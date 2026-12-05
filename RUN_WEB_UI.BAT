@echo off
rem Launch MEDCHECK 2.0 Modern Clinical Web UI (FastAPI + Turbo Prolog 2.0 backend)
cd /d "%~dp0"
echo Starting MEDCHECK 2.0 Web UI at http://127.0.0.1:8000 ...
start "" http://127.0.0.1:8000
python -m uvicorn web_app:app --host 127.0.0.1 --port 8000
