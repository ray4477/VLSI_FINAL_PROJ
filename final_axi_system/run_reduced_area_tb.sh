#!/bin/bash
# Directed test for the 4-slot ID tracker and 2-deep FIFO (Synopsys VCS).
cd "$(dirname "$0")" || exit 1
command -v vcs >/dev/null || { echo "ERROR: vcs not in PATH (try: module load synopsys/2022)"; exit 1; }
mkdir -p build
vcs -full64 +v2k -timescale=1ns/1ps -top tb_reduced_area -Mdir=build/reduced_csrc \
    -o build/reduced.simv -l build/reduced_compile.log \
    rtl/sync_fifo.v rtl/axi_id_tracker.v tb/tb_reduced_area.v >/dev/null 2>&1 \
    || { echo "FAIL: compile"; cat build/reduced_compile.log; exit 1; }
./build/reduced.simv -l build/reduced.log >/dev/null 2>&1
cat build/reduced.log | grep -vE "^(Chronologic|Contains|Copyright|Compiler|This|\s*$)"
grep -q "ALL REDUCED-AREA TESTS PASSED" build/reduced.log && ! grep -q "FAIL:" build/reduced.log
