@echo off
rem Warband warchief playtest entry: -- --bd=warchief [--foe-scale=2.5]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=warchief %*
popd
