# Builds a self-contained full release archive for AlliancePack (Mechanism 1).
# Contains DLC (with DLL), installer scripts, README and manifest - no git/CI needed by user.
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$Version = '12.3a',
    [string]$OutDir = (Join-Path $RepoRoot 'artifacts')
)

$ErrorActionPreference = 'Stop'
$packSource = Join-Path $RepoRoot 'release\AlliancePack'
$dll = Join-Path $OutDir 'CvGameCore_Expansion2.dll'
$staging = Join-Path $OutDir ("AlliancePack_$Version" + '_Full')
$zip = Join-Path $OutDir ("AlliancePack_$Version" + '_Full.zip')
$assetName = Split-Path -Leaf $zip

if (-not (Test-Path -LiteralPath $dll)) { throw "DLL artifact not found: $dll" }
if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Recurse -Force }
New-Item -ItemType Directory -Path $staging -Force | Out-Null

# DLC folder with bundled DLL (no .orig leftovers)
$dlcDest = Join-Path $staging 'release\AlliancePack'
Copy-Item -LiteralPath $packSource -Destination $dlcDest -Recurse -Force
Get-ChildItem -LiteralPath $dlcDest -Recurse -File -Filter '*.orig' | Remove-Item -Force
Copy-Item -LiteralPath $dll -Destination (Join-Path $dlcDest 'CvGameCore_Expansion2.dll') -Force

# Manifest and user tools only
New-Item -ItemType Directory -Path (Join-Path $staging 'release') -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $RepoRoot 'release\manifest.json') -Destination (Join-Path $staging 'release\manifest.json') -Force
New-Item -ItemType Directory -Path (Join-Path $staging 'tools') -Force | Out-Null
foreach ($tool in @('patch_alliance.ps1','common_paths.ps1','validate.ps1','check_lua.ps1','validate_sql.ps1','Update_AlliancePack.bat')) {
    Copy-Item -LiteralPath (Join-Path $RepoRoot "tools\$tool") -Destination (Join-Path $staging "tools\$tool") -Force
}
Copy-Item -LiteralPath (Join-Path $RepoRoot 'README.md') -Destination (Join-Path $staging 'README.md') -Force
Copy-Item -LiteralPath (Join-Path $RepoRoot 'Install_AlliancePack.bat') -Destination (Join-Path $staging 'Install_AlliancePack.bat') -Force

# Windows PowerShell 5.1 reads UTF-8 without BOM as ANSI; normalize staged .ps1 to UTF-8 BOM.
$utf8Bom = [System.Text.UTF8Encoding]::new($true)
Get-ChildItem -LiteralPath $staging -Recurse -File -Filter '*.ps1' | ForEach-Object {
    $text = [System.IO.File]::ReadAllText($_.FullName, [System.Text.UTF8Encoding]::new($false))
    [System.IO.File]::WriteAllText($_.FullName, $text, $utf8Bom)
}

# ASCII-only entry names (PowerShell 5.1 Compress-Archive mangles non-ASCII names)
Get-ChildItem -LiteralPath $staging -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring($staging.Length + 1)
    if ($rel -match '[^\x20-\x7E]') { throw "Non-ASCII filename in release archive: $rel" }
}
# Hashes for bundled DLC files
$hashes = @{}
Get-ChildItem -LiteralPath $dlcDest -Recurse -File | Where-Object { $_.Name -ne 'version.txt' } | ForEach-Object {
    $rel = $_.FullName.Substring($dlcDest.Length + 1)
    $hashes[$rel.Replace('\', '/')] = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
}
$lines = @(
    "PackVersion=$Version",
    "BaseVersion=$Version",
    "BaseDllSha256=$((Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash)",
    "BuiltUtc=$([DateTime]::UtcNow.ToString('o'))",
    '--- HASHES ---'
)
$hashes.GetEnumerator() | Sort-Object Name | ForEach-Object { $lines += "$($_.Key)=$($_.Value)" }
[System.IO.File]::WriteAllText((Join-Path $dlcDest 'version.txt'), (($lines -join "`r`n") + "`r`n"), $utf8Bom)

if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $zip -CompressionLevel Optimal
$zipHash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
Write-Output "Release: $zip"
Write-Output "Size: $((Get-Item -LiteralPath $zip).Length)"
Write-Output "SHA256: $zipHash"

$m = Get-Content -LiteralPath (Join-Path $RepoRoot 'release\manifest.json') -Raw | ConvertFrom-Json
foreach ($e in $m.supported) {
    if ($e.tournament_version -eq $Version) {
        $e.sha256 = $zipHash
        $e.asset_url = "https://github.com/comm9896/civ5-patch-alliances/releases/download/alliancepack-12.3a/$assetName"
    }
}
[System.IO.File]::WriteAllText((Join-Path $RepoRoot 'release\manifest.json'), (($m | ConvertTo-Json -Depth 5) + "`n"), [System.Text.UTF8Encoding]::new($false))
