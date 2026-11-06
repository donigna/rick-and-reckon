@echo off
set "LOVE=C:\Program Files\LOVE\lovec.exe"
if not exist "%LOVE%" set "LOVE=love"
echo [RUN] Launching Love2D...
cd /d "%~dp0..\src" && "%LOVE%" . %*
