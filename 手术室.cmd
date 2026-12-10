@echo off
title Five More Minutes - Operating Room
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\launch_screen_wall.ps1" -Presentation operatingroom %*
if errorlevel 1 pause
