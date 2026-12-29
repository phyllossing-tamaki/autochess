@echo off
rem Arcane overload playtest entry (overload): -- --bd=overload [--foe-scale=2.6]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=overload %*
popd
