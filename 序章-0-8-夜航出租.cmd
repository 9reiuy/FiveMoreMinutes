@echo off
title Prologue - 0-8 Night Taxi
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\launch_screen_wall.ps1" -Presentation level08 %*
if errorlevel 1 pause
