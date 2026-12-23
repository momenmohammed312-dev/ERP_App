import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pos_offline_desktop/core/config/app_flavor.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/services/enhanced_backup_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory rootDir;
  late File templateDbFile;
  late Directory testDir;
  late Directory backupsDir;
  late File liveDbFile;
  late AppDatabase db;
  late EnhancedBackupService service;

  setUpAll(() async {
    AppFlavor.initialize(Flavor.hr);
    rootDir = await Directory.systemTemp.createTemp('madar_bug041_root_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall _) async => rootDir.path,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/shared_preferences'),
          (MethodCall call) async =>
              call.method == 'getAll' ? <String, dynamic>{} : true,
        );

    templateDbFile = File(p.join(rootDir.path, 'template_v84.sqlite'));
    final seedDb = AppDatabase(NativeDatabase(templateDbFile));
    await seedDb
        .customSelect("SELECT name FROM sqlite_master WHERE type='table'")
        .get();
    await seedDb.close();
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/shared_preferences'),
          null,
        );
    if (await rootDir.exists()) {
      await rootDir.delete(recursive: true);
    }
  });

  setUp(() async {
    testDir = await Directory.systemTemp.createTemp('madar_bug041_case_');
    backupsDir = Directory(p.join(testDir.path, 'backups'))
      ..createSync(recursive: true);
    liveDbFile = File(p.join(testDir.path, '${AppFlavor.databaseName}.sqlite'));
    await templateDbFile.copy(liveDbFile.path);

    EnhancedBackupService.customBackupDirectory = backupsDir;
    EnhancedBackupService.customDatabasePath = liveDbFile.path;

    db = AppDatabase(NativeDatabase(liveDbFile));
    await db
        .customSelect("SELECT name FROM sqlite_master WHERE type='table'")
        .get();

    service = EnhancedBackupService();
    service.init(db);
  });

  tearDown(() async {
    EnhancedBackupService.customBackupDirectory = null;
    EnhancedBackupService.customDatabasePath = null;
    try {
      await db.close();
    } catch (_) {}
    if (await testDir.exists()) {
      await testDir.delete(recursive: true);
    }
  });

  test(
    'BUG-041: reads SQLite user_version (84) read-only and allows restore on Flavor.hr',
    () async {
      final headerVersion = await service.readDatabaseUserVersionForTest(
        liveDbFile.path,
      );
      expect(headerVersion, AppDatabase.currentSchemaVersion);

      await db.customInsert(
        "INSERT INTO customers (id, name, phone, address, opening_balance, status) "
        "VALUES ('hr-c1', 'عميل اختبار 041', '01000000000', 'القاهرة', 0.0, 'Active')",
      );

      final backupInfo = await service.createBackup(
        type: 'manual',
        description: 'BUG-041 schema 84 restore check',
        encrypt: false,
      );

      await db.customUpdate("DELETE FROM customers WHERE id = 'hr-c1'");

      final restored = await service.restoreBackup(backupInfo.filename);
      expect(restored, isTrue);

      final restoredHeaderVersion = await service.readDatabaseUserVersionForTest(
        liveDbFile.path,
      );
      expect(restoredHeaderVersion, AppDatabase.currentSchemaVersion);

      final reopened = AppDatabase(NativeDatabase(liveDbFile));
      try {
        final rows = await reopened
            .customSelect("SELECT name FROM customers WHERE id = 'hr-c1'")
            .get();
        expect(rows.length, 1);
        expect(rows.first.data['name'], 'عميل اختبار 041');
      } finally {
        await reopened.close();
      }
    },
  );

  test(
    'BUG-041: restoreBackup rejects backup from a newer schemaVersion without altering live DB',
    () async {
      await db.customInsert(
        "INSERT INTO customers (id, name, phone, address, opening_balance, status) "
        "VALUES ('hr-keep', 'بيانات محفوظة', '01000000001', 'الجيزة', 0.0, 'Active')",
      );

      final futureVersion = AppDatabase.currentSchemaVersion + 15;
      await db.customStatement('PRAGMA user_version = $futureVersion');
      final futureBackup = await service.createBackup(
        type: 'manual',
        description: 'Future schema v$futureVersion',
        encrypt: false,
      );

      // Restore live DB's own schema version header before attempting restore.
      await db.customStatement(
        'PRAGMA user_version = ${AppDatabase.currentSchemaVersion}',
      );

      await expectLater(
        service.restoreBackup(futureBackup.filename),
        throwsA(isA<StateError>()),
      );

      final rows = await db
          .customSelect("SELECT name FROM customers WHERE id = 'hr-keep'")
          .get();
      expect(rows.length, 1);
      expect(rows.first.data['name'], 'بيانات محفوظة');
    },
  );
}
