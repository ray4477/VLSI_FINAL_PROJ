# Parameterized AXI3 multi-master write path — Phase 2

This package **adds** a write-only development module and an independent testbench. It does not replace or modify the passing Phase 1 `axi_mm_read_path.v`, the single-master baseline, or the repository's `src/` files.

## Included files

- `rtl/axi_mm_write_path.v`: AW/W/B for parameterized `NM`, four slaves (`NS=4`), parameterized AXI widths.
- `tb/tb_mm_aw_w_b.v`: directed verification for `NM=2`, `NM=3`, `NM=4`.
- `run_aw_w_b_tests.bat`: Windows Command Prompt regression runner compatible with old Icarus (`-g2005`, `-DMM_TEST_NM`).

The module relies on the **existing** `rtl/addrdecoder.v`, `rtl/sync_fifo.v` and `rtl/axi_id_tracker.v` from Phase 1. Make sure the Phase 1 package is already extracted.

## Run

From the repository root:

```cmd
cd work\multi_master
run_aw_w_b_tests.bat
```

To run only `NM=2` in this directory:

```cmd
if not exist build mkdir build
iverilog -g2005 -Wall -s tb_mm_aw_w_b -DMM_TEST_NM=2 -o build\mm_aw_w_b_nm2.vvp rtl\addrdecoder.v rtl\sync_fifo.v rtl\axi_id_tracker.v rtl\axi_mm_write_path.v tb\tb_mm_aw_w_b.v
vvp build\mm_aw_w_b_nm2.vvp
```

The batch runner saves per-configuration compile logs and simulation logs under `build/` and exits nonzero if a configuration does not pass. Simulation writes `mm_aw_w_b.vcd` into the working directory; do not commit VCD/VVP files.

## Architecture

- Each master has an independent four-entry AW FIFO and original-ID write tracker. An AW request enters the FIFO on master `AWVALID && AWREADY`.
- Each slave has a round-robin AW arbiter and holds a stalled address stable. After accepting an AW, that slave is reserved for the selected master until the final W handshake.
- Each master can have **only one active W burst at a time** (its AW FIFO head). Different masters can send data concurrently to *different* slaves. Bursts are **never interleaved** at a slave. Later AW requests may queue but are not granted to that slave while its W burst is active.
- AW/W IDs on the slave side are `{master_index, original_id}`. Returned BIDs must preserve this prefix. The interconnect strips it on the master side and routes the response to the correct master.
- A FIFO head is popped only on the accepted final W beat; the corresponding ID tracker retires only on an accepted B response. Independent slave B responses to one master are arbitrated with a held grant under backpressure.

## Directed tests

1. All `NM` masters contend for slave 1, which initially stalls AW. Verify held AW fields, round-robin grants, serialized two-beat bursts, WDATA/WID/WLAST, and B responses in reverse order.
2. Masters 0 and 1 issue AW to different slaves in parallel, transmit W with independent backpressure, then process multiple B responses to master 1 with held selection when stalled.
3. Assert reset during an active burst; verify a fresh transaction with the same ID completes afterward.

## Boundaries / not yet verified

This is a **development milestone**, not a complete AXI3 compliance claim. It supports the agreed non-interleaved W traffic only. It does not implement AXI3 write-data interleaving, AXI locking/exclusive semantics, a configurable address map for `NS != 4`, error response synthesis for invalid transactions, or a combined five-channel top-level. Additional tests are needed for 16-beat bursts, FIFO full/ID saturation, simultaneous reset races and wider parameter configurations. Slave models must hold BVALID/BID/BRESP stable until a B handshake and produce correctly prefixed IDs.

Next phase: integrate the already-verified `axi_mm_read_path.v` with this write module into a common five-channel top-level and run combined read/write concurrency and corner-case regressions.
