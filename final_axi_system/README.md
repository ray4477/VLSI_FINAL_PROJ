# Final AXI master–interconnect–slave implementation

This folder is a **self-contained copy** of the working complete-system RTL and the two end-to-end regression testbenches. It intentionally does not change `src/`, `tb/`, or any existing `work/` directories.

## Design source (`rtl/`)

- `master.v`, `slave.v`: teammates' source modules
- `axi_full_system.v`: complete parameterized master–interconnect–slave top level
- `axi_mm_interconnect.v`: all five channels combined
- `axi_mm_read_path.v`: AR/R multi-master arbitration and routing
- `axi_mm_write_path.v`: AW/W/B arbitration and routing
- `addrdecoder.v`, `axi_id_tracker.v`, `sync_fifo.v`: shared helpers

The primary integrated top-level module is **`axi_full_system`**. The standard tested configuration is 4 slaves, 32-bit address and data, and 4-bit IDs at the master side. The supplied regression scripts test `NM=2`, `NM=3`, and `NM=4`. This design targets the team's implemented subset of AXI3, not a claim of full AXI3 specification compliance.

## Tests (`tb/`)

- `tb_axi_full_system.v`: end-to-end functional integration regression
- `tb_axi_full_system_stress.v`: end-to-end stress regression
- `axi_full_system_stress_dut.v`: **test-only wrapper** to inject realistic AW and W stalls; this file is **not** a production RTL module

No intermediate unit-test benches or the original point-to-point master/slave test are included.

## Running the tests on Windows

From this folder, with `iverilog` and `vvp` in `PATH`:

```cmd
run_all_full_system_tests.bat
```

Or run each suite independently:

```cmd
run_full_system.bat
run_full_system_stress.bat
```

All scripts invoke the installed Icarus Verilog with `-g2005` and `-DMM_TEST_NM` and automatically test 2, 3, and 4 masters. Generated `build/` outputs and waveforms are ignored by Git. Re-run the scripts after copying this snapshot to a new branch, even if the source tests previously passed in `work/full_system/`.

## Version notes

The stress testbench and test-only wrapper come from the **Phase 6.3 W-stall-gate correction** (the version reported passing in user simulations). The stress runner is the Phase 6.2 runner that explicitly compiles the stress wrapper. All nine RTL files come unchanged from the earlier complete-system integration package. This curated snapshot has not been separately simulated by this packaging process.

## Lab 3 ARM and TinyML integration

The [Lab 3 AXI SoC](lab3/README.md) connects the course ARM core, TinyML, and
boot RAM through this interconnect and includes an end-to-end regression.

## AXI and Wishbone bus benchmark

From this directory, with Icarus Verilog, VCS, or Vivado XSim on `PATH`:

```sh
./run_bus_benchmark.sh 100 > bus_benchmark.csv
```

The optional argument is the clock frequency in MHz used to convert measured
bytes per cycle to decimal MB/s. The script produces one row per implementation
and workload after both simulations pass their response and data checks.

The benchmark drives the project AXI3 interconnect and a two-master,
round-robin Wishbone B4 pipelined reference. Both paths target the same
32-bit memory model through their respective interfaces. The comparison
covers one target and uses synthetic bus masters. It does not exercise the
Lab 3 ARM or its Wishbone interface.

Each master issues 32 groups with one idle cycle between groups. A group is
one word or 16 sequential words. Reported group latency includes the first
cycle the request is offered through the final response, including time
spent waiting for arbitration or memory service. Throughput includes gaps
between groups and excludes memory setup and write readback. In mixed
traffic, master 0 reads and master 1 writes. In `mixed_stalled`, the memory
admits no beats for two consecutive cycles out of every eight.
