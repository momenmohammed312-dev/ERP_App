import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/logger.dart';
import '../../config/license_config.dart';
import '../../services/online_license_service.dart';
import '../../services/license_manager.dart';

/// Service for handling periodic online license validation & 24/7 heartbeat.
///  - Runs non-blocking at startup so dead networks never stall POS boot.
///  - Runs a lightweight 6-hour timer (inner checkin throttled to 24h).
///  - Only stamps `last_online_validation` when the server actually responded.
///  - Skips automatic check-ins for `offline_file` licenses.
///  - Pings lightweight trial telemetry for time-limited trial builds.
class PeriodicLicenseValidator {
  static const String _lastValidationKey = 'last_online_validation';
  static const Duration _validationInterval = Duration(days: 7);
  static const Duration _heartbeatTick = Duration(hours: 6);
  static const int _maxOfflineDays = 14; // 7 days + 7 days grace

  static Timer? _heartbeatTimer;

  static final PeriodicLicenseValidator _instance =
      PeriodicLicenseValidator._internal();
  factory PeriodicLicenseValidator() => _instance;
  PeriodicLicenseValidator._internal();

  /// Starts the background heartbeat loop for POS terminals that stay open 24/7.
  static void startHeartbeatTimer() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatTick, (_) {
      unawaited(runHeartbeatCycle());
    });
  }

  static void stopHeartbeatTimer() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  /// Main validation method called at startup (or non-blocking via `unawaited`).
  static Future<bool> validateWithPeriodicCheck() async {
    try {
      final licenseManager = LicenseManager();
      final isLicenseValid = await licenseManager.isLicenseValid();

      if (isLicenseValid) {
        await runHeartbeatCycle();
        return true;
      }
      return false;
    } catch (e) {
      AppLogger.e('Error validating license: $e');
      return false;
    }
  }

  /// Performs a single non-blocking heartbeat cycle:
  ///  - Time-limited trial -> fire-and-forget trial_ping
  ///  - Offline file license -> skip automatic online check-in
  ///  - Online paid license -> check-in (throttled to 1/day inside OnlineLicenseService)
  static Future<void> runHeartbeatCycle() async {
    try {
      if (LicenseConfig.isPermanentFreeVersion) return;

      final licenseManager = LicenseManager();
      final currentLicense = await licenseManager.getCurrentLicense();
      if (currentLicense == null) return;

      if (currentLicense.type == LicenseType.trial ||
          currentLicense.licenseKey.startsWith('TRIAL_')) {
        if (LicenseConfig.isTimeLimitedTrial) {
          await OnlineLicenseService().pingTrialTelemetry(
            trialDays: LicenseConfig.freeTrialDays,
            expiresAt: currentLicense.expiryDate,
          );
        }
        return;
      }

      if (currentLicense.type == LicenseType.free ||
          currentLicense.deviceFingerprint == 'free' ||
          currentLicense.licenseMode == 'offline_file') {
        return;
      }

      final result = await OnlineLicenseService().performCheckinIfNeeded(
        currentLicense.licenseKey,
      );

      // Stamp ONLY when the server was actually reached; never erase the
      // offline-age counter during a transient outage.
      if (result.status != OnlineLicenseStatus.offline) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _lastValidationKey,
          DateTime.now().toIso8601String(),
        );
      }

      switch (result.status) {
        case OnlineLicenseStatus.active:
          AppLogger.i('Periodic license check-in successful');
          break;
        case OnlineLicenseStatus.expired:
          AppLogger.w('License expired during periodic validation');
          break;
        case OnlineLicenseStatus.suspended:
        case OnlineLicenseStatus.revoked:
          AppLogger.w('License ${result.status.name} during periodic check-in');
          break;
        case OnlineLicenseStatus.offline:
          final daysSinceLastValidation = await _getDaysSinceLastValidation();
          if (daysSinceLastValidation > _maxOfflineDays) {
            AppLogger.w(
              'License has not reached server for $daysSinceLastValidation days',
            );
          }
          break;
        default:
          AppLogger.w('Unexpected validation status: ${result.status}');
          break;
      }
    } catch (e) {
      AppLogger.e('Error during periodic license heartbeat: $e');
    }
  }

  static Future<bool> _needsPeriodicValidation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastValidationStr = prefs.getString(_lastValidationKey);
      if (lastValidationStr == null) return true;
      final lastValidation = DateTime.parse(lastValidationStr);
      return DateTime.now().difference(lastValidation) >= _validationInterval;
    } catch (e) {
      return true;
    }
  }

  static Future<int> _getDaysSinceLastValidation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastValidationStr = prefs.getString(_lastValidationKey);
      if (lastValidationStr == null) return 999;
      final lastValidation = DateTime.parse(lastValidationStr);
      return DateTime.now().difference(lastValidation).inDays;
    } catch (e) {
      return 999;
    }
  }

  static Future<void> clearValidationCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_lastValidationKey);
    } catch (e) {
      AppLogger.e('Error clearing validation cache: $e');
    }
  }

  static Future<Map<String, dynamic>> getValidationStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastValidationStr = prefs.getString(_lastValidationKey);
      final daysSinceLastValidation = await _getDaysSinceLastValidation();
      final needsValidation = await _needsPeriodicValidation();

      return {
        'lastValidation': lastValidationStr,
        'daysSinceLastValidation': daysSinceLastValidation,
        'needsValidation': needsValidation,
        'isInGracePeriod':
            daysSinceLastValidation > 7 && daysSinceLastValidation <= 14,
        'isBeyondGracePeriod': daysSinceLastValidation > 14,
      };
    } catch (e) {
      return {'error': e.toString()};
    }
  }
}
