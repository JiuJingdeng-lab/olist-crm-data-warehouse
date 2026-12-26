@echo off
cd /d "%~dp0.."
python scripts\import_ecommerce.py --check
pause
