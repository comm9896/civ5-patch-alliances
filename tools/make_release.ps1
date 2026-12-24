# Builds a clean AlliancePack_<version>.zip release from CI DLL artifact.
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$Version = '12.3a',
    [string]$OutDir = (Join-Path $RepoRoot 'artifacts')
)

$ErrorActionPreference = 'Stop'
$packSource = Join-Path $RepoRoot 'release\AlliancePack'
$dll = Join-Path $OutDir 'CvGameCore_Expansion2.dll'
$staging = Join-Path $OutDir "AlliancePack_$Version"
$zip = Join-Path $OutDir "AlliancePack_$Version.zip"

if (-not (Test-Path -LiteralPath $dll)) { throw "DLL artifact not found: $dll" }
if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Recurse -Force }
New-Item -ItemType Directory -Path $staging -Force | Out-Null

Copy-Item -LiteralPath (Join-Path $packSource 'AlliancePack.Civ5Pkg') -Destination $staging -Force
Copy-Item -LiteralPath (Join-Path $packSource 'UI') -Destination $staging -Recurse -Force
Copy-Item -LiteralPath (Join-Path $packSource 'Gameplay') -Destination $staging -Recurse -Force
Copy-Item -LiteralPath $dll -Destination (Join-Path $staging 'CvGameCore_Expansion2.dll') -Force

$hashes = @{}
Get-ChildItem -LiteralPath $staging -Recurse -File | Where-Object { $_.Name -ne 'version.txt' } | ForEach-Object {
    $rel = $_.FullName.Substring($staging.Length + 1)
    $hashes[$rel] = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
}
$lines = @(
    "PackVersion=$Version",
    "BaseVersion=$Version",
    "BuiltUtc=$([DateTime]::UtcNow.ToString('o'))",
    '--- HASHES ---'
)
$hashes.GetEnumerator() | Sort-Object Name | ForEach-Object { $lines += "$($_.Key)=$($_.Value)" }
$lines | Set-Content -LiteralPath (Join-Path $staging 'version.txt') -Encoding UTF8

if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $zip -CompressionLevel Optimal
$zipHash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
Write-Output "Release: $zip"
Write-Output "Size: $((Get-Item -LiteralPath $zip).Length)"
Write-Output "SHA256: $zipHash"

# Update manifest with asset hash
$manifestPath = Join-Path $RepoRoot 'release\manifest.json'
$m = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
foreach ($e in $m.supported) {
    if ($e.tournament_version -eq $Version) { $e.sha256 = $zipHash }
}
$m | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
