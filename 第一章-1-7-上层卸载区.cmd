@echo off
title Chapter One - 1-7 Upper Dock
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\launch_screen_wall.ps1" -Presentation chapter17 %*
if errorlevel 1 pause
