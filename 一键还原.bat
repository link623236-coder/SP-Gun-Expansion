@echo off
setlocal
chcp 65001 >nul
title SP Gun Expansion - Restore
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0_tools\restore.ps1" %*
echo.
pause
