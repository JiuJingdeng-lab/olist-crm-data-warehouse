@echo off
cd /d "%~dp0"
wsl.exe -d Ubuntu-24.04 -- bash ./build-seller-operation.sh
pause
