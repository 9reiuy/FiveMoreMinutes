@echo off
setlocal
set "actor_engine=%GODOT_BIN%"
if not defined actor_engine set "actor_engine=E:\Godot\Godot_v4.7.1-stable_win64.exe"
if not exist "%actor_engine%" (
    echo Set GODOT_BIN to the Godot 4.7 executable.
    pause
    exit /b 1
)
set "APPDATA=%~dp0.runtime\pixel_actions\Roaming"
set "LOCALAPPDATA=%~dp0.runtime\pixel_actions\Local"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
start "Pixel Actor Actions" "%actor_engine%" --path "%~dp0." --windowed --resolution 1280x720 --max-fps 60 res://scenes/preview/pixel_action_gallery.tscn
