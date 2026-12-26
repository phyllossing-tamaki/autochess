@echo off
rem Curse playtest entry: -- --bd=curse [--foe-scale=2.5]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=curse %*
popd
