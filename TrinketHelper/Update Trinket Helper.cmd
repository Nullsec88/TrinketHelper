@echo off
title Trinket Helper updater
rem Downloads the newest version of Trinket Helper from its GitHub page. Your settings are kept.
copy /y "%~dp0update.ps1" "%TEMP%\TrinketHelperUpdate.ps1" >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%TEMP%\TrinketHelperUpdate.ps1" -Folder "%~dp0."
echo.
pause
exit /b
