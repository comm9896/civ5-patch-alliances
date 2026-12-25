# One-time local installation of the legacy VS2008 (v90) + Windows SDK 7.1 toolchain.
# Downloads ISOs into a local cache dir (never into the repository).
param(
    [string]$CacheDir = (Join-Path $env:LOCALAPPDATA 'AllianceBuildCache'),
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Output 'Administrator rights are required to install VS2008 / Windows SDK 7.1.'
    $argsLine = '-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '"'
    if ($Force) { $argsLine += ' -Force' }
    if ($CacheDir) { $argsLine += (' -CacheDir "' + $CacheDir + '"') }
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argsLine -Wait
    $cl = 'C:\Program Files (x86)\Microsoft Visual Studio 9.0\VC\bin\cl.exe'
    if (Test-Path -LiteralPath $cl) { Write-Output 'LOCAL TOOLCHAIN READY.'; exit 0 }
    throw 'Elevated installation did not complete.'
}

$urls = @{
    'vs2008.iso' = 'https://archive.org/download/vs-2008-express-w-sp-1/VS2008-Express-w-SP1.ISO'
    'net4.iso'   = 'https://archive.org/download/microsoftnet.framework4.0/Microsoft%20Net.Framework%204.0.iso'
    'sdk7_1.iso' = 'https://archive.org/download/microsoft-windows-sdk-for-windows-7-and-.net-framework-4/GRMSDKX_EN_DVD.iso'
    'KB2519277.exe' = 'https://download.microsoft.com/download/7/5/0/75040801-126c-4591-bce4-4cd1fd1499aa/VC-Compiler-KB2519277.exe'
}

New-Item -ItemType Directory -Path $CacheDir -Force | Out-Null
$sevenZip = @(Get-Command 7z.exe -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source)
if (-not $sevenZip -and (Test-Path -LiteralPath 'C:\Program Files\7-Zip\7z.exe')) { $sevenZip = 'C:\Program Files\7-Zip\7z.exe' }
if (-not $sevenZip) {
    Write-Output '7-Zip not found; installing via chocolatey...'
    choco install 7zip.install -y | Out-Null
    $sevenZip = 'C:\Program Files\7-Zip\7z.exe'
}
if (-not (Test-Path -LiteralPath $sevenZip)) { throw '7-Zip is required to extract the ISO images.' }

function Get-CachedFile([string]$Name, [string]$Url) {
    $path = Join-Path $CacheDir $Name
    if (-not (Test-Path -LiteralPath $path) -or $Force) {
        Write-Output "Downloading $Name ..."
        Invoke-WebRequest -Uri $Url -OutFile $path
    }
    return $path
}

$vsIso = Get-CachedFile 'vs2008.iso' $urls['vs2008.iso']
$netIso = Get-CachedFile 'net4.iso' $urls['net4.iso']
$sdkIso = Get-CachedFile 'sdk7_1.iso' $urls['sdk7_1.iso']
$kb = Get-CachedFile 'KB2519277.exe' $urls['KB2519277.exe']

function Expand-Iso([string]$Iso, [string]$OutDir) {
    if ((Test-Path -LiteralPath $OutDir) -and ((Get-ChildItem -LiteralPath $OutDir -Recurse -File -ErrorAction SilentlyContinue | Measure-Object).Count -gt 10)) {
        return $OutDir
    }
    New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
    Write-Output "Extracting $(Split-Path $Iso -Leaf) ..."
    & $sevenZip x -y "-o$OutDir" "$Iso" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Failed to extract $Iso" }
    return $OutDir
}

$vsDir = Expand-Iso $vsIso (Join-Path $CacheDir 'extracted\vs2008')
$netDir = Expand-Iso $netIso (Join-Path $CacheDir 'extracted\net4')
$sdkDir = Expand-Iso $sdkIso (Join-Path $CacheDir 'extracted\sdk7_1')

function Find-Setup([string]$Dir, [string]$Pattern) {
    $hit = Get-ChildItem -LiteralPath $Dir -Recurse -File -Filter $Pattern -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $hit) { throw "Setup file '$Pattern' not found in $Dir" }
    return $hit.FullName
}

$vsSetup = Find-Setup $vsDir 'setup.exe'
$netSetup = Find-Setup $netDir 'dotNetFx40_Full_x86_x64.exe'
$sdkSetup = Find-Setup $sdkDir 'setup.exe'

Write-Output 'Installing Visual Studio 2008 Express SP1 (silent, may take several minutes)...'
Start-Process -FilePath $vsSetup -ArgumentList '/q' -Wait
Write-Output 'Installing .NET Framework 4.0 (silent)...'
Start-Process -FilePath $netSetup -ArgumentList '/q' -Wait
Write-Output 'Installing Windows SDK 7.1 (silent, may take several minutes)...'
Start-Process -FilePath $sdkSetup -ArgumentList '/q' -Wait
Write-Output 'Installing VC++ 2010 SP1 compiler update for SDK 7.1...'
Start-Process -FilePath $kb -ArgumentList '/q' -Wait

Set-ItemProperty -Path 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Microsoft SDKs\Windows' -Name 'CurrentInstallFolder' -Value 'C:\Program Files\Microsoft SDKs\Windows\v7.1\'

$cl = 'C:\Program Files (x86)\Microsoft Visual Studio 9.0\VC\bin\cl.exe'
$msbuild = 'C:\Windows\Microsoft.NET\Framework\v4.0.30319\MSBuild.exe'
if (-not (Test-Path -LiteralPath $cl) -or -not (Test-Path -LiteralPath $msbuild)) {
    throw 'Local v90 toolchain installation did not complete. Run this script as Administrator.'
}
Write-Output 'LOCAL TOOLCHAIN READY (v90 + SDK 7.1 + MSBuild 4.0).'
