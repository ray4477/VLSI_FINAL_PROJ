The Lab 3 AXI3 integration connects the course ARM core to boot RAM and the TinyML accelerator. The ARM bridge issues one 32-bit AXI transaction per access. It delays the next ARM clock phase while that transaction is outstanding. TinyML runs on the system clock, so computation can continue after the ARM receives the command write response.

# System architecture

```mermaid
flowchart LR
    ARM[Course ARM core] <--> Bridge[ARM bus bridge]
    Bridge <--> Master[AXI3 master]
    Master <--> Fabric[AXI interconnect]
    Fabric <--> RAM[Boot RAM]
    Fabric <--> Wrapper[TinyML AXI wrapper]
    Wrapper <--> TinyML[TinyML core and FIFOs]
```

`lab3_axi_soc.v` wires the system together. The ARM exposes an address bus, a shared data bus, and read/write controls. `arm_bus_bridge.v` translates those signals into requests to `axi3_master`. The interconnect routes instruction fetches and ordinary memory accesses to RAM and memory-mapped peripheral accesses to `axi_tinyml.v`. ARM code uses ordinary `LDR` and `STR` instructions.

# Address map

| ARM address | AXI byte address | Operation |
| - | - | - |
| `0x0000_0000`–`0x0000_FFFF` | Same window, aligned to a word | Access 64 KiB of RAM |
| `0x0001_0000` | `0x4000_0000` | Push one activation word |
| `0x0001_0001` | `0x4000_0004` | Push one weight word |
| `0x0001_0002` | `0x4000_0008` | Submit a compute command |
| `0x0001_0003` | `0x4000_000C` | Read accelerator status |
| `0x0001_0004` | `0x4000_0010` | Read and pop one result |

The bridge maps the five consecutive ARM peripheral addresses to five word-aligned AXI addresses. The TinyML status word exposes `busy` at bit 0 and the result FIFO’s empty and full flags at bits 1 and 2.

# AXI handshakes and ARM clock phases

Each channel transfers on a rising edge of `clk` when its `VALID` and `READY` signals are both high. A load or instruction fetch sends an address on `AR` and receives data and status on `R`. A store sends the address on `AW` and the payload and byte strobes on `W`, then receives the status on `B`. The ARM initiator sets `ARLEN` and `AWLEN` to zero for a single beat, and sets `ARSIZE` and `AWSIZE` to `2` for four bytes per beat.

The bridge generates the two non-overlapping ARM clock phases, `phi1` and `phi2`, from the free-running system clock. Each phase stays high for 12 system-clock cycles. When a bus access needs more time, the bridge extends the gap with both phases low.

- **Read or instruction fetch.** The bridge waits for `read_done`, latches the response word, and drives it on the ARM data bus before raising `phi1`. The ARM samples the data on the rising edge of `phi1`.

- **Write.** After `phi1` falls, the bridge captures the ARM address and data and launches the AXI write. It waits for `write_done` before raising `phi2`.

- **TinyML compute.** An `OKAY` response on `B` confirms that the command write was accepted. The ARM can proceed while TinyML computes. The bridge, fabric, RAM, and TinyML all continue to receive `clk` during ARM wait periods.

A result read with an empty FIFO returns `SLVERR`. An unmapped address returns `DECERR`. The bridge latches `bus_error` on an unsuccessful AXI response and holds it high until reset.

# Following the result in a waveform

At the TinyML wrapper, `select_read` qualifies the accepted peripheral read. For a result read, the wrapper captures `peripheral_read` from the core’s `PRDATA`, and the core pops its result FIFO. The interconnect carries the registered response to `m_axi_rdata`. Find the `AR` handshake at `0x4000_0010`, then inspect `m_axi_rdata` on the corresponding rising edge with `m_axi_rvalid && m_axi_rready` and `m_axi_rresp == 2'b00`. The internal data probe shows the peripheral-side value at capture. The AXI handshake shows the value delivered on the bus.

The Lab 3 regression checks TinyML results `0x0000_3F4C` and `0xFFFF_FFB1` in ARM registers. It also checks an ARM store and load of `0x0000_005A` at RAM address `0x0000_0200`. For a burst waveform, use Test B in the standalone AXI functional bench, which performs four-beat writes and reads. The Lab 3 ARM initiator uses single-beat accesses.

# Saving the AXI and Wishbone benchmark CSV

Run this from the integrated `final_axi_system` directory with Icarus Verilog (`iverilog` and `vvp`) available. The `100` argument sets the clock frequency in MHz used to convert measured bytes per cycle to MB/s.

```bash
SIMULATOR=iverilog ./run_bus_benchmark.sh 100 > bus_benchmark.csv
```

The CSV goes into the shell’s current directory. The runner prints the header and 16 workload rows after both simulations pass. Check the command’s exit status and confirm that `wc -l bus_benchmark.csv` reports `17`. If the file is empty, read the simulator error printed in the terminal. VCS and Vivado XSim are also supported when their environments are available.

The benchmark compares this project’s AXI3 interconnect with a pipelined Wishbone B4 reference. Synthetic masters drive both implementations against the same memory model. This measures bus-level throughput and latency under the selected workloads. Lab 3 end-to-end verification uses `lab3/run_test.sh`.

# Source files

`lab3/README.md`, `lab3/lab3_axi_soc.v`, `lab3/arm_bus_bridge.v`, `lab3/axi_tinyml.v`, `lab3/lab3_tinyml_core.sv`, `lab3/tb_lab3_axi_soc.sv`, and `run_bus_benchmark.sh`.

Earlier walkthrough and discussion. [Lab 3 AXI implementation conversation](codex://threads/01a22e4c-10e5-78e1-8d57-92e12bcd5f94)
