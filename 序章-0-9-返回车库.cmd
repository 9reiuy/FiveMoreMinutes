@echo off
title Prologue - 0-9 Garage Return
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\launch_screen_wall.ps1" -Presentation level09 %*
if errorlevel 1 pause
