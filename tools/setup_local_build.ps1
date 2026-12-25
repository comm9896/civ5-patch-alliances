# One-time local installation of the legacy VS2008 (v90) + Windows SDK 7.1 toolchain.
# Downloads ISOs into a local cache dir (never into the repository) using curl.exe.
param(
    [string]$CacheDir = (Join-Path $env:LOCALAPPDATA 'AllianceBuildCache'),
    [switch]$Force,
    [switch]$SkipDownload,
    [switch]$UseArchive
)

$ErrorActionPreference = 'Stop'
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

$cacheBase = 'https://github.com/comm9896/civ5-patch-alliances/releases/download/toolchain-cache'
if ($UseArchive) {
    $urls = @{
        'vs2008.iso'    = 'https://archive.org/download/vs-2008-express-w-sp-1/VS2008-Express-w-SP1.ISO'
        'net4.iso'      = 'https://archive.org/download/microsoftnet.framework4.0/Microsoft%20Net.Framework%204.0.iso'
        'sdk7_1.iso'    = 'https://archive.org/download/microsoft-windows-sdk-for-windows-7-and-.net-framework-4/GRMSDKX_EN_DVD.iso'
        'KB2519277.exe' = 'https://download.microsoft.com/download/7/5/0/75040801-126c-4591-bce4-4cd1fd1499aa/VC-Compiler-KB2519277.exe'
    }
} else {
    $urls = @{
        'vs2008.iso'    = "$cacheBase/vs2008.iso"
        'net4.iso'      = "$cacheBase/net4.iso"
        'sdk7_1.iso'    = "$cacheBase/sdk7_1.iso"
        'KB2519277.exe' = "$cacheBase/KB2519277.exe"
    }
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

$curl = Join-Path $env:WINDIR 'System32\curl.exe'
if (-not (Test-Path -LiteralPath $curl)) { throw 'curl.exe is required for downloads.' }

function Get-CachedFile([string]$Name, [string]$Url) {
    $path = Join-Path $CacheDir $Name
    if ((-not (Test-Path -LiteralPath $path)) -or ((Get-Item -LiteralPath $path).Length -lt 10000) -or $Force) {
        Write-Output "Downloading $Name ..."
        & $curl -L --fail --retry 3 --silent --show-error -o "$path" "$Url"
        if ($LASTEXITCODE -ne 0) { throw "Failed to download $Url" }
        Write-Output "  $([math]::Round((Get-Item -LiteralPath $path).Length / 1MB, 1)) MB"
    }
    return $path
}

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

function Find-Setup([string]$Dir, [string]$Pattern) {
    $hit = Get-ChildItem -LiteralPath $Dir -Recurse -File -Filter $Pattern -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $hit) { throw "Setup file '$Pattern' not found in $Dir" }
    return $hit.FullName
}

function Get-ExpectedSize([string]$Url) {
    $hdr = & $curl -sIL --max-time 30 "$Url"
    $len = ($hdr | Select-String -Pattern '^content-length:\s*(\d+)' | Select-Object -Last 1)
    if ($len -and $len.Matches[0].Groups[1].Value) { return [long]$len.Matches[0].Groups[1].Value }
    return 0
}

function Download-Resumable([string]$Name, [string]$Url, [string]$Path) {
    $expected = Get-ExpectedSize $Url
    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if ($expected -gt 104857600) {
            $chunks = 8
            $chunkSize = [long][math]::Ceiling($expected / $chunks)
            $parts = @()
            for ($i = 0; $i -lt $chunks; $i++) {
                $from = [long]($i * $chunkSize)
                $to = [math]::Min($expected - 1, $from + $chunkSize - 1)
                $parts += [pscustomobject]@{ Part = "$Path.part$i"; Want = ($to - $from + 1); From = $from; To = $to }
            }
            for ($attempt = 1; $attempt -le 12; $attempt++) {
                $pending = @($parts | Where-Object {
                    $have = if (Test-Path -LiteralPath $_.Part) { (Get-Item -LiteralPath $_.Part).Length } else { 0 }
                    $have -lt $_.Want
                })
                if ($pending.Count -eq 0) { break }
                Write-Output "  $Name attempt ${attempt}: $($pending.Count)/$($parts.Count) chunks remaining"
                foreach ($c in $pending) {
                    $have = if (Test-Path -LiteralPath $c.Part) { (Get-Item -LiteralPath $c.Part).Length } else { 0 }
                    $rFrom = $c.From + $have
                    $tmpPart = "$($c.Part).tmp"
                    & $curl -L --retry 2 --max-time 600 --silent --show-error -r "$rFrom-$($c.To)" -o "$tmpPart" "$Url" 2>$null
                    if (Test-Path -LiteralPath $tmpPart) {
                        $fs = [System.IO.File]::Open($c.Part, [System.IO.FileMode]::Append)
                        try { $buf = [System.IO.File]::ReadAllBytes($tmpPart); $fs.Write($buf, 0, $buf.Length) } finally { $fs.Close() }
                        Remove-Item -LiteralPath $tmpPart -Force
                    }
                }
            }
            foreach ($c in $parts) {
                $have = if (Test-Path -LiteralPath $c.Part) { (Get-Item -LiteralPath $c.Part).Length } else { 0 }
                if ($have -lt $c.Want) { throw "Incomplete chunk $($c.Part) ($have / $($c.Want))" }
            }
            $fs = [System.IO.File]::Create($Path)
            try {
                foreach ($c in $parts) {
                    $buf = [System.IO.File]::ReadAllBytes($c.Part)
                    $fs.Write($buf, 0, $buf.Length)
                    Remove-Item -LiteralPath $c.Part -Force
                }
            } finally { $fs.Close() }
        } else {
            for ($attempt = 1; $attempt -le 12; $attempt++) {
                $have = if (Test-Path -LiteralPath $Path) { (Get-Item -LiteralPath $Path).Length } else { 0 }
                if ($expected -gt 0 -and $have -ge $expected) { break }
                Write-Output "  $Name attempt ${attempt}: $([math]::Round($have/1MB,1)) / $([math]::Round($expected/1MB,1)) MB"
                & $curl -L -C - --retry 2 --max-time 600 --silent --show-error -o "$Path" "$Url" 2>$null
            }
        }
    } finally { $ErrorActionPreference = $oldEap }
    $have = if (Test-Path -LiteralPath $Path) { (Get-Item -LiteralPath $Path).Length } else { 0 }
    if ($expected -gt 0 -and $have -lt $expected) { throw "Incomplete download of $Name ($have / $expected bytes)" }
    Write-Output "  $Name OK: $([math]::Round($have/1MB,1)) MB"
}
if (-not $SkipDownload) {
    foreach ($name in @('vs2008.iso', 'net4.iso', 'sdk7_1.iso', 'KB2519277.exe')) {
        $path = Join-Path $CacheDir $name
        $need = (-not (Test-Path -LiteralPath $path)) -or $Force
        if (-not $need) {
            $exp = Get-ExpectedSize $urls[$name]
            $need = ($exp -gt 0 -and (Get-Item -LiteralPath $path).Length -lt $exp)
        }
        if ($need) { Download-Resumable $name $urls[$name] $path }
    }
    $vsIso = Join-Path $CacheDir 'vs2008.iso'
    $netIso = Join-Path $CacheDir 'net4.iso'
    $sdkIso = Join-Path $CacheDir 'sdk7_1.iso'
    $vsIso = Join-Path $CacheDir 'vs2008.iso'
    $netIso = Join-Path $CacheDir 'net4.iso'
    $sdkIso = Join-Path $CacheDir 'sdk7_1.iso'
    $vsDir = Expand-Iso $vsIso (Join-Path $CacheDir 'extracted\vs2008')
    $netDir = Expand-Iso $netIso (Join-Path $CacheDir 'extracted\net4')
    $sdkDir = Expand-Iso $sdkIso (Join-Path $CacheDir 'extracted\sdk7_1')
}

if (-not $isAdmin) {
    Write-Output 'Downloads cached. Elevating to Administrator to install VS2008 / SDK 7.1 (confirm UAC)...'
    $argsLine = '-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -SkipDownload -CacheDir "' + $CacheDir + '"'
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argsLine -Wait
    $cl = 'C:\Program Files (x86)\Microsoft Visual Studio 9.0\VC\bin\cl.exe'
    if (Test-Path -LiteralPath $cl) { Write-Output 'LOCAL TOOLCHAIN READY (v90 + SDK 7.1).'; exit 0 }
    throw 'Elevated installation did not complete.'
}

$vsSetup = Find-Setup (Join-Path $CacheDir 'extracted\vs2008') 'setup.exe'
$netSetup = Find-Setup (Join-Path $CacheDir 'extracted\net4') 'dotNetFx40_Full_x86_x64.exe'
$sdkSetup = Find-Setup (Join-Path $CacheDir 'extracted\sdk7_1') 'setup.exe'
$kb = Join-Path $CacheDir 'KB2519277.exe'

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
    throw 'Local v90 toolchain installation did not complete.'
}
Write-Output 'LOCAL TOOLCHAIN READY (v90 + SDK 7.1 + MSBuild 4.0).'
