@echo off
setlocal EnableExtensions
cd /d "%~dp0"
echo Running previously verified full-system tests...
call run_full_system.bat
if errorlevel 1 (
    echo ERROR: original full-system regressions failed.
    exit /b 1
)
echo.
echo Running additional real-master/slave stress tests...
call run_full_system_stress.bat
if errorlevel 1 (
    echo ERROR: full-system stress regressions failed.
    exit /b 1
)
echo.
echo ALL ORIGINAL AND STRESS FULL-SYSTEM REGRESSIONS PASSED
exit /b 0
