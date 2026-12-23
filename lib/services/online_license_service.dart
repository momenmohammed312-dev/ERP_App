import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'license_manager.dart';
import 'hardware_id_service.dart';
import '../config/license_config.dart';
import '../core/config/app_flavor.dart';
import '../core/utils/logger.dart';

enum OnlineLicenseStatus {
  active,
  suspended,
  expired,
  revoked,
  notFound,
  wrongDevice,
  offline,
}

class OnlineLicenseResult {
  final OnlineLicenseStatus status;
  final String message;
  final int warningCount;
  final String? suspendedReason;
  final DateTime? expiresAt;

  const OnlineLicenseResult({
    required this.status,
    required this.message,
    this.warningCount = 0,
    this.suspendedReason,
    this.expiresAt,
  });

  bool get isAllowed => status == OnlineLicenseStatus.active;
  bool get isSuspended => status == OnlineLicenseStatus.suspended;

  /// True when the SERVER explicitly refused the license (as opposed to
  /// "no internet" or a server glitch). Used for first-time activation.
  bool get isDefinitiveRejection =>
      status == OnlineLicenseStatus.suspended ||
      status == OnlineLicenseStatus.expired ||
      status == OnlineLicenseStatus.revoked ||
      status == OnlineLicenseStatus.notFound ||
      status == OnlineLicenseStatus.wrongDevice;

  /// Only explicit 403 refusals (suspended/revoked/expired/wrongDevice) may
  /// drop an already-verified RS256 license during background check-in.
  /// HTTP 404 (notFound) is excluded so existing customers with valid offline
  /// `.madarlicense` files not yet registered in the cloud DB are NEVER locked out.
  bool get shouldRevokeOnCheckin =>
      status == OnlineLicenseStatus.suspended ||
      status == OnlineLicenseStatus.expired ||
      status == OnlineLicenseStatus.revoked ||
      status == OnlineLicenseStatus.wrongDevice;
}

/// Talks to the licensing API (Supabase Edge Function or portable REST server).
///  - activate: first activation, binds this device and returns a signed lease
///  - checkin : renews the lease (at most once a day, never blocks offline use)
///  - trial_ping: lightweight non-blocking trial visibility telemetry
/// The lease itself is verified/stored by [LicenseManager.saveLease].
class OnlineLicenseService {
  static const String _lastCheckinKey = 'online_last_checkin';
  static const String _lastTrialPingKey = 'trial_last_ping';
  static const Duration _checkinInterval = Duration(days: 1);
  static const Duration _requestTimeout = Duration(seconds: 8);

  /// Override with --dart-define=LICENSE_API_URL=...
  /// Test seams (null in production).
  @visibleForTesting
  static http.Client? httpClientOverride;
  @visibleForTesting
  static String? apiUrlOverride;
  @visibleForTesting
  static String? anonKeyOverride;

  /// Optional custom URL set by the user in Settings/ActivationScreen (null = use build config).
  static String? runtimeUrlOverride;

  static String get _url =>
      apiUrlOverride ?? runtimeUrlOverride ?? LicenseConfig.licenseApiUrl;

  static String get _anonKey =>
      anonKeyOverride ?? LicenseConfig.licenseApiAnonKey;

  final LicenseManager _licenseManager = LicenseManager();

  /// Broadcasts live online license state updates (lease refreshed or definitively rejected)
  /// so a running app immediately updates entitlements & routes without requiring a restart.
  final StreamController<OnlineLicenseResult> _stateChangesController =
      StreamController<OnlineLicenseResult>.broadcast();

  Stream<OnlineLicenseResult> get onLicenseStateChanged =>
      _stateChangesController.stream;

  OnlineLicenseResult? lastRejection;

  static final OnlineLicenseService _instance =
      OnlineLicenseService._internal();
  factory OnlineLicenseService() => _instance;
  OnlineLicenseService._internal();

  Map<String, String> _buildHeaders() {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (_anonKey.isNotEmpty) {
      headers['apikey'] = _anonKey;
      headers['Authorization'] = 'Bearer $_anonKey';
    }
    return headers;
  }

  static String _currentFlavorName() =>
      AppFlavor.isInitialized ? AppFlavor.current.name : 'base';

  /// First activation with a key typed by the customer.
  Future<OnlineLicenseResult> activateLicense(String licenseKey) {
    return _callLicenseApi(licenseKey, 'activate');
  }

  /// Manual "تحديث الترخيص من السحابة" button — bypasses the 24-hour throttle.
  Future<OnlineLicenseResult> forceRefreshLicense(String licenseKey) {
    return _callLicenseApi(licenseKey, 'checkin');
  }

  /// Background renewal. Skips the network when the last check-in is recent.
  Future<OnlineLicenseResult> performCheckinIfNeeded(
    String licenseKey, {
    int activeUsersCount = 1,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final last = DateTime.tryParse(prefs.getString(_lastCheckinKey) ?? '');
    if (last != null && DateTime.now().difference(last) < _checkinInterval) {
      return const OnlineLicenseResult(
        status: OnlineLicenseStatus.active,
        message: 'تم التحقق مؤخراً',
      );
    }
    return _callLicenseApi(
      licenseKey,
      'checkin',
      activeUsersCount: activeUsersCount,
    );
  }

  /// Lightweight fire-and-forget trial ping (throttled to 1/day).
  /// Never throws and never affects the local trial's validity when offline.
  Future<void> pingTrialTelemetry({
    required int trialDays,
    required DateTime expiresAt,
  }) async {
    if (_url.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final last = DateTime.tryParse(prefs.getString(_lastTrialPingKey) ?? '');
      if (last != null && DateTime.now().difference(last) < _checkinInterval) {
        return;
      }

      final post = httpClientOverride?.post ?? http.post;
      final response = await post(
            Uri.parse(_url),
            headers: _buildHeaders(),
            body: jsonEncode({
              'action': 'trial_ping',
              'hardware_id': await HardwareIdService.getHardwareId(),
              'machine_guid': await HardwareIdService.getMachineGuid(),
              'install_uuid': await HardwareIdService.getInstallUuid(),
              'device_name': await HardwareIdService.getDeviceName(),
              'platform': await HardwareIdService.getPlatformName(),
              'flavor': _currentFlavorName(),
              'app_version': LicenseConfig.appVersion,
              'trial_days': trialDays,
              'expires_at': expiresAt.toUtc().toIso8601String(),
            }),
          )
          .timeout(_requestTimeout);

      if (response.statusCode == 200) {
        await prefs.setString(
          _lastTrialPingKey,
          DateTime.now().toIso8601String(),
        );
      }
    } catch (e) {
      AppLogger.w('Trial telemetry skipped (offline): $e');
    }
  }

  Future<OnlineLicenseResult> _callLicenseApi(
    String licenseKey,
    String action, {
    int activeUsersCount = 1,
  }) async {
    if (_url.isEmpty) {
      AppLogger.e('LICENSE_API_URL not injected via --dart-define');
      return const OnlineLicenseResult(
        status: OnlineLicenseStatus.offline,
        message: 'خادم التراخيص غير مُعدّ في هذه النسخة.',
      );
    }

    try {
      final post = httpClientOverride?.post ?? http.post;
      final response = await post(
            Uri.parse(_url),
            headers: _buildHeaders(),
            body: jsonEncode({
              'action': action,
              'license_key': licenseKey,
              'hardware_id': await HardwareIdService.getHardwareId(),
              'machine_guid': await HardwareIdService.getMachineGuid(),
              'install_uuid': await HardwareIdService.getInstallUuid(),
              'device_name': await HardwareIdService.getDeviceName(),
              'platform': await HardwareIdService.getPlatformName(),
              'flavor': _currentFlavorName(),
              'app_version': LicenseConfig.appVersion,
              'active_users_count': activeUsersCount < 1 ? 1 : activeUsersCount,
            }),
          )
          .timeout(_requestTimeout);

      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

      if (response.statusCode == 200) {
        final saved = await _licenseManager.saveLease(
          data['lease_token'] as String,
          serverTime: data['server_time'] as String?,
        );
        if (!saved.isValid) {
          return OnlineLicenseResult(
            status: OnlineLicenseStatus.offline,
            message: saved.errorMessage ?? 'تعذر حفظ الترخيص.',
          );
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _lastCheckinKey,
          DateTime.now().toIso8601String(),
        );
        lastRejection = null;
        final result = OnlineLicenseResult(
          status: OnlineLicenseStatus.active,
          message: 'تم تحديث والتحقق من الترخيص بنجاح',
          expiresAt: DateTime.tryParse(
            '${data['license_expires_at'] ?? data['expires_at']}',
          ),
        );
        if (!_stateChangesController.isClosed) {
          _stateChangesController.add(result);
        }
        return result;
      }

      final errorMsg = '${data['error'] ?? 'Unknown error'}';
      final serverReason = data['suspended_reason'] as String?;
      AppLogger.w('License API ${response.statusCode}: $errorMsg');
      final result = _mapRejection(
        response.statusCode,
        errorMsg,
        serverReason: serverReason,
      );

      // Only explicit 403 refusals (suspended, revoked, expired, device limit)
      // drop an already-verified RS256 license during background check-in.
      // HTTP 404 (notFound) never locks out an existing offline/unmigrated key.
      if (action == 'checkin' && result.shouldRevokeOnCheckin) {
        lastRejection = result;
        await _licenseManager.deactivate();
        if (!_stateChangesController.isClosed) {
          _stateChangesController.add(result);
        }
      }
      return result;
    } catch (e) {
      // No internet / timeout / bad response: keep working on the stored
      // lease. For a first activation there is nothing to fall back to.
      AppLogger.w('License API unreachable: $e');
      return OnlineLicenseResult(
        status: OnlineLicenseStatus.offline,
        message: action == 'activate'
            ? 'تعذر الاتصال بالإنترنت. التفعيل الأول يحتاج اتصالاً بالإنترنت.'
            : 'لا يوجد اتصال بالإنترنت — التطبيق يعمل بالترخيص المحفوظ.',
      );
    }
  }

  /// Maps a server refusal to a status. Only 403/404 are definitive; anything
  /// else (500, malformed...) is treated as a temporary problem.
  OnlineLicenseResult _mapRejection(
    int code,
    String msg, {
    String? serverReason,
  }) {
    if (code != 403 && code != 404) {
      return const OnlineLicenseResult(
        status: OnlineLicenseStatus.offline,
        message: 'تعذر التحقق من الترخيص حالياً. حاول لاحقاً.',
      );
    }
    final m = msg.toLowerCase();
    if (m.contains('suspended')) {
      return OnlineLicenseResult(
        status: OnlineLicenseStatus.suspended,
        message: serverReason?.isNotEmpty == true
            ? 'تم إيقاف هذا الترخيص: $serverReason'
            : 'تم إيقاف هذا الترخيص. تواصل مع الدعم.',
        suspendedReason:
            serverReason?.isNotEmpty == true
                ? serverReason
                : 'تم إيقاف ترخيص المنظومة من قِبل المزود.',
      );
    }
    if (m.contains('revoked')) {
      return OnlineLicenseResult(
        status: OnlineLicenseStatus.revoked,
        message: serverReason?.isNotEmpty == true
            ? 'تم إلغاء هذا الترخيص: $serverReason'
            : 'تم إلغاء هذا الترخيص. تواصل مع الدعم.',
        suspendedReason: serverReason,
      );
    }
    if (m.contains('expired')) {
      return const OnlineLicenseResult(
        status: OnlineLicenseStatus.expired,
        message: 'انتهت صلاحية الترخيص.',
      );
    }
    if (m.contains('limit reached') || m.contains('blocked')) {
      return const OnlineLicenseResult(
        status: OnlineLicenseStatus.wrongDevice,
        message:
            'هذا الترخيص مُفعَّل على جهاز آخر. تواصل مع الدعم لنقله لهذا الجهاز.',
      );
    }
    return const OnlineLicenseResult(
      status: OnlineLicenseStatus.notFound,
      message: 'مفتاح الترخيص غير صحيح.',
    );
  }

  Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastCheckinKey);
    await prefs.remove(_lastTrialPingKey);
    lastRejection = null;
  }
}
