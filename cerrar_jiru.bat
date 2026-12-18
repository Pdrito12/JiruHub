@echo off
rem Cierra la app al instante (evita el crash de dcomp al cerrar la ventana).
taskkill /IM jiruhub.exe /F >nul 2>&1
echo JiruHub cerrado.
