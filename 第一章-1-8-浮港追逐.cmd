@echo off
title Chapter One - 1-8 Harbor Air Chase
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\launch_screen_wall.ps1" -Presentation chapter18 %*
if errorlevel 1 pause
