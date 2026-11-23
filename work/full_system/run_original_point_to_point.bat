@echo off
setlocal EnableExtensions
cd /d "%~dp0"
if not exist build mkdir build
iverilog -g2005 -Wall -s tb_master_slave -o build\original_master_slave.vvp rtl\master.v rtl\slave.v tb\tb_master_slave_original.v
if errorlevel 1 exit /b 1
vvp build\original_master_slave.vvp
