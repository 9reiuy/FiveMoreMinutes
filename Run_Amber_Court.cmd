@echo off
setlocal
set "AMBER_COURT_ENGINE=E:\Godot\Godot_v4.7.1-stable_win64.exe"
if not exist "%AMBER_COURT_ENGINE%" (
  for /f "delims=" %%G in ('where godot.exe 2^>nul') do if not exist "%AMBER_COURT_ENGINE%" set "AMBER_COURT_ENGINE=%%G"
)
if not exist "%AMBER_COURT_ENGINE%" (
  echo Godot 4.7.1 was not found.
  pause
  exit /b 1
)
set "APPDATA=%~dp0.runtime\amber_court_play\Roaming"
set "LOCALAPPDATA=%~dp0.runtime\amber_court_play\Local"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
start "" "%AMBER_COURT_ENGINE%" --path "%~dp0." --audio-driver Dummy --rendering-method forward_plus --rendering-driver vulkan --windowed --resolution 1280x720 "res://scenes/preview/amber_court.tscn"
