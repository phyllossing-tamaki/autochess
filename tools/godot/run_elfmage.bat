@echo off
rem Arcane overload playtest entry (elfmage): -- --bd=elfmage [--foe-scale=11.3]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=elfmage %*
popd
