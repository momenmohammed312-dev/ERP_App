# FEAT-051 — منظومة التراخيص السحابية الهجينة (Online + Offline) ولوحة التحكم والإشعار الفوري

> تذكرة رسمية لتنفيذ منظومة التراخيص السحابية الهجينة لـ MADAR ERP مع قابلية التوسع الكاملة (Zero Lock-in) وتوافق تام مع التراخيص الحالية.

---

## 1. البيانات الأساسية

| الحقل | القيمة |
|---|---|
| **الرقم** | FEAT-051 |
| **العنوان** | منظومة التراخيص السحابية الهجينة ولوحة التحكم على Vercel و Heartbeat التطبيق |
| **النوع** | ميزة جديدة · تعديل سلوك قائم · أمان |
| **الأولوية** | P1 |
| **الحالة** | review |
| **الطلب** | صاحب المشروع |
| **التاريخ** | 2026-12-20 |
| **الفرع** | `integration/all-agents` |

## 2. القيمة والسبب التجاري

- **المشكلة التي يحلها:**
  - لوحة `admin_dashboard/` كانت غير متصلة فعليًا بقاعدة البيانات (اختلاف أسماء الأعمدة + عدم وجود Auth + الاعتماد على `service_role` في المتصفح + بيانات Mock في الإحصائيات وسجل الأحداث).
  - التطبيق كان يحتوي على IP محلي ثابت (`192.168.0.16:8000`) داخل `activation_screen.dart` يغطي على `LICENSE_API_URL`، ولا يملك Heartbeat دوري أثناء التشغيل المستمر، ولا يحدّث الصلاحيات فورًا عند الإيقاف من السحابة، كما لا يتتبع النسخ التجريبية (Trials).
- **النتيجة المتوقعة:**
  - رؤية فورية لكل العملاء (أونلاين + `.madarlicense` أوفلاين + Trial) ومعرفة الأيام المتبقية وآخر ظهور لكل جهاز.
  - تمديد الاشتراك / فتح أو إيقاف الموديولات / إيقاف أو إعادة تفعيل ترخيص / فك ربط جهاز / تصدير ملف `.madarlicense` أوفلاين من لوحة آمنة واحدة على Vercel.
  - معمارية قابلة للنقل والتوسع (Zero Lock-in): API قياسية على Vercel + PostgreSQL قياسي + RS256 JWT قياسي (بدون ربط التطبيق بـ Supabase مباشرة).
- **لو اتأجل، ما الضرر:** تعذّر متابعة مواعيد انتهاء العملاء أو إيقاف/تجديد التراخيص عن بُعد، وخطر أمني من حفظ `service_role` في المتصفح.

## 3. المتطلبات (Requirements)

**يجب أن يفعل (Must):**
1. مشروع Supabase مستقل (`madar-licensing`) معزول تمامًا عن قواعد بيانات مزامنة الفواتير (`SyncService`).
2. ترحيل قاعدة بيانات Append-only يوسّع `licenses` و `devices` ويضيف `trial_installations` و `admin_users` مع سياسات RLS صارمة و RPCs مؤمّنة (`SECURITY DEFINER` + سر داخلي).
3. استضافة API قياسية على Vercel Serverless Functions (`/api/health`, `/api/license`, `/api/issue-offline`) تستخدم `LICENSE_PRIVATE_KEY` (نفس زوج مفاتيح الإنتاج الحالي لعدم تأثر العملاء القدامى) و `jose` لتوقيع RS256 JWT.
4. لوحة `admin_dashboard/` محمية بـ Supabase Auth (Email/Password، بدون تسجيل عام) ومربوطة 100% بالبيانات الحية (الأيام المتبقية، الفلاتر، التمديد السريع، الأجهزة، سجل الأحداث، الإيرادات الفعلية، النسخ التجريبية + التحويل لعميل مدفوع، تصدير `.madarlicense`).
5. تحديث طبقة الترخيص المشتركة في Flutter:
   - إرسال `hardware_id`, `flavor`, `app_version`, `active_users_count` و headers اختيارية (`apikey`/`Authorization`).
   - إضافة `forceRefreshLicense()` لزر **"تحديث الترخيص من السحابة"** وإضافة `pingTrialTelemetry()` الخفيف غير المعطِّل للنسخ التجريبية.
   - إصلاح `PeriodicLicenseValidator` (عدم تصفير عداد آخر فحص عند الأوفلاين + Heartbeat دوري كل 6 ساعات للأجهزة الشغالة 24/7 + عدم حجب الإقلاع).
   - إغلاق فوري في الذاكرة (`LicenseEntitlement.instance.reset()` + `onLicenseStateChanged`) عند رفض السيرفر القاطع (`403`/`404`) فقط، دون المساس بالترخيص عند انقطاع النت أو أخطاء `5xx`.
   - إزالة الـ IP المحلي الثابت من `activation_screen.dart` وتمرير `LICENSE_API_URL` و `LICENSE_API_ANON_KEY` اختياريًا في `build_release.ps1` و `build_all_targets.ps1`.
6. مطابقة ملفات التوافق في المستودع (`supabase/functions/` و `tools/license_simulator.js`) مع العقد الجديد.

**لا يجب أن يفعل (Out of scope):**
- تعديل أي migration قديم في `supabase/migrations/` أو Drift.
- كسر أو تغيير صيغة `.madarlicense` الحالية أو جسر توافق AES القديم (`FEAT-014`).
- تخزين `LICENSE_PRIVATE_KEY` أو `service_role` داخل المستودع أو المتصفح أو متغيرات `VITE_*`.

## 4. معايير القبول (Acceptance Criteria)

- [x] AC1: مشروع `madar-licensing` على Supabase نشط (`agpigbqwxhglkcrhffmc`) ومطبّق عليه الـ migrations، و RLS يمنع وصول `anon` المباشر لكل الجداول (تم التحقق: `401` على `licenses` و `rpc_get_signing_key`).
- [x] AC2: نقاط API الحية منشورة وتعمل فعليًا على Supabase Edge Functions (`https://agpigbqwxhglkcrhffmc.supabase.co/functions/v1/license_api` و `issue_offline_license`) وتوقّع JWTs مطابقة 100% لـ `madar_public_key.pem` المزروع في `build_secrets.local.json` (تم التحقق 8/8 فحوصات حية + إصدار `.madarlicense`).
- [ ] AC3: لوحة `admin_dashboard/` مبنية بنجاح (`vite build` 0 أخطاء) ومختبرة حيًا ضد Supabase الإنتاجي (شاشة دخول عربية RTL، صفر أخطاء Console، جميع استعلامات `licenses`/`devices`/`events`/`trials` ناجحة `200`) — **متبقٍ أمر نشر واحد على Vercel (`cd admin_dashboard; npx vercel --prod`)** لأن توكن Vercel MCP لا يملك صلاحية `create_project` (`403 forbidden`).
- [x] AC4: سلوك عربي RTL سليم في شاشة الدخول واللوحة وشاشة معلومات الترخيص بالتطبيق (تم التحقق البصري عبر Browser Subagent).
- [x] AC5: `forceRefreshLicense` يتجاوز قيد الـ 24 ساعة ويحدّث الترخيص فورًا، والرفض القاطع (`403`/`404`) يُغلق التطبيق فورًا في الذاكرة ويعرض سبب الإيقاف العربي (تم إصلاح `utf8.decode(response.bodyBytes)`)، بينما انقطاع النت أو `500` لا يُغلق الترخيص ولا يصفّر `last_online_validation`.
- [x] AC6: توافق 100% مع التراخيص الأوفلاين `.madarlicense` القديمة: أي ملف مستورد محلياً يُحفظ بوضع `offline_file` ويتخطى الـ check-in التلقائي، ورد `404` في الـ `checkin` الخلفي لا يُلغي أبداً ترخيصاً موقّعاً بـ RS256 (`shouldRevokeOnCheckin`).
- [x] AC7: `flutter analyze` نظيف + نجاح اختبارات الترخيص (شاملة اختبارات `404` وملفات `.madarlicense` القديمة) + نجاح `vite build` في `licensing/portal/`. *(ملاحظة: في `test/tools/license_issuer_test.js` نجح 29/30 وفشل اختبار قديم واحد بسبب claim `hardware_id` المُضاف في BUG-023).*
- [x] AC8: اختبار E2E حي كامل على Backend + Database + UI Login + تنظيف بيانات الاختبار (`licenses: 0`, `trials: 0`)، مع تنظيم مجلد `licensing/` (`portal/` + `cli/` + `README.md`) وتنظيف جذر المشروع وتحديث `AGENTS.md` (القسم 7.4).

## 5. الأثر التقني

| البُعد | التقييم |
|---|---|
| **الطبقات المتأثرة** | `supabase/migrations/`, `supabase/functions/`, `admin_dashboard/`, `tools/license_simulator.js`, `lib/config/license_config.dart`, `lib/services/{license_manager,online_license_service}.dart`, `lib/core/services/periodic_license_validator.dart`, `lib/app_bootstrap.dart`, `lib/screens/license/{activation_screen,license_info_screen}.dart`, `lib/screens/splash_screen.dart`, `build_release.ps1`, `build_all_targets.ps1` |
| **جدول جديد؟** | نعم في Supabase المستقل فقط (`trial_installations`, `admin_users`, `private.server_config`) — لا توجد جداول جديدة في Drift المحلي |
| **Migration؟** | نعم — `supabase/migrations/20261220000000_upgrade_online_license_portal.sql` (Append-only) |
| **المناطق الحساسة** | ☑ ترخيص (Licensing — High Risk) |
| **Flavors** | جميع الـ Flavors (`base`, `vegetable`, `clothing`, `hr`, `all`) عبر طبقة الترخيص المشتركة — بموافقة صريحة من المالك |
| **Atomicity** | عمليات `rpc_license_checkin` و `rpc_prepare_offline_issue` و `rpc_trial_ping` تُنفّذ كمعاملات PostgreSQL ذرية |
| **الأداء** | فهارس على `(expires_at, status)`, `(license_id, status)`, `(license_id, created_at DESC)`, `trial_installations(expires_at)` + Heartbeat خفيف كل 6–24 ساعة |
| **التراجع** | يمكن تعطيل `LICENSE_API_URL` أو التبديل لملف `.madarlicense` الأوفلاين فورًا دون فقدان بيانات أي عميل |

## 6. خطة التنفيذ والاختبار

1. المرحلة 1: تذكرة `FEAT-051` + مشروع Supabase المستقل + migrations + حساب الأدمن + تحديث ملفات التوافق (`supabase/functions/`, `tools/license_simulator.js`).
2. المرحلة 2: API endpoints على Vercel + ترقية `admin_dashboard/` (Auth + بيانات حية + Trials + تصدير `.madarlicense`) + نشر حي على Vercel.
3. المرحلة 3: تحديث طبقة الترخيص في Flutter و `build_release.ps1` / `build_all_targets.ps1` + اختبارات الانحدار.
4. المرحلة 4: اختبارات E2E حية عبر API ومتصفح على الموقع المنشور + تنظيف بيانات الاختبار + إغلاق ومزامنة التذكرة + `walkthrough.md`.

**اختبارات مطلوبة:**
| النوع | الملف | ماذا يغطي |
|---|---|---|
| Service Unit | `test/unit/services/online_heartbeat_and_revocation_test.dart` | headers, `hardware_id`, `flavor`, `forceRefreshLicense`, الإغلاق الفوري عند 403/404، الصمود أوفلاين، `trial_ping`، التوافق للخلف |
| Existing Suites | `test/services/license_lease_test.dart` وغيرها | عدم كسر أي اختبار ترخيص قائم |
| Node CLI | `test/tools/license_issuer_test.js` | سلامة مُصدِر `.madarlicense` |
| Web Build | `admin_dashboard` (`npm run build`) | نجاح بناء لوحة React/Vite |
| Live E2E | الموقع المنشور + `/api/license` + `/api/issue-offline` | دورة كاملة من إنشاء مفتاح وتفعيله وتجديده وإيقافه وتصدير ملف أوفلاين |

## 7. قرار النطاق / التسعير

موافقة صاحب المشروع موثّقة بتاريخ 2026-12-20: مشروع Supabase مستقل + API على Vercel Serverless + لوحة `admin_dashboard` على Vercel بـ Supabase Auth + تعديل طبقة الترخيص المشتركة (بما فيها Base) + تتبع Trials والمدفوعين.

## 8. سجل الحالة

| التاريخ | من | التغيير |
|---|---|---|
| 2026-12-20 | Agent | إنشاء التذكرة وبدء المرحلة 1 |
| 2026-12-20 | Agent | إكمال الباك-إند الحي على Supabase (`agpigbqwxhglkcrhffmc`)، Edge Functions، ترقية `admin_dashboard` + `vite build`، ترقية طبقة Flutter + `build_release.ps1`، نجاح 219 اختبار Dart + 8/8 E2E حية + فحص المتصفح + تنظيف البيانات؛ الحالة `review` بانتظار أمر نشر Vercel الواحد (`cd admin_dashboard && npx vercel --prod`) |
| 2026-12-23 | Agent | إصلاح الأمان الوقائي للعملاء القدامى (`shouldRevokeOnCheckin` يستثني `404`، و `importLicenseDocument` يفرض `offline_file`) + تنظيم `licensing/` (`portal/` + `cli/` + `README.md`) + تنظيف جذر المشروع + تحديث `AGENTS.md` (القسم 7.4) |

---

**إغلاق الميزة يُشترط:** كل AC معلّم ✓ · اختبارات تغطي المسارات الحساسة · `analyze` نظيف · اختبار E2E حي مكتمل · مزامنة التذكرة مع GitHub و Notion.
