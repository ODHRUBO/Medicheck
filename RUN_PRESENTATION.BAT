@echo off
rem Launch MEDCHECK 2.0 12-Slide Interactive Presentation + 30s HTTP 206 Video Stream
cd /d "%~dp0"
echo Starting MEDCHECK 2.0 Interactive Presentation at http://127.0.0.1:8000/presentation ...
start "" http://127.0.0.1:8000/presentation
python -m uvicorn web_app:app --host 127.0.0.1 --port 8000
