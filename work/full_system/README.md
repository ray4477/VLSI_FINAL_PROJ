# End-to-end AXI full-system integration — first functional milestone

This standalone folder connects the **original master and slave from the teammate's `master_slave_sources.zip`** to the multi-master AR/R + AW/W/B interconnect that passed the earlier independent regressions. The original source modules are copied unchanged; no changes to `src/`, `work/single_master/`, or `work/multi_master/` are required.

## Structure

- `rtl/master.v` — teammate's `axi3_master` (unchanged)
- `rtl/slave.v` — teammate's `axi3_slave` (unchanged)
- `rtl/axi_mm_read_path.v`, `axi_mm_write_path.v`, `axi_mm_interconnect.v` — saved multi-master modules (unchanged)
- `rtl/addrdecoder.v`, `sync_fifo.v`, `axi_id_tracker.v` — saved dependency modules (unchanged)
- `rtl/axi_full_system.v` — **new** top-level wrapper instantiating `NM` masters, `NS` slaves, and the crossbar
- `tb/tb_axi_full_system.v` — **new** end-to-end 2/3/4-master testbench
- `tb/tb_master_slave_original.v` — teammate's original point-to-point testbench (copied unchanged)
- `run_full_system.bat` — compiles and checks `NM=2,3,4` on Windows Icarus (`-g2005`, `-DMM_TEST_NM`)
- `run_original_point_to_point.bat` — optional independent test of teammate master/slave pair

## Run

Extract the package under your repository's root (`VLSI_FINAL_PROJ/`). In **Command Prompt** at the repository root:

```cmd
cd work\full_system
run_full_system.bat
```

For the teammate's original point-to-point test (no interconnect):

```cmd
run_original_point_to_point.bat
```

Review `build/full_system_nm2.log`, `...nm3.log`, `...nm4.log` if any test fails. The testbenches are **not yet confirmed by execution in the assistant environment**; the first Icarus run on your PC is necessary. The batch script checks for a success banner, zero-failure summary, and unexpected errors.

## Parameters and interfaces

- `NM=2,3,4` tested by the new script; design is parameterized but other values are not verified here.
- `NS=4` is the supported decoder map, selected by address `[31:30]`: `00` -> Slave 0, `01` -> Slave 1, `10` -> Slave 2, `11` -> Slave 3.
- Master-facing original AXI ID width remains 4 bits. Slave-facing IDs are **5 bits at NM=2** and **6 bits at NM=3 or 4** (`EXT_ID_WIDTH = AXI_ID_WIDTH + ceil(log2(NM))`). The teammate's slave is instantiated with `.AXI_ID_WIDTH(EXT_ID_WIDTH)` to echo these IDs correctly.
- Each master has independent user-side `write_start`, write parameters, supplied write data/strobes, `write_beat_accepted`, `write_done`, and analogous read signals. These are flattened over `NM` like the crossbar bus: port `m` occupies `[m*WIDTH +: WIDTH]`.
- For this initial integration the reset and clock are shared by every module.
- Each slave has its own independent internal word-addressed memory (`MEM_ADDR_W=10`); low address bits index the memory. Writes followed by reads must use the same slave and low address.
- Master's user-side `write_data_in` must advance **only after `write_beat_accepted`**, holding stable otherwise. The new testbench provides that behavior.

## New testbench coverage

1. All masters write and read different slaves in parallel; verify data.
2. All masters compete for the **same slave**, using the **same original AXI ID=3** and four-beat INCR bursts; verify B completion and readback per master.
3. Master 0 reads while master `NM-1` writes another slave for eight beats; verify both complete and data remains correct.

These are system-level **functional tests**, not an AXI3 compliance certification. The earlier Phase 5 review identified a possible AW/W dependency with some slave implementations, but **this particular slave asserts AWREADY independently of WVALID** and therefore doesn't trigger that deadlock scenario. We intentionally leave the original RTL untouched for now.

## Note on the teammate's original `src/main.v`

It instantiates `axi3_master` with only clock/reset connected and has `NM=1`. Consequently it is not a complete functional top. Rather than modifying your teammate's files, `axi_full_system.v` is the new, standalone complete top module.

## Git

Keep this integration under a separate branch or commit on `feature/multi-master` after simulation succeeds. Don't replace `src/main.v` or merge into `master` until the combined system tests pass and the team approves.
