@echo off
rem Hunt 3-star wolf playtest entry: -- --bd=wolf [--foe-scale=3.7]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=wolf %*
popd
