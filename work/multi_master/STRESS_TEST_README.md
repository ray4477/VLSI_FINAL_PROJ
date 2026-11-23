# AXI3 parameterized multi-master — extended directed stress regression

**Additive package:** copy into `VLSI_FINAL_PROJ/`; it adds only `tb/tb_mm_stress.v`, `run_stress_tests.bat`, `run_all_mm_with_stress.bat`, and this README. It **does not overwrite** any RTL, prior testbench, or existing runner. The verified `work/single_master` folder remains unchanged.

## Run from Windows Command Prompt

```bat
cd /d "E:\UT Austin\Coursework\Fall 2026 Courses\VLSI 1\Project\GitRepo\VLSI_FINAL_PROJ\work\multi_master"
run_stress_tests.bat
```

To run **every** multi-master regression (the previous AR/R, AW/W/B and full-integration suites, followed by this stress suite):

```bat
run_all_mm_with_stress.bat
```

These scripts use `-g2005` and `-DMM_TEST_NM=2/3/4` for compatibility with the installed older Icarus Verilog; no `-P` flag and no SystemVerilog testbench features are needed. Outputs, including `mm_stress_nmN.log` and compile logs, are under `build/` (ignored by Git if the existing `.gitignore` is in place). A VCD file `mm_stress.vcd` is produced in the current directory; it should not be committed.

## Cases in `tb_mm_stress.v`

1. **AR FIFO full and fairness.** Fill all master-local AR FIFOs to their four-entry capacity while slave 1 is stalled; verify a fifth AR stalls, release the slave, check 5 requests/master are accepted exactly once and slave-side extended IDs follow a round-robin sequence. Return all R responses with intermittent master backpressure; verify originating master, original RID, data, and completion count.
2. **AW FIFO full and fairness.** Fill all four-entry AW FIFOs while slave 1 is stalled and hold a fifth AW. Drain writes by granting one single-beat burst at a time. Stall every W beat and B response, check WLAST-driven FIFO advancement, extended WID/BID routing, strict rotation across competing masters, and all B completions.
3. **Simultaneous long bursts.** Drive a 16-beat write for master 0 to slave 0 and an 8-beat write for master 1 to slave 2, *concurrently* with 16- and 8-beat reads (slaves 1 and 3). Apply deterministic periodic W and R stalls. Check every accepted WDATA, RDATA, original/extended ID, and WLAST/RLAST; confirm overlapping W/R transfers and subsequent B responses.
4. **Reset with multiple outstanding transactions.** Create a pending B for master 1, a partially transmitted four-beat W burst for master 0, stalled R and B, and AR/AW queued for multiple masters. Assert reset; confirm valid suppression and queue clearing. Then reuse IDs on different destination slaves, complete fresh AR/R and AW/W/B exchanges, and verify recovery.

## What a passing run means

The script checks for a specific successful summary and explicitly rejects timeouts and test assertions. This is **directed verification**, not exhaustive AXI3 conformance or a formal proof. Only `NS=4`, `AXI_DATA_WIDTH=32` and `NM=2,3,4` are covered here. The testbench supplies protocol-compliant source/slave behavior; malformed input and constrained-random coverage are separate projects. AXI3 write-data interleaving is intentionally out of scope.

## Troubleshooting

- **Compilation failure:** open `build/mm_stress_nmN_compile.log` and share the first error and line number.
- **Assertion failure or timeout:** open `build/mm_stress_nmN.log` and share its final messages, or the full file.
- **Clean up before committing:** stage only `.v`, `.bat`, `.md` files. Do not stage generated `.vvp`, `.vcd`, or `build/` outputs.
- Run on the Git branch `feature/multi-master`, not `baseline/single-master-verified`.
