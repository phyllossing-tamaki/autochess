@echo off
rem Hunt nightmare playtest entry: -- --bd=nightmare [--foe-scale=2.5]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=nightmare %*
popd
