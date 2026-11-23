# AXI3 multi-master full five-channel integration — Phase 3

## Files added (nothing replaced)

- `rtl/axi_mm_interconnect.v`: top-level for the AR/R and AW/W/B modules.
- `tb/tb_mm_full.v`: simultaneous 5-channel directed integration testbench.
- `run_full_tests.bat`: executes integrated test for `NM=2,3,4`.
- `run_all_mm_tests.bat`: runs existing AR/R, AW/W/B, and new integrated regressions.

**Keep** the existing `rtl/axi_mm_read_path.v`, `rtl/axi_mm_write_path.v`,
`rtl/addrdecoder.v`, `rtl/sync_fifo.v`, `rtl/axi_id_tracker.v`, and both
existing testbenches in place. The new RTL does **not** modify any of these.

## Requirements

Windows Command Prompt, Icarus Verilog (`iverilog`, `vvp`) on PATH. Supports
older Icarus with `-g2005` and `-DMM_TEST_NM`, not `-P`.

From `VLSI_FINAL_PROJ`:

```cmd
cd work\multi_master
run_full_tests.bat
```

To rerun **all three** regression suites:

```cmd
run_all_mm_tests.bat
```

Run the integrated 2-master configuration manually:

```cmd
iverilog -g2005 -Wall -s tb_mm_full -DMM_TEST_NM=2 -o build\mm_full_nm2.vvp rtl\addrdecoder.v rtl\sync_fifo.v rtl\axi_id_tracker.v rtl\axi_mm_read_path.v rtl\axi_mm_write_path.v rtl\axi_mm_interconnect.v tb\tb_mm_full.v
vvp build\mm_full_nm2.vvp
```

## Test scenarios

1. **Same slave, all masters:** concurrent AR and AW requests with matching
   *original* IDs, held requests while slave is stalled, independent
   round-robin arbitration of AR and AW, two-beat W bursts, and simultaneous
   accepted R and W beats. B responses complete in reverse master order with
   B backpressure. Extended IDs distinguish masters at the slave interface.
2. **Parallel destinations:** master 0 and master 1 issue AR and AW to
   different slaves concurrently; simultaneous W and R transfers and B
   completions have no cross-master data or ID mixup.
3. **Reset and recovery:** pending read/write requests are cleared, and new
   read/write transactions using the same IDs complete afterward.

The bench produces `mm_full.vcd` in the current working folder. Detailed logs
are saved under `build\`.

## Architectural notes / scope

- `NM` is parameterized, and the supplied test configurations are 2, 3, 4.
- `NS=4` is required by the reused address decoder.
- Slave-facing ARID/AWID/WID/RID/BID width is `AXI_ID_WIDTH +
  max(1,ceil(log2(NM)))`. Masters use original IDs only. Slave models must
  return extended IDs correctly.
- Read and write transaction tracking are separate (one tracker/channel per
  master). AW holds write-burst ownership until its accepted final W beat.
- Burst-level write routing deliberately does not support AXI3 W interleaving.
- AXI locked/exclusive transaction semantics and full compliance/corner-case
  coverage are **not** implemented or claimed. This is coursework development
  RTL with directed verification, not a production AXI crossbar.
- No formal verification or local simulator was available when packaged;
  simulation results must be confirmed on the user's Icarus installation.

## Git hygiene

Do not commit `build/`, `*.vcd`, `*.vvp`, or simulator logs. Keep the verified
`work/single_master/` baseline unchanged. Use `feature/multi-master` branch.
