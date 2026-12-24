# Installs the alliance MVP into the existing Tournament Mod DLC folder.
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$DllPath = (Join-Path $RepoRoot 'artifacts\CvGameCore_Expansion2.dll'),
    [string]$ModDir = "C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization V\Assets\DLC\Tournament Mod V12.2a",
    [switch]$SkipDll
)

if (-not $SkipDll -and -not (Test-Path -LiteralPath $DllPath)) { throw "DLL not found: $DllPath (download CI artifact first)" }
if (-not (Test-Path -LiteralPath $ModDir)) { throw "Mod folder not found: $ModDir" }

if (-not $SkipDll) { Copy-Item -LiteralPath $DllPath -Destination (Join-Path $ModDir 'CvGameCore_Expansion2.dll') -Force }
foreach ($rel in @('UI\AllianceStrings.lua','UI\CityBannerManager.lua','UI\CityBannerManager.xml','UI\CityView.lua','UI\DiploList.lua','UI\DiploList.xml','UI\SimpleDiploTrade.lua','UI\SimpleDiploTrade.xml','UI\TradeLogic.lua','UI\EUI_core_library.lua','UI\VictoryProgress.lua')) {
    Copy-Item -LiteralPath (Join-Path $RepoRoot $rel) -Destination (Join-Path $ModDir $rel) -Force
}
foreach ($loc in @('en_US', 'RU_RU')) {
    $dest = Join-Path $ModDir "Gameplay\XML\Text\$loc"
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $RepoRoot "Gameplay\XML\Text\$loc\CIV5GameTextInfos_Alliances.xml") `
              -Destination (Join-Path $dest 'CIV5GameTextInfos_Alliances.xml') -Force
}
Copy-Item -LiteralPath (Join-Path $RepoRoot 'MPModsPack.Civ5Pkg') -Destination $ModDir -Force

Write-Output "Installed alliance MVP into $ModDir"
