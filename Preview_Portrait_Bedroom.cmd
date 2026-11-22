@echo off
setlocal
set "room_engine=%GODOT_BIN%"
if not defined room_engine set "room_engine=E:\Godot\Godot_v4.7.1-stable_win64.exe"
if not exist "%room_engine%" (
    echo Set GODOT_BIN to the Godot 4.7 executable.
    pause
    exit /b 1
)
set "APPDATA=%~dp0.runtime\portrait_bedroom_play\Roaming"
set "LOCALAPPDATA=%~dp0.runtime\portrait_bedroom_play\Local"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
start "Level bedroom" "%room_engine%" --path "%~dp0." --windowed --resolution 1280x720 --max-fps 60 res://scenes/preview/level_bedroom.tscn
