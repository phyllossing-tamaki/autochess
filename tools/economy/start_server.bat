@echo off
setlocal
set "PYW="
for /f "delims=" %%p in ('where pythonw 2^>nul') do if not defined PYW set "PYW=%%p"
if not defined PYW set "PYW=pythonw"
start "" "%PYW%" "%~dp0server.py" --no-browser --port 8765
endlocal
