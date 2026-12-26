@echo off
rem Undead playtest entry: -- --bd=undead [--foe-scale=2.5]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=undead %*
popd
