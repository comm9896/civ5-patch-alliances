@ECHO OFF
SETLOCAL
SET "SCRIPT=%~dp0patch_alliance.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" %*
IF ERRORLEVEL 2 (
  ECHO.
  ECHO AlliancePack update requires a matching release for your Tournament Mod version.
  PAUSE
)
ENDLOCAL
