@echo off
rem Arrow rain playtest entry (3-star ranger lineup): -- --bd=ranger [--foe-scale=4.0]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=ranger %*
popd
