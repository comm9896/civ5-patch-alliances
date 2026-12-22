# Pre-commit validation: Lua 5.1 syntax, XML well-formedness and SQL queries.
# Run from the repository root (or pass -RepoRoot).
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [switch]$ChangedOnly
)

$ErrorActionPreference = 'Stop'
$failed = 0

# Collect files
if ($ChangedOnly) {
    $base = (& git -C $RepoRoot merge-base HEAD main 2>$null).Trim()
    if (-not $base) { $base = 'HEAD' }
    $names = @(& git -C $RepoRoot diff --name-only $base; & git -C $RepoRoot diff --name-only; & git -C $RepoRoot diff --cached --name-only) | Sort-Object -Unique
    $files = @($names | ForEach-Object { Join-Path $RepoRoot $_ } | Where-Object { Test-Path -LiteralPath $_ })
} else {
    $files = @(Get-ChildItem -LiteralPath $RepoRoot -Recurse -File -Include *.lua,*.xml,*.sql -ErrorAction SilentlyContinue |
               Where-Object { $_.FullName -notlike '*\.git\*' -and $_.FullName -notlike '*\tools\tmp\*' } |
               Select-Object -ExpandProperty FullName)
}

$lua   = @($files | Where-Object { $_ -like '*.lua' })
$xml   = @($files | Where-Object { $_ -like '*.xml' -or $_ -like '*.Civ5Pkg' })
$sql   = @($files | Where-Object { $_ -like '*.sql' })

Write-Output "=== Lua 5.1 syntax ($($lua.Count) files) ==="
if ($lua.Count -gt 0) {
    $ps32 = 'C:\Windows\SysWOW64\WindowsPowerShell\v1.0\powershell.exe'
    if (Test-Path -LiteralPath $ps32) {
        $arg = ($lua -join ',')
        & $ps32 -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'check_lua.ps1') -Files $arg 2>&1
        if ($LASTEXITCODE -ne 0) { $failed++ }
    } else {
        Write-Output 'SKIP: 32-bit PowerShell not found.'
    }
}

Write-Output "=== XML well-formedness ($($xml.Count) files) ==="
foreach ($f in $xml) {
    try {
        [xml](Get-Content -LiteralPath $f -Raw -Encoding UTF8) | Out-Null
        Write-Output "OK $f"
    } catch {
        Write-Output "FAIL $f : $($_.Exception.Message)"
        $failed++
    }
}

Write-Output "=== SQL validation ($($sql.Count) files) ==="
& (Join-Path $PSScriptRoot 'validate_sql.ps1') -RepoRoot $RepoRoot 2>&1
if ($LASTEXITCODE -ne 0) { $failed++ }

if ($failed -gt 0) {
    Write-Output "VALIDATION FAILED ($failed group(s))"
    exit 1
}
Write-Output 'VALIDATION PASSED'
