# Generic External SQLite Safe Online Backup & Cloud Sync Script
# Uses Python's sqlite3.Connection.backup() API so backups are transactionally
# consistent even while SQLite is in WAL mode with active writers.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File "scripts/backup_external_sqlite_to_cloud.ps1" `
#     -SourceDbPath "C:\path\to\database.sqlite" `
#     -CloudBackupDir "C:\Users\User\Google Drive\Backups" `
#     -Prefix "external_app" `
#     -RetentionDays 30

param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDbPath,

    [Parameter(Mandatory = $true)]
    [string]$CloudBackupDir,

    [string]$Prefix = 'external_app',

    [int]$RetentionDays = 30
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $SourceDbPath)) {
    throw "Source SQLite database not found: $SourceDbPath"
}

$pythonCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $pythonCmd) {
    $pythonCmd = Get-Command python3 -ErrorAction SilentlyContinue
}
if (-not $pythonCmd) {
    throw 'Python 3 is required for safe SQLite online backup (sqlite3.Connection.backup).'
}

if (-not (Test-Path -LiteralPath $CloudBackupDir)) {
    New-Item -ItemType Directory -Path $CloudBackupDir -Force | Out-Null
}

$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$safePrefix = ($Prefix -replace '[^a-zA-Z0-9_-]', '_')
$tempWorkDir = Join-Path ([System.IO.Path]::GetTempPath()) "madar_ext_backup_$timestamp"
New-Item -ItemType Directory -Path $tempWorkDir -Force | Out-Null

$snapshotSqlite = Join-Path $tempWorkDir "${safePrefix}_${timestamp}.sqlite"
$zipName = "${safePrefix}_backup_${timestamp}.zip"
$tempZipPath = Join-Path $tempWorkDir $zipName
$destZipPath = Join-Path $CloudBackupDir $zipName
$destShaPath = "$destZipPath.sha256"

try {
    # 1. Perform transactional online SQLite backup (safe with WAL mode & live readers/writers)
    $pyScript = @'
import sqlite3, sys
src_path, dst_path = sys.argv[1], sys.argv[2]
src = sqlite3.connect(src_path, timeout=30.0)
dst = sqlite3.connect(dst_path)
try:
    with dst:
        src.backup(dst)
    check = dst.execute("PRAGMA integrity_check;").fetchone()
    if not check or check[0].lower() != "ok":
        raise RuntimeError(f"Backup integrity_check failed: {check}")
finally:
    dst.close()
    src.close()
'@
    $pyFile = Join-Path $tempWorkDir 'sqlite_online_backup.py'
    [System.IO.File]::WriteAllText($pyFile, $pyScript, [System.Text.Encoding]::UTF8)

    & $pythonCmd.Source $pyFile $SourceDbPath $snapshotSqlite
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $snapshotSqlite)) {
        throw 'SQLite online backup failed.'
    }

    # 2. Compress snapshot to ZIP and compute SHA-256 checksum
    Compress-Archive -LiteralPath $snapshotSqlite -DestinationPath $tempZipPath -CompressionLevel Optimal -Force
    $hash = (Get-FileHash -LiteralPath $tempZipPath -Algorithm SHA256).Hash.ToLowerInvariant()

    # 3. Copy ZIP + SHA-256 atomically into Cloud Backup Directory
    $tempDestZip = "$destZipPath.tmp"
    Copy-Item -LiteralPath $tempZipPath -Destination $tempDestZip -Force
    Move-Item -LiteralPath $tempDestZip -Destination $destZipPath -Force
    [System.IO.File]::WriteAllText($destShaPath, "$hash  $zipName`n", [System.Text.Encoding]::UTF8)

    # 4. Prune old archives beyond RetentionDays
    $prunedCount = 0
    if ($RetentionDays -gt 0) {
        $cutoff = (Get-Date).AddDays(-$RetentionDays)
        $oldZips = Get-ChildItem -LiteralPath $CloudBackupDir -Filter "${safePrefix}_backup_*.zip" -File |
            Where-Object { $_.LastWriteTime -lt $cutoff }
        foreach ($oldZip in $oldZips) {
            Remove-Item -LiteralPath $oldZip.FullName -Force -ErrorAction SilentlyContinue
            $oldSha = "$($oldZip.FullName).sha256"
            if (Test-Path -LiteralPath $oldSha) {
                Remove-Item -LiteralPath $oldSha -Force -ErrorAction SilentlyContinue
            }
            $prunedCount++
        }
    }

    $sizeKb = [Math]::Round((Get-Item -LiteralPath $destZipPath).Length / 1KB, 2)
    Write-Output "[OK] Backup created: $destZipPath ($sizeKb KB)"
    Write-Output "[OK] SHA-256: $hash"
    Write-Output "[OK] Pruned old backups: $prunedCount (retention: $RetentionDays days)"
}
finally {
    if (Test-Path -LiteralPath $tempWorkDir) {
        Remove-Item -LiteralPath $tempWorkDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
