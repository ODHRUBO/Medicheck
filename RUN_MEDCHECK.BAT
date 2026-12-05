@echo off
rem Launch MEDCHECK 2.0 Clinical Triage Workstation in DOSBox
start "" "C:\Program Files (x86)\DOSBox-0.74-3\DOSBox.exe" -noconsole -conf "%~dp0MEDCHECK.CONF"
