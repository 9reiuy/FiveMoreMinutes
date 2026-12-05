@echo off
title Prologue - 0-7 Orbit Diner
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\launch_screen_wall.ps1" -Presentation level07 %*
if errorlevel 1 pause
