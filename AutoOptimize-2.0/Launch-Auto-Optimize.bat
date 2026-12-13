@echo off
setlocal EnableExtensions
title Auto Optimize 2.1.0.1
rem ============================================================
rem  Auto Optimize 2.1.0.1 launcher (clean-room rewrite)
rem  - Elevates to administrator (UAC prompt) if needed
rem  - Starts the PowerShell WPF GUI; ExecutionPolicy Bypass
rem    applies to this process only, nothing is changed system-wide
rem ============================================================

set "ROOT=%~dp0"
set "GUI=%ROOT%src\AutoOptimize.GUI.ps1"

if not exist "%GUI%" (
    echo [ERROR] GUI script not found:
    echo   %GUI%
    echo Please keep Launch-Auto-Optimize.bat next to the src folder.
    pause
    exit /b 1
)

rem --- Check for administrator rights -------------------------
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting administrator rights...
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command ^
        "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

rem --- Prefer Windows PowerShell 5.1 (ships with Windows 10/11)
set "PS=powershell.exe"
where pwsh.exe >nul 2>&1 && set "PS=pwsh.exe"

echo Starting Auto Optimize 2.1.0.1 GUI...
"%PS%" -NoProfile -STA -ExecutionPolicy Bypass -File "%GUI%" %*
set "EXITCODE=%errorlevel%"

if %EXITCODE% neq 0 (
    echo.
    echo [ERROR] Auto Optimize exited with code %EXITCODE%.
    echo If the GUI did not open, check that you are on Windows 10/11
    echo and that the src folder is complete.
    pause
)
exit /b %EXITCODE%
