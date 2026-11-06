@echo off
setlocal

set "ROOT=%~dp0.."
set "DIST=%ROOT%\dist"
set "LOVE_DIR=C:\Program Files\LOVE"

set "APP_NAME=game"
for /f "tokens=2 delims==" %%A in ('findstr /i "window.title" "%ROOT%\src\conf.lua" 2^>nul') do (
    for /f "tokens=* delims= " %%B in ("%%A") do (
        set "APP_NAME=%%~B"
    )
)

if not exist "%DIST%" mkdir "%DIST%"

echo [BUILD] Packaging src into dist\%APP_NAME%.love...
pushd "%ROOT%\src"
tar --format zip -cf "%DIST%\%APP_NAME%.love" *
popd

if not exist "%DIST%\%APP_NAME%.love" (
    echo [ERROR] %APP_NAME%.love not created
    exit /b 1
)

tar -tf "%DIST%\%APP_NAME%.love" | findstr /x "main.lua" >nul
if errorlevel 1 (
    echo [ERROR] Invalid %APP_NAME%.love: main.lua must be at root
    exit /b 1
)
echo [VALIDATE] %APP_NAME%.love OK (main.lua at root)

if exist "%LOVE_DIR%\love.exe" (
    echo [BUILD] Fusing Windows executable into dist\%APP_NAME%.exe...
    copy /b "%LOVE_DIR%\love.exe"+"%DIST%\%APP_NAME%.love" "%DIST%\%APP_NAME%.exe" >nul
    copy "%LOVE_DIR%\*.dll" "%DIST%\" >nul
    copy "%LOVE_DIR%\license.txt" "%DIST%\" >nul 2>&1
    if not exist "%DIST%\%APP_NAME%.exe" (
        echo [ERROR] Failed to create %APP_NAME%.exe
        exit /b 1
    )
    echo [VALIDATE] %APP_NAME%.exe OK
)
echo [BUILD] Complete. Output in dist\
