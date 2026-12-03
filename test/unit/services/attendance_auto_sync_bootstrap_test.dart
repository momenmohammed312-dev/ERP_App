import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/app_bootstrap.dart';
import 'package:pos_offline_desktop/core/config/app_features.dart';
import 'package:pos_offline_desktop/core/config/app_flavor.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/provider/app_database_provider.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_calculation_engine.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_source.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_sync_service.dart';

class _FakeAutoSyncSource extends AttendanceSource {
  final List<RawAttendanceEvent> events;
  final Completer<void>? gate;
  int fetchCount = 0;

  _FakeAutoSyncSource({required this.events, this.gate})
      : super(deviceIdentifier: 'fake-auto-sync');

  @override
  AttendanceSourceStatus get status => AttendanceSourceStatus.connected;

  @override
  Future<bool> connect() async => true;

  @override
  Future<void> disconnect() async {}

  @override
  Future<List<RawAttendanceEvent>> fetchEvents({DateTime? since}) async {
    fetchCount++;
    if (gate != null) {
      await gate!.future;
    }
    if (since == null) return List.of(events);
    return events.where((e) => e.eventTime.isAfter(since)).toList();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async => '.',
      );

  setUp(() {
    AppFeatures.enableAllFeaturesOverride = false;
    AppFlavor.initialize(Flavor.hr);
  });

  tearDown(() {
    AppFeatures.enableAllFeaturesOverride = null;
    AppFlavor.initialize(Flavor.base);
  });

  Future<(AppDatabase, int)> createSeededDb(DateTime now) async {
    final db = AppDatabase(NativeDatabase.memory());
    await db.staffManagementDao.addStaff(
      StaffTableCompanion.insert(
        staffId: 'EMP-1',
        name: 'Test Employee',
        department: const Value('Production'),
        position: 'Operator',
        employmentType: 'weekly',
        basicSalary: 1500,
        hireDate: DateTime(2026, 1, 1),
        status: 'active',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final devId = await db.attendanceDeviceDao.addDevice(
      BiometricDevicesCompanion.insert(
        deviceCode: 'ZK-AUTO-1',
        name: 'ZKTeco Main',
        connectionType: 'tcp_ip',
        ipAddress: const Value('192.0.2.10'),
        port: const Value(4370),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.attendanceDeviceDao.addMapping(
      StaffBiometricMappingsCompanion.insert(
        staffId: 'EMP-1',
        deviceId: devId,
        externalUserId: '101',
        enrollmentStatus: 'enrolled',
        createdAt: now,
        updatedAt: now,
      ),
    );
    return (db, devId);
  }

  test(
    'initializeAttendanceAutoSync starts auto-sync and pulls missed punches at app launch',
    () async {
      final now = DateTime.now();
      final missedCheckIn = DateTime(now.year, now.month, now.day, 8, 5);
      final (db, devId) = await createSeededDb(now);
      final fakeSource = _FakeAutoSyncSource(
        events: [
          RawAttendanceEvent(
            externalUserId: '101',
            eventTime: missedCheckIn,
            eventType: 'check_in',
          ),
        ],
      );

      final createdServices = <AttendanceSyncService>[];
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) {
            ref.onDispose(db.close);
            return db;
          }),
          attendanceSyncServiceProvider.overrideWith((ref) {
            final deviceDao = ref.watch(attendanceDeviceDaoProvider);
            final database = ref.watch(appDatabaseProvider);
            final engine = AttendanceCalculationEngine(
              database,
              deviceDao,
              database.staffManagementDao,
            );
            final svc = AttendanceSyncService(
              deviceDao,
              database.staffManagementDao,
              engine,
              sourceFactory: (_) => fakeSource,
            );
            svc.startAutoSync(interval: const Duration(minutes: 2));
            ref.onDispose(svc.stopAutoSync);
            createdServices.add(svc);
            return svc;
          }),
        ],
      );
      addTearDown(container.dispose);

      await initializeAttendanceAutoSync(container, waitForInitialSync: true);

      expect(createdServices, hasLength(1));
      expect(createdServices.single.isAutoSyncEnabled, isTrue);
      expect(fakeSource.fetchCount, 1);

      final attendance = await db.staffManagementDao.getAttendanceByStaff('EMP-1');
      expect(attendance, hasLength(1));
      expect(attendance.single.checkInTime, missedCheckIn);

      final logs = await db.attendanceDeviceDao.getRecentSyncLogs(10);
      expect(
        logs.any(
          (l) =>
              l.deviceId == devId &&
              l.triggeredBy == 'app_start' &&
              l.status == 'success',
        ),
        isTrue,
      );

      container.dispose();
      expect(createdServices.single.isAutoSyncEnabled, isFalse);
    },
  );

  test(
    'initializeAttendanceAutoSync skips flavors without staff module',
    () async {
      AppFlavor.initialize(Flavor.vegetable);
      var providerBuilt = false;

      final container = ProviderContainer(
        overrides: [
          attendanceSyncServiceProvider.overrideWith((ref) {
            providerBuilt = true;
            throw StateError('Should not build attendance sync for vegetable flavor');
          }),
        ],
      );
      addTearDown(container.dispose);

      await initializeAttendanceAutoSync(container);
      expect(providerBuilt, isFalse);
    },
  );

  test(
    'startAutoSync with runImmediately avoids overlapping ticks while sync is in flight',
    () async {
      final now = DateTime.now();
      final (db, _) = await createSeededDb(now);
      addTearDown(db.close);
      final gate = Completer<void>();
      final fakeSource = _FakeAutoSyncSource(events: const [], gate: gate);
      final engine = AttendanceCalculationEngine(
        db,
        db.attendanceDeviceDao,
        db.staffManagementDao,
      );
      final svc = AttendanceSyncService(
        db.attendanceDeviceDao,
        db.staffManagementDao,
        engine,
        sourceFactory: (_) => fakeSource,
      );
      addTearDown(svc.stopAutoSync);

      svc.startAutoSync(
        interval: const Duration(milliseconds: 25),
        runImmediately: true,
      );

      // Give immediate microtask + several timer intervals time to attempt ticks
      // while the first sync is blocked on `gate`.
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(fakeSource.fetchCount, 1);

      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(fakeSource.fetchCount, greaterThanOrEqualTo(2));
    },
  );
}
