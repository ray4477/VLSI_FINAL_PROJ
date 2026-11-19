# Verified single-master AXI3 interconnect baseline

This folder is a **self-contained snapshot of the single-master design** created before multi-master arbitration work. Copy the entire `work/single_master/` folder into your Git working tree; it does not modify `src/` or `work/integration/`.

## Design

- One AXI master (`NM=1`), four slaves (`NS=4`) in the tested configuration.
- Default 32-bit addresses and data, 4-bit AXI transaction IDs.
- AR request FIFO and read ID tracker; R fixed-priority arbitration with response-selection hold while stalled.
- AW request FIFO and separate write ID tracker; W data sent one burst at a time in AW order (**no write-data interleaving**); B response arbitration with hold under backpressure.
- The integrated `rtl/axi_interconnect.v` instantiates `rtl/axi_write_path.v`; supporting modules `sync_fifo.v`, `addrdecoder.v`, and `axi_id_tracker.v` are included here, with no paths outside this folder needed.
- This snapshot includes the corrected AR FIFO input permission gating and R-channel selection hold.

The design was verified in a prior conversation using **Icarus Verilog on Windows**, not in the packaging environment. The reported checks are directed functional checks, not formal proof of AXI3 compliance.

## Folder layout

```
work/single_master/
  rtl/
    addrdecoder.v
    sync_fifo.v
    axi_id_tracker.v
    axi_write_path.v
    axi_interconnect.v
  tb/
    tb_axi_write_path.v
    tb_axi_full_smoke.v
    tb_r_backpressure.v
    tb_ar_r_smoke.v
    tb_fifo_full.v
    tb_long_bursts.v
    tb_reset_outstanding.v
  run_tests.bat
  .gitignore
  README.md
```

## Running all tests (Windows Command Prompt)

Install Icarus Verilog and ensure `iverilog` and `vvp` are in PATH. Open Command Prompt and run:

```
cd /d "C:\path\to\VLSI_FINAL_PROJ\work\single_master"
run_tests.bat
```

Alternatively run `work\single_master\run_tests.bat` from your repository root; the batch file switches to its own folder.

The script compiles each testbench using `-g2005 -Wall`, runs it, checks both its success message and a `0 FAIL` summary, and returns a nonzero status when a test fails. It writes transcripts and compiled `.vvp` files under `build/`. GTKWave `.vcd` files are generated in this folder, and ignored by Git.

**Note:** The snapshot `tb_axi_write_path.v` has only a compatibility edit to replace `$fatal` with `$display` and `$finish`, matching the workaround previously used for Icarus Verilog 0.9.7. The batch file checks the actual PASS/FAIL summary so a failing test cannot be mistaken for a successful run just because `$finish` exits normally.

## Previously reported results (from user-run simulations)

| Testbench | Reported checks |
|---|---:|
| `tb_axi_write_path` (standalone write path) | 68 PASS, 0 FAIL |
| `tb_axi_full_smoke` (combined AR/R + AW/W/B) | 38 PASS, 0 FAIL |
| `tb_r_backpressure` | 23 PASS, 0 FAIL |
| `tb_ar_r_smoke` (original read regression) | 23 PASS, 0 FAIL |
| `tb_fifo_full` | 138 PASS, 0 FAIL |
| `tb_long_bursts` (8- and 16-beat bursts) | 1,188 PASS, 0 FAIL |
| `tb_reset_outstanding` | 91 PASS, 0 FAIL |
| **Total** | **1,569 PASS, 0 FAIL** |

Some checks cover overlapping behaviors. The included RTL is reconstructed from the specific versions shared and used during the integration and regression steps. Re-run `run_tests.bat` in this exact directory to establish a new reproducible baseline.

## How to preserve in Git

From the repository root:

```
git status
git add work/single_master
git diff --cached --stat
git commit -m "Archive tested single-master AXI3 RTL and testbenches"
git push origin master
```

On a shared repository, consider a backup branch instead of pushing directly to `master` if that is your team's workflow. Do not commit `build/`, `.vvp`, `.vcd`, or simulation logs.

## Reference snapshot provenance

- `axi_interconnect.v` / `tb_r_backpressure.v`: R-backpressure-fix package (after previous combined test and loop-variable fix).
- `axi_write_path.v` / `tb_axi_full_smoke.v`: combined-integration workspace package (the write RTL remained unchanged through subsequent verification).
- `addrdecoder.v`, `sync_fifo.v`, `axi_id_tracker.v`, `tb_ar_r_smoke.v`: original shared project ZIP.
- `tb_axi_write_path.v`: standalone-write starter package, with the Icarus 0.9.7 `$fatal` compatibility edit described above.
- `tb_fifo_full.v`, `tb_long_bursts.v`, `tb_reset_outstanding.v`: respective directed test packages.

**Out of scope in this snapshot:** Multi-master support, exhaustive AXI3 compliance, synthesis, place-and-route, and any unverified hardware master/slave integration.
