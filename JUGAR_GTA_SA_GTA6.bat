@echo off
setlocal
title Bahia Omega
cd /d "%~dp0"
if not defined GODOT (
    where godot.exe >nul 2>nul
    if not errorlevel 1 set "GODOT=godot.exe"
)
if not defined GODOT (
    echo No encontre Godot. Abre project.godot en Godot 4.7 o configura GODOT con la ruta de godot.exe.
    pause
    exit /b 1
)
"%GODOT%" --headless --path . --import
if errorlevel 1 (
    pause
    exit /b 1
)
"%GODOT%" --path . -- %*
