import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/config/app_features.dart';
import 'package:pos_offline_desktop/core/config/app_flavor.dart';

void main() {
  tearDown(() {
    AppFlavor.initialize(Flavor.base);
    AppFeatures.enableAllFeaturesOverride = null;
    AppFeatures.hasProductVariantsOverride = null;
  });

  group('Flavor.hr isolation', () {
    test('parse maps hr and staff aliases to Flavor.hr', () {
      expect(AppFlavor.parse('hr'), Flavor.hr);
      expect(AppFlavor.parse('HR'), Flavor.hr);
      expect(AppFlavor.parse('staff'), Flavor.hr);
    });

    test('uses isolated SQLite database and HR title', () {
      AppFlavor.initialize(Flavor.hr);
      expect(AppFlavor.databaseName, 'pos_hr_database');
      expect(AppFlavor.appTitle, 'مِدار | MADAR HR');
    });

    test('enables only HR/Staff features and hides POS/Sales/Manufacturing', () {
      AppFlavor.initialize(Flavor.hr);
      expect(AppFeatures.isHrOnly, isTrue);
      expect(AppFeatures.hasSalesAndPos, isFalse);
      expect(AppFeatures.hasStaffModule, isTrue);
      expect(AppFeatures.hasProductVariants, isFalse);
      expect(AppFeatures.hasSuppliersModule, isFalse);
      expect(AppFeatures.hasCustodyModule, isFalse);
      expect(AppFeatures.hasManufacturing, isFalse);
      expect(AppFeatures.hasDamagedModule, isFalse);
      expect(AppFeatures.hasShipmentTracking, isFalse);
      expect(AppFeatures.hasEmptyContainerTracking, isFalse);
      expect(AppFeatures.hasCommissionPricing, isFalse);
    });

    test('does not alter Flavor.base behavior', () {
      AppFlavor.initialize(Flavor.base);
      expect(AppFlavor.databaseName, 'pos_offline_desktop_database');
      expect(AppFeatures.isHrOnly, isFalse);
      expect(AppFeatures.hasSalesAndPos, isTrue);
      expect(AppFeatures.hasStaffModule, isTrue);
      expect(AppFeatures.hasSuppliersModule, isTrue);
      expect(AppFeatures.hasCustodyModule, isTrue);
      expect(AppFeatures.hasManufacturing, isTrue);
      expect(AppFeatures.hasDamagedModule, isTrue);
    });
  });
}
