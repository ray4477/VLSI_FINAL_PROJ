// -----------------------------------------------------------------------------
// axi_id_tracker
//
// Per-master-port ID ordering tracker for an AXI3 interconnect.
// Instantiate twice per master port: once for AR/R, once for AW/B.
//
// Rule enforced: for a given ID, all outstanding transactions must target the
// same slave. A new request whose ID is in flight to a DIFFERENT slave (or whose
// per-ID outstanding count is already D) is not allowed to issue (o_req_ok = 0).
// The interconnect must AND o_req_ok into the master-side ARREADY/AWREADY.
//
// Naming: inputs are prefixed i_, outputs o_.
//
// Hookup:
//   AR/R instance: i_req_id = ARID, i_req_slave = decoded slave of ARADDR,
//                  i_push = master-side AR handshake (ARVALID & ARREADY),
//                  i_pop  = master-side R handshake with RLAST
//                           (RVALID & RREADY & RLAST), i_pop_id = post-strip RID.
//   AW/B instance: i_req_id = AWID, i_req_slave = decoded slave of AWADDR,
//                  i_push = master-side AW handshake,
//                  i_pop  = master-side B handshake (BVALID & BREADY),
//                  i_pop_id = post-strip BID.
//
// Notes:
//   - o_req_ok is combinational from i_req_id/i_req_slave and registered state
//     only (it does not depend on i_push or i_pop), so it is safe to use in the
//     ready path without creating a combinational loop through the handshake.
//   - A same-cycle pop does not free a slot for o_req_ok (conservative); the
//     freed slot is visible next cycle.
//   - Slave identifiers are one-hot (NS bits). i_req_slave must be exactly
//     one-hot on any push; o_pop_slave is one-hot.
//   - Storage: 2^ID_W * (clog2(D+1) + NS) flops.
// -----------------------------------------------------------------------------
module axi_id_tracker #(
    parameter ID_W = 3,   // master-side ID width
    parameter NS   = 2,   // number of slave ports
    parameter D    = 4    // max outstanding transactions per ID
) (
    input  wire                         i_clk,
    input  wire                         i_rst_n,

    // Request side (AR or AW), master port
    input  wire [ID_W-1:0]              i_req_id,
    input  wire [NS-1:0]                i_req_slave,  // one-hot target slave (default/DECERR slave counts as one of NS)
    output wire                         o_req_ok,     // gate master-side ARREADY/AWREADY
    input  wire                         i_push,       // request handshake completed

    // Completion side (last R beat or B), master port
    input  wire                         i_pop,        // completion handshake completed
    input  wire [ID_W-1:0]              i_pop_id,
    output wire [NS-1:0]                o_pop_slave,  // one-hot slave that owes this completion (usable as R/B return mux select)

    output wire                         o_empty       // no outstanding transactions at all
);

    // Local width helpers (avoid zero-width vectors when D == 1)
    localparam CNT_W = $clog2(D + 1);
    localparam N_ID  = 1 << ID_W;

    reg [CNT_W-1:0] cnt   [0:N_ID-1];
    reg [NS-1:0]    slave [0:N_ID-1];   // one-hot; only meaningful while cnt != 0

    // ---- Issue permission --------------------------------------------------
    // Both operands are exactly one-hot, so vector equality is the slave match.
    wire [CNT_W-1:0] cur_cnt   = cnt[i_req_id];
    wire [NS-1:0]    cur_slave = slave[i_req_id];

    assign o_req_ok = (cur_cnt == {CNT_W{1'b0}}) ||
                      ((cur_slave == i_req_slave) && (cur_cnt < D));

    assign o_pop_slave = slave[i_pop_id];

    // ---- State update ------------------------------------------------------
    integer i;
    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            for (i = 0; i < N_ID; i = i + 1) begin
                cnt[i]   <= {CNT_W{1'b0}};
                slave[i] <= {NS{1'b0}};
            end
        end else begin
            // Push and pop on the same ID in the same cycle: net count change
            // is 0 (a push is only legal if o_req_ok, which implies same slave
            // or empty entry, and an empty entry cannot also be popped).
            if (i_push) begin
                slave[i_req_id] <= i_req_slave;
                if (!(i_pop && i_pop_id == i_req_id))
                    cnt[i_req_id] <= cnt[i_req_id] + 1'b1;
            end
            if (i_pop && !(i_push && i_pop_id == i_req_id))
                cnt[i_pop_id] <= cnt[i_pop_id] - 1'b1;
        end
    end

    // ---- empty flag --------------------------------------------------------
    reg all_zero;
    integer j;
    always @* begin
        all_zero = 1'b1;
        for (j = 0; j < N_ID; j = j + 1)
            if (cnt[j] != {CNT_W{1'b0}})
                all_zero = 1'b0;
    end
    assign o_empty = all_zero;

`ifndef SYNTHESIS
    // ---- Simulation-only protocol checks -----------------------------------
    always @(posedge i_clk) if (i_rst_n) begin
        if (i_push && !o_req_ok)
            $display("[%m] ERROR: push while o_req_ok low (id=%0d slave=%b)", i_req_id, i_req_slave);
        if (i_push && !((i_req_slave != {NS{1'b0}}) &&
                        ((i_req_slave & (i_req_slave - 1'b1)) == {NS{1'b0}})))
            $display("[%m] ERROR: i_req_slave not one-hot on push (%b)", i_req_slave);
        if (i_pop && cnt[i_pop_id] == {CNT_W{1'b0}})
            $display("[%m] ERROR: completion for ID %0d with nothing outstanding", i_pop_id);
    end
`endif

endmodule