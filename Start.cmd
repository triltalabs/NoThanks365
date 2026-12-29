@echo off
setlocal
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if defined PROCESSOR_ARCHITEW6432 set "PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
"%PS%" -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "%~dp0NoThanks365.ps1"
if errorlevel 1 (
    echo.
    echo NoThanks365 could not open. Extract the complete ZIP first.
    echo See README.md or README.ru.md for help with Windows security policies.
    pause
    exit /b 1
)
