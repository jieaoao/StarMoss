@echo off
setlocal
set "DOTNET_ROOT=%USERPROFILE%\.dotnet"
set "PATH=%DOTNET_ROOT%;%PATH%"
set "ENGINE=D:\DevTools\Godot\Godot_v4.6.3-stable_mono_win64\Godot_v4.6.3-stable_mono_win64.exe"
if not exist "%ENGINE%" (
 echo Godot 4.6.3 not found. Please see README.md.
 pause
 exit /b 1
)
start "" "%ENGINE%" --path "%~dp0demo_b"
