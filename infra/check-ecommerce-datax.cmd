@echo off
cd /d "%~dp0"
wsl.exe -d Ubuntu-24.04 -- bash ./check-ecommerce-datax.sh
pause
