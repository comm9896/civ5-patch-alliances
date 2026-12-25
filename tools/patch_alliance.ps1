# Mechanism 1 installer/patcher: AlliancePack DLC for Tournament Mod.
# - Verifies installed Tournament Mod version and DLL hash against the pack's base.
# - Checks upstream GitHub (releases + git tags) for newer Tournament Mod versions.
# - Refuses to blindly apply an outdated pack onto a newer Tournament Mod (version lock).
# - Disables every other CvGameCore_Expansion2.dll so only one gameplay DLL is active.
# - Supports -Restore to remove the pack and re-enable the original DLL.
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$PackSource = (Join-Path $RepoRoot 'release\AlliancePack'),
    [string]$DlcRoot = '',
    [switch]$Force,
    [switch]$Restore,
    [switch]$CheckOnly,
    [switch]$NoGitCheck,
    [string]$ManifestPath = ''
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common_paths.ps1')
if (-not $DlcRoot) { $DlcRoot = $Civ5DlcRoot }
if (-not $ManifestPath) { $ManifestPath = Join-Path $RepoRoot 'release\manifest.json' }
$PackDir = Join-Path $DlcRoot 'AlliancePack'
$BackupFile = Join-Path $Civ5Temp 'AlliancePack_disabled_dlls.json'
$Expansion2DllBackup = Join-Path $Civ5Temp 'AlliancePack_Expansion2_original.dll'

function Get-Sha256([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

function Get-TournamentModInfo {
    $dirs = @(Get-ChildItem -LiteralPath $DlcRoot -Directory -ErrorAction SilentlyContinue |
              Where-Object { $_.Name -like 'Tournament Mod V*' } | Sort-Object Name -Descending)
    if ($dirs.Count -eq 0) { return $null }
    $dir = $dirs[0]
    $verFile = Join-Path $dir.FullName 'PATCH_VERSION.txt'
    $version = if (Test-Path -LiteralPath $verFile) {
        (Get-Content -LiteralPath $verFile -TotalCount 1).Trim()
    } elseif ($dir.Name -match 'Tournament Mod V?([0-9]+(?:\.[0-9]+)*[a-z]?)') {
        $Matches[1]
    } else { 'unknown' }
    $dll = Join-Path $dir.FullName 'CvGameCore_Expansion2.dll'
    if (-not (Test-Path -LiteralPath $dll) -and (Test-Path -LiteralPath "$dll.disabled")) { $dll = "$dll.disabled" }
    $hash = if (Test-Path -LiteralPath $dll) { Get-Sha256 $dll } else { '' }
    return [pscustomobject]@{ Dir = $dir.FullName; Version = $version; Dll = $dll; DllSha256 = $hash }
}

function Sort-VersionLike([string[]]$Values) {
    return @($Values | Sort-Object -Unique -Descending -Property @{
        Expression = {
            $v = $_ -replace '^v',''
            $parts = @()
            foreach ($seg in ($v -split '(?<=[0-9])(?=[a-z])|[\.]')) {
                if ($seg -match '^([0-9]+)([a-z]?)$') {
                    $parts += ('{0:D4}{1}' -f [int]$Matches[1], $Matches[2])
                } else { $parts += $seg }
            }
            ($parts -join '.')
        }
    })
}

function Get-UpstreamVersions([string]$Manifest) {
    $releases = @()
    $tags = @()
    if ($Manifest -and (Test-Path -LiteralPath $Manifest)) {
        $m = Get-Content -LiteralPath $Manifest -Raw | ConvertFrom-Json
        $api = $m.upstream.api_releases
        $git = $m.upstream.git
        try {
            $resp = Invoke-RestMethod -Uri $api -Headers @{ 'User-Agent' = 'AlliancePackPatcher' } -TimeoutSec 15
            $releases = @($resp | ForEach-Object { $_.tag_name })
        } catch { Write-Output "  [git] releases check skipped: $($_.Exception.Message)" }
        try {
            $out = & git ls-remote --tags --refs $git 2>$null
            $tags = @($out | ForEach-Object { ($_ -split 'refs/tags/')[-1] })
        } catch { Write-Output "  [git] tag check skipped: $($_.Exception.Message)" }
    }
    return [pscustomobject]@{ Releases = $releases; Tags = $tags }
}

function Get-PackVersion([string]$Dir) {
    $vf = Join-Path $Dir 'version.txt'
    if (-not (Test-Path -LiteralPath $vf)) { return $null }
    $data = @{}
    foreach ($line in (Get-Content -LiteralPath $vf)) {
        if ($line -match '^([A-Za-z0-9_]+)=(.*)$') { $data[$Matches[1]] = $Matches[2] }
    }
    return [pscustomobject]$data
}

function Disable-OtherDlls {
    $map = @{}
    if (Test-Path -LiteralPath $BackupFile) {
        try { $map = Get-Content -LiteralPath $BackupFile -Raw | ConvertFrom-Json -AsHashtable } catch { $map = @{} }
    }
    foreach ($d in (Get-ChildItem -LiteralPath $DlcRoot -Directory -ErrorAction SilentlyContinue)) {
        if ($d.Name -eq 'AlliancePack' -or $d.Name -like 'Expansion*' -or $d.Name -like 'DLC_*') { continue }
        $dll = Join-Path $d.FullName 'CvGameCore_Expansion2.dll'
        if (Test-Path -LiteralPath $dll) {
            $disabled = "$dll.disabled"
            if (Test-Path -LiteralPath $disabled) { Remove-Item -LiteralPath $disabled -Force }
            Move-Item -LiteralPath $dll -Destination $disabled -Force
            $map[$disabled] = $dll
            Write-Output "  Disabled DLL: $($d.Name)\CvGameCore_Expansion2.dll"
        }
    }
    $map | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $BackupFile -Encoding UTF8
}

function Enable-DisabledDlls {
    if (-not (Test-Path -LiteralPath $BackupFile)) { return }
    $map = Get-Content -LiteralPath $BackupFile -Raw | ConvertFrom-Json
    foreach ($prop in $map.PSObject.Properties) {
        if (Test-Path -LiteralPath $prop.Name) {
            Move-Item -LiteralPath $prop.Name -Destination $prop.Value -Force
            Write-Output "  Restored DLL: $($prop.Value)"
        }
    }
    Remove-Item -LiteralPath $BackupFile -Force
}

if ($Restore) {
    Write-Output '=== AlliancePack: RESTORE ==='
    if (Test-Path -LiteralPath $PackDir) { Remove-Item -LiteralPath $PackDir -Recurse -Force; Write-Output "Removed $PackDir" }
    Enable-DisabledDlls
    # Restore the original Brave New World DLL that we replaced in Expansion2.
    $e2Dll = Join-Path $DlcRoot 'Expansion2\CvGameCore_Expansion2.dll'
    if (Test-Path -LiteralPath $Expansion2DllBackup) {
        Copy-Item -LiteralPath $Expansion2DllBackup -Destination $e2Dll -Force
        Remove-Item -LiteralPath $Expansion2DllBackup -Force
        Write-Output "  Restored original DLL: $e2Dll"
    }
    exit 0
}

if (-not (Test-Path -LiteralPath $PackSource)) { throw "Pack source not found: $PackSource" }
$tm = Get-TournamentModInfo
$packVer = Get-PackVersion $PackSource
$installedVer = Get-PackVersion $PackDir

Write-Output '=== AlliancePack: CHECK ==='
Write-Output "  Installed Tournament Mod: $($tm.Version) (DLL $($tm.DllSha256.Substring(0,[Math]::Min(12,$tm.DllSha256.Length))))"
if ($packVer) { Write-Output "  Pack base version:        $($packVer.BaseVersion)" }

if (-not $NoGitCheck) {
    Write-Output '=== Upstream git check ==='
    $up = Get-UpstreamVersions $ManifestPath
    $all = @(Sort-VersionLike (@($up.Releases) + @($up.Tags)))
    if ($all.Count -gt 0) {
        Write-Output "  Latest upstream tags/release: $($all[0..([Math]::Min(4,$all.Count-1))] -join ', ')"
        if ($tm -and $tm.Version -ne 'unknown' -and $up.Releases -contains $tm.Version) {
            Write-Output "  Installed version $($tm.Version) is present upstream; a newer release is: $($up.Releases[0])."
        }
    } else {
        Write-Output '  No upstream version data received (offline).'
    }
}

function Download-MatchingPack([string]$Version, [string]$Manifest) {
    if (-not $Manifest -or -not (Test-Path -LiteralPath $Manifest)) { return $false }
    $m = Get-Content -LiteralPath $Manifest -Raw | ConvertFrom-Json
    $entry = @($m.supported) | Where-Object { $_.tournament_version -eq $Version -and $_.asset_url } | Select-Object -First 1
    if (-not $entry) { return $false }
    $tmpZip = Join-Path $env:TEMP "AlliancePack_$Version.zip"
    Write-Output "  Downloading matching AlliancePack $($entry.alliancepack_version)..."
    Invoke-WebRequest -Uri $entry.asset_url -OutFile $tmpZip -TimeoutSec 120
    if ($entry.sha256 -and (Get-Sha256 $tmpZip) -ne $entry.sha256) { throw 'Downloaded AlliancePack SHA256 mismatch' }
    $tmpDir = Join-Path $env:TEMP "AlliancePack_$Version"
    if (Test-Path -LiteralPath $tmpDir) { Remove-Item -LiteralPath $tmpDir -Recurse -Force }
    Expand-Archive -LiteralPath $tmpZip -DestinationPath $tmpDir -Force
    # Full release layout: release\AlliancePack\; legacy layout: AlliancePack\ or zip root.
    $candidates = @(
        (Join-Path $tmpDir 'release\AlliancePack'),
        (Join-Path $tmpDir 'AlliancePack'),
        $tmpDir
    )
    $packDirName = $candidates | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'AlliancePack.Civ5Pkg') } | Select-Object -First 1
    if (-not $packDirName) { throw 'Downloaded AlliancePack archive has no AlliancePack.Civ5Pkg' }
    New-Item -ItemType Directory -Path $PackSource -Force | Out-Null
    Copy-Item -Path (Join-Path $packDirName '*') -Destination $PackSource -Recurse -Force -ErrorAction Stop
    Write-Output '  Matching AlliancePack downloaded and verified.'
    return $true
}

if ($tm -and $packVer -and $packVer.BaseVersion -and $tm.Version -ne $packVer.BaseVersion) {
    $msg = "VERSION LOCK: Tournament Mod $($tm.Version) != pack base $($packVer.BaseVersion)."
    $downloaded = $false
    if (-not $Force) {
        $downloaded = Download-MatchingPack $tm.Version $ManifestPath
    }
    if (-not $downloaded -and -not $Force) {
        Write-Output "  $msg"
        Write-Output '  Using an outdated AlliancePack with a newer Tournament Mod can cause DLL/DB/UI desync.'
        Write-Output '  Download the matching AlliancePack release or run with -Force at your own risk.'
        exit 2
    }
    if (-not $downloaded) { Write-Output "  WARNING: $msg  Proceeding due to -Force." }
    $packVer = Get-PackVersion $PackSource
}

# AlliancePack overrides Tournament Mod UI with Priority=999. It must not ship
# legacy FrontEnd/LegalScreen/JoiningRoom/StagingRoom files: doing so would
# override the UI generated by ui_check.bat and show a blank LegalScreen popup.
$LegacyUIFiles = @('FrontEnd.lua', 'LegalScreen.lua', 'LegalScreen.xml', 'JoiningRoom.lua', 'StagingRoom.lua')
$LegacyFound = @($LegacyUIFiles | Where-Object { Test-Path -LiteralPath (Join-Path $PackSource "UI\$_") })
if ($LegacyFound.Count -gt 0) {
    throw "AlliancePack package contains legacy UI files that override Tournament Mod: $($LegacyFound -join ', ')"
}
if ($tm) {
    $tmFrontEnd = Join-Path $tm.Dir 'UI\FrontEnd.lua'
    if (-not (Test-Path -LiteralPath $tmFrontEnd)) {
        throw "Tournament Mod UI is not initialized. Run ui_check.bat in $($tm.Dir) before installing AlliancePack."
    }
    $tmFrontEndText = Get-Content -LiteralPath $tmFrontEnd -Raw
    if ($tmFrontEndText -match '(?m)^\s*UIManager:QueuePopup\(\s*Controls\.LegalScreen') {
        throw "Tournament Mod FrontEnd.lua still queues LegalScreen. Run ui_check.bat in $($tm.Dir) before installing AlliancePack."
    }
}

if ($CheckOnly) { Write-Output '=== CheckOnly: no changes made ==='; exit 0 }

Write-Output '=== AlliancePack: INSTALL ==='
New-Item -ItemType Directory -Path $PackDir -Force | Out-Null
Copy-Item -Path (Join-Path $PackSource '*') -Destination $PackDir -Recurse -Force -ErrorAction Stop
$dllDest = Join-Path $PackDir 'CvGameCore_Expansion2.dll'
if (-not (Test-Path -LiteralPath $dllDest)) {
    $artifact = Join-Path $RepoRoot 'artifacts\CvGameCore_Expansion2.dll'
    if (Test-Path -LiteralPath $artifact) {
        try { Copy-Item -LiteralPath $artifact -Destination $dllDest -Force -ErrorAction Stop }
        catch { throw "Cannot copy DLL (game may be running): $($_.Exception.Message)" }
    }
    else { Write-Output '  WARNING: CvGameCore_Expansion2.dll not found in pack or artifacts folder.' }
}
Disable-OtherDlls

# Civ V loads CvGameCore_Expansion2.dll from Assets\DLC\Expansion2 by path,
# ignoring Civ5Pkg Priority on custom DLCs (also with Steam emulators).
# Replace that DLL with the AlliancePack DLL so the game gets all Tournament
# Mod + alliance Lua methods; keep a backup for -Restore.
$e2Dll = Join-Path $DlcRoot 'Expansion2\CvGameCore_Expansion2.dll'
if (Test-Path -LiteralPath $dllDest) {
    if (-not (Test-Path -LiteralPath $Expansion2DllBackup)) {
        if (Test-Path -LiteralPath $e2Dll) { Copy-Item -LiteralPath $e2Dll -Destination $Expansion2DllBackup -Force }
    }
    Copy-Item -LiteralPath $dllDest -Destination $e2Dll -Force -ErrorAction Stop
    Write-Output "  Installed active gameplay DLL into Expansion2: $((Get-Sha256 $e2Dll).Substring(0,12))"
}

$hashes = @{}
Get-ChildItem -LiteralPath $PackDir -Recurse -File | Where-Object { $_.Name -ne 'version.txt' } | ForEach-Object {
    $hashes[$_.FullName.Substring($PackDir.Length + 1)] = Get-Sha256 $_.FullName
}
$lines = @(
    "PackVersion=$($packVer.PackVersion)",
    "BaseVersion=$($packVer.BaseVersion)",
    "BaseDllSha256=$($tm.DllSha256)",
    "InstalledUtc=$( [DateTime]::UtcNow.ToString('o') )",
    '--- HASHES ---'
)
$hashes.GetEnumerator() | Sort-Object Name | ForEach-Object { $lines += "$($_.Key)=$($_.Value)" }
$lines | Set-Content -LiteralPath (Join-Path $PackDir 'version.txt') -Encoding UTF8

Write-Output '=== Validation ==='
$valArgs = @()
if (Test-Path -LiteralPath (Join-Path $RepoRoot '.git')) { $valArgs += '-ChangedOnly' }
$ps32 = Join-Path $env:WINDIR 'SysWOW64\WindowsPowerShell\v1.0\powershell.exe'
if (Test-Path -LiteralPath $ps32) {
    & $ps32 -NoProfile -ExecutionPolicy Bypass -File (Join-Path $RepoRoot 'tools\validate.ps1') -RepoRoot $RepoRoot @valArgs
} else {
    & (Join-Path $RepoRoot 'tools\validate.ps1') -RepoRoot $RepoRoot @valArgs
}
if ($LASTEXITCODE -ne 0) { throw 'Validation failed after install' }

Write-Output "Installed AlliancePack into $PackDir"
Write-Output 'Restart Civilization V to load the DLL.'
