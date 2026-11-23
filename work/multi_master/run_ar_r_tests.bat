@echo off
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"
where iverilog >nul 2>&1
if errorlevel 1 (echo ERROR: iverilog not found in PATH.& exit /b 1)
where vvp >nul 2>&1
if errorlevel 1 (echo ERROR: vvp not found in PATH.& exit /b 1)
if not exist build mkdir build
set "RTL=rtl\addrdecoder.v rtl\sync_fifo.v rtl\axi_id_tracker.v rtl\axi_mm_read_path.v"
set "FAILURES=0"
call :RUN 2
call :RUN 3
call :RUN 4
if "!FAILURES!"=="0" (
  echo.
  echo ALL MULTI-MASTER AR/R REGRESSIONS PASSED FOR NM=2,3,4
  exit /b 0
)
echo.
echo ERROR: !FAILURES! multi-master regression(s) failed. Review build\*.log
exit /b 1

:RUN
set "N=%~1"
echo.
echo =======================================================
echo Running multi-master AR/R test: NM=%N%, NS=4
echo =======================================================
iverilog -g2005 -Wall -s tb_mm_ar_r -DMM_TEST_NM=%N% -o "build\mm_ar_r_nm%N%.vvp" %RTL% tb\tb_mm_ar_r.v > "build\mm_ar_r_nm%N%_compile.log" 2>&1
if errorlevel 1 (
  echo FAIL: compile NM=%N%
  type "build\mm_ar_r_nm%N%_compile.log"
  set /a FAILURES+=1
  goto :eof
)
vvp "build\mm_ar_r_nm%N%.vvp" > "build\mm_ar_r_nm%N%.log" 2>&1
if errorlevel 1 (
  echo FAIL: simulation NM=%N%
  type "build\mm_ar_r_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"ALL MULTI-MASTER AR/R TESTS PASSED" "build\mm_ar_r_nm%N%.log" >nul
if errorlevel 1 (
  echo FAIL: no success banner NM=%N%
  type "build\mm_ar_r_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"0 FAIL" "build\mm_ar_r_nm%N%.log" >nul
if errorlevel 1 (
  echo FAIL: zero-failure summary missing NM=%N%
  type "build\mm_ar_r_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /C:"TIMEOUT:" "build\mm_ar_r_nm%N%.log" >nul
if not errorlevel 1 (
  echo FAIL: timed out NM=%N%
  type "build\mm_ar_r_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
echo PASS: NM=%N%
findstr /L /C:" PASS, 0 FAIL" "build\mm_ar_r_nm%N%.log"
goto :eof
