@echo off
rem Reroll playtest entry: -- --bd=reroll [--foe-scale=1]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=reroll %*
popd
