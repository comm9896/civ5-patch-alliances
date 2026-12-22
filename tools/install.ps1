# Installs the alliance MVP into the existing Tournament Mod DLC folder.
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$DllPath = (Join-Path $RepoRoot 'artifacts\CvGameCore_Expansion2.dll'),
    [string]$ModDir = "C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization V\Assets\DLC\Tournament Mod V12.2a"
)

if (-not (Test-Path -LiteralPath $DllPath)) { throw "DLL not found: $DllPath (download CI artifact first)" }
if (-not (Test-Path -LiteralPath $ModDir)) { throw "Mod folder not found: $ModDir" }

Copy-Item -LiteralPath $DllPath -Destination (Join-Path $ModDir 'CvGameCore_Expansion2.dll') -Force
foreach ($rel in @('UI\DiploList.lua','UI\TradeLogic.lua','UI\EUI_core_library.lua')) {
    Copy-Item -LiteralPath (Join-Path $RepoRoot $rel) -Destination (Join-Path $ModDir $rel) -Force
}
New-Item -ItemType Directory -Path (Join-Path $ModDir 'Gameplay\XML\Text') -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $RepoRoot 'Gameplay\XML\Text\CIV5GameTextInfos_Alliances.xml') `
          -Destination (Join-Path $ModDir 'Gameplay\XML\Text\CIV5GameTextInfos_Alliances.xml') -Force
Copy-Item -LiteralPath (Join-Path $RepoRoot 'MPModsPack.Civ5Pkg') -Destination $ModDir -Force

Write-Output "Installed alliance MVP into $ModDir"
