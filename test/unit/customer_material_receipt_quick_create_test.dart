import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/ui/manufacturing/customer_material_receipt_list_screen.dart';
import 'package:pos_offline_desktop/ui/manufacturing/widgets/searchable_customer_picker.dart';
import 'package:pos_offline_desktop/ui/manufacturing/widgets/searchable_product_picker.dart';

/// FEAT-006 + BUG-039: receiving material the workshop does not stock.
/// Contract: the receipt dialog exposes the quick-create custody-product
/// button, starts with no auto-selected product, allows searching & picking a
/// custody-only product, and keeps factory stock at 0.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (MethodCall methodCall) async => '.',
  );

  testWidgets('FEAT-006: custody-only product receives into custody only',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.into(db.customers).insert(
          CustomersCompanion.insert(id: 'cust-1', name: 'Cust One'),
        );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerMaterialReceiptDialog(db: db),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('fe006-add-custody-product')), findsOneWidget);
  });

  testWidgets('FEAT-006: zero-stock product receipt keeps factory stock 0',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.into(db.customers).insert(
          CustomersCompanion.insert(id: 'cust-1', name: 'Cust One'),
        );
    final createdId = await db.into(db.products).insert(
          ProductsCompanion.insert(
            name: 'Customer Skirt',
            quantity: 0,
            price: 0,
            productType: const Value('custody_only'),
            status: const Value('Custody'),
          ),
        );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerMaterialReceiptDialog(db: db),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Product does NOT auto-select; user searches and selects it (even custody_only).
    expect(find.text('Customer Skirt'), findsNothing);
    final prodSearchField = find.descendant(
      of: find.byType(SearchableProductPicker),
      matching: find.byType(TextField),
    );
    await tester.tap(prodSearchField);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customer Skirt').last);
    await tester.pumpAndSettle();

    final qtyField = find.widgetWithText(TextFormField, 'المستلم كلياً');
    await tester.enterText(qtyField, '5');
    await tester.pump();

    // Pick customer via SearchableCustomerPicker.
    final custSearchField = find.descendant(
      of: find.byType(SearchableCustomerPicker),
      matching: find.byType(TextField),
    );
    await tester.tap(custSearchField);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cust One').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('تسجيل الاستلام'));
    await tester.pump();

    await tester.runAsync(() async {});
    await tester.pumpAndSettle();

    final receipts = await db.customerMaterialReceiptDao.getAllReceipts();
    expect(receipts.length, 1);
    final custody = await db.customerMaterialReceiptDao
        .getCustomerAvailableQuantity(
          customerId: 'cust-1',
          productId: createdId,
        );
    expect(custody, 5.0);

    // Factory stock of the custody-only product stays 0.
    final product = await (db.select(db.products)).getSingle();
    expect(product.quantity, 0);
  });
}
