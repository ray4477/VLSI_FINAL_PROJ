# OpenRAM SRAM macro for axi3_slave

Each slave's backing store can be an OpenRAM-generated hard macro instead of
flip-flops. The RTL hook is `rtl/slave_mem.v`: by default it is a behavioral
`reg` array; with `USE_SRAM_MACRO` defined it instantiates `sram_256x32_1rw1r`.

## Macro

| | |
|---|---|
| Config | `sram_256x32.py` |
| Size | 256 words x 32 bits, 8-bit write mask (matches `MEM_ADDR_W = 8`, `WSTRB`) |
| Ports | port 0 read/write (used for AXI writes), port 1 read-only (AXI reads) |
| Technology | FreePDK45 (same base as gscl45nm) |
| Area | 35,392 um^2 (234.6 x 150.9 um) per macro |
| Timing | analytical model only (`analytical_delay = True`): clk-to-dout ~0.32 ns, setup ~0.009 ns. Optimistic placeholder, not SPICE-characterized. |
| DRC/LVS | not run (`check_lvsdrc = False`) |

Files in `macro/`:

| File | Used by |
|---|---|
| `sram_256x32_1rw1r.v` | simulation (behavioral model) |
| `sram_256x32_1rw1r_TT_1p0V_25C.lib` | timing/area; convert to `.db` for DC, used directly by Innovus |
| `sram_256x32_1rw1r.lef` | APR (load after `apr/gscl45nm.lef`); layers metal1-metal4, pins vdd/gnd |
| `sram_256x32_1rw1r.gds` | merged into final layout at `streamOut` |
| `sram_256x32_1rw1r.lvs.sp`, `.sp` | LVS / SPICE netlist |
| `sram_256x32_1rw1r.html` | datasheet |

## Using it

1. Make the `.db` once (on the ECE servers):

   ```bash
   cd final_axi_system/sram
   lc_shell -f lib2db.tcl
   ```

2. Synthesize with the macro: `synthesis/syn.tcl` has `set USE_SRAM_MACRO 1`
   (set to 0 for the flip-flop memory).

3. Simulate with the macro model (MEM_ADDR_W must be 8):

   ```bash
   iverilog -g2005 -DUSE_SRAM_MACRO ... rtl/slave_mem.v rtl/slave.v ... sram/macro/sram_256x32_1rw1r.v ...
   ```

## Notes

- The macro's `dout` is only valid in the cycle after a read (OpenRAM's model
  drives X after every clock edge), so `slave_mem` keeps a 32-bit hold
  register to keep `RDATA` stable while `RVALID && !RREADY`.
- Regenerating: OpenRAM is not needed for normal use. To regenerate, run
  `python3 <OpenRAM>/sram_compiler.py sram_256x32.py` from a local (non-sshfs)
  directory with `use_nix = False`; it takes about 3 minutes.
