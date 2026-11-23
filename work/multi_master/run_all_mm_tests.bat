@echo off
setlocal
cd /d "%~dp0"
echo =======================================================
echo Running AR/R regressions
call run_ar_r_tests.bat
if errorlevel 1 (echo ERROR: AR/R regression failed.& exit /b 1)
echo.
echo =======================================================
echo Running AW/W/B regressions
call run_aw_w_b_tests.bat
if errorlevel 1 (echo ERROR: AW/W/B regression failed.& exit /b 1)
echo.
echo =======================================================
echo Running integrated five-channel regressions
call run_full_tests.bat
if errorlevel 1 (echo ERROR: five-channel regression failed.& exit /b 1)
echo.
echo ALL MULTI-MASTER REGRESSION SUITES PASSED
exit /b 0
