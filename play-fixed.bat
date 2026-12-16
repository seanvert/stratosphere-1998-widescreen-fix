@echo off
rem Launch Stratosphere with the cursor-clip watchdog running in the background.
rem Put this file (and strat-watchdog.ps1) in the Stratosphere folder.
setlocal
set GAMEDIR=%~dp0
start "" /min powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "%GAMEDIR%strat-watchdog.ps1"
start "" "%GAMEDIR%Start Stratosphere.exe"
endlocal
