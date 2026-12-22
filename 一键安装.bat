@echo off
setlocal
chcp 65001 >nul
title SP Gun Expansion - Install
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0_tools\install.ps1" %*
echo.
pause
