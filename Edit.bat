@echo off
setlocal
set "GODOT=D:\Apps\Godot-4.8-SuperZol\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=godot"
"%GODOT%" --editor --path "%~dp0."
