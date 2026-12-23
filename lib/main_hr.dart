import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pos_offline_desktop/app_bootstrap.dart';
import 'package:pos_offline_desktop/core/config/app_flavor.dart';
import 'package:pos_offline_desktop/core/utils/logger.dart';

/// Entry point for the standalone HR & Biometric Attendance (الموظفين والبصمة) flavor.
///
/// Build examples:
/// ```bash
/// flutter run -t lib/main_hr.dart --dart-define=FLAVOR=hr --dart-define=FREE_VERSION=true
/// .\build_release.ps1 -Flavor hr -DisableCloudSync
/// ```
void main() {
  runZonedGuarded<Future<void>>(() => bootstrapApp(flavor: Flavor.hr), (
    error,
    stack,
  ) {
    AppLogger.e('Fatal error outside the Flutter zone', error, stack);
    debugPrint('FATAL: $error\n$stack');
  });
}
