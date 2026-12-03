# MADAR HR Local REST API & External Integration Guide

Generic integration specification for connecting an external local web application (e.g., Laravel 7 + SQLite + Guzzle) to **MADAR HR** running on the same host (`127.0.0.1`), including Snapshot fallback, Cloudflare Tunnel exposure, SQLite hardening, and dual cloud backups.

---

## 1. Architecture Overview

- **Authoritative Source of Truth:** MADAR Desktop (`Flavor.hr` or `Flavor.base` with `api_access`) connects over LAN TCP/IP (port `4370`) to biometric terminals, deduplicates raw punches, and computes attendance metrics (`AttendanceCalculationEngine` + `AttendanceReportService`).
- **Read-Only Local REST API:** `LocalHrApiServer` binds strictly to `127.0.0.1` (default port `47821`) and exposes read-only JSON endpoints authenticated via `X-API-Key` or `Authorization: Bearer <key>`.
- **Atomic Snapshot Fallback:** After every biometric sync (and on startup / manual export), MADAR atomically writes 4 JSON files (`employees.json`, `today.json`, `current_month_general.json`, `meta.json`) to a configured directory so the external app still displays the latest reports even if MADAR Desktop is temporarily closed.
- **Multi-Client Isolation:** Build standalone HR releases with:
  ```powershell
  .\build_release.ps1 -Flavor hr -DisableCloudSync
  ```
  This uses an isolated database (`pos_hr_database`) and leaves `SUPABASE_URL` / `SUPABASE_ANON_KEY` empty so no cross-client cloud sync ever runs.

---

## 2. REST API Contract (`http://127.0.0.1:47821`)

All authenticated requests must include one of:
- `X-API-Key: <64-char-hex-key>`
- `Authorization: Bearer <64-char-hex-key>`

All responses set `Content-Type: application/json; charset=utf-8`, `Cache-Control: no-store`, and `X-Content-Type-Options: nosniff`. Non-`GET` methods return `405 Method Not Allowed` with `Allow: GET`.

### 2.1 Health Check (Unauthenticated)
`GET /api/v1/health`
```json
{
  "status": "ok",
  "service": "madar-hr-api",
  "version": "1.0.0",
  "timestamp": "2026-11-28T18:30:00.000"
}
```

### 2.2 List Employees
`GET /api/v1/employees?status=active&department=Production&page=1&limit=50`
- `status`: `active` (default) or `all`
- `limit`: `1..200` (default `50`)
```json
{
  "data": [
    {
      "staffId": "STAFF001",
      "name": "Employee Name",
      "department": "Production",
      "position": "Operator",
      "employmentType": "full_time",
      "status": "active",
      "isActive": true
    }
  ],
  "meta": { "page": 1, "limit": 50, "total": 1, "totalPages": 1 }
}
```

### 2.3 Today's General Attendance Report
`GET /api/v1/attendance/reports/today?department=...`
```json
{
  "data": {
    "fromDate": "2026-11-28",
    "toDate": "2026-11-28",
    "departmentFilter": null,
    "statusFilter": null,
    "generatedAt": "2026-11-28T18:30:00.000",
    "analytics": {
      "totalActiveStaff": 12,
      "totalRecordedDays": 12,
      "totalPresentDays": 10,
      "totalLateDays": 2,
      "totalAbsentDays": 1,
      "totalLeaveDays": 1,
      "totalExcusedDays": 0,
      "totalWorkingHours": 78.5,
      "totalOvertimeHours": 3.0,
      "totalLateMinutes": 25,
      "averageAttendanceRatePercent": 90.9,
      "topCompliantEmployees": [],
      "mostLateEmployees": [],
      "mostAbsentEmployees": []
    },
    "employees": []
  }
}
```

### 2.4 General Attendance Report (Date Range)
`GET /api/v1/attendance/reports/general?from=2026-11-01&to=2026-11-28&department=...&status=...`
- `from` & `to`: required `YYYY-MM-DD`, with `from <= to` (returns `400 BAD_REQUEST` otherwise).

### 2.5 Individual Employee Attendance Report
`GET /api/v1/attendance/reports/employee/{staffId}?from=2026-11-01&to=2026-11-28`
- `from` & `to`: optional (default to first day of current month through today).
- Returns `404 NOT_FOUND` if `staffId` does not exist or is deleted.
- Includes `employee`, `summary`, and day-by-day `entries`.

### 2.6 Standard Error Envelope
```json
{
  "error": {
    "code": "UNAUTHORIZED | BAD_REQUEST | NOT_FOUND | METHOD_NOT_ALLOWED | INTERNAL_ERROR",
    "message": "Human-readable description."
  }
}
```

---

## 3. Atomic Snapshot Fallback Schema

When `Snapshot Dir` is configured in MADAR (`SettingsService.setLocalHrSnapshotDir`), MADAR atomically writes:
- `employees.json`: `{"generatedAt": "...", "data": [...]}`
- `today.json`: serialized `GeneralAttendanceReport` for today
- `current_month_general.json`: serialized `GeneralAttendanceReport` for the current month
- `meta.json`: `{"schemaVersion": "1.0.0", "generatedAt": "...", "employeeCount": N, "todayPresent": P, "todayAbsent": A}`

---

## 4. Drop-In Laravel 7 Backend Integration (Guzzle + Snapshot Fallback)

### `.env` entries (Server-Side Only — Never Expose to Browser JS)
```dotenv
MADAR_API_URL=http://127.0.0.1:47821
MADAR_API_KEY=your_64_char_hex_key_from_madar
MADAR_SNAPSHOT_DIR=C:\ProgramData\MadarHrSnapshots
```

### `routes/web.php` (inside `Route::middleware('auth')->group(...)`)
```php
Route::prefix('reports/madar')->group(function () {
    Route::get('general', 'MadarAttendanceController@general')->name('reports.madar.general');
    Route::get('employee', 'MadarAttendanceController@employee')->name('reports.madar.employee');
});
```

### `app/Http/Controllers/MadarAttendanceController.php`
```php
<?php

namespace App\Http\Controllers;

use GuzzleHttp\Client;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;

class MadarAttendanceController extends Controller
{
    private function fetchFromMadar(string $path, array $query = []): ?array
    {
        $baseUrl = rtrim(env('MADAR_API_URL', 'http://127.0.0.1:47821'), '/');
        $apiKey  = env('MADAR_API_KEY', '');

        try {
            $client = new Client(['base_uri' => $baseUrl, 'timeout' => 3.0]);
            $res = $client->get($path, [
                'headers' => ['X-API-Key' => $apiKey, 'Accept' => 'application/json'],
                'query'   => $query,
            ]);
            $decoded = json_decode((string) $res->getBody(), true);
            return $decoded['data'] ?? null;
        } catch (\Throwable $e) {
            return null;
        }
    }

    private function readSnapshot(string $filename): ?array
    {
        $dir = env('MADAR_SNAPSHOT_DIR', '');
        $path = $dir ? rtrim($dir, "\\/") . DIRECTORY_SEPARATOR . $filename : '';
        if ($path && is_file($path)) {
            return json_decode(file_get_contents($path), true);
        }
        return null;
    }

    public function general(Request $request)
    {
        $from = $request->input('from', date('Y-m-01'));
        $to   = $request->input('to', date('Y-m-d'));
        $dept = $request->input('department');

        $cacheKey = "madar_general_{$from}_{$to}_{$dept}";
        $report = Cache::remember($cacheKey, 60, function () use ($from, $to, $dept) {
            $query = array_filter(['from' => $from, 'to' => $to, 'department' => $dept]);
            return $this->fetchFromMadar('/api/v1/attendance/reports/general', $query);
        });

        $fromSnapshot = false;
        if (!$report) {
            $report = $this->readSnapshot('current_month_general.json');
            $fromSnapshot = (bool) $report;
        }

        return view('reports.madar_general', compact('report', 'from', 'to', 'dept', 'fromSnapshot'));
    }

    public function employee(Request $request)
    {
        $staffId = $request->input('staff_id');
        $from    = $request->input('from', date('Y-m-01'));
        $to      = $request->input('to', date('Y-m-d'));

        $employees = $this->fetchFromMadar('/api/v1/employees', ['limit' => 200])
            ?? ($this->readSnapshot('employees.json')['data'] ?? []);

        $report = null;
        if ($staffId) {
            $report = $this->fetchFromMadar("/api/v1/attendance/reports/employee/{$staffId}", [
                'from' => $from,
                'to'   => $to,
            ]);
        }

        return view('reports.madar_employee', compact('employees', 'staffId', 'from', 'to', 'report'));
    }
}
```

---

## 5. External Web App Hardening & Cloudflare Tunnel Checklist

1. **Move SQLite DB outside web-accessible `public/`**: Store the `.sqlite` file in `storage/app/private/database.sqlite` (not inside `public/` or `resources/views/`) and set `DB_DATABASE=/absolute/path/to/database.sqlite` in `.env`.
2. **Block sensitive files in Apache/Nginx**: Ensure `.env`, `.sqlite`, `.sqlite-wal`, and `.git` return HTTP 403/404.
3. **Production `.env`**: Set `APP_ENV=production`, `APP_DEBUG=false`, `APP_URL=https://your-domain.example`.
4. **Enable SQLite WAL mode**: Run once on the SQLite DB:
   ```sql
   PRAGMA journal_mode=WAL;
   PRAGMA synchronous=NORMAL;
   ```
5. **Cloudflare Tunnel (`cloudflared`) as Windows Service**:
   - Install `cloudflared`, authenticate (`cloudflared tunnel login`), create tunnel, route DNS CNAME to the tunnel, configure ingress pointing to `http://127.0.0.1:80` (with Apache VirtualHost DocumentRoot set strictly to `<app>\public`), then run `cloudflared service install`.
6. **Daily Cloud Backup via Task Scheduler**:
   Schedule `scripts/backup_external_sqlite_to_cloud.ps1` daily at 23:30:
   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\path\to\scripts\backup_external_sqlite_to_cloud.ps1" -SourceDbPath "C:\path\to\database.sqlite" -CloudBackupDir "C:\Users\User\Google Drive\Backups" -Prefix "external_app" -RetentionDays 30
   ```
