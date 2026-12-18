@echo off
rem Abre JiruHub ya compilado, sin recompilar (arranque ~1 segundo).
rem Si cambiaste codigo Dart, primero hay que recompilar con:
rem   flutter run -d windows
start "" "%~dp0build\windows\x64\runner\Debug\jiruhub.exe"
