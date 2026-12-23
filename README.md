# MADAR ERP (مِدار) — Offline-First Arabic ERP & POS

An offline-first, Arabic RTL point-of-sale and ERP system built with Flutter (`pos_offline_desktop`), designed for small and medium businesses in Egypt and the Middle East. Runs natively on **Windows Desktop** and **Android** from the same codebase.

🌐 **Product Overview & Details:** [https://madar-erp-kappa.vercel.app/](https://madar-erp-kappa.vercel.app/)

![Version](https://img.shields.io/badge/version-2.3.0-blue)
![Platform](https://img.shields.io/badge/platform-Windows%20%7C%20Android-blue)
![Flutter](https://img.shields.io/badge/Flutter-3.41.4-02569B)
![License](https://img.shields.io/badge/license-Proprietary-red)

## Contents

- [Why this exists](#why-this-exists)
- [Platform status](#platform-status)
- [ERP modules](#erp-modules)
- [Licensing & pricing](#licensing--pricing)
- [Tech stack](#tech-stack)
- [Getting started](#getting-started)
- [Build flavors](#build-flavors)
- [Project structure](#project-structure)
- [Contributing](#contributing)
- [License](#license)
- [Contact & author](#contact--author)

## Why this exists

Most POS systems stop working when the internet drops. **MADAR ERP** doesn't: sales, inventory, accounting, manufacturing, HR, and cash tracking all run on an encrypted local database, with automatic local & Google Drive cloud backups and optional multi-device cloud sync when connectivity returns. The full interface is Arabic RTL, with thermal and A4 receipts, invoices, and reports to match.

## Platform status

| Platform | Status | Notes |
|---|---|---|
| Windows desktop | ✅ Available | Primary desktop target, installer in `installer.iss` |
| Android | ✅ Available | Responsive mobile build from the same codebase |
| Product website | ✅ Live | Full details & showcase at [madar-erp-kappa.vercel.app](https://madar-erp-kappa.vercel.app/) |

## ERP modules

### FI — Finance & Accounting 💰

- **Double-entry accounting & chart of accounts** — structured accounts tree, journal entries & lines, partners & equity tracking, and consolidated accounts reporting.
- **General ledger** — every sale and purchase posts balanced due and payment entries so customer and supplier balances always reconcile.
- **Cash custody** — open and close employee cash advances with per-custody expense tracking and settlement.
- **Payroll** — configurable hourly rate, overtime multipliers, late-arrival deductions, commitment bonuses, advance caps, and permission tracking with full breakdown per slip and batch slip printing.
- **Expenses & budgets** — categorized expenses, purchase budgets with alerts, and branded PDF account statements.

### HR — Human Resources & Biometric Attendance 👥

- **Biometric attendance** — direct sync with ZKTeco devices over TCP with deduplication and sync logs.
- **Excel import** — bulk staff import and attendance sheet import with automatic fingerprint-number matching.
- **Staff management** — employee profiles, vacations, advances, rewards/penalties, performance reviews, documents, and a unified staff reports center.

### PP — Manufacturing 🏭

- **BOM & production** — bill-of-materials (recipes), manufacturing orders, routing templates, and stage-by-stage tracking.
- **Costing, QC & fulfillment** — customer material receipts, scrap tracking, production costing, quality inspections, deliveries, and manufacturing reports.

### SD/MM — Sales, Purchases & Inventory 📦

- **Sales & POS** — cash and credit sales, thermal and A4 invoice printing, full invoice history with reprint, and sales returns.
- **Purchases** — supplier purchase invoices with edit/return flows, purchase orders, and damaged-goods tracking.
- **Inventory & catalog** — product variants, stock tracking, low-stock alerts, barcode label printing, and Excel import/export.
- **Customers & suppliers** — color-coded balances and complete transaction histories.
- **Multi-device sync** — offline-first local database with Supabase cloud sync, conflict handling, and row-level security.

### Data Analysis & Smart Insights 📊

- **Analytics dashboards** — sales, purchasing, profit, and performance analytics across periods.
- **Smart alerts & notifications** — proactive business insights, low-stock warnings, and budget/operational alerts.

### Security & Cloud Backup 🔒

- SQLCipher 256-bit local database encryption.
- Encrypted Google Drive cloud backup and local auto-backups.
- Hardware device binding, AES-256 + HMAC-SHA256 license keys, audit-trail logging, anti-tamper time protection, and auto-update checks.

## Licensing & pricing

MADAR ERP offers flexible plans tailored to your business size, user count, and required modules/flavors.

To inquire about pricing, request a live demo, or get a license key, please contact us directly:

- 🌐 **Website:** [https://madar-erp-kappa.vercel.app/](https://madar-erp-kappa.vercel.app/)
- 📧 **Email:** [momenmohammed132@icloud.com](mailto:momenmohammed132@icloud.com)
- 💻 **GitHub:** [github.com/momenmohammed312-dev](https://github.com/momenmohammed312-dev)

## Tech stack

| Layer | Technology |
|---|---|
| Framework | Flutter 3.41.4 (via `.fvmrc`) |
| Database | SQLite via Drift ORM, encrypted with SQLCipher |
| State management | Riverpod |
| Routing | GoRouter |
| Cloud & sync | Supabase, Firebase, Google Drive API |
| Export & printing | `pdf` + `printing`, `excel` |
| Localization | Arabic RTL (`flutter_localizations`, NotoNaskhArabic) |

No alternative state-management or ORM swaps — Riverpod + Drift are the decided stack (see `AGENTS.md`).

## Getting started

### Prerequisites

- Flutter 3.41.4 via [FVM](https://fvm.app) (`fvm use` in the repo root), with desktop/Android support enabled
- Java 17+
- Windows 10/11

### Run locally

```bash
git clone https://github.com/momenmohammed312-dev/ERP_App.git
cd ERP_App
fvm flutter pub get
fvm flutter run -d windows
```

### Regenerate Drift code (after touching tables/DAOs)

```bash
dart run build_runner build --delete-conflicting-outputs
```

### Run tests

```bash
fvm flutter test
```

## Build flavors

One codebase powers **5 specialized flavors**, controlled centrally through `AppFeatures` (`lib/core/config/app_features.dart`), each with its own entry point and isolated database:

| Flavor | Entry point | Purpose |
|---|---|---|
| `base` | `lib/main.dart` | Standard MADAR ERP & POS |
| `vegetable` | `lib/main_vegetable.dart` | Vegetable market (shipments, barnika containers, commission pricing, day settlement) |
| `clothing` | `lib/main_clothing.dart` | Clothing & retail (color/size variants, returns) |
| `hr` | `lib/main_hr.dart` | Standalone HR, biometric attendance & payroll |
| `all` | `lib/main_all.dart` | All modules enabled (full-suite demo & testing) |

```bash
# Base (default — مِدار | MADAR ERP)
fvm flutter run -d windows

# Vegetable market (سوق الخضار)
fvm flutter run -t lib/main_vegetable.dart --dart-define=FLAVOR=vegetable
fvm flutter build windows -t lib/main_vegetable.dart --dart-define=FLAVOR=vegetable

# Clothing (محل ملابس)
fvm flutter run -t lib/main_clothing.dart --dart-define=FLAVOR=clothing
fvm flutter build apk -t lib/main_clothing.dart --dart-define=FLAVOR=clothing

# Standalone HR & Biometric Attendance (مِدار | MADAR HR)
fvm flutter run -t lib/main_hr.dart --dart-define=FLAVOR=hr

# All features enabled (النسخة الشاملة)
fvm flutter run -t lib/main_all.dart --dart-define=FLAVOR=all --dart-define=ENABLE_ALL_FEATURES=true
```

> The base flavor stays untouched while flavor-specific work is in progress.

## Project structure

```
lib/
├── core/
│   ├── database/
│   │   ├── tables/   — Drift table definitions
│   │   └── dao/      — Data access objects (@DriftAccessor)
│   ├── router/       — GoRouter configuration
│   └── config/       — Flavors (app_flavor.dart) + feature flags (app_features.dart)
├── services/         — Backup, Google Drive cloud, license, print, export, attendance, analytics
├── ui/<feature>/     — One screen per feature, widgets under <feature>/widgets/
└── main.dart / main_vegetable.dart / main_clothing.dart / main_hr.dart / main_all.dart
```

Conventions: `camelCase` vars/functions, `PascalCase` classes, `snake_case` files. Money/stock operations run atomically in a single transaction. Soft delete (`status = 'Deleted'`) is the default. Never edit an applied migration step — new schema changes get a new version + `onUpgrade` step.

## Contributing

1. Read `AGENTS.md` first — database, flavor, and workflow rules are mandatory.
2. Implement one plan phase at a time; don't close a phase without review.
3. Add/extend tests for money, stock, and payroll logic; run `fvm flutter test` before pushing.

## License

Proprietary commercial license — see [license.txt](license.txt) for the full agreement. The user-facing install guide is [readme.txt](readme.txt) (also bundled by `installer.iss`).

## Contact & author

**Moamen Mohamed** — Flutter Developer
🌐 [https://madar-erp-kappa.vercel.app/](https://madar-erp-kappa.vercel.app/) · 📧 [momenmohammed132@icloud.com](mailto:momenmohammed132@icloud.com) · 💻 [GitHub](https://github.com/momenmohammed312-dev)
