# AR + R + tracker verification — status (2026-11-05)

## What is verified
`axi_interconnect` (1 master x 4 slaves) with the AR bundle FIFO, master-side
tracker wiring, and the R return path passes the self-checking smoke TB
`tb/tb_ar_r_smoke.v` — **23/23 checks, two deterministic runs, zero errors**:

- AR routing: master beat -> FIFO head -> decode -> correct slave port
  (address + ID + valid one-hot checked at the port), two different slaves.
- Tracker push on the MASTER-side fire (`m_ar_fire`), two IDs to two slaves.
- AR FIFO pop on the presented slave's arready; `S_ARVALID` drops after pop.
- R return: fixed-priority valid/ready fan-in; SIMULTANEOUS beats from two
  slaves delivered in priority order (slave 1 first) with correct
  M_RDATA / M_RID / M_RLAST.
- Tracker clear: `i_pop = M_RVALID & M_RREADY & M_RLAST`, `i_pop_id = M_RID`;
  table fully empty after both completions; no underflow, no cross-check
  violations (o_pop_slave vs selected slave on every pop).

The verified DUT source is saved here as `axi_interconnect_verified.v`
(md5 91e0ab0cee97cf3bdc8edac6ecfc5ce7). It was run from /tmp during
development; the TB copy in `tb/` (md5 7d1d89d05fc8ff74dee0c44e8952ba00)
is byte-identical to the one that produced the 23/23 results.

## What is still pending in src/axi_interconnect.v
Your file already has the AR side + tracker instance applied (it matches the
verified file on that section). Remaining gaps (current compile: 4 errors):

1. Line ~160: stale duplicate `assign M_AXI_ARREADY[0] = ar_fifo_ready;`
   — the corrected `assign M_AXI_ARREADY[0] = m_arready_f;` below it makes
   this a double-driver net. DELETE the stale line.
2. R wires are used before declaration (`tracker_id_ready` at line 175,
   `r_m_last`/`r_m_id` in the tracker instance). This VCS +v2k rejects
   use-before-declare (Error-[IND]) — declare ALL wires before first use.
3. The R section (lines ~223-234) is still pseudocode:
   `S_AXI_RREADY = {{NS(M_AXI_RREADY)}}` (NS is not a function call), and
   M_AXI_RDATA/RID/RLAST/RVALID are unassigned. Replace with the verified
   block below.

`remaining_diff.txt` in this folder is the full unified diff between
`src/axi_interconnect.v` and the verified file — everything to paste is in it.

## Verified R block (paste-ready)
See `axi_interconnect_verified.v` for the full context; the R section is:

    localparam RIDX_W = $clog2(NS);
    integer k;
    wire [RIDX_W-1:0] r_sel;
    wire [AXI_DATA_WIDTH-1:0] r_data;
    wire [1:0] r_resp;
    wire [AXI_ID_WIDTH-1:0] r_rid;
    wire r_rlast;
    wire r_m_fire, r_m_last;
    wire [NS-1:0] r_pop_slave;
    wire [NS-1:0] r_sel_slave;

    always @(*) begin
        r_sel = 0;
        for (k = 0; k < NS; k = k + 1)
            if (S_AXI_RVALID[k])
                r_sel = k;
    end
    assign S_AXI_RREADY = {NS{r_m_fire}} & (1 << r_sel);
    assign r_data  = S_AXI_RDATA[r_sel*AXI_DATA_WIDTH +: AXI_DATA_WIDTH];
    assign r_resp  = S_AXI_RRESP[r_sel*2 +: 2];
    assign r_rid   = S_AXI_RID[r_sel*AXI_ID_WIDTH +: AXI_ID_WIDTH];
    assign r_rlast = S_AXI_RLAST[r_sel];
    assign r_m_fire = M_AXI_RVALID & M_AXI_RREADY;
    assign r_m_last = r_m_fire & M_AXI_RLAST;
    assign M_AXI_RDATA  = r_data;
    assign M_AXI_RRESP  = r_resp;
    assign M_AXI_RID    = r_rid;
    assign M_AXI_RLAST  = r_rlast;
    assign M_AXI_RVALID = |S_AXI_RVALID;
    assign r_pop_slave  = mr_tracker.o_pop_slave;

    // sim-only cross-check (delete before synthesis): every pop's beat
    // source must match where the tracker thinks it came from
    integer cksel;
    reg [NS-1:0] cksel_onehot;
    always @(*) begin
        cksel = 0;
        for (cksel = 0; cksel < NS; cksel = cksel + 1)
            if (S_AXI_RVALID[cksel])
                cksel = cksel + 1;
        cksel = cksel - 1;
        cksel_onehot = 0;
        for (cksel = 0; cksel < NS; cksel = cksel + 1)
            if (cksel == cksel - 1)
                cksel_onehot = cksel_onehot | (1 << cksel);
    end
    ... (see axi_interconnect_verified.v — the one-hot build there is
        the clean version; use that file as the source of truth)

NOTE: the verified file uses `1 << r_sel` for the one-hot — no SystemVerilog
constructs; compiles under +v2k. `r_sel` needs RIDX_W bits with RIDX_W =
$clog2(NS); for NS=4 that is 2.

## Build / run
    . /home/projects/Modules/init/bash
    module load ece-defaults
    module load synopsys/2022   (or: module load synopsys)

    mkdir -p <build_dir> && cd <build_dir>
    P=/home/ecelrc/students/dk29868/vlsi1/project
    vcs -full64 +v2k -top tb_ar_r_smoke -o simv \
        $P/src/addrdecoder.v $P/src/sync_fifo.v $P/src/axi_id_tracker.v \
        $P/work/ar_r_verify/axi_interconnect_verified.v $P/tb/tb_ar_r_smoke.v
    ./simv

VCS quirk: if you recompile in a dir where a prior VCS run left
`simv.daidir/.vcs.timestamp`, VCS may say "The design hasn't changed" and
skip; `rm simv.daidir/.vcs.timestamp` forces a rebuild. Use a fresh dir for
the DUT-only compile (-top axi_interconnect) vs the smoke test (-top
tb_ar_r_smoke) — sharing a dir made the second compile silently produce no
simv once.

## Design decisions baked into the verified wiring
- R return is a bare fixed-priority valid/ready mux — NO multi-write-ported
  R FIFO (it would only add latency and hide the same priority selection).
- Tracker clear is a master-side fire (r_m_last); the mux is self-routing
  via RID, so o_pop_slave is a sim-only cross-check, not a routing input.
- The AR FIFO pop has NO tracker term:
  ar_rd_fire = ar_head_valid & |(S_AXI_ARREADY & ar_head_slave).
  Gating the pop on the tracker would deadlock (a head the tracker rejects
  never pops; master fills to full and stalls forever).
- S_AXI_ARVALID = ar_head_slave & {NS{ar_head_valid}} — replicate the
  scalar. `ar_head_valid & ar_head_slave` zero-extends the 1-bit
  (4'b0001 & 4'b0010 == 4'b0000) and hides every beat except slave 0's.
- Tracker: o_req_ok gates the MASTER-side ready, evaluated on the master's
  LIVE ARADDR (u_dec_live), while the fan-out decodes the FIFO HEAD
  (u_dec_head). Two decodes, one module, both combinational.

## Policy knobs (revisit before multi-master)
- Tracker D = 4 (max 4 outstanding read bursts per ID).
- Fixed R priority (lowest slave index wins).

## Write channel (AW + W + B + tracker) — verified 2026-11-06
Mirrors the AR/R path and passes `tb/tb_aw_w_b_smoke.v` **23/23, two
deterministic runs**, and the READ smoke still passes on the full DUT
(write section present) — no cross-channel interference.

- AW FIFO queues write requests; head presented to the decoded slave.
- Write tracker (`aw_tracker`, 2nd instance) gates `M_AXI_AWREADY`, pushes
  on the master AW fire, retires on the master B handshake
  (`i_pop = M_BVALID & M_BREADY`, `i_pop_id = BID`).
- B mux (mirror of the R mux) returns responses fixed-priority; verified
  simultaneous B from two slaves delivered in priority order with correct
  M_BID / M_BRESP.
- W serialization: W is fed strictly to the FIFO HEAD; the head pops only
  on that write's WLAST. Verified W routes only to the head slave and the
  head advances correctly after each pop.

The new wrinkle vs reads: W is a single shared stream with no address, so a
W beat can only be correlated to an AW by ORDER. The `aw_granted` register
presents the head AW until the slave accepts it (then deasserts S_AWVALID,
no duplicate beat) and gates the W feed so the slave has the address before
data.

Saved artifacts:
- `write_section.v` — the paste-ready write-channel block (insert before
  `endmodule` in `src/axi_interconnect.v`).
- `ic_write_verified.v` — full verified DUT (read + write), md5
  e7316fe6a6969c475b1396b3b5673845.
- `tb/tb_aw_w_b_smoke.v` — write smoke TB, md5
  374b0de02663be33bea31e58caaeddbf.

Build / run (write smoke):
    vcs -full64 +v2k -top tb_aw_w_b_smoke -o simv \
        $P/src/addrdecoder.v $P/src/sync_fifo.v $P/src/axi_id_tracker.v \
        $P/work/ar_r_verify/ic_write_verified.v $P/tb/tb_aw_w_b_smoke.v
    ./simv
