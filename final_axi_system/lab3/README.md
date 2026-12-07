# Lab 3 ARM, TinyML, and RAM over AXI

`lab3_axi_soc` connects the course ARM core to the existing AXI3 master and
interconnect. The ARM bridge issues one 32-bit transaction per access and
holds the ARM clocks between phases while waiting for a response. The AXI
fabric, RAM, and TinyML keep running on `clk`. The active-low input `resetn`
resets the fabric. The bridge releases the ARM reset after two phase pairs.

## Address map

| ARM byte address | AXI byte address | Target |
| --- | --- | --- |
| `0x0000_0000–0x0000_FFFF` | Same window, aligned to a word | 64 KiB RAM |
| `0x0001_0000` | `0x4000_0000` | Activation FIFO write |
| `0x0001_0001` | `0x4000_0004` | Weight FIFO write |
| `0x0001_0002` | `0x4000_0008` | Command write |
| `0x0001_0003` | `0x4000_000C` | Status read |
| `0x0001_0004` | `0x4000_0010` | Result read and pop |

RAM uses the Lab 3 word-oriented memory interface. TinyML accepts single-beat
word transactions. Unmapped ARM accesses return `DECERR`. Unsupported
peripheral accesses, full input queues, and empty result reads return
`SLVERR`. The top's `bus_error` output stays high after an AXI error until
reset.

## Run the regression

Run `final_axi_system/lab3/run_test.sh` from the repository root. It uses
Icarus Verilog if available, or VCS with its normal license environment.
Set `SIMULATOR=vcs` to select VCS explicitly. The runner uses `../lab3` by
default and accepts a Lab 3 root as its first argument. It reads the ARM
and course cell models under `rtl/`, reuses the Lab 3 FIFO and MAC RTL,
and boots the 83-word `images/mem.data` program. The test checks both
TinyML results and appends an ARM RAM store/load check in simulation.

## Run interactively in VCS

From `final_axi_system/lab3`, run `./run_test.sh --gui` in a terminal with
VCS loaded and a working graphical display. If you supply a custom Lab 3 root,
put it after `--gui`. The script builds with debug access, opens the GUI, and
prints the build directory. In the GUI, add the signals you want to see to the
waveform window, then run the simulation. To reopen it later, change to the
printed directory and run `./simv -gui &`.

Set `RAM_INIT_FILE` on `lab3_axi_soc` to boot another hexadecimal memory
image.

## Verify AXI transactions in the waveform

In the Lab 3 simulation, add `clk` and `resetn` from `tb_lab3_axi_soc`,
then add the master-side `m_axi_*` signals from `tb_lab3_axi_soc.dut`.
After `resetn` goes high, a channel transfers on every rising edge of
`clk` with both `VALID` and `READY` high. Count those edges to count beats.
While `VALID` is high and `READY` is low, check that `VALID` and the channel
payload stay stable through the edge that completes the handshake.

| Channel | Signals after `m_axi_` | What to check |
| --- | --- | --- |
| Write address | `awvalid`, `awready`, `awaddr`, `awlen`, `awsize`, `awburst` | One handshake provides the start address and burst settings. |
| Write data | `wvalid`, `wready`, `wdata`, `wstrb`, `wlast` | Count accepted beats. `wstrb` selects the byte lanes, and `wlast` is high on the final beat. |
| Write response | `bvalid`, `bready`, `bresp` | One response handshake follows the final accepted write beat. `bresp = 2'b00` means `OKAY`. |
| Read address | `arvalid`, `arready`, `araddr`, `arlen`, `arsize`, `arburst` | One handshake provides the start address and burst settings. |
| Read data | `rvalid`, `rready`, `rdata`, `rresp`, `rlast` | Check data and `rresp = 2'b00` on each accepted beat. `rlast` is high on the final beat. |

`AWLEN` and `ARLEN` encode the number of beats minus one. `AWSIZE` and
`ARSIZE` encode the base-2 logarithm of bytes per beat, so `2` means four
bytes per beat. A `BURST` field of `2'b01` selects incrementing addresses
(`INCR`).

### Lab 3 RAM write and read

Near the end of the Lab 3 run, find the `awaddr = 0x0000_0200` handshake.
The write sends `wdata = 0x0000_005A` with `wstrb = 4'hF` and receives an
`OKAY` response. The subsequent read handshakes at `araddr = 0x0000_0200`
and returns `rdata = 0x0000_005A`. The ARM initiator drives `awlen` and
`arlen` to zero, so `wlast` and `rlast` are high on their respective sole
data beats. See the [Lab 3 testbench](tb_lab3_axi_soc.sv).

### Four-beat write and read bursts

Run the standalone AXI functional regression. On Windows, run
[`run_full_system.bat`](../run_full_system.bat) from `final_axi_system/`
with Icarus Verilog on `PATH`. The bench writes `full_system.vcd` in the
simulation working directory. Open it in your waveform viewer and find
**TEST B** traffic under `tb_axi_full_system.dut`.

Use the uppercase `M_AXI_*` signals and follow master 0, which occupies
bit 0 of the handshake vectors and the low slice of each payload bus.
Find the write and subsequent read at `0x4000_0200`. Their address
handshakes carry `AWLEN` or `ARLEN` of `3` and `AWBURST` or `ARBURST`
of `2'b01`. Count four accepted `W` beats and four accepted `R` beats,
with `WLAST` and `RLAST` high on the fourth beat of their respective
channels. The read data should match the write data in order. See the
[standalone functional testbench](../tb/tb_axi_full_system.v).
