# FEAT-050 — دعم اللغتين العربية والإنجليزية (Bilingual Arabic & English Localization)

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **الرقم** | FEAT-050 |
| **العنوان** | دعم اللغتين العربية والإنجليزية (Bilingual Arabic & English Localization) |
| **النوع** | ميزة جديدة · تقني/ديون |
| **الأولوية** | P2 |
| **الحالة** | in-progress |
| **الطلب** | صاحب المشروع |
| **التاريخ** | 2026-12-12 |
| **الفرع** | `feat/bilingual-ar-en` من `integration/all-agents` |

## 2. القيمة والسبب التجاري

- **المشكلة التي يحلها:** التطبيق حالياً مقفول برمجياً على اللغة العربية (`locale: const Locale('ar')`) مع نصوص عربية مكتوبة مباشرة داخل ~281 ملف Dart واتجاه `TextDirection.rtl` ثابت في عدة شاشات، مما يمنع استخدام التطبيق باللغة الإنجليزية للعملاء غير الناطقين بالعربية أو الفرق متعددة اللغات.
- **النتيجة المتوقعة:** تطبيق ثنائي اللغة (العربية RTL + الإنجليزية LTR) قابل للتبديل الفوري من الإعدادات مع حفظ التفضيل، وتوحيد المصطلحات المحاسبية، وخطوط واضحة لكل لغة، وبدون كسر للتخطيط أو بيانات العملاء.
- **لو اتأجل، ما الضرر:** استمرار تعذر تسليم النظام لعملاء اللغة الإنجليزية وزيادة حجم النصوص الثابتة مع كل ميزة جديدة.

## 3. المتطلبات (Requirements)

**يجب أن يفعل (Must):**
1. إتاحة تبديل لغة الواجهة بين العربية (`ar`) والإنجليزية (`en`) من الإعدادات وحفظ الاختيار محلياً عبر `SettingsService` مع بقاء العربية هي الافتراضي للتركيبات الحالية.
2. ربط `MaterialApp.router` بـ `localeProvider` وتحديث الخطوط (`NotoSansArabic` للعربية و`Roboto` للإنجليزية مع fallback متبادل).
3. توحيد المصطلحات المحاسبية والـ ERP في قاموس معتمد (Glossary) قبل تعميم الترجمة على الشاشات.
4. تنظيف التكرارات في `app_en.arb` / `app_ar.arb` وضمان تطابق المفاتيح والمتغيرات (`placeholders`) وتمرير أدوات `locale_utils` (تطبيع الأرقام وعزل Bidi).
5. تنفيذ الميزة على 5 مراحل متدرجة بموافقة بعد كل مرحلة:
   - **المرحلة 1 (الحالية):** البنية التحتية للّغة (`SettingsService`, `localeProvider`, `Theme`/`PosApp`, `locale_utils`, تنظيف ARB، مبدّل اللغة في `SettingsScreen`، القاموس الموحد، اختبارات الوحدة والودجت).
   - **المرحلة 2:** إزالة تثبيت `TextDirection.rtl` و`Directionality` اليدوي وتحويل الحواف والاتجاهات الفيزيائية (`left`/`right`) إلى Directional (`EdgeInsetsDirectional`, `AlignmentDirectional`, `TextAlign.start/end`).
   - **المرحلة 3:** استخراج النصوص تدريجياً حسب الموديولات (الدخول والتنقل ولوحة التحكم والإعدادات ← البيع والمنتجات والعملاء والصندوق ← المشتريات والموردين والمصروفات ← التصنيع والرواتب والتقارير والترخيص والمزامنة) وفصل حالات DB عن نصوص العرض.
   - **المرحلة 4:** دعم اللغتين في ملفات PDF/الإيصالات، تصدير Excel، تنسيق التواريخ والعملات، `number_to_words`، وعناوين الـ Flavors.
   - **المرحلة 5:** فحص تلقائي لتطابق ARB واختبارات Widget للشاشات الرئيسية باللغتين (RTL/LTR) لمنع `RenderFlex overflow`.

**لا يجب أن يفعل (Out of scope):**
- تعديل بيانات العملاء المخزنة في قاعدة البيانات أو تغيير schema الجداول أو migrations.
- تغيير State Management (Riverpod) أو ORM (Drift).
- المساس بملفات العمل غير المرحّلة الجارية لموديول الموظفين/الحضور.

**قواعد العمل الدقيقة:**
> - اللغة الافتراضية عند عدم وجود قيمة محفوظة هي `'ar'` للحفاظ على التوافق الكامل مع الإصدارات السابقة.
> - اللغات المدعومة في المرحلة 1: `['ar', 'en']`، وأي كود غير مدعوم يرجع تلقائياً إلى `Locale('ar')`.
> - `nullable-getter: false` في `l10n.yaml` لضمان أن أي مفتاح مفقود يظهر كخطأ ترجمة (compile error).

### القاموس المحاسبي والـ ERP المعتمد (Standardized Glossary: AR ↔ EN)

| المصطلح العربي | المصطلح الإنجليزي المعتمد | ملاحظات الاستخدام |
|---|---|---|
| فاتورة / فاتورة مبيعات | Invoice / Sales Invoice | في نقاط البيع والتقارير |
| نقدي / كاش | Cash | طريقة دفع / نوع فاتورة |
| آجل | Credit | نوع فاتورة / ذمم |
| ذمم مدينة (لنا) | Receivables | مستحقات لنا لدى العملاء |
| ذمم دائنة (علينا) | Payables | مستحقات علينا للموردين |
| وردية | Shift | وردية الكاشير أو العمل |
| عهدة نقدية | Cash Custody | تسليم/استلام العهدة |
| إقفال يومي | Day Close | إغلاق اليوم المالي |
| صندوق النقدية | Cash Box | الخزينة / الصندوق |
| مشتريات | Purchases | فواتير وتقارير الشراء |
| مردودات | Returns | مرتجع مبيعات/مشتريات |
| ملغاة | Voided | فاتورة ملغاة (`void`) |
| مورد | Supplier | حساب الموردين |
| عميل | Customer | حساب العملاء |
| مخزون | Inventory | أرصدة وحركة المخزن |
| أمر تصنيع | Manufacturing Order | MO في موديول التصنيع |
| قائمة مكونات (BOM) | Bill of Materials (BOM) | مكونات المنتج المصنّع |
| هالك / تالف | Scrap | فواقد التصنيع أو المخزون |
| استلام خامات | Material Receipt | استلام خامات التشغيل |
| رواتب | Payroll | كشوف ومسيرات الرواتب |
| حضور وانصراف | Attendance | سجلات البصمة والدوام |
| سلفة | Advance | سلفة موظف |
| مكافأة | Bonus | إضافات ومكافآت |
| خصم / جزاء | Deduction / Penalty | خصومات وإجراءات |
| مصروفات | Expenses | بنود المصروفات |

## 4. معايير القبول (Acceptance Criteria)

**معايير المرحلة 1 (الحالية):**
- [x] AC1 (Phase 1): حفظ واسترجاع اللغة (`ar` / `en`) في `SharedPreferences` عبر `SettingsService` مع بقاء `'ar'` افتراضياً وتطبيع أي قيمة غير مدعومة إلى `'ar'`.
- [x] AC2 (Phase 1): `localeProvider` يحدّث `MaterialApp.router` فوراً دون إعادة تشغيل، ويتغير `Directionality` بين `TextDirection.rtl` و`TextDirection.ltr`.
- [x] AC3 (Phase 1): تفعيل `NotoSansArabic` للعربية و`Roboto` للإنجليزية مع `fontFamilyFallback` متبادل في `AppTheme` و`PosApp`.
- [x] AC4 (Phase 1): إزالة جميع المفاتيح المكررة في `app_en.arb` و`app_ar.arb` مع تطابق 100% للمفاتيح والـ placeholders، ونجاح `flutter gen-l10n`.
- [x] AC5 (Phase 1): إضافة عنصر اختيار اللغة في `SettingsScreen` يعمل بدون `RenderFlex overflow` على الشاشات العريضة والضيقة.
- [x] AC6 (Phase 1): تغطية اختبارات الوحدة والودجت (`test/unit/locale_provider_test.dart`, `test/widget/locale_switcher_test.dart`) مع نجاح `fvm flutter analyze`.

**معايير المرحلة 2 (مكتملة):**
- [x] AC7 (Phase 2): تحويل القيود الاتجاهية الثابتة (`Directionality(textDirection: TextDirection.rtl)` في 21 شاشة/حوار و`EdgeInsets`/`Alignment` الفيزيائية في 17 ملفاً) إلى directional geometry، مع إضافة إعداد **لغة الطباعة والفواتير (PDF)** في `SettingsScreen` (`auto` / `ar` / `en` عبر `printLanguageProvider` و`resolvedPrintLocaleProvider`) بناءً على تأكيد المستخدم، والتحقق الفعلي من التبديل بين اللغات.

**معايير المراحل اللاحقة (3-5):**
- [ ] AC8 (Phase 3): استخراج النصوص العربية المكتوبة مباشرة عبر شاشات التطبيق.
- [ ] AC9 (Phase 4): دعم اللغتين في PDF وExcel وتنسيقات التاريخ/العملة والـ Flavors (مربوطة بإعداد `resolvedPrintLocaleProvider`).
- [ ] AC10 (Phase 5): اختبارات RTL/LTR شاملة بدون overflow.

## 5. الأثر التقني

| البُعد | التقييم |
|---|---|
| **الطبقات المتأثرة** | `core/services/` · `core/provider/` · `core/config/` · `core/l10n/` · `l10n/` · `ui/` · `app_bootstrap.dart` |
| **جدول جديد؟** | ☑ لا — الإعدادات تُحفظ في `SharedPreferences` عبر `SettingsService` |
| **Migration؟** | ☑ لا |
| **المناطق الحساسة** | ☐ ترخيص ☐ رواتب ☐ تصنيع ☐ دفتر ☐ فواتير ☐ نقد ☐ نسخ ☐ حضور ☐ مزامنة (في المرحلة 1 لم نلمس منطقها؛ المراحل 3-4 ستُغطي عرض نصوصها فقط عبر المعاملات والاختبارات) |
| **Flavors** | base / vegetable / clothing / hr / all — البنية مشتركة عبر `app_bootstrap.dart` و`AppFeatures` |
| **Atomicity** | لا مساس بمسارات المال/المخزون في المرحلة 1 |
| **الأداء** | قراءة واحدة من `SharedPreferences` عند الإقلاع مع `StateNotifier` خفيف |
| **التراجع** | إعادة `locale: const Locale('ar')` في `app_bootstrap.dart` |

## 6. خطة التنفيذ والاختبار

**خطوات المرحلة 1:**
1. تسجيل خط `Roboto` في `pubspec.yaml`.
2. إضافة `getAppLocale` / `setAppLocale` في `SettingsService` وإنشاء `locale_provider.dart` و`locale_utils.dart`.
3. تحديث `AppTheme` و`PosApp` لدعم الخطوط واللغة الديناميكية.
4. إزالة التكرارات من ARB وإضافة مفاتيح المرحلة 1 وتشغيل `gen-l10n`.
5. إضافة مبدّل اللغة في `SettingsScreen`.
6. كتابة وتشغيل اختبارات `locale_provider_test.dart` و`locale_switcher_test.dart`.

**اختبارات مطلوبة (المرحلة 1):**
| النوع | الملف | ماذا يغطي |
|---|---|---|
| Unit | `test/unit/locale_provider_test.dart` | persistence، تطبيع اللغات، `locale_utils`، تطابق ARB ومنع التكرار |
| Widget | `test/widget/locale_switcher_test.dart` | تبديل RTL/LTR، تحديث `AppLocalizations`، وتحديث خط الثيم |

**أمر التحقق:** `fvm flutter gen-l10n` + `fvm flutter analyze` + `fvm flutter test test/unit/locale_provider_test.dart test/widget/locale_switcher_test.dart`
**مرحلة واحدة في المرة:** تُعرض نتيجة المرحلة 1 وتُؤخذ موافقة قبل الانتقال للمرحلة 2.

## 7. قرار النطاق / التسعير (عند طلب عميل)

غير منطبق (مبادرة تطوير داخلية من صاحب المشروع).

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-12-12 | Antigravity | إنشاء التذكرة وبدء تنفيذ المرحلة 1 (البنية التحتية ومبدّل اللغة والقاموس) |
| 2026-12-12 | Antigravity | إتمام المرحلة 1 + المرحلة 2 (إزالة RTL الثابت، تحويل Directional geometry، وإضافة إعداد لغة الطباعة PDF في الإعدادات `auto/ar/en` والتحقق من تبديل اللغات) |
| 2026-12-12 | Antigravity | إتمام المرحلة 3A (تعريب `LoginScreen` و`ModernHomeScreen` و`SettingsScreen` و`AboutScreen` و`MadarContactDialog` مع مبدّلات اللغة، واجتياز الاختبارات 17/17 و`flutter analyze` بلا مشاكل وبناء `Release` للويندوز) |
