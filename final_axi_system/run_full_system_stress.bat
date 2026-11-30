@echo off
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"
where iverilog >nul 2>&1
if errorlevel 1 (echo ERROR: iverilog not found in PATH.& exit /b 1)
where vvp >nul 2>&1
if errorlevel 1 (echo ERROR: vvp not found in PATH.& exit /b 1)
if not exist build mkdir build
set "RTL=rtl\addrdecoder.v rtl\sync_fifo.v rtl\axi_id_tracker.v rtl\axi_mm_read_path.v rtl\axi_mm_write_path.v rtl\axi_mm_interconnect.v rtl\master.v rtl\slave_mem.v rtl\slave.v rtl\axi_full_system.v tb\axi_full_system_stress_dut.v"
set "FAILURES=0"
call :RUN 2
call :RUN 3
call :RUN 4
if "!FAILURES!"=="0" (
    echo.
    echo ALL FULL-SYSTEM STRESS REGRESSIONS PASSED FOR NM=2,3,4
    exit /b 0
)
echo.
echo ERROR: !FAILURES! full-system stress configuration(s) failed. See build\full_system_stress_nm*.log
exit /b 1

:RUN
set "N=%~1"
echo.
echo ============================================================
echo Running real master-interconnect-slave stress: NM=%N%, NS=4
echo ============================================================
iverilog -g2005 -Wall -s tb_axi_full_system_stress -DMM_TEST_NM=%N% -o "build\full_system_stress_nm%N%.vvp" %RTL% tb\tb_axi_full_system_stress.v > "build\full_system_stress_nm%N%_compile.log" 2>&1
if errorlevel 1 (
    echo FAIL: compile NM=%N%
    type "build\full_system_stress_nm%N%_compile.log"
    set /a FAILURES+=1
    goto :eof
)
vvp "build\full_system_stress_nm%N%.vvp" > "build\full_system_stress_nm%N%.log" 2>&1
if errorlevel 1 (
    echo FAIL: simulation process NM=%N%
    type "build\full_system_stress_nm%N%.log"
    set /a FAILURES+=1
    goto :eof
)
findstr /L /C:"ALL REAL MASTER-INTERCONNECT-SLAVE STRESS TESTS PASSED" "build\full_system_stress_nm%N%.log" >nul
if errorlevel 1 (
    echo FAIL: no passing summary NM=%N%
    type "build\full_system_stress_nm%N%.log"
    set /a FAILURES+=1
    goto :eof
)
findstr /L /C:" PASS, 0 FAIL" "build\full_system_stress_nm%N%.log" >nul
if errorlevel 1 (
    echo FAIL: no zero-failure tally NM=%N%
    type "build\full_system_stress_nm%N%.log"
    set /a FAILURES+=1
    goto :eof
)
findstr /L /C:"FAIL:" /C:"ERROR:" /C:"***" "build\full_system_stress_nm%N%.log" >nul
if not errorlevel 1 (
    echo FAIL: assertions or module errors in NM=%N%
    type "build\full_system_stress_nm%N%.log"
    set /a FAILURES+=1
    goto :eof
)
echo PASS: NM=%N%
findstr /L /C:"FULL SYSTEM STRESS TESTS (NM=%N%)" "build\full_system_stress_nm%N%.log"
goto :eof
