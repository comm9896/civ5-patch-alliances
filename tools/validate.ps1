# Pre-commit validation: Lua 5.1 syntax, XML well-formedness and SQL queries.
# Run from the repository root (or pass -RepoRoot).
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [switch]$ChangedOnly
)

# Native git commands write warnings to stderr; do not turn those into terminating errors.
$ErrorActionPreference = 'Continue'
$failed = 0
Write-Output 'STEP: start'

# Collect files
if ($ChangedOnly) {
    $base = (& git -C $RepoRoot merge-base HEAD main 2>$null)
    if ($base) { $base = $base.Trim() }
    if (-not $base) { $base = (& git -C $RepoRoot rev-list --max-parents=0 HEAD 2>$null) }
    if ($base) { $base = $base.Trim() }
    if ($base) {
        $names = @(& git -C $RepoRoot diff --name-only $base; & git -C $RepoRoot diff --name-only; & git -C $RepoRoot diff --cached --name-only) | Where-Object { $_ -and $_.Trim().Length -gt 0 } | Sort-Object -Unique
        $files = @($names | ForEach-Object { Join-Path $RepoRoot $_ } | Where-Object { try { Test-Path -LiteralPath $_ -ErrorAction Stop } catch { $false } })
    } else {
        # CI sparse-checkout with detached HEAD and no history.
        $files = @(Get-ChildItem -LiteralPath $RepoRoot -Recurse -File -Include *.lua,*.xml,*.sql -ErrorAction SilentlyContinue)
    }
} else {
    $files = @(Get-ChildItem -LiteralPath $RepoRoot -Recurse -File -Include *.lua,*.xml,*.sql -ErrorAction SilentlyContinue)
}

# Normalize to full path strings; skip upstream ui_check.bat templates and build output.
$files = @($files | ForEach-Object {
    if ($_ -is [System.IO.FileInfo]) { $_.FullName } else { [string]$_ }
} | Where-Object {
    $_ -and $_ -notlike '*\tmp\*' -and $_ -notlike '*\artifacts\*' -and $_ -notlike '*\.git\*' -and $_ -notlike '*\Override\*'
})
$lua   = @($files | Where-Object { $_ -like '*.lua' })
$xml   = @($files | Where-Object { $_ -like '*.xml' -or $_ -like '*.Civ5Pkg' })
$sql   = @($files | Where-Object { $_ -like '*.sql' })

Write-Output "STEP: files collected ($($files.Count))" 
Write-Output "=== Lua 5.1 syntax ($($lua.Count) files) ==="
if ($lua.Count -gt 0) {
    . (Join-Path $PSScriptRoot 'common_paths.ps1')
$luaDll = $Civ5LuaDll
    if ([IntPtr]::Size -ne 4) {
        Write-Output 'SKIP Lua syntax: run this validator with 32-bit PowerShell (SysWOW64).'
    } elseif (-not (Test-Path -LiteralPath $luaDll)) {
        Write-Output "SKIP Lua syntax: game Lua DLL not found at $luaDll"
    } else {
        $global:LuaCheckFailed = $false
        . (Join-Path $PSScriptRoot 'check_lua.ps1') -Files ($lua -join ',') -NoExit -LuaDll $luaDll
        if ($global:LuaCheckFailed) { $failed++ }
    }
}

Write-Output 'STEP: lua done'
Write-Output "=== XML well-formedness ($($xml.Count) files) ==="
foreach ($f in $xml) {
    try {
        try {
            [xml]([System.IO.File]::ReadAllText($f, [System.Text.Encoding]::UTF8)) | Out-Null
        } catch {
            # Some Tournament Mod XML files declare utf-8 but are encoded in CP1251.
            $bytes = [System.IO.File]::ReadAllBytes($f)
            $cp1251Text = [System.Text.Encoding]::GetEncoding(1251).GetString($bytes)
            $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
            $ms = New-Object System.IO.MemoryStream(, $utf8NoBom.GetBytes($cp1251Text))
            $doc = New-Object System.Xml.XmlDocument
            $doc.Load($ms)
            $ms.Dispose()
        }
        Write-Output "OK $f"
    } catch {
        Write-Output "FAIL $f : $($_.Exception.Message)"
        $failed++
    }
}

Write-Output 'STEP: xml done'
Write-Output "=== SQL validation ($($sql.Count) files) ==="
$global:SqlCheckFailed = $false
if ($sql.Count -gt 0) {
    . (Join-Path $PSScriptRoot 'validate_sql.ps1') -RepoRoot $RepoRoot -NoExit
    if ($global:SqlCheckFailed) { $failed++ }
}

if ($failed -gt 0) {
    Write-Output "VALIDATION FAILED ($failed group(s))"
    exit 1
}
Write-Output 'VALIDATION PASSED'
