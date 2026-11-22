@echo off
title Prologue - 0-1 to 0-6
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\launch_screen_wall.ps1" -Presentation prologue %*
if errorlevel 1 pause
