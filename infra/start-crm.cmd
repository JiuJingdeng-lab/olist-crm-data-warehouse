@echo off
cd /d "%~dp0"
wsl.exe -d Ubuntu-24.04 -- bash -c "sudo -v && bash ./run.sh start 2>&1 | tee crm-start.log"
pause
