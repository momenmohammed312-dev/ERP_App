import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pos_offline_desktop/config/license_config.dart';
import 'package:pos_offline_desktop/core/services/periodic_license_validator.dart';
import 'package:pos_offline_desktop/services/hardware_id_service.dart';
import 'package:pos_offline_desktop/services/license_entitlement.dart';
import 'package:pos_offline_desktop/services/license_manager.dart';
import 'package:pos_offline_desktop/services/online_license_service.dart';
import 'package:pos_offline_desktop/services/secure_license_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fixtures = 'test/fixtures/license';
late final String _publicPem;
late final RSAPrivateKey _serverKey;

const _machine = 'MACHINE-HB';
const _install = 'INSTALL-HB';

String _makeLease({
  String plan = 'yearly',
  List<String> features = const ['pos', 'cash_sales', 'inventory', 'reports', 'manufacturing'],
  int? maxUsers,
  String? licenseMode,
  Duration validFor = const Duration(days: 30),
  String licenseKey = 'POS-HB-0001',
}) {
  final now = DateTime.now();
  int secs(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;
  final payload = <String, dynamic>{
    'license_key': licenseKey,
    'machine_guid': _machine,
    'install_uuid': _install,
    'plan': plan,
    'features': features,
    'license_expires_at': now.add(const Duration(days: 365)).toUtc().toIso8601String(),
    'status': 'active',
    'iat': secs(now.subtract(const Duration(minutes: 1))),
    'exp': secs(now.add(validFor)),
  };
  if (maxUsers != null) payload['max_users'] = maxUsers;
  if (licenseMode != null) payload['license_mode'] = licenseMode;
  return JWT(payload).sign(_serverKey, algorithm: JWTAlgorithm.RS256, noIssueAt: true);
}

void main() {
  late Directory tmp;

  setUpAll(() {
    _publicPem = File('$_fixtures/test_public.pem').readAsStringSync();
    _serverKey = RSAPrivateKey(File('$_fixtures/test_private.pem').readAsStringSync());
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('online_hb_test_');
    SecureLicenseStorage.useDirectory(tmp);
    SharedPreferences.setMockInitialValues({});
    LicenseConfig.publicKeyOverride = _publicPem;
    LicenseConfig.isFreeVersionOverride = false;
    LicenseConfig.freeTrialDaysOverride = 36500;
    HardwareIdService.debugMachineGuid = _machine;
    HardwareIdService.debugInstallUuid = _install;
    OnlineLicenseService.apiUrlOverride = 'https://test.local/functions/v1/license_api';
    OnlineLicenseService.anonKeyOverride = 'sb_publishable_test_key';
    OnlineLicenseService.httpClientOverride = null;
    LicenseEntitlement.instance.reset();
    await OnlineLicenseService().clearCache();
  });

  tearDown(() async {
    LicenseConfig.publicKeyOverride = null;
    LicenseConfig.isFreeVersionOverride = null;
    LicenseConfig.freeTrialDaysOverride = null;
    HardwareIdService.debugMachineGuid = null;
    HardwareIdService.debugInstallUuid = null;
    OnlineLicenseService.apiUrlOverride = null;
    OnlineLicenseService.anonKeyOverride = null;
    OnlineLicenseService.runtimeUrlOverride = null;
    OnlineLicenseService.httpClientOverride = null;
    PeriodicLicenseValidator.stopHeartbeatTimer();
    if (await tmp.exists()) {
      await tmp.delete(recursive: true);
    }
  });

  test('sends apikey, Authorization, hardware_id, flavor, and app_version', () async {
    Map<String, String>? capturedHeaders;
    Map<String, dynamic>? capturedBody;

    OnlineLicenseService.httpClientOverride = MockClient((req) async {
      capturedHeaders = req.headers;
      capturedBody = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'status': 'success',
          'lease_token': _makeLease(maxUsers: 7, licenseMode: 'online'),
          'server_time': DateTime.now().toUtc().toIso8601String(),
        }),
        200,
      );
    });

    final res = await OnlineLicenseService().activateLicense('POS-HB-0001');
    expect(res.isAllowed, isTrue);
    expect(capturedHeaders?['apikey'], 'sb_publishable_test_key');
    expect(capturedHeaders?['Authorization'], 'Bearer sb_publishable_test_key');
    expect(capturedBody?['action'], 'activate');
    expect(capturedBody?['hardware_id'], isA<String>());
    expect((capturedBody?['hardware_id'] as String).isNotEmpty, isTrue);
    expect(capturedBody?['flavor'], 'base');
    expect(capturedBody?['app_version'], LicenseConfig.appVersion);

    final lic = await LicenseManager().getCurrentLicense();
    expect(lic, isNotNull);
    expect(lic!.maxUsers, 7);
    expect(lic.licenseMode, 'online');
    expect(LicenseEntitlement.instance.grants('manufacturing'), isTrue);
  });

  test('forceRefreshLicense bypasses 24h throttle and updates entitlements', () async {
    var calls = 0;
    OnlineLicenseService.httpClientOverride = MockClient((req) async {
      calls++;
      final feats = calls == 1
          ? ['pos', 'cash_sales', 'inventory', 'reports']
          : ['pos', 'cash_sales', 'inventory', 'reports', 'manufacturing'];
      return http.Response(
        jsonEncode({
          'status': 'success',
          'lease_token': _makeLease(features: feats),
          'server_time': DateTime.now().toUtc().toIso8601String(),
        }),
        200,
      );
    });

    await OnlineLicenseService().activateLicense('POS-HB-0001');
    expect(LicenseEntitlement.instance.grants('manufacturing'), isFalse);

    // Regular checkin is throttled
    final skipped = await OnlineLicenseService().performCheckinIfNeeded('POS-HB-0001');
    expect(skipped.isAllowed, isTrue);
    expect(calls, 1);

    // Force refresh bypasses throttle and immediately grants new module
    final refreshed = await OnlineLicenseService().forceRefreshLicense('POS-HB-0001');
    expect(refreshed.isAllowed, isTrue);
    expect(calls, 2);
    expect(LicenseEntitlement.instance.grants('manufacturing'), isTrue);
  });

  test('definitive 403 suspended drops lease, resets entitlements, and broadcasts event', () async {
    final events = <OnlineLicenseResult>[];
    final sub = OnlineLicenseService().onLicenseStateChanged.listen(events.add);

    OnlineLicenseService.httpClientOverride = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      if (body['action'] == 'activate') {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'lease_token': _makeLease(),
            'server_time': DateTime.now().toUtc().toIso8601String(),
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'error': 'License is suspended',
          'suspended_reason': 'برجاء تجديد الاشتراك',
        }),
        403,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    await OnlineLicenseService().activateLicense('POS-HB-0001');
    expect(LicenseEntitlement.instance.grants('manufacturing'), isTrue);

    final rejected = await OnlineLicenseService().forceRefreshLicense('POS-HB-0001');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(rejected.status, OnlineLicenseStatus.suspended);
    expect(rejected.suspendedReason, 'برجاء تجديد الاشتراك');
    expect(LicenseEntitlement.instance.isLoaded, isFalse);
    expect(LicenseEntitlement.instance.grants('manufacturing'), isFalse);
    expect(await LicenseManager().getCurrentLicense(), isNull);
    expect(events.any((e) => e.status == OnlineLicenseStatus.suspended), isTrue);

    await sub.cancel();
  });

  test('offline / 500 keeps local lease and does NOT stamp last_online_validation', () async {
    OnlineLicenseService.httpClientOverride = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      if (body['action'] == 'activate') {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'lease_token': _makeLease(),
            'server_time': DateTime.now().toUtc().toIso8601String(),
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'error': 'Internal server error'}), 500);
    });

    await OnlineLicenseService().activateLicense('POS-HB-0001');
    await OnlineLicenseService().clearCache();
    await PeriodicLicenseValidator.clearValidationCache();

    await PeriodicLicenseValidator.runHeartbeatCycle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('last_online_validation'), isNull);
    final lic = await LicenseManager().getCurrentLicense();
    expect(lic, isNotNull);
    expect(lic!.isValid, isTrue);
  });

  test('pingTrialTelemetry sends trial_ping and ignores network errors gracefully', () async {
    String? sentAction;
    OnlineLicenseService.httpClientOverride = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      sentAction = body['action'] as String?;
      return http.Response(jsonEncode({'status': 'recorded'}), 200);
    });

    await OnlineLicenseService().pingTrialTelemetry(
      trialDays: 7,
      expiresAt: DateTime.now().add(const Duration(days: 7)),
    );
    expect(sentAction, 'trial_ping');

    // Simulate dead network — must never throw
    await OnlineLicenseService().clearCache();
    OnlineLicenseService.httpClientOverride = MockClient((_) async {
      throw TimeoutException('offline');
    });
    await OnlineLicenseService().pingTrialTelemetry(
      trialDays: 7,
      expiresAt: DateTime.now().add(const Duration(days: 7)),
    );
  });

  test('backward compatible with RS256 lease lacking max_users and license_mode', () async {
    final legacyLease = _makeLease(plan: 'yearly', maxUsers: null, licenseMode: null);
    final saved = await LicenseManager().saveLease(legacyLease);
    expect(saved.isValid, isTrue);
    expect(saved.license!.maxUsers, 5); // professional fallback for yearly
    expect(saved.license!.licenseMode, 'online');
  });

  test('offline_file lease is skipped during automatic heartbeat', () async {
    var networkCalled = false;
    OnlineLicenseService.httpClientOverride = MockClient((_) async {
      networkCalled = true;
      return http.Response('{}', 500);
    });

    final offlineLease = _makeLease(licenseMode: 'offline_file');
    final saved = await LicenseManager().saveLease(offlineLease);
    expect(saved.isValid, isTrue);
    expect(saved.license!.licenseMode, 'offline_file');

    await PeriodicLicenseValidator.runHeartbeatCycle();
    expect(networkCalled, isFalse);
  });

  test('404 notFound on background checkin NEVER revokes a valid RS256 license', () async {
    OnlineLicenseService.httpClientOverride = MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      if (body['action'] == 'activate') {
        return http.Response(
          jsonEncode({
            'status': 'success',
            'lease_token': _makeLease(),
            'server_time': DateTime.now().toUtc().toIso8601String(),
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response(
        jsonEncode({'error': 'Invalid license key'}),
        404,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    await OnlineLicenseService().activateLicense('POS-HB-0001');
    expect(LicenseEntitlement.instance.grants('manufacturing'), isTrue);

    final res = await OnlineLicenseService().forceRefreshLicense('POS-HB-0001');
    expect(res.status, OnlineLicenseStatus.notFound);
    expect(res.shouldRevokeOnCheckin, isFalse);

    // Existing customer keeps working without interruption!
    expect(LicenseEntitlement.instance.grants('manufacturing'), isTrue);
    final lic = await LicenseManager().getCurrentLicense();
    expect(lic, isNotNull);
    expect(lic!.isValid, isTrue);
  });

  test('importLicenseDocument on legacy RS256 JWT without license_mode stores offline_file and skips heartbeat', () async {
    var networkCalled = false;
    OnlineLicenseService.httpClientOverride = MockClient((_) async {
      networkCalled = true;
      return http.Response(jsonEncode({'error': 'Invalid license key'}), 404);
    });

    final legacyOfflineJwt = _makeLease(plan: 'yearly', licenseMode: null);
    final envelope = jsonEncode({
      'madar_license_envelope': 'v1',
      'lease': legacyOfflineJwt,
    });
    final imported = await LicenseManager().importLicenseDocument(envelope);
    expect(imported.isValid, isTrue);
    expect(imported.license!.licenseMode, 'offline_file');

    final readBack = await LicenseManager().getCurrentLicense();
    expect(readBack, isNotNull);
    expect(readBack!.licenseMode, 'offline_file');

    await PeriodicLicenseValidator.runHeartbeatCycle();
    expect(networkCalled, isFalse);
  });
}
