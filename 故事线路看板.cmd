@echo off
setlocal EnableExtensions DisableDelayedExpansion
title FiveMinuteMore - Story Board
set "boardScript=%~dp0tools\open_story_board.ps1"
if not exist "%boardScript%" set "boardScript=E:\GameProjects\FiveMinuteMore\tools\open_story_board.ps1"
set "log=%TEMP%\FiveMinuteMore-StoryBoard.log"
>"%log%" echo [%date% %time%] Starting "%~f0"
>>"%log%" echo Script "%boardScript%"
set "result=1"
if not exist "%boardScript%" (
    >>"%log%" echo Cannot find the Story Board script. Check the FiveMinuteMore project folder.
    goto finish
)
echo Opening FiveMinuteMore Story Board...
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%boardScript%" %* >>"%log%" 2>&1
set "result=%errorlevel%"

:finish
>>"%log%" echo [%date% %time%] Exit code %result%
type "%log%"
if "%result%"=="0" exit /b 0
echo Log: "%log%"
if "%~1"=="" pause
exit /b 1
