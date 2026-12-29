@echo off
rem Arrow rain playtest entry (standard lineup): -- --bd=arrow [--foe-scale=3.0]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=arrow %*
popd
