@echo off
setlocal
set "preview_engine=%GODOT_BIN%"
if not defined preview_engine set "preview_engine=E:\Godot\Godot_v4.7.1-stable_win64.exe"
if not exist "%preview_engine%" (
    echo Set GODOT_BIN to the Godot 4.7 executable.
    pause
    exit /b 1
)
set "APPDATA=%~dp0.runtime\pixelfx_firearm_play\Roaming"
set "LOCALAPPDATA=%~dp0.runtime\pixelfx_firearm_play\Local"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
start "PixelFX firearm comparison" "%preview_engine%" --path "%~dp0." --windowed --resolution 1280x720 --max-fps 60 --rendering-method forward_plus --rendering-driver vulkan res://scenes/preview/pixelfx_firearm_compare.tscn
