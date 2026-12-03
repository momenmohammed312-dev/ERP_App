# BUG-039 — إصلاح أعطال التصنيع للغير + إضافة بحث للعملاء والمنتجات + تحديث تصميم صفحة إضافة المنتج

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **رقم البلاغ** | BUG-039 |
| **العنوان** | أعطال في شاشات التصنيع للغير (تحديد تلقائي لصنف غير ذي صلة، إخفاء أصناف عهدة العميل من البحث، قائمة أذون عالقة، كميات عائمة في PDF) + استبدال قوائم العملاء ببحث نصي + تحديث تصميم شاشة المنتج للوضع الداكن/الفاتح والموبايل |
| **النوع** | Defect / UI-UX |
| **الأولوية** | P2 عالية |
| **الحالة** | done |
| **الأبلغ** | المالك (مراجعة فيديو تشغيل فعلي) |
| **تاريخ البلاغ** | 2026-11-25 |
| **تاريخ الاكتشاف** | أثناء تسجيل فيديو شرح موديول التصنيع |
| **نسخة التطبيق** | 2.3.0+1 |
| **الفرع المتأثر** | integration/all-agents |

## 2. النطاق التقني

| الحقل | القيمة |
|---|---|
| **الشاشات / المسارات** | `lib/ui/manufacturing/customer_material_receipt_list_screen.dart` · `lib/ui/manufacturing/widgets/mo_form_dialog.dart` · `lib/ui/manufacturing/widgets/bom_form_dialog.dart` · `lib/ui/manufacturing/widgets/receipt_picker_field.dart` · `lib/ui/manufacturing/widgets/searchable_product_picker.dart` · `lib/ui/manufacturing/widgets/searchable_customer_picker.dart` · `lib/ui/manufacturing/mo_detail_screen.dart` · `lib/core/database/dao/product_dao.dart` · `lib/ui/product/widgets/product_form.dart` |
| **الـ Feature Flag** | `AppFeatures.hasManufacturing` · `AppFeatures.hasProductVariants` |
| **الـ Flavors المتأثرة** | جميع الـ flavors (base + التوسعات) |
| **منطقة حساسة** | ☑ تصنيع/manufacturing ☐ مخزون |
| **مستوى المخاطرة** | متوسط — إصلاح منطق العرض والاختيار والتحقق في الواجهة دون المساس بـ transactions المحاسبية أو جدول DB |

## 3. إعادة الإنتاج

**الخطوات:**
1. افتح "أذونات استلام خامات العملاء" واضغط "إذن استلام جديد": يظهر أول منتج في القاعدة تلقائيًا وبكمية افتراضية `100` دون اختيار المستخدم، ولا يظهر اسم صنف العهدة في الجدول أو عند البحث في منتقي المنتجات.
2. افتح "أمر تصنيع جديد" -> اختر "تشغيل للغير" -> اختر إذن استلام، ثم غيّر نوع الأمر أو أنشئ وصفة: منتقي الإذن قد يحتفظ بالإذن القديم بصريًا بعد مسحه، وحقل `الخامة من عهدة العميل *` الإجباري يغير الكمية المخططة تلقائيًا ولا يُمرَّر أصلًا عند الحفظ، كما يمكن اختيار وصفة لا تطابق عهدة العميل فتُخصم بالكامل من مخزون المصنع.
3. اطبع بطاقة الإنتاج PDF لأمر يحتوي على نسبة هالك عشرية: يظهر المطلوب بصيغة عائمة غير مقربة (مثل `1.5750000000000002`).
4. افتح "إضافة منتج" في الوضع الداكن (Dark Mode): زر الحفظ يظهر بلون غير واضح (نص أبيض على خلفية فاتحة/ذهبية) والتصميم قديم وغير مستجيب على الشاشات الضيقة.

**البيئة:** Windows / Flutter 3.41.4 · Desktop + Mobile responsive · Light & Dark Mode
**قابل للتكرار؟** دائمًا

## 4. السبب الجذري

1. `customer_material_receipt_list_screen.dart`: تهيئة أول صف بـ `selectedProductId: prods.first.id` وكمية افتراضية `'100'` بدل ترك المستخدم يختار.
2. `customer_material_receipt_list_screen.dart`: `_productMap` فارغة لم تُحمَّل أبدًا، واستدعاء `getAllProducts()` بدل `getAllProductsIncludingCustody()`.
3. `product_dao.dart` و`searchable_product_picker.dart`: `searchProducts` يستبعد `custody_only` دائمًا دون خيار `includeCustody: true` لشاشات التصنيع.
4. `bom_list_screen.dart`, `mo_list_screen.dart`, `bom_form_dialog.dart`, `mo_form_dialog.dart`, `manufacturing_reports_screen.dart`: استخدام `getAllProducts()` بدل `getAllProductsIncludingCustody()` في شاشات التصنيع فظهر معرف رقمي بدل اسم صنف العهدة.
5. `receipt_picker_field.dart`: `_applyInitial()` يخرج مبكرًا عند `id == null` ولا يصفر `_selected`.
6. `mo_form_dialog.dart`: وجود قائمة إجبارية شكلية `_selectedBalance` تغيّر `_plannedQtyCtrl` وتُمرَّر كافتراضي غير مرتبط للوصفة دون استخدامها عند الحفظ، وعدم تهيئة `_pricingMode = 'inclusive'` عند الفتح من `initialReceiptId` مع غياب زر `+ إذن استلام جديد` وغياب منع حفظ أمر للغير بدون أي تطابق مع عهدة العميل.
7. `customer_material_receipt_list_screen.dart` و`mo_form_dialog.dart`: استخدام `DropdownButtonFormField` للعملاء بدل حقل بحث نصي.
8. `mo_detail_screen.dart`: تمرير قيمة `req` الخام بدون تقريب عشري إلى مستند PDF.
9. `product_form.dart`: زر الحفظ يفرض `foregroundColor: Colors.white` فوق `colorScheme.primary` (الذهبي في الداكن) واستخدام `inversePrimary` و`Colors.grey.shade300` بدون تقسيم كروت مستجيب.
10. `lib/core/database/dao/bom_dao.dart:163-214`: دالة `insertBomWithItemsChecked` لم تضف `case 'custody_only':` ولا `case 'semi_finished':` في `switch (finished.productType)` ولا `case 'custody_only':` في `switch (raw.productType)`، مما أدى لرفض حفظ أي وصفة ناتجها أو مكونها صنف عهدة عميل (`custody_only`).

## 5. الحل

- **ما تم تغييره:**
  1. إضافة معامل اختياري `includeCustody: false` في `ProductDao.searchProducts` و`SearchableProductPicker` (مع شارة `عهدة عميل` لأصناف الأمانة واستمرار استبعادها افتراضيًا في شاشات البيع).
  2. إنشاء `SearchableCustomerPicker` للبحث النصي عن العميل بالاسم أو رقم الهاتف أو المعرف، واستبدال قوائم `DropdownButtonFormField` للعملاء في إذن الاستلام وأمر التصنيع.
  3. إيقاف التحديد التلقائي لأول منتج أو كمية `100` في `CustomerMaterialReceiptDialog` وتعبئة `_productMap` بـ `getAllProductsIncludingCustody()` في كافة شاشات وتقارير التصنيع وجعل الجداول والصفوف متجاوبة للموبايل والدارك مود.
  4. إصلاح `ReceiptPickerField` ليصفّر `_selected` عند عودة `initialReceiptId` إلى `null` ويعيد التحميل تلقائيًا عند تمرير إذن جديد منشأ من نفس الحوار.
  5. إضافة زر `+ إذن استلام جديد` داخل `MoFormDialog`، وإزالة حقل `_selectedBalance` الشكلي واستبداله بملخص قراءة لأرصدة العهدة، وإصلاح `_pricingMode` عند الفتح من `initialReceiptId` مع إضافة `isExpanded: true` للقوائم، وتفعيل تحذير ومنع الحفظ عند عدم وجود أي تطابق مع عهدة العميل.
  6. تقريب الكميات المطلوبة في `_printProductionCard()` إلى 3 منازل عشرية في `mo_detail_screen.dart`.
  7. إعادة تصميم `ProductForm` بكروت `MadarThemeContext` المتجاوبة للوضع الفاتح والداكن والموبايل والكمبيوتر، وإضافة معاينة هامش الربح الحي، وإصلاح تباين زر الحفظ باستخدام `colorScheme.onPrimary` مع الحفاظ على تسميات `الكمية` و`حفظ المنتج` وموانع إدخال الباركود.
  8. السماح بصنف `custody_only` (عهدة العميل) و`semi_finished` في `BomDao.insertBomWithItemsChecked` كناتج وصفة أو مكون خام صامتًا بدون خطأ أو تحذير.
- **ملفات معدّلة:**
  - `lib/core/database/dao/product_dao.dart`
  - `lib/core/database/dao/bom_dao.dart`
  - `lib/ui/manufacturing/widgets/searchable_customer_picker.dart` (جديد)
  - `lib/ui/manufacturing/widgets/searchable_product_picker.dart`
  - `lib/ui/manufacturing/widgets/receipt_picker_field.dart`
  - `lib/ui/manufacturing/customer_material_receipt_list_screen.dart`
  - `lib/ui/manufacturing/widgets/mo_form_dialog.dart`
  - `lib/ui/manufacturing/widgets/bom_form_dialog.dart`
  - `lib/ui/manufacturing/bom_list_screen.dart`
  - `lib/ui/manufacturing/mo_list_screen.dart`
  - `lib/ui/manufacturing/reports/manufacturing_reports_screen.dart`
  - `lib/ui/manufacturing/mo_detail_screen.dart`
  - `lib/ui/product/widgets/product_form.dart`
  - `test/unit/customer_material_receipt_dialog_guard_test.dart`
  - `test/unit/customer_material_receipt_quick_create_test.dart`
  - `test/widget/manufacturing_bug039_pickers_and_product_form_test.dart` (جديد)

## 6. الاختبارات والتحقق

| البند | القيمة |
|---|---|
| **اختبار انحدار أُضيف** | `test/widget/manufacturing_bug039_pickers_and_product_form_test.dart` + تحديث اختبارات إذن الاستلام في `test/unit/` |
| **الحالة التي يغطيها** | بحث أصناف العهدة، بحث العملاء، تصفير `ReceiptPickerField`، عدم التحديد التلقائي في إذن الاستلام، منع حفظ أمر للغير بدون خامات عهدة، توافق `ProductForm` للموبايل والدارك مود، وقبول `BomDao` لأصناف `custody_only` و`semi_finished` |
| **الأمر المُنفَّذ** | `flutter test --no-pub test/unit/manufacturing_scrap_test.dart test/unit/manufacturing_mixed_order_job_test.dart test/widget/manufacturing_bug039_pickers_and_product_form_test.dart` (وقبلها حزمة 192 اختبارًا) |
| **النتيجة الفعلية** | `22/22 All tests passed!` بعد تعديل `BomDao` (وقبلها `192/192 passed`) |
| **تحليل ثابت** | `flutter analyze --no-fatal-infos --no-pub` — `No issues found!` على `bom_dao.dart` والاختبار الجديد و0 أخطاء/تحذيرات على الـ 15 ملفًا |
| **بناء Drift** | غير مطلوب — لا توجد تغييرات على جداول قاعدة البيانات |

## 7. الأثر الخلفي

- هل يتغير حساب مالي قائم؟ ☑ لا
- هل يلزم Migration؟ ☑ لا — لا يوجد أي تعديل على جداول Drift
- هل يلزم تحديث النسخ الاحتياطي (قوائم الجداول)؟ ☑ لا

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-11-25 | Agent | فتح البلاغ `in-progress` وتوثيق الأسباب الجذرية |
| 2026-11-25 | Agent | تنفيذ جميع الإصلاحات والتحديثات التصميمية ونجاح التحليل والـ 192 اختبارًا وإغلاق البلاغ `done` |
| 2026-11-25 | Agent | إصلاح `BomDao.insertBomWithItemsChecked` لقبول `custody_only` و`semi_finished` ونجاح 22/22 اختبارًا |
