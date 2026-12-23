# build_release.ps1
# One reliable Windows release build for pos_offline_desktop.
#
# Reads required secrets from build_secrets.local.json (gitignored, never
# committed) so you never have to type long --dart-define flags by hand and
# never ship a build with sync or licensing silently broken.
#
# Usage (from repo root):
#   .\build_release.ps1                                   # Standard licensed base build
#   .\build_release.ps1 -FreeVersion                      # Free/Pre-activated build
#   .\build_release.ps1 -TrialDays 7                      # 7-day trial build
#   .\build_release.ps1 -Flavor hr -DisableCloudSync -Clean   # Clean rebuild for isolated HR client
#   .\build_release.ps1 -SecretsFile clients\a.local.json     # Isolated per-client secrets

param(
    [switch]$FreeVersion,
    [int]$TrialDays = 0,
    [ValidateSet('base', 'vegetable', 'clothing', 'hr', 'all')]
    [string]$Flavor = 'base',
    [string]$SecretsFile = '',
    [switch]$DisableCloudSync,
    [switch]$Clean
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = (Get-Location).Path
if ([string]::IsNullOrWhiteSpace($SecretsFile)) {
    $SecretsFile = Join-Path $ProjectRoot 'build_secrets.local.json'
} elseif (-not [System.IO.Path]::IsPathRooted($SecretsFile)) {
    $SecretsFile = Join-Path $ProjectRoot $SecretsFile
}

# ────────────────────────────────────────────────────────────────────────────
# 0) Secrets file guard
# ────────────────────────────────────────────────────────────────────────────
if (-not (Test-Path -LiteralPath $SecretsFile)) {
    Write-Host "[ABORT] $SecretsFile does not exist." -ForegroundColor Red
    Write-Host '' -ForegroundColor Red
    Write-Host 'Create it with this exact shape (replace values):' -ForegroundColor Yellow
    Write-Host '{' -ForegroundColor Yellow
    Write-Host '  "SUPABASE_URL": "https://your-project.supabase.co",' -ForegroundColor Yellow
    Write-Host '  "SUPABASE_ANON_KEY": "sb_publishable_...",' -ForegroundColor Yellow
    Write-Host '  "LICENSE_SECRET_KEY": "the-real-production-secret",' -ForegroundColor Yellow
    Write-Host '  "LICENSE_PUBLIC_KEY": "-----BEGIN PUBLIC KEY-----\nMIIB...\n-----END PUBLIC KEY-----"' -ForegroundColor Yellow
    Write-Host '}' -ForegroundColor Yellow
    Write-Host '' -ForegroundColor Red
    Write-Host 'LICENSE_PUBLIC_KEY is REQUIRED (FEAT-016). Without it the' -ForegroundColor Red
    Write-Host 'release build compiles with an EMPTY verification key and' -ForegroundColor Red
    Write-Host '_parseLease() rejects every signed license - which locks out' -ForegroundColor Red
    Write-Host 'every customer. It is a PUBLIC key and is safe in this file.' -ForegroundColor Red
    Write-Host '' -ForegroundColor Red
    Write-Host 'The file is gitignored and must never be committed.' -ForegroundColor Red
    exit 1
}

$secrets = Get-Content -LiteralPath $SecretsFile -Raw | ConvertFrom-Json

$requiredKeys = @('LICENSE_SECRET_KEY', 'LICENSE_PUBLIC_KEY')
if (-not $DisableCloudSync) {
    $requiredKeys = @('SUPABASE_URL', 'SUPABASE_ANON_KEY') + $requiredKeys
}

foreach ($key in $requiredKeys) {
    $val = $secrets.$key
    if ([string]::IsNullOrEmpty($val) -or $val -eq 'PLACEHOLDER_REPLACE_WITH_PRODUCTION_SECRET' -or $val -eq 'CHANGE_ME') {
        Write-Host "[ABORT] $key in $SecretsFile is empty or still a placeholder." -ForegroundColor Red
        Write-Host "[ABORT] Fill in the real value before building." -ForegroundColor Red
        exit 1
    }
}

$supabaseUrl = if ($DisableCloudSync) { '' } else { [string]$secrets.SUPABASE_URL }
$supabaseAnonKey = if ($DisableCloudSync) { '' } else { [string]$secrets.SUPABASE_ANON_KEY }
$licenseApiUrl = if ($secrets.PSObject.Properties['LICENSE_API_URL']) { [string]$secrets.LICENSE_API_URL } else { '' }
$licenseApiAnonKey = if ($secrets.PSObject.Properties['LICENSE_API_ANON_KEY']) { [string]$secrets.LICENSE_API_ANON_KEY } else { '' }

# ────────────────────────────────────────────────────────────────────────────
# 1) Read current version from pubspec.yaml
# ────────────────────────────────────────────────────────────────────────────
$pubspecPath = Join-Path $ProjectRoot 'pubspec.yaml'
if (-not (Test-Path -LiteralPath $pubspecPath)) {
    Write-Host "[ABORT] $pubspecPath not found. Run this script from the repo root." -ForegroundColor Red
    exit 1
}

$versionLine = Select-String -LiteralPath $pubspecPath -Pattern '^version:\s*' | Select-Object -First 1
if (-not $versionLine) {
    Write-Host "[ABORT] Could not find a 'version:' line in $pubspecPath." -ForegroundColor Red
    exit 1
}
$appVersion = ($versionLine.Line -replace '^version:\s*', '').Trim()

# ────────────────────────────────────────────────────────────────────────────
# 2) Build
# ────────────────────────────────────────────────────────────────────────────
Write-Host "=== Building release v$appVersion (Flavor: $Flavor) ===" -ForegroundColor Cyan

# Robust defensive extraction for LICENSE_PUBLIC_KEY
$rawKey = if ($secrets.LICENSE_PUBLIC_KEY.value) {
    [string]$secrets.LICENSE_PUBLIC_KEY.value
} else {
    [string]$secrets.LICENSE_PUBLIC_KEY
}
$publicKeyPem = ($rawKey -replace "`r`n", '\n' -replace "`n", '\n').Trim()

if (-not $publicKeyPem.StartsWith('-----BEGIN PUBLIC KEY-----')) {
    Write-Host "[ABORT] LICENSE_PUBLIC_KEY is invalid or malformed! Must start with '-----BEGIN PUBLIC KEY-----'." -ForegroundColor Red
    exit 1
}

$entryPoint = if ($Flavor -eq 'base') { 'lib/main.dart' } else { "lib/main_$Flavor.dart" }
if (-not (Test-Path -LiteralPath (Join-Path $ProjectRoot $entryPoint))) {
    Write-Host "[ABORT] Entry point '$entryPoint' not found for flavor '$Flavor'." -ForegroundColor Red
    exit 1
}

$buildArgs = @(
    'build', 'windows', '--release',
    '-t', $entryPoint,
    "--dart-define=FLAVOR=$Flavor",
    "--dart-define=SUPABASE_URL=$supabaseUrl",
    "--dart-define=SUPABASE_ANON_KEY=$supabaseAnonKey",
    "--dart-define=LICENSE_SECRET_KEY=$($secrets.LICENSE_SECRET_KEY)",
    "--dart-define=LICENSE_PUBLIC_KEY=$publicKeyPem",
    # Customer release gate: Smart Analytics & Smart Notifications are hidden.
    # Unconditional - it must NOT depend on -FreeVersion or any other flag.
    '--dart-define=ENABLE_SMART_ANALYTICS=false'
)

if (-not [string]::IsNullOrWhiteSpace($licenseApiUrl)) {
    $buildArgs += "--dart-define=LICENSE_API_URL=$licenseApiUrl"
    if (-not [string]::IsNullOrWhiteSpace($licenseApiAnonKey)) {
        $buildArgs += "--dart-define=LICENSE_API_ANON_KEY=$licenseApiAnonKey"
    }
    $licHost = try { ([Uri]$licenseApiUrl).Host } catch { 'configured' }
    Write-Host "[MODE] Online Licensing API: ENABLED (host: $licHost)" -ForegroundColor Cyan
} else {
    Write-Host '[MODE] Online Licensing API: OFFLINE-ONLY (.madarlicense)' -ForegroundColor Yellow
}

if ($DisableCloudSync) {
    Write-Host '[MODE] Cloud Sync (Supabase): DISABLED (isolated offline/local build)' -ForegroundColor Yellow
} else {
    $syncHost = try { ([Uri]$supabaseUrl).Host } catch { 'configured' }
    Write-Host "[MODE] Cloud Sync (Supabase): ENABLED (host: $syncHost)" -ForegroundColor Cyan
}

if ($TrialDays -gt 0) {
    Write-Host ">>> [MODE] TRIAL VERSION ($TrialDays days - hard expiry, upgradeable via .madarlicense or online key) <<<" -ForegroundColor Yellow
    $buildArgs += '--dart-define=FREE_VERSION=true'
    $buildArgs += "--dart-define=FREE_TRIAL_DAYS=$TrialDays"
} elseif ($FreeVersion) {
    Write-Host ">>> [MODE] FREE VERSION ACTIVATED (--dart-define=FREE_VERSION=true) <<<" -ForegroundColor Yellow
    Write-Host ">>> Application will run completely unlocked without requiring client activation." -ForegroundColor Yellow
    $buildArgs += "--dart-define=FREE_VERSION=true"
} else {
    Write-Host "[MODE] Standard Licensed Version (requires client activation via .madarlicense or cloud key)." -ForegroundColor Cyan
}
Write-Host "[MODE] Smart Analytics & Smart Notifications are HIDDEN in this release build (--dart-define=ENABLE_SMART_ANALYTICS=false)." -ForegroundColor Yellow

if ($Clean) {
    Write-Host '=== Cleaning previous build artifacts (-Clean) ===' -ForegroundColor Cyan
    & flutter clean
    if ($LASTEXITCODE -ne 0) {
        Write-Host '[ABORT] flutter clean failed.' -ForegroundColor Red
        exit 1
    }
    & flutter pub get
    if ($LASTEXITCODE -ne 0) {
        Write-Host '[ABORT] flutter pub get failed.' -ForegroundColor Red
        exit 1
    }
}

& flutter @buildArgs
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ABORT] flutter build windows --release failed." -ForegroundColor Red
    exit 1
}

# ────────────────────────────────────────────────────────────────────────────
# 3) Post-build verification & bundling (Release DLL + MSVC Runtimes)
# ────────────────────────────────────────────────────────────────────────────
$releaseDir = Join-Path $ProjectRoot 'build\windows\x64\runner\Release'
$outputPath = Join-Path $releaseDir 'pos_offline_desktop.exe'

# Locate Flutter SDK cache to guarantee Release AOT flutter_windows.dll
$flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
if ($flutterCmd) {
    $flutterBin = Split-Path $flutterCmd.Source
    $flutterRoot = Split-Path $flutterBin
    $engineReleaseDll = Join-Path $flutterRoot 'bin\cache\artifacts\engine\windows-x64-release\flutter_windows.dll'
    $targetDll = Join-Path $releaseDir 'flutter_windows.dll'

    if (Test-Path $engineReleaseDll) {
        $targetItem = Get-Item $targetDll -ErrorAction SilentlyContinue
        # If the target DLL is the debug one (>30MB) or missing, overwrite with genuine release AOT DLL
        if (-not $targetItem -or $targetItem.Length -gt 30MB) {
            Write-Host "[POST-BUILD] Ensuring genuine Release AOT flutter_windows.dll..." -ForegroundColor Yellow
            Copy-Item -LiteralPath $engineReleaseDll -Destination $targetDll -Force
        }
    }
}

# Copy MSVC C++ Redistributable DLLs so client machines never hit missing runtime DLLs
$msvcDlls = @('msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll')
foreach ($dll in $msvcDlls) {
    $sysPath = Join-Path $env:windir "System32\$dll"
    $destPath = Join-Path $releaseDir $dll
    if (Test-Path $sysPath) {
        Copy-Item -LiteralPath $sysPath -Destination $destPath -Force -ErrorAction SilentlyContinue
    }
}

# Sanity smoke-test: verify binary launches cleanly and doesn't crash on start
Write-Host "[POST-BUILD] Running sanity smoke-test on release binary..." -ForegroundColor Cyan
$p = Start-Process -FilePath $outputPath -PassThru
Start-Sleep -Seconds 2
if ($p.HasExited) {
    Write-Host "[FATAL] Release binary crashed immediately with exit code $($p.ExitCode)!" -ForegroundColor Red
    exit 1
}
Stop-Process -Id $p.Id -Force
Write-Host "[POST-BUILD] Sanity smoke-test passed! Application launches cleanly." -ForegroundColor Green

# ────────────────────────────────────────────────────────────────────────────
# 4) Report
# ────────────────────────────────────────────────────────────────────────────
Write-Host '' -ForegroundColor Green
Write-Host "[DONE] Release build succeeded and verified." -ForegroundColor Green
Write-Host "[DONE] Version: $appVersion" -ForegroundColor Green
if ($TrialDays -gt 0) {
    Write-Host "[DONE] License Mode: TRIAL VERSION ($TrialDays days - hard expiry, upgradeable in-app)" -ForegroundColor Yellow
} elseif ($FreeVersion) {
    Write-Host "[DONE] License Mode: FREE VERSION (Unlocked - No activation needed)" -ForegroundColor Yellow
} else {
    Write-Host "[DONE] License Mode: STANDARD LICENSED (Client activation required)" -ForegroundColor Cyan
}
Write-Host "[DONE] Output: $outputPath" -ForegroundColor Green
Write-Host "[DONE] Smart Analytics & Smart Notifications: HIDDEN (ENABLE_SMART_ANALYTICS=false)" -ForegroundColor Yellow
Write-Host "[IMPORTANT] To deliver to client: Copy the ENTIRE folder 'build\windows\x64\runner\Release\' (including 'data/' and all .dll files), not just pos_offline_desktop.exe alone." -ForegroundColor Yellow
Write-Host '' -ForegroundColor Green
exit 0
