@echo off
rem Writes every sound in KTBT out as a WAV into reports\sounds\ (with sounds.json), so you
rem can play them in Windows: tools\export_sounds.gd, run headless. Then, if Python's there,
rem checks them by their numbers (tools\check_sounds.py: check.txt beside them).
rem Anything after it goes on to the export: --only mars,canon (just those), --game (into the
rem game's own sounds\, after changing a recipe; no check then), --no-pause.
rem Godot's own path: set GODOT, or put it in tools\godot_path.txt (not in git: it's this PC's own).
setlocal
if "%GODOT%"=="" if exist "%~dp0godot_path.txt" set /p GODOT=<"%~dp0godot_path.txt"
if "%GODOT%"=="" goto no_godot
for %%F in ("%GODOT%") do set CONSOLE=%%~dpnF_console%%~xF
if exist "%CONSOLE%" set GODOT=%CONSOLE%
echo Writing KTBT's sounds into reports\sounds\...
echo %* | find /i "--game" >nul && set GAME=1
"%GODOT%" --headless --path "%~dp0.." -s res://tools/export_sounds.gd -- %*
if defined GAME goto game_done
where python >nul 2>nul && python "%~dp0check_sounds.py" "%~dp0..\reports\sounds"
echo Done: reports\sounds\ has a WAV for each sound.
goto finished

:game_done
echo Done: the game's sounds\ written. Let Godot import them (switch to its window).

:finished
if not "%~1"=="--no-pause" pause
exit /b 0

:no_godot
echo Where's Godot? Put the full path of its .exe in tools\godot_path.txt, on one line.
if not "%~1"=="--no-pause" pause
exit /b 1
