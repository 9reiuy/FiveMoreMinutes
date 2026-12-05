@echo off
setlocal
title Chapter One - 1-8 Harbor District Study
set "FMM_STUDY_ENGINE=E:\Godot\Godot_v4.7.1-stable_win64.exe"
set "FMM_STUDY_SCENE=res://scenes/preview/chapter18_district_study.tscn"
if not exist "%~dp0scenes\preview\chapter18_district_study.tscn" exit /b 1
if /i "%~1"=="-CheckOnly" (
  echo Scene: %FMM_STUDY_SCENE%
  exit /b 0
)
if not exist "%FMM_STUDY_ENGINE%" (
  echo Godot executable was not found: %FMM_STUDY_ENGINE%
  pause
  exit /b 1
)
set "APPDATA=%~dp0.runtime\chapter_18_district_study\user_data\appdata"
set "LOCALAPPDATA=%~dp0.runtime\chapter_18_district_study\user_data\localappdata"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
"%FMM_STUDY_ENGINE%" --path "%~dp0." --max-fps 60 --disable-vsync --windowed --resolution 1280x720 --scene "%FMM_STUDY_SCENE%"
if errorlevel 1 pause
