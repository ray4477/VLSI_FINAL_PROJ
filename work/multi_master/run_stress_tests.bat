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
  echo ALL MULTI-MASTER STRESS REGRESSIONS PASSED FOR NM=2,3,4
  exit /b 0
)
echo.
echo ERROR: !FAILURES! stress configuration(s) failed. See build\mm_stress_nm*.log
exit /b 1

:RUN
set "N=%~1"
echo.
echo ==============================================================
echo Running multi-master stress test: NM=%N%, NS=4
echo ==============================================================
iverilog -g2005 -Wall -s tb_mm_stress -DMM_TEST_NM=%N% -o "build\mm_stress_nm%N%.vvp" %RTL% tb\tb_mm_stress.v > "build\mm_stress_nm%N%_compile.log" 2>&1
if errorlevel 1 (
  echo FAIL: compile NM=%N%
  type "build\mm_stress_nm%N%_compile.log"
  set /a FAILURES+=1
  goto :eof
)
vvp "build\mm_stress_nm%N%.vvp" > "build\mm_stress_nm%N%.log" 2>&1
if errorlevel 1 (
  echo FAIL: simulation NM=%N%
  type "build\mm_stress_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"ALL MULTI-MASTER STRESS TESTS PASSED" "build\mm_stress_nm%N%.log" >nul
if errorlevel 1 (
  echo FAIL: missing success marker NM=%N%
  type "build\mm_stress_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:" PASS, 0 FAIL" "build\mm_stress_nm%N%.log" >nul
if errorlevel 1 (
  echo FAIL: zero-failure summary missing NM=%N%
  type "build\mm_stress_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"FAIL:" "build\mm_stress_nm%N%.log" >nul
if not errorlevel 1 (
  echo FAIL: assertions failed NM=%N%
  type "build\mm_stress_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"ERROR:" "build\mm_stress_nm%N%.log" >nul
if not errorlevel 1 (
  echo FAIL: diagnostic error NM=%N%
  type "build\mm_stress_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"TIMEOUT:" "build\mm_stress_nm%N%.log" >nul
if not errorlevel 1 (
  echo FAIL: timeout NM=%N%
  type "build\mm_stress_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
echo PASS: NM=%N%
findstr /L /C:" PASS, 0 FAIL" "build\mm_stress_nm%N%.log"
goto :eof
