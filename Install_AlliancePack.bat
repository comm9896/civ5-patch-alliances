@ECHO OFF
SETLOCAL
SET "ROOT=%~dp0"
IF "%ROOT:~-1%"=="\" SET "ROOT=%ROOT:~0,-1%"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%ROOT%\tools\patch_alliance.ps1" -RepoRoot "%ROOT%" %*
IF ERRORLEVEL 2 (
  ECHO.
  ECHO AlliancePack requires a matching release for your Tournament Mod version.
  PAUSE
)
ENDLOCAL
