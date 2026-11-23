@echo off
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"
where iverilog >nul 2>&1
if errorlevel 1 (echo ERROR: iverilog not found in PATH.& exit /b 1)
where vvp >nul 2>&1
if errorlevel 1 (echo ERROR: vvp not found in PATH.& exit /b 1)
if not exist build mkdir build
set "RTL=rtl\addrdecoder.v rtl\sync_fifo.v rtl\axi_id_tracker.v rtl\axi_mm_read_path.v rtl\axi_mm_write_path.v rtl\axi_mm_interconnect.v"
set "FAILURES=0"
call :RUN 2
call :RUN 3
call :RUN 4
if "!FAILURES!"=="0" (
  echo.
  echo ALL MULTI-MASTER FULL REGRESSIONS PASSED FOR NM=2,3,4
  exit /b 0
)
echo.
echo ERROR: !FAILURES! integrated regression(s) failed. Review build\mm_full_nm*.log
exit /b 1

:RUN
set "N=%~1"
echo.
echo =======================================================
echo Running integrated five-channel test: NM=%N%, NS=4
echo =======================================================
iverilog -g2005 -Wall -s tb_mm_full -DMM_TEST_NM=%N% -o "build\mm_full_nm%N%.vvp" %RTL% tb\tb_mm_full.v > "build\mm_full_nm%N%_compile.log" 2>&1
if errorlevel 1 (
  echo FAIL: compile NM=%N%
  type "build\mm_full_nm%N%_compile.log"
  set /a FAILURES+=1
  goto :eof
)
vvp "build\mm_full_nm%N%.vvp" > "build\mm_full_nm%N%.log" 2>&1
if errorlevel 1 (
  echo FAIL: simulation NM=%N%
  type "build\mm_full_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"ALL MULTI-MASTER FULL TESTS PASSED" "build\mm_full_nm%N%.log" >nul
if errorlevel 1 (
  echo FAIL: missing success banner NM=%N%
  type "build\mm_full_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:" PASS, 0 FAIL" "build\mm_full_nm%N%.log" >nul
if errorlevel 1 (
  echo FAIL: zero-failure summary missing NM=%N%
  type "build\mm_full_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"FAIL:" "build\mm_full_nm%N%.log" >nul
if not errorlevel 1 (
  echo FAIL: test assertions failed NM=%N%
  type "build\mm_full_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"ERROR:" "build\mm_full_nm%N%.log" >nul
if not errorlevel 1 (
  echo FAIL: simulation error NM=%N%
  type "build\mm_full_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"TIMEOUT:" "build\mm_full_nm%N%.log" >nul
if not errorlevel 1 (
  echo FAIL: simulation timeout NM=%N%
  type "build\mm_full_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
echo PASS: NM=%N%
findstr /L /C:" PASS, 0 FAIL" "build\mm_full_nm%N%.log"
goto :eof
