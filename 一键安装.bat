@echo off
setlocal
chcp 65001 >nul
title Standard Procedures Mod Pack (PSG-1 + 1P78 + PKM) - Install
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0_tools\install.ps1" %*
echo.
pause
