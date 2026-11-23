@echo off
setlocal EnableExtensions
cd /d "%~dp0"
echo Running existing AR/R, AW/W/B, and five-channel regressions...
call run_all_mm_tests.bat
if errorlevel 1 (
  echo ERROR: Existing multi-master regression failed. Stress tests not run.
  exit /b 1
)
echo.
echo Running extended stress regressions...
call run_stress_tests.bat
if errorlevel 1 (
  echo ERROR: Multi-master stress regression failed.
  exit /b 1
)
echo.
echo ALL MULTI-MASTER STANDARD AND STRESS REGRESSIONS PASSED
exit /b 0
