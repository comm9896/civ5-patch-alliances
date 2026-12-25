# Resolves Civ V paths without hardcoded absolute locations.
# Dot-source from any script in tools/:  . (Join-Path $PSScriptRoot 'common_paths.ps1')
param([string]$StartDir = $PSScriptRoot)

function Find-Civ5GameRoot([string]$Hint) {
    # 1. Explicit environment override
    if ($env:CIV5_DIR -and (Test-Path -LiteralPath (Join-Path $env:CIV5_DIR 'Assets\DLC'))) {
        return (Resolve-Path -LiteralPath $env:CIV5_DIR).Path
    }
    # 2. Steam registry entries (Civ V base / BNW)
    foreach ($app in @('8930', '235580')) {
        foreach ($view in @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
                            'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')) {
            $key = Join-Path $view "Steam App $app"
            if (Test-Path -LiteralPath $key) {
                $loc = (Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue).InstallLocation
                if ($loc -and (Test-Path -LiteralPath (Join-Path $loc 'Assets\DLC'))) { return $loc }
            }
        }
    }
    # 3. Walk up from script location / hint
    $dir = if ($Hint) { $Hint } else { $PSScriptRoot }
    for ($i = 0; $i -lt 10 -and $dir; $i++) {
        if (Test-Path -LiteralPath (Join-Path $dir 'Assets\DLC')) { return $dir }
        $dir = Split-Path -Path $dir -Parent
    }
    # 4. Common Steam library relative to Program Files (x86)
    $pf = ${env:ProgramFiles(x86)}
    if ($pf) {
        $guess = Join-Path $pf 'Steam\steamapps\common\Sid Meier''s Civilization V'
        if (Test-Path -LiteralPath (Join-Path $guess 'Assets\DLC')) { return $guess }
    }
    return $null
}

$Civ5GameRoot = Find-Civ5GameRoot $StartDir
if (-not $Civ5GameRoot) { throw 'Civilization V installation not found (set $env:CIV5_DIR).' }
$Civ5DlcRoot = Join-Path $Civ5GameRoot 'Assets\DLC'
$Civ5LuaDll = Join-Path $Civ5GameRoot 'lua51_Win32.dll'
$Civ5Temp = Join-Path $env:TEMP 'AlliancePack'
if (-not (Test-Path -LiteralPath $Civ5Temp)) { New-Item -ItemType Directory -Path $Civ5Temp -Force | Out-Null }
