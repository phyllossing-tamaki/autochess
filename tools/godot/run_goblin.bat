@echo off
rem Warband goblin playtest entry: -- --bd=goblin [--foe-scale=4.2]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=goblin %*
popd
