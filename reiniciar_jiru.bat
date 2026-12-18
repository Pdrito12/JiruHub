@echo off
rem Cierra y vuelve a abrir la app (para ver el splash otra vez).
taskkill /IM jiruhub.exe /F >nul 2>&1
timeout /t 1 /nobreak >nul
start "" "%~dp0build\windows\x64\runner\Debug\jiruhub.exe"
