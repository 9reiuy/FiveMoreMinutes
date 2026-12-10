@echo off
title FiveMinuteMore - Story Board
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\open_story_board.ps1" %*
if errorlevel 1 pause
