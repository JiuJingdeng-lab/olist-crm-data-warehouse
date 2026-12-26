@echo off
cd /d "%~dp0.."
echo Exporting aggregate report data from local Hive. This may take a minute.
python scripts\export_dashboard.py
if errorlevel 1 (
  echo Export failed. Check that Hive is running and all reports have a common cutoff.
  pause
  exit /b 1
)
start "" "%CD%\dashboard\index.html"
echo Dashboard opened in your browser. Data stays on this computer.
pause
