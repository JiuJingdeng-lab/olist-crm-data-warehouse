@echo off
cd /d "%~dp0.."
set "RUN_ID=%RANDOM%-%RANDOM%"
set "RUN_LOG=infra\ecommerce-import-%RUN_ID%.log"
echo Checking CSV data, then enter your MySQL password when prompted.
echo Password input is hidden. Please keep this window open.
python -u scripts\import_ecommerce.py --create-missing > "%RUN_LOG%"
set "RESULT=%ERRORLEVEL%"
>> "%RUN_LOG%" echo EXIT_CODE=%RESULT%
type "%RUN_LOG%"
echo.
echo Process exit code: %RESULT%. Log: %RUN_LOG%
pause
