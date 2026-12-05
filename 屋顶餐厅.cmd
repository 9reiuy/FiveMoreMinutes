@echo off
title Orbit Diner
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\launch_screen_wall.ps1" -Presentation rooftopdiner %*
if errorlevel 1 pause
