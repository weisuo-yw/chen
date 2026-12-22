@echo off
setlocal
cd /d "%~dp0"
set "ENGINE=%LOCALAPPDATA%\CodexTavern-Godot-4.5.1\Godot_v4.5.1-stable_win64.exe"
if defined GODOT_EXE set "ENGINE=%GODOT_EXE%"
if exist "%~dp0Godot_v4.5.1-stable_win64.exe" set "ENGINE=%~dp0Godot_v4.5.1-stable_win64.exe"
if exist "%ENGINE%" goto ready
echo Please install Godot 4.5.1 or set GODOT_EXE to its executable path.
pause
exit /b 1
:ready
if exist ".godot\imported\workshop.png-*.ctex" goto run
echo Preparing local artwork and sound...
start "" /wait "%ENGINE%" --headless --path "%CD%" --import
if errorlevel 1 (
    echo Could not import game assets.
    pause
    exit /b 1
)
:run
start "" "%ENGINE%" --path "%CD%" %*
