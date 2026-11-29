@echo off
rem Makes an 8-bit copy of the faces' text encoder (qwen_3_4b_fp8.safetensors, about 4.4 GB) beside
rem the full-size one in ComfyUI's models\text_encoders, with ComfyUI's own Python. Once is enough.
rem Close the game and ComfyUI first: it needs about 5 GB of free RAM. A minute or two.
rem What it did goes in logs\small_text_encoder.log too.
setlocal
set "HERE=%~dp0"
if not exist "%HERE%comfyui_path.txt" (
  echo No tools\comfyui_path.txt: put ComfyUI's folder on one line in it first.
  pause
  exit /b 1
)
set /p COMFY=<"%HERE%comfyui_path.txt"
set "COMFY=%COMFY:"=%"
if not exist "%COMFY%\python_embeded\python.exe" (
  echo Can't find ComfyUI's Python in "%COMFY%".
  pause
  exit /b 1
)
"%COMFY%\python_embeded\python.exe" -s "%HERE%small_text_encoder.py" "%COMFY%" "%HERE%..\logs\small_text_encoder.log"
echo.
if errorlevel 1 (echo It didn't work: see above, or logs\small_text_encoder.log.) else (echo Done.)
pause
