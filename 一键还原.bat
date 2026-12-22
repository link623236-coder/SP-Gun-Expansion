@echo off
setlocal
chcp 65001 >nul
title Standard Procedures Mod Pack (PSG-1 + 1P78 + PKM) - Restore
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0_tools\restore.ps1" %*
echo.
pause
