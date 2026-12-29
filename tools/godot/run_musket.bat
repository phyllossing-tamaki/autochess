@echo off
rem Arrow rain playtest entry (musket lineup): -- --bd=musket [--foe-scale=3.5]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=musket %*
popd
