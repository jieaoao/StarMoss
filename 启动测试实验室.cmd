@echo off
setlocal
cd /d "%~dp0"
py -3 -B lab\lab.py serve %*
if errorlevel 1 pause
