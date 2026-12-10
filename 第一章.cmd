@echo off
title Chapter 1 - 1-1 to 1-7
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\launch_screen_wall.ps1" -Presentation chapter1 %*
if errorlevel 1 pause
