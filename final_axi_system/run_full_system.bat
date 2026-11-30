@echo off
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"
where iverilog >nul 2>&1
if errorlevel 1 (echo ERROR: iverilog not found in PATH.& exit /b 1)
where vvp >nul 2>&1
if errorlevel 1 (echo ERROR: vvp not found in PATH.& exit /b 1)
if not exist build mkdir build
set "RTL=rtl\addrdecoder.v rtl\sync_fifo.v rtl\axi_id_tracker.v rtl\axi_mm_read_path.v rtl\axi_mm_write_path.v rtl\axi_mm_interconnect.v rtl\master.v rtl\slave_mem.v rtl\slave.v rtl\axi_full_system.v"
set "FAILURES=0"
call :RUN 2
call :RUN 3
call :RUN 4
if "!FAILURES!"=="0" (
  echo.
  echo ALL FULL-SYSTEM REGRESSIONS PASSED FOR NM=2,3,4
  exit /b 0
)
echo.
echo ERROR: !FAILURES! full-system configuration(s) failed. Review build\full_system_nm*.log
exit /b 1

:RUN
set "N=%~1"
echo.
echo ==============================================================
echo Running REAL MASTER - MULTI-MASTER INTERCONNECT - SLAVE: NM=%N%
echo ==============================================================
iverilog -g2005 -Wall -s tb_axi_full_system -DMM_TEST_NM=%N% -o "build\full_system_nm%N%.vvp" %RTL% tb\tb_axi_full_system.v > "build\full_system_nm%N%_compile.log" 2>&1
if errorlevel 1 (
  echo FAIL: compile NM=%N%
  type "build\full_system_nm%N%_compile.log"
  set /a FAILURES+=1
  goto :eof
)
vvp "build\full_system_nm%N%.vvp" > "build\full_system_nm%N%.log" 2>&1
if errorlevel 1 (
  echo FAIL: simulation NM=%N%
  type "build\full_system_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"ALL MASTER-INTERCONNECT-SLAVE TESTS PASSED" "build\full_system_nm%N%.log" >nul
if errorlevel 1 (
  echo FAIL: missing success banner NM=%N%
  type "build\full_system_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:" PASS, 0 FAIL" "build\full_system_nm%N%.log" >nul
if errorlevel 1 (
  echo FAIL: zero-failure summary missing NM=%N%
  type "build\full_system_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"FAIL:" /C:"ERROR:" /C:"***" "build\full_system_nm%N%.log" >nul
if not errorlevel 1 (
  echo FAIL: assertion or module error found NM=%N%
  type "build\full_system_nm%N%.log"
  set /a FAILURES+=1
  goto :eof
)
echo PASS: NM=%N%
findstr /L /C:"FULL SYSTEM TESTS (NM=%N%)" "build\full_system_nm%N%.log"
goto :eof
