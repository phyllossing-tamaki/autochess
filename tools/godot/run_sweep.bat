@echo off
rem Rune workshop playtest entry (sweep squad): -- --bd=sweep [--foe-scale=2.0]
call "%~dp0_godot_path.bat" || exit /b 1
pushd "%~dp0..\.."
"%GODOT_GUI%" --path . -- --bd=sweep %*
popd
