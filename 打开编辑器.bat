@echo off
chcp 65001 >nul
cd /d "%~dp0"
set APPDATA=D:\godot\.godot-home
start "" "D:\godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe" --editor --path "%CD%"
