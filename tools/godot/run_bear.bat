@echo off
rem Rune workshop playtest entry (bear furnace): -- --bd=bear [--foe-scale=3.0]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=bear %*
popd
