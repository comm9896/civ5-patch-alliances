# SQL validator for mod content.
# Executes every *.sql file in the repository against a temporary SQLite DB
# seeded with the Civ V engine schemas, with .bail on and foreign keys enabled.
# Never writes to the game's real databases.
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$GameRoot = "",
    [string]$TempDir = "",
    [switch]$NoExit
)

# CI runners do not have Civilization V installed; skip game-dependent SQL checks.
try { . (Join-Path $PSScriptRoot 'common_paths.ps1') } catch {
    Write-Output "SKIP SQL validation: $($_.Exception.Message)"
    $global:SqlCheckFailed = $false
    return
}
if (-not $GameRoot) { $GameRoot = $Civ5GameRoot }
if (-not $TempDir) { $TempDir = $Civ5Temp }
$global:SqlCheckFailed = $false

$sqlite = $null
foreach ($candidate in @($env:SQLITE3, (Join-Path $PSScriptRoot 'bin\sqlite3.exe'))) {
    if ($candidate -and (Test-Path -LiteralPath $candidate)) { $sqlite = $candidate; break }
}
if (-not $sqlite) {
    $cmd = Get-Command sqlite3.exe -ErrorAction SilentlyContinue
    if ($cmd) { $sqlite = $cmd.Source }
}
if (-not $sqlite) {
    Write-Output "SKIP SQL validation: sqlite3.exe not available (set SQLITE3 env var)."
    return
}

if (-not (Test-Path -LiteralPath $TempDir)) { New-Item -ItemType Directory -Path $TempDir -Force | Out-Null }
$db = Join-Path $TempDir 'civ5-alliance-sql-check.db'
if (Test-Path -LiteralPath $db) { Remove-Item -LiteralPath $db -Force }

$schemaDir = Join-Path $GameRoot 'Assets\SQL'
$sqlFiles = @(Get-ChildItem -LiteralPath $RepoRoot -Recurse -File -Filter '*.sql' -ErrorAction SilentlyContinue |
              Where-Object { $_.FullName -notlike '*\tools\tmp\*' })

if ($sqlFiles.Count -eq 0) {
    Write-Output "OK: no SQL content in this build (nothing to validate)."
    return
}

# Seed with game schemas so INSERT INTO existing tables is really checked.
$seed = New-Object System.Collections.Generic.List[string]
$seed.Add('.bail on')
$seed.Add('PRAGMA foreign_keys=ON;')
if (Test-Path -LiteralPath $schemaDir) {
    foreach ($s in (Get-ChildItem -LiteralPath $schemaDir -Filter '*.sql' | Sort-Object Name)) {
        $seed.Add(".read `"$($s.FullName)`"")
    }
}
$seedFile = Join-Path $TempDir 'civ5-sql-seed.sql'
[System.IO.File]::WriteAllText($seedFile, ($seed -join "`n"))

$failed = 0
& $sqlite $db ".read $seedFile" 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Output "FAIL: cannot seed schema DB"; $global:SqlCheckFailed = $true; return }

foreach ($f in $sqlFiles) {
    $rel = $f.FullName.Substring($RepoRoot.Length + 1)
    & $sqlite $db ".bail on" "PRAGMA foreign_keys=ON;" ".read `"$($f.FullName)`"" 2>&1 | ForEach-Object { Write-Output "  $_" }
    if ($LASTEXITCODE -ne 0) { Write-Output "FAIL $rel"; $failed++ } else { Write-Output "OK $rel" }
}
if ($failed -gt 0) { $global:SqlCheckFailed = $true }
