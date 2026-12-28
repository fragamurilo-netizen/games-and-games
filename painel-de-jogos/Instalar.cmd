@echo off
chcp 65001 >nul
cd /d "%~dp0"
painel-cli.exe instalar
if errorlevel 1 (
  pause
  exit /b 1
)
start "" "%USERPROFILE%\Painel de Jogos\Painel.exe"
