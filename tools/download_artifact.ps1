# Downloads the latest successful CvGameCore_Expansion2 artifact from the fork's CI.
param(
    [string]$Repo = 'comm9896/civ5-patch-alliances',
    [string]$OutDir = (Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..')).Path 'artifacts')
)

$tok = ""
$cred = "protocol=https`nhost=github.com`n`n" | & "C:\Users\commander\AppData\Local\hermes\git\mingw64\bin\git-credential-manager.exe" get 2>$null
foreach ($line in $cred) { if ($line -like 'password=*') { $tok = $line.Substring(9) } }
if (-not $tok) { $tok = $env:GITHUB_TOKEN }
if (-not $tok) { throw 'GitHub token not available' }

$h = @{ Authorization = "Bearer $tok"; 'User-Agent' = 'opencode'; Accept = 'application/vnd.github+json' }
$runs = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/actions/runs?status=success&per_page=10" -Headers $h
$run = $runs.workflow_runs | Where-Object { $_.head_branch -eq 'feature/alliances-mvp' } | Select-Object -First 1
if (-not $run) { throw 'No successful CI run for feature/alliances-mvp' }
$arts = Invoke-RestMethod -Uri $run.artifacts_url -Headers $h
$art = $arts.artifacts | Where-Object { $_.name -eq 'CvGameCore_Expansion2' } | Select-Object -First 1
if (-not $art) { throw 'Artifact not found' }

if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$zip = Join-Path $OutDir 'artifact.zip'
Invoke-WebRequest -Uri $art.archive_download_url -Headers $h -OutFile $zip
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::ExtractToDirectory($zip, $OutDir, $true)
Get-ChildItem -LiteralPath $OutDir -Recurse -File | Select-Object FullName,Length
