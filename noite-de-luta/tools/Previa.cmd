@echo off
setlocal
title CagePulse MMA - Previa
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0preparar_windows.ps1" -Offline -Previa
if errorlevel 1 (
    echo.
    echo Confira a mensagem acima. Guia em WINDOWS.md.
    pause
    exit /b 1
)
echo.
pause
