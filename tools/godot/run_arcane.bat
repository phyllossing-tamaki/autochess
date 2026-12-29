@echo off
rem Arcane overload playtest entry (arcane): -- --bd=arcane [--foe-scale=3.0]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=arcane %*
popd
