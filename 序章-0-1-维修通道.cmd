@echo off
title Prologue - 0-1 Maintenance Corridor
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\run_maintenance_corridor.ps1" %*
if errorlevel 1 pause
