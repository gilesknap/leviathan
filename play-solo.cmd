@echo off
cd /d "%~dp0"
if exist Leviathan.exe (
    Leviathan.exe -- --solo
) else (
    godot --path game -- --solo
)
