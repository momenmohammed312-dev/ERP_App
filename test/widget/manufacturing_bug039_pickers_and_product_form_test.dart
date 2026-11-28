import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/database/dao/customer_material_receipt_dao.dart';
import 'package:pos_offline_desktop/core/theme/madar_colors.dart';
import 'package:pos_offline_desktop/l10n/app_localizations.dart';
import 'package:pos_offline_desktop/ui/manufacturing/customer_material_receipt_list_screen.dart';
import 'package:pos_offline_desktop/ui/manufacturing/widgets/mo_form_dialog.dart';
import 'package:pos_offline_desktop/ui/manufacturing/widgets/receipt_picker_field.dart';
import 'package:pos_offline_desktop/ui/manufacturing/widgets/searchable_customer_picker.dart';
import 'package:pos_offline_desktop/ui/manufacturing/widgets/searchable_product_picker.dart';
import 'package:pos_offline_desktop/ui/product/widgets/product_form.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (MethodCall methodCall) async => '.',
  );

  group('BUG-039: Pickers, Receipt/MO Guards & ProductForm UI', () {
    test('ProductDao.searchProducts respects includeCustody flag', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await db.into(db.products).insert(
            ProductsCompanion.insert(
              name: 'قماش مصنع قياسي',
              quantity: 50,
              price: 100,
              productType: const Value('raw_material'),
            ),
          );
      await db.into(db.products).insert(
            ProductsCompanion.insert(
              name: 'سترة عميل عهدة',
              quantity: 0,
              price: 0,
              productType: const Value('custody_only'),
              status: const Value('Custody'),
            ),
          );

      final retailResults = await db.productDao.searchProducts('سترة');
      expect(retailResults, isEmpty);

      final allResults =
          await db.productDao.searchProducts('سترة', includeCustody: true);
      expect(allResults.length, 1);
      expect(allResults.first.name, 'سترة عميل عهدة');
    });

    testWidgets(
      'SearchableCustomerPicker filters by name/phone and resets when initialCustomerId becomes null',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await db.into(db.customers).insert(
              CustomersCompanion.insert(
                id: 'c-alpha',
                name: 'أحمد للتجارة',
                phone: const Value('01011223344'),
              ),
            );
        await db.into(db.customers).insert(
              CustomersCompanion.insert(
                id: 'c-beta',
                name: 'مطبعة النيل',
                phone: const Value('01299887766'),
              ),
            );

        String? currentInitialId;
        Customer? selectedCustomer;

        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      SearchableCustomerPicker(
                        db: db,
                        initialCustomerId: currentInitialId,
                        onSelected: (c) => selectedCustomer = c,
                      ),
                      TextButton(
                        onPressed: () => setState(() => currentInitialId = null),
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Filter by phone number of second customer.
        final searchField = find.byType(TextField);
        await tester.enterText(searchField, '0129988');
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();

        expect(find.text('مطبعة النيل'), findsOneWidget);
        expect(find.text('أحمد للتجارة'), findsNothing);

        await tester.tap(find.text('مطبعة النيل'));
        await tester.pumpAndSettle();
        expect(selectedCustomer?.id, 'c-beta');

        // Also test clearing via parent initialCustomerId transition -> null.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SearchableCustomerPicker(
                db: db,
                initialCustomerId: 'c-alpha',
                onSelected: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('أحمد للتجارة'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SearchableCustomerPicker(
                db: db,
                initialCustomerId: null,
                onSelected: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('أحمد للتجارة'), findsNothing);
      },
    );

    testWidgets(
      'SearchableProductPicker shows custody badge only when includeCustody is true',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await db.into(db.products).insert(
              ProductsCompanion.insert(
                name: 'تيشيرت عهدة',
                quantity: 0,
                price: 0,
                productType: const Value('custody_only'),
                status: const Value('Custody'),
              ),
            );

        // includeCustody: false -> does not find custody item.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: SearchableProductPicker(
                  key: const ValueKey('retail-picker'),
                  db: db,
                  label: 'المنتج',
                  includeCustody: false,
                  showAddButton: false,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'تيشيرت');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(find.text('تيشيرت عهدة'), findsNothing);

        // includeCustody: true -> finds custody item and shows custody badge.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: SearchableProductPicker(
                  key: const ValueKey('mfg-picker'),
                  db: db,
                  label: 'المنتج',
                  includeCustody: true,
                  showAddButton: false,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'تيشيرت');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(find.text('تيشيرت عهدة'), findsOneWidget);
        expect(find.text('عهدة عميل'), findsOneWidget);
      },
    );

    testWidgets(
      'ReceiptPickerField clears selected receipt when initialReceiptId resets to null',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await db.into(db.customers).insert(
              CustomersCompanion.insert(id: 'cust-1', name: 'عميل تجريبي'),
            );
        final prodId = await db.into(db.products).insert(
              ProductsCompanion.insert(
                name: 'قماش عميل',
                quantity: 0,
                price: 0,
                productType: const Value('custody_only'),
              ),
            );
        final receipt =
            await db.customerMaterialReceiptDao.receiveCustomerMaterial(
          customerId: 'cust-1',
          items: [
            ReceiptItemInput(productId: prodId, quantityReceived: 12),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ReceiptPickerField(
                db: db,
                label: 'إذن الاستلام',
                initialReceiptId: receipt.id,
                onChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(receipt.receiptNumber), findsOneWidget);

        // Parent resets initialReceiptId -> null (e.g. changing order type).
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ReceiptPickerField(
                db: db,
                label: 'إذن الاستلام',
                initialReceiptId: null,
                onChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(receipt.receiptNumber), findsNothing);
      },
    );

    testWidgets(
      'CustomerMaterialReceiptDialog does not auto-select first product or default qty 100',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await db.into(db.customers).insert(
              CustomersCompanion.insert(id: 'cust-1', name: 'عميل أول'),
            );
        await db.into(db.products).insert(
              ProductsCompanion.insert(
                name: 'صنف غير ذي صلة',
                quantity: 100,
                price: 15,
              ),
            );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: CustomerMaterialReceiptDialog(db: db)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('صنف غير ذي صلة'), findsNothing);
        expect(find.text('100'), findsNothing);
      },
    );

    testWidgets(
      'MoFormDialog blocks for_others order when BOM has zero overlap with customer custody',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await db.into(db.customers).insert(
              CustomersCompanion.insert(id: 'cust-1', name: 'عميل الطباعة'),
            );
        final custodyProdId = await db.into(db.products).insert(
              ProductsCompanion.insert(
                name: 'تيشيرت العميل',
                quantity: 0,
                price: 0,
                productType: const Value('custody_only'),
              ),
            );
        final factoryRawId = await db.into(db.products).insert(
              ProductsCompanion.insert(
                name: 'لون أزرق مصنع',
                quantity: 40,
                price: 10,
                productType: const Value('raw_material'),
              ),
            );
        final unrelatedFinishedId = await db.into(db.products).insert(
              ProductsCompanion.insert(
                name: 'منتج مصنع غير مرتبط',
                quantity: 0,
                price: 120,
                productType: const Value('finished_product'),
              ),
            );

        final bomId = await db.into(db.billOfMaterials).insert(
              BillOfMaterialsCompanion.insert(
                finishedProductId: unrelatedFinishedId,
                name: 'وصفة مصنع فقط',
              ),
            );
        await db.into(db.bomItems).insert(
              BomItemsCompanion.insert(
                bomId: bomId,
                rawMaterialProductId: factoryRawId,
                quantityRequired: 2,
              ),
            );

        final receipt =
            await db.customerMaterialReceiptDao.receiveCustomerMaterial(
          customerId: 'cust-1',
          items: [
            ReceiptItemInput(productId: custodyProdId, quantityReceived: 15),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MoFormDialog(db: db, initialReceiptId: receipt.id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Inline + إذن استلام جديد button is exposed, and fake _selectedBalance dropdown is gone.
        expect(find.byKey(const Key('mo-new-receipt-btn')), findsOneWidget);
        expect(find.text('الخامة من عهدة العميل *'), findsNothing);

        // Reveal all recipes and pick the unrelated factory-only recipe.
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();

        final bomDropdown = find.widgetWithText(
          DropdownButtonFormField<int>,
          'الوصفة (BOM) *',
        );
        await tester.ensureVisible(bomDropdown);
        await tester.tap(bomDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('وصفة مصنع فقط').last);
        await tester.pumpAndSettle();

        // Zero-custody warning banner is shown cleanly.
        expect(
          find.textContaining('لا توجد أي خامة من هذه الوصفة ضمن عهدة هذا العميل'),
          findsOneWidget,
        );

        // Attempting submit must be blocked.
        final submitBtn = find.text('إنشاء الأمر');
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        final orders = await db.manufacturingOrderDao.getAll();
        expect(orders, isEmpty);
      },
    );

    testWidgets(
      'ProductForm renders cleanly without overflow on Mobile & Desktop in Light & Dark modes',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final darkTheme = ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(
            primary: MadarColors.gold,
            onPrimary: MadarColors.bgDark,
            surface: MadarColors.bgCard,
          ),
        );
        final lightTheme = ThemeData.light().copyWith(
          colorScheme: const ColorScheme.light(
            primary: MadarColors.lightPrimary,
            onPrimary: Colors.white,
            surface: MadarColors.lightBgCard,
          ),
        );

        for (final entry in <(String, Size, ThemeData)>[
          ('Mobile Dark', const Size(360, 800), darkTheme),
          ('Mobile Light', const Size(360, 800), lightTheme),
          ('Desktop Dark', const Size(1200, 800), darkTheme),
        ]) {
          tester.view.physicalSize = entry.$2;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            MaterialApp(
              theme: entry.$3,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              locale: const Locale('ar'),
              home: ProductForm(db: db),
            ),
          );
          await tester.pumpAndSettle();

          // Preserved BUG-020 labels remain unique and intact.
          expect(
            find.widgetWithText(TextFormField, 'الكمية'),
            findsOneWidget,
            reason: '${entry.$1}: Quantity label must stay unique',
          );
          expect(
            find.text('حفظ المنتج'),
            findsOneWidget,
            reason: '${entry.$1}: Save button label must stay unique',
          );

          // Live profit margin badge appears when both price & cost are filled.
          await tester.enterText(
            find.widgetWithText(TextFormField, 'سعر التكلفة'),
            '60',
          );
          await tester.enterText(
            find.widgetWithText(TextFormField, 'السعر'),
            '100',
          );
          await tester.pump();
          expect(find.textContaining('هامش الربح المتوقع'), findsOneWidget);

          // In Dark mode, save button foreground and background must differ cleanly.
          if (entry.$3.brightness == Brightness.dark) {
            final buttonWidget = tester.widget<FilledButton>(
              find.ancestor(
                of: find.text('حفظ المنتج'),
                matching: find.byType(FilledButton),
              ),
            );
            final bg = buttonWidget.style?.backgroundColor?.resolve({});
            final fg = buttonWidget.style?.foregroundColor?.resolve({});
            expect(bg, isNotNull);
            expect(fg, isNotNull);
            expect(bg, isNot(equals(fg)));
          }
        }

        addTearDown(tester.view.reset);
      },
    );

    test(
      'BomDao.insertBomWithItemsChecked accepts custody_only & semi_finished products silently',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final custodyId = await db.into(db.products).insert(
              ProductsCompanion.insert(
                name: 'سترة عميل عهدة',
                quantity: 0,
                price: 0,
                productType: const Value('custody_only'),
                status: const Value('Custody'),
              ),
            );
        final inkRawId = await db.into(db.products).insert(
              ProductsCompanion.insert(
                name: 'حبر طباعة مصنع',
                quantity: 20,
                price: 50,
                productType: const Value('raw_material'),
              ),
            );
        final semiFinishedId = await db.into(db.products).insert(
              ProductsCompanion.insert(
                name: 'قطعة نصف مصنعة',
                quantity: 0,
                price: 0,
                productType: const Value('semi_finished'),
              ),
            );

        // Custody-only item as BOTH finished output (same-product job-work) and
        // raw material input alongside factory ink.
        final custodyResult = await db.bomDao.insertBomWithItemsChecked(
          bom: BillOfMaterialsCompanion(
            finishedProductId: Value(custodyId),
            name: const Value('وصفة طباعة عهدة عميل'),
          ),
          items: [
            BomItemsCompanion(
              rawMaterialProductId: Value(custodyId),
              quantityRequired: const Value(1),
            ),
            BomItemsCompanion(
              rawMaterialProductId: Value(inkRawId),
              quantityRequired: const Value(0.1),
            ),
          ],
        );
        expect(custodyResult.bomId, greaterThan(0));
        expect(custodyResult.warnings, isEmpty);
        expect(await db.bomDao.getItemsForBom(custodyResult.bomId), hasLength(2));

        // Semi-finished item as finished output.
        final semiResult = await db.bomDao.insertBomWithItemsChecked(
          bom: BillOfMaterialsCompanion(
            finishedProductId: Value(semiFinishedId),
            name: const Value('وصفة نصف مصنع'),
          ),
          items: [
            BomItemsCompanion(
              rawMaterialProductId: Value(inkRawId),
              quantityRequired: const Value(2),
            ),
          ],
        );
        expect(semiResult.bomId, greaterThan(0));
        expect(semiResult.warnings, isEmpty);
        expect(await db.bomDao.getItemsForBom(semiResult.bomId), hasLength(1));
      },
    );
  });
}
