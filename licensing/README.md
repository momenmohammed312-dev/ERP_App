# منظومة التراخيص السحابية الهجينة — MADAR ERP (`licensing/`)

مركز موحّد لإدارة التراخيص الأونلاين والأوفلاين (`.madarlicense`)، مع قابلية نقل كاملة (**Zero Lock-in**) وأمان كامل للعملاء الحاليين.

## هيكل المجلد

```text
licensing/
├── portal/          # لوحة التحكم (React + Vite + Tailwind + Supabase Auth + RLS)
│   ├── api/         # نقاط Serverless اختيارية للنقل لـ Vercel/Node مستقلاً (health, license, issue-offline)
│   ├── src/         # واجهة الإدارة (عملاء، أجهزة، أيام متبقية، سجل أحداث، Trials، تصدير أوفلاين)
│   └── vercel.json  # إعداد SPA rewrite للرفع على Vercel
├── cli/
│   ├── issue_license.ps1       # معالج تفاعلي لإصدار ملف .madarlicense أوفلاين
│   ├── issue_license.bat       # اختصار تشغيل سريع للمعالج
│   └── license_simulator.js    # محاكي محلي للتطوير والاختبار على http://localhost:8000
└── README.md
```

> ملفات تبقى في مواقعها القياسية لضمان توافق الأدوات والاختبارات:
> - `supabase/` في جذر المشروع (Supabase CLI & Edge Functions & migrations).
> - `tools/license_issuer.js` (مُصدِّر CLI المرجعي المستخدم في `test/unit/services/license_issuer_roundtrip_test.dart`).

## الروابط الحية (الإنتاج)

| الخدمة | الرابط |
|---|---|
| **مشروع Supabase مستقل (للتراخيص فقط)** | `madar-licensing` (`agpigbqwxhglkcrhffmc`) |
| **API التطبيقات (`LICENSE_API_URL`)** | `https://agpigbqwxhglkcrhffmc.supabase.co/functions/v1/license_api` |
| **API إصدار ملف أوفلاين (Admin فقط)** | `https://agpigbqwxhglkcrhffmc.supabase.co/functions/v1/issue_offline_license` |
| **بيانات الدخول المؤقتة** | `%USERPROFILE%\.madar\admin_portal_credentials.txt` *(خارج Git دائماً)* |

## نشر لوحة التحكم على Vercel

```powershell
cd g:\development\POS-Offline-Desktop-main\licensing\portal
npx vercel --prod
```

*(المتغيرات المطلوبة في Vercel للواجهة فقط: `VITE_SUPABASE_URL` و `VITE_SUPABASE_ANON_KEY` — لا تضع أي مفتاح `service_role` أو `LICENSE_PRIVATE_KEY` في الواجهة أبداً).*

## تشغيل المحاكي المحلي (تطوير فقط)

```powershell
node licensing/cli/license_simulator.js
```

## إصدار ملف أوفلاين `.madarlicense` من سطر الأوامر

```powershell
.\licensing\cli\issue_license.ps1
```

## قواعد الأمان وعدم كسر العملاء القدامى

1. **مفتاح التوقيع الخاص (`madar_private_key.pem`)** يبقى خارج المستودع دائماً في `%USERPROFILE%\.madar\` وداخل `private.server_config` في Supabase (محجوب عن `anon` و `authenticated`).
2. **لا إيقاف عند `404`:** أي رد `404 Not Found` أثناء الـ `checkin` الخلفي **لا** يُلغي ترخيصاً موقّعاً بـ RS256 (حماية للعملاء القدامى قبل تسجيل مفاتيحهم في السحابة).
3. **الاستيراد المحلي = أوفلاين تلقائياً:** أي ملف `.madarlicense` مستورد محلياً (بما فيها الملفات القديمة بدون claim `license_mode`) يُحفظ كـ `offline_file` ويتخطى الـ check-in التلقائي.
4. **انقطاع الإنترنت / `5xx`:** لا يوقف التطبيق أبداً ولا يصفّر `last_online_validation`.
