@echo off
cd /d "%~dp0.."
set "RUN_ID=%RANDOM%-%RANDOM%"
set "RUN_LOG=infra\ecommerce-mysql-check-%RUN_ID%.log"
echo Independent read-only database check. Enter your MySQL password when prompted.
python -u scripts\check_ecommerce_mysql.py > "%RUN_LOG%"
set "RESULT=%ERRORLEVEL%"
>> "%RUN_LOG%" echo EXIT_CODE=%RESULT%
type "%RUN_LOG%"
echo.
echo Process exit code: %RESULT%. Log: %RUN_LOG%
pause
