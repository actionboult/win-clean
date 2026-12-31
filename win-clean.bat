@echo off
setlocal EnableExtensions

:: win-clean Windows launcher (requests Administrator privileges if needed)
set "SCRIPT_DIR=%~dp0"
set "PS_SCRIPT=%SCRIPT_DIR%src\Invoke-WinClean.ps1"

if not exist "%PS_SCRIPT%" (
    echo [ERROR] Could not find "%PS_SCRIPT%".
    pause
    exit /b 1
)

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting Administrator privileges...
    set "WINCLEAN_BAT=%~f0"
    set "WINCLEAN_ARGS=%*"
    powershell -NoProfile -ExecutionPolicy Bypass -Command "if ($env:WINCLEAN_ARGS) { Start-Process -FilePath $env:WINCLEAN_BAT -ArgumentList $env:WINCLEAN_ARGS -Verb RunAs } else { Start-Process -FilePath $env:WINCLEAN_BAT -Verb RunAs }"
    exit /b
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%" %*
if %errorlevel% neq 0 (
    echo.
    echo win-clean exited with error code %errorlevel%.
    pause
)
endlocal
