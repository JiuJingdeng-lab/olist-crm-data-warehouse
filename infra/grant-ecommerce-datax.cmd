@echo off
cd /d "%~dp0.."
set "RUN_ID=%RANDOM%-%RANDOM%"
set "RUN_LOG=infra\ecommerce-datax-grant-%RUN_ID%.log"
echo Grant SELECT on orders and order_items to the existing datax account.
echo Enter the MySQL administrator password when prompted.
python -u scripts\grant_ecommerce_datax.py > "%RUN_LOG%"
set "RESULT=%ERRORLEVEL%"
>> "%RUN_LOG%" echo EXIT_CODE=%RESULT%
type "%RUN_LOG%"
echo.
echo Process exit code: %RESULT%. Log: %RUN_LOG%
pause
