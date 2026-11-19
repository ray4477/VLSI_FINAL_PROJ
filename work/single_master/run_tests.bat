@echo off
setlocal EnableExtensions
rem Always run from this script's directory (works even when repository path has spaces).
cd /d "%~dp0"

where iverilog >nul 2>&1
if errorlevel 1 (
  echo ERROR: iverilog was not found in PATH.
  exit /b 1
)
where vvp >nul 2>&1
if errorlevel 1 (
  echo ERROR: vvp was not found in PATH.
  exit /b 1
)
if not exist "build" mkdir "build"

set "RTL=rtl\addrdecoder.v rtl\sync_fifo.v rtl\axi_id_tracker.v rtl\axi_write_path.v rtl\axi_interconnect.v"
set "FAILURES=0"

call :RUN tb_axi_write_path "ALL TESTS PASSED"
call :RUN tb_axi_full_smoke "ALL COMBINED TESTS PASSED"
call :RUN tb_r_backpressure "ALL R BACKPRESSURE TESTS PASSED"
call :RUN tb_ar_r_smoke "ALL PASS"
call :RUN tb_fifo_full "ALL FIFO FULL TESTS PASSED"
call :RUN tb_long_bursts "ALL LONG BURST TESTS PASSED"
call :RUN tb_reset_outstanding "ALL RESET OUTSTANDING TESTS PASSED"

echo.
if "%FAILURES%"=="0" (
  echo ALL SEVEN SINGLE-MASTER REGRESSIONS PASSED.
  exit /b 0
)
echo ERROR: %FAILURES% regression test(s) failed. Check build\*.log.
exit /b 1

:RUN
set "TEST=%~1"
set "SUCCESS=%~2"
echo.
echo =========================================================
echo TEST: %TEST%
echo =========================================================
iverilog -g2005 -Wall -s %TEST% -o "build\%TEST%.vvp" %RTL% "tb\%TEST%.v" > "build\%TEST%_compile.log" 2>&1
if errorlevel 1 (
  echo FAILED: Compile of %TEST%
  type "build\%TEST%_compile.log"
  set /a FAILURES+=1
  goto :eof
)
vvp "build\%TEST%.vvp" > "build\%TEST%.log" 2>&1
if errorlevel 1 (
  echo FAILED: Simulator reported nonzero exit status for %TEST%
  type "build\%TEST%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"%SUCCESS%" "build\%TEST%.log" >nul
if errorlevel 1 (
  echo FAILED: Missing success banner for %TEST%
  type "build\%TEST%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /L /C:"0 FAIL" "build\%TEST%.log" >nul
if errorlevel 1 (
  echo FAILED: Missing zero-failure summary for %TEST%
  type "build\%TEST%.log"
  set /a FAILURES+=1
  goto :eof
)
findstr /I /C:"TIMEOUT:" "build\%TEST%.log" >nul
if not errorlevel 1 (
  echo FAILED: Timeout reported for %TEST%
  type "build\%TEST%.log"
  set /a FAILURES+=1
  goto :eof
)
echo PASSED: %TEST%
findstr /L /C:" PASS, 0 FAIL" "build\%TEST%.log"
goto :eof
