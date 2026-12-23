import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/ui/manufacturing/customer_material_receipt_list_screen.dart';
import 'package:pos_offline_desktop/ui/manufacturing/widgets/searchable_customer_picker.dart';

/// BUG-006 + BUG-039 regression:
/// The customer-material receipt dialog starts with no auto-selected product
/// (even when products exist in DB) and rejects submitting an unselected row
/// with a clear validation message instead of crashing.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async => '.',
      );

  testWidgets(
    'BUG-006: unselected product row shows validation error, no crash',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await db
          .into(db.customers)
          .insert(CustomersCompanion.insert(id: 'cust-1', name: 'Cust One'));
      await db
          .into(db.products)
          .insert(
            ProductsCompanion.insert(name: 'Test Fab', quantity: 100, price: 5),
          );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CustomerMaterialReceiptDialog(db: db)),
        ),
      );
      await tester.pumpAndSettle();

      // No product may be auto-selected on open.
      expect(find.text('Test Fab'), findsNothing);

      // Fill the received quantity so only the product guard can trigger.
      final qtyField = find.widgetWithText(TextFormField, 'المستلم كلياً');
      await tester.enterText(qtyField, '10');
      await tester.pump();

      // Pick the customer via SearchableCustomerPicker so customer guard passes.
      final custSearchField = find.descendant(
        of: find.byType(SearchableCustomerPicker),
        matching: find.byType(TextField),
      );
      await tester.tap(custSearchField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cust One').last);
      await tester.pumpAndSettle();

      // Submit without selecting a product.
      await tester.tap(find.text('تسجيل الاستلام'));
      await tester.pumpAndSettle();

      expect(find.textContaining('اختر المنتج'), findsWidgets);
      expect(find.textContaining('Null check'), findsNothing);

      // No receipt may have been written.
      final receipts = await db.customerMaterialReceiptDao.getAllReceipts();
      expect(receipts, isEmpty);
    },
  );
}
