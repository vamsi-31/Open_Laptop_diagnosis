@echo off
:: ============================================================
:: ZenDiag One-Click Launcher
:: Double-click this file to run ZenDiag with full admin rights.
:: No manual PowerShell setup needed — just click Yes on the UAC prompt.
:: ============================================================

:: Check if already running as Administrator
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting Administrator privileges...
    powershell -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

:: Set title
title ZenDiag v4.0.0 — System Diagnostic Suite

:: Navigate to this script's directory (handles any launch location)
cd /d "%~dp0"

echo.
echo  ============================================================
echo   ZenDiag v4.0.0 — One-Click Launcher
echo   Running from: %~dp0
echo  ============================================================
echo.

:: Run ZenDiag with clean profile and bypassed execution policy
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\ZenDiag.ps1"

echo.
echo  ============================================================
echo   Diagnostic complete. Press any key to close this window.
echo  ============================================================
pause >nul
