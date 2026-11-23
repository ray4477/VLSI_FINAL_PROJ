# AXI3 Multi-Master Extension — Milestone 1 (AR/R)

**This folder is a new, independent development workspace.** Leave `work/single_master/` untouched. It contains the existing verified RTL/testbench snapshot.

## Contents

```
work/multi_master/
  rtl/
    axi_mm_read_path.v     # NEW: parameterized AR and R datapaths
    addrdecoder.v          # Unchanged copy from the saved single-master RTL
    sync_fifo.v            # Unchanged copy from the saved single-master RTL
    axi_id_tracker.v       # Unchanged copy from the saved single-master RTL
  tb/
    tb_mm_ar_r.v           # NEW: directed NM=2/3/4 read-path test
  run_ar_r_tests.bat       # Compiles and checks all three configurations
  README.md
```

## Design

- Supports **parameterized `NM`** (2, 3, 4 configurations exercised by the directed testbench).
- `NS=4` for the existing top-two-address-bit decoder (`00`, `01`, `10`, `11`). This milestone does **not** claim an arbitrary-slave address map.
- Master-facing `ARID` / `RID` remain `AXI_ID_WIDTH` wide (default 4).
- Slave-facing `ARID` / `RID` are **`EXT_ID_WIDTH = AXI_ID_WIDTH + MASTER_ID_WIDTH`** wide, where `MASTER_ID_WIDTH = max(1, ceil(log2(NM)))`.
- The interconnect, not the master device, assigns a master-port number. Slave ARID is `{master_port, original_arid}`. On R, upper bits select the master; lower bits become its original RID.
- **Each master** has its own 4-entry AR FIFO and same-ID same-slave tracker (`D=4`). Master input ARREADY is independent of the slave's immediate ARREADY while that FIFO has space.
- **Each slave** has an independent round-robin AR arbiter: distinct slaves can accept addresses concurrently. Selection is held stable during `ARVALID && !ARREADY`; fairness rotates after an accepted AR beat.
- Each master receives R data through a per-master, round-robin selection among slave responses tagged for it. A stalled R beat retains its slave selection until accepted.
- RLAST with RVALID/RREADY retires the corresponding master's local ID tracker entry.

## Run tests on Windows

From the repository root:

```cmd
cd work\multi_master
run_ar_r_tests.bat
```

The script selects each test configuration using `-DMM_TEST_NM=N` (supported by older Icarus Verilog versions that do not accept `-P`). It compiles with `iverilog -g2005`, runs with `vvp`, and validates a zero-failure success banner for each of `NM=2`, `NM=3`, and `NM=4`. Per-run logs and compiled VVP files are in `build/`.

You can also start with just **NM=2** from inside `work\multi_master`:

```cmd
if not exist build mkdir build
iverilog -g2005 -Wall -s tb_mm_ar_r -DMM_TEST_NM=2 -o build\mm_ar_r_nm2.vvp rtl\addrdecoder.v rtl\sync_fifo.v rtl\axi_id_tracker.v rtl\axi_mm_read_path.v tb\tb_mm_ar_r.v
vvp build\mm_ar_r_nm2.vvp
```

The test checks: two or more masters using the same ID at the same destination; slave-side AR backpressure; held AR fields; two complete round-robin rotations; parallel AR transfers to different slaves; extended ID identification; concurrent R responses for different masters; stable RDATA/RID through a stall when a competing response arrives; and tracker retirement.

## Important boundaries

**This is not a complete multi-master AXI3 implementation.** The AW/W/B channels, no-interleaving write ownership, and complete full-duplex integration are next stages. Neither full AXI3 compliance nor all reset/ordering cases are proven by these tests.

The slave models must accept/return extended IDs and maintain AXI3 protocol stability of their R response while stalled. Invalid/unmapped AR addresses currently cause ARREADY low rather than a DECERR transaction. This first module assumes the `NS=4` decoder mapping, where the top two address bits choose the slave.

No changes are made to `src/`, `tb/`, or `work/single_master/`. After verifying this milestone, proceed to parameterized AW arbitration, per-slave master-aware IDs, burst-owner W routing, and BID-based B demultiplexing.
