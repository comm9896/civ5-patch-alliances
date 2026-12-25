# Smart build script: uses local VS2008 (v90) toolchain when present,
# otherwise asks whether to install it locally or run the build via GitHub Actions.
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [switch]$UseGitHub,
    [switch]$InstallLocal,
    [switch]$Validate,
    [switch]$Install,
    [switch]$Clean,
    [string]$GitHubRepo = 'comm9896/civ5-patch-alliances',
    [string]$Workflow = 'alliance-build.yml',
    [string]$Branch = 'feature/alliances-mvp'
)

$ErrorActionPreference = 'Stop'
$cl = 'C:\Program Files (x86)\Microsoft Visual Studio 9.0\VC\bin\cl.exe'
$msbuild = 'C:\Windows\Microsoft.NET\Framework\v4.0.30319\MSBuild.exe'
$sdkHeader = 'C:\Program Files\Microsoft SDKs\Windows\v7.1\include\windows.h'
$vcxproj = Join-Path $RepoRoot 'CvGameCoreDLL_Expansion2\_build_gh_actions.vcxproj'
$outDir = Join-Path $RepoRoot 'CvGameCoreDLL_Expansion2\BuildOutput\VS2013_ModWin32'
$artifacts = Join-Path $RepoRoot 'artifacts'

function Test-LocalToolchain {
    return ((Test-Path -LiteralPath $cl) -and (Test-Path -LiteralPath $msbuild) -and (Test-Path -LiteralPath $sdkHeader))
}

function Get-GitHubToken {
    $cred = "protocol=https`nhost=github.com`n`n" | & git credential fill 2>$null
    foreach ($line in $cred) { if ($line -like 'password=*') { return $line.Substring(9) } }
    if ($env:GITHUB_TOKEN) { return $env:GITHUB_TOKEN }
    throw 'GitHub credentials not found (git credential fill).'
}

function Invoke-GitHubBuild {
    Write-Output '=== Building via GitHub Actions ==='
    $token = Get-GitHubToken
    $h = @{ Authorization = "Bearer $token"; 'User-Agent' = 'AllianceBuild'; Accept = 'application/vnd.github+json' }
    $dispatch = "https://api.github.com/repos/$GitHubRepo/actions/workflows/$Workflow/dispatches"
    $before = (Get-Date).ToUniversalTime().AddSeconds(-5)
    Invoke-RestMethod -Method Post -Uri $dispatch -Headers $h -Body (@{ ref = $Branch } | ConvertTo-Json)
    Write-Output "Dispatched $Workflow on $Branch; waiting for completion..."
    $deadline = (Get-Date).AddMinutes(30)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 20
        $runs = Invoke-RestMethod -Uri "https://api.github.com/repos/$GitHubRepo/actions/runs?per_page=5" -Headers $h
        $run = @($runs.workflow_runs) | Where-Object { $_.head_branch -eq $Branch -and $_.status -eq 'completed' -and ([datetime]::Parse($_.created_at).ToUniversalTime() -gt $before) } | Select-Object -First 1
        if ($run) {
            Write-Output "CI finished: $($run.id) conclusion=$($run.conclusion)"
            if ($run.conclusion -ne 'success') { throw "GitHub Actions build failed: $($run.html_url)" }
            & (Join-Path $PSScriptRoot 'download_artifact.ps1')
            return
        }
        Write-Output '  ... still running'
    }
    throw 'Timed out waiting for GitHub Actions build.'
}

function Invoke-LocalBuild {
    Write-Output '=== Building locally (v90 / Win32 / Mod) ==='
    if ($Clean -and (Test-Path -LiteralPath (Join-Path $RepoRoot 'CvGameCoreDLL_Expansion2\BuildTemp'))) {
        Remove-Item -LiteralPath (Join-Path $RepoRoot 'CvGameCoreDLL_Expansion2\BuildTemp') -Recurse -Force
    }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    Push-Location -LiteralPath $RepoRoot
    try {
        & $msbuild $vcxproj /p:configuration=Mod /p:platform=Win32 /m /v:minimal /nologo
    } finally { Pop-Location }
    if ($LASTEXITCODE -ne 0) { throw "MSBuild failed with exit code $LASTEXITCODE" }
    $sw.Stop()
    New-Item -ItemType Directory -Path $artifacts -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $outDir 'CvGameCore_Expansion2.dll') -Destination (Join-Path $artifacts 'CvGameCore_Expansion2.dll') -Force
    $pdb = Join-Path $outDir 'CvGameCore_Expansion2.pdb'
    if (Test-Path -LiteralPath $pdb) { Copy-Item -LiteralPath $pdb -Destination (Join-Path $artifacts 'CvGameCore_Expansion2.pdb') -Force }
    Write-Output ("LOCAL BUILD OK in {0:N1}s -> {1}" -f $sw.Elapsed.TotalSeconds, (Join-Path $artifacts 'CvGameCore_Expansion2.dll'))
}

$localOk = Test-LocalToolchain
if ($UseGitHub) {
    Invoke-GitHubBuild
} elseif (-not $localOk) {
    Write-Output 'Local VS2008 (v90) + Windows SDK 7.1 toolchain NOT found.'
    $answer = if ($InstallLocal) { 'y' } else { Read-Host 'Install the local toolchain now? [Y/n]' }
    if ($answer -match '^(y|yes|д|да)?$' -and $answer.Trim() -ne 'n' -and $answer.Trim() -ne 'no') {
        & (Join-Path $PSScriptRoot 'setup_local_build.ps1')
        if (Test-LocalToolchain) { Invoke-LocalBuild }
        else {
            $sw = Read-Host 'Local installation failed. Build via GitHub Actions instead? [Y/n]'
            if ($sw -match '^(y|yes|д|да)?$' -and $sw.Trim() -ne 'n') { Invoke-GitHubBuild }
            else { throw 'No build performed.' }
        }
    } else {
        $sw = Read-Host 'Build via GitHub Actions instead? [Y/n]'
        if ($sw -match '^(y|yes|д|да)?$' -and $sw.Trim() -ne 'n') { Invoke-GitHubBuild }
        else { throw 'No build performed.' }
    }
} else {
    Invoke-LocalBuild
}

if ($Validate) {
    & (Join-Path $PSScriptRoot 'validate.ps1') -RepoRoot $RepoRoot -ChangedOnly
    if ($LASTEXITCODE -ne 0) { throw 'Validation failed' }
}
if ($Install) {
    & (Join-Path $PSScriptRoot 'patch_alliance.ps1') -RepoRoot $RepoRoot
    if ($LASTEXITCODE -ne 0) { throw 'Install failed' }
}
