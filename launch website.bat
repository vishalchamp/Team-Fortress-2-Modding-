@echo off
setlocal
cd /d "%~dp0"

if not exist .venv (
    echo Virtual environment not found. Running setup first...
    call .setup.bat
)

call .venv\Scripts\activate.bat

echo Launching TF2 StatForge dashboard...
start "" "http://127.0.0.1:8000"
python backend\app.py
pause
