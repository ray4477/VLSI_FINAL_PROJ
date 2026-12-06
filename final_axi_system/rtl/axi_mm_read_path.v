`timescale 1ns / 1ps
// ============================================================================
// AXI3 multi-master AR/R read path: first development milestone.
//
// - Parameterized NM (number of masters), 4 address-decoded slave ports.
// - One original-ID tracker + one four-deep AR FIFO per master.
// - Per-slave round-robin AR arbitration, lock while VALID && !READY.
// - Slave IDs = {master port number, original master transaction ID}.
// - Per-master round-robin R selection, lock while VALID && !READY.
// - Original master RID is restored on return.
//
// This is a *read-only development module*, not a complete AXI3 interconnect.
// Write channels and W burst ownership will be added in a separate milestone.
// Slave-facing ARID/RID use EXT_ID_WIDTH bits. Slave models must return the
// extended RID on every R beat. Responses must obey AXI3 burst semantics.
// ============================================================================
module axi_mm_read_path #(
    parameter AXI_ADDR_WIDTH = 32,
    parameter AXI_DATA_WIDTH = 32,
    parameter AXI_ID_WIDTH   = 4,
    parameter NM             = 2,
    parameter NS             = 4,
    parameter MASTER_ID_WIDTH = (NM <= 1) ? 1 : $clog2(NM),
    parameter EXT_ID_WIDTH    = AXI_ID_WIDTH + MASTER_ID_WIDTH
)(
    input wire AXI_ACLK,
    input wire AXI_ARESETn,

    // AR: master -> interconnect (each field flattened, port m at [m*W +: W])
    input  wire [NM*AXI_ID_WIDTH-1:0]   M_AXI_ARID,
    input  wire [NM*AXI_ADDR_WIDTH-1:0] M_AXI_ARADDR,
    input  wire [NM*4-1:0]              M_AXI_ARLEN,
    input  wire [NM*3-1:0]              M_AXI_ARSIZE,
    input  wire [NM*2-1:0]              M_AXI_ARBURST,
    input  wire [NM-1:0]                M_AXI_ARLOCK,
    input  wire [NM*4-1:0]              M_AXI_ARCACHE,
    input  wire [NM*3-1:0]              M_AXI_ARPROT,
    input  wire [NM-1:0]                M_AXI_ARVALID,
    output wire [NM-1:0]                M_AXI_ARREADY,

    // R: interconnect -> master (RID is original width)
    output wire [NM*AXI_ID_WIDTH-1:0]   M_AXI_RID,
    output wire [NM*AXI_DATA_WIDTH-1:0] M_AXI_RDATA,
    output wire [NM*2-1:0]              M_AXI_RRESP,
    output wire [NM-1:0]                M_AXI_RLAST,
    output wire [NM-1:0]                M_AXI_RVALID,
    input  wire [NM-1:0]                M_AXI_RREADY,

    // AR: interconnect -> slave (extended ID!)
    output wire [NS*EXT_ID_WIDTH-1:0]   S_AXI_ARID,
    output wire [NS*AXI_ADDR_WIDTH-1:0] S_AXI_ARADDR,
    output wire [NS*4-1:0]              S_AXI_ARLEN,
    output wire [NS*3-1:0]              S_AXI_ARSIZE,
    output wire [NS*2-1:0]              S_AXI_ARBURST,
    output wire [NS-1:0]                S_AXI_ARLOCK,
    output wire [NS*4-1:0]              S_AXI_ARCACHE,
    output wire [NS*3-1:0]              S_AXI_ARPROT,
    output wire [NS-1:0]                S_AXI_ARVALID,
    input  wire [NS-1:0]                S_AXI_ARREADY,

    // R: slave -> interconnect (extended ID!)
    input  wire [NS*EXT_ID_WIDTH-1:0]   S_AXI_RID,
    input  wire [NS*AXI_DATA_WIDTH-1:0] S_AXI_RDATA,
    input  wire [NS*2-1:0]              S_AXI_RRESP,
    input  wire [NS-1:0]                S_AXI_RLAST,
    input  wire [NS-1:0]                S_AXI_RVALID,
    output wire [NS-1:0]                S_AXI_RREADY
);
    localparam AR_BUNDLE_W = AXI_ID_WIDTH + AXI_ADDR_WIDTH + 4 + 3 + 2 + 1 + 4 + 3 + NS;

    wire [NM*AR_BUNDLE_W-1:0] ar_head_bus;
    wire [NM*NS-1:0]          ar_head_slave_bus;
    wire [NM-1:0]             ar_head_valid;
    wire [NM-1:0]             ar_fifo_pop;

    // One arbitration decision per slave. If it is stalled, hold it.
    wire [NM-1:0]             ar_accepted_by_slave [0:NS-1];
    wire [MASTER_ID_WIDTH-1:0] ar_selected_master [0:NS-1];
    wire [NS-1:0] ar_transfer;

    // ----------------------------------------------------------------------
    // Master-local request FIFO and ID tracker (reuse verified modules).
    // ----------------------------------------------------------------------
    localparam SLAVE_IDX_W = (NS <= 1) ? 1 : $clog2(NS);

    genvar m;
    generate for (m = 0; m < NM; m = m+1) begin : MASTER
        wire [NS-1:0] decoded_slave;
        wire [AR_BUNDLE_W-1:0] live_bundle;
        wire tracker_ok;
        wire fifo_ready;
        wire [2:0] fifo_count_unused;
        wire [NS-1:0] pop_slave_unused;
        wire tracker_empty_unused;
        wire [NM-1:0] unused_ar_accepted;
        wire decode_ok;
        wire m_ar_fire;
        wire r_last_fire;

        addrdecoder #(.NS(NS), .AW(AXI_ADDR_WIDTH)) u_decode (
            .i_addr(M_AXI_ARADDR[m*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
            .o_decode(decoded_slave), .o_addr()
        );
        // Reject unmapped / multiple-match destinations rather than silently
        // queueing an invalid one-hot slave. Mapping is the top clog2(NS) address bits.
        assign decode_ok = (decoded_slave != {NS{1'b0}}) &&
                           ((decoded_slave & (decoded_slave - 1'b1)) == {NS{1'b0}});

        assign live_bundle = {
            M_AXI_ARID[m*AXI_ID_WIDTH +: AXI_ID_WIDTH],
            M_AXI_ARADDR[m*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH],
            M_AXI_ARLEN[m*4 +: 4], M_AXI_ARSIZE[m*3 +: 3],
            M_AXI_ARBURST[m*2 +: 2], M_AXI_ARLOCK[m],
            M_AXI_ARCACHE[m*4 +: 4], M_AXI_ARPROT[m*3 +: 3],
            decoded_slave
        };

        assign M_AXI_ARREADY[m] = AXI_ARESETn && decode_ok && tracker_ok && fifo_ready;
        assign m_ar_fire = M_AXI_ARVALID[m] && M_AXI_ARREADY[m];

        sync_fifo #(.WIDTH(AR_BUNDLE_W), .PTR_W(2)) u_ar_fifo (
            .i_clk(AXI_ACLK), .i_reset(~AXI_ARESETn),
            .i_wr_valid(AXI_ARESETn && M_AXI_ARVALID[m] && decode_ok && tracker_ok),
            .i_wr_data(live_bundle), .o_wr_ready(fifo_ready),
            .o_rd_valid(ar_head_valid[m]),
            .o_rd_data(ar_head_bus[m*AR_BUNDLE_W +: AR_BUNDLE_W]),
            .i_rd_ready(ar_fifo_pop[m]), .o_count(fifo_count_unused)
        );
        assign ar_head_slave_bus[m*NS +: NS] = ar_head_bus[m*AR_BUNDLE_W +: NS];

        assign r_last_fire = M_AXI_RVALID[m] && M_AXI_RREADY[m] && M_AXI_RLAST[m];
        axi_id_tracker #(.ID_W(AXI_ID_WIDTH), .NS(NS), .D(4)) u_read_tracker (
            .i_clk(AXI_ACLK), .i_rst_n(AXI_ARESETn),
            .i_req_id(M_AXI_ARID[m*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
            .i_req_slave(decoded_slave), .o_req_ok(tracker_ok),
            .i_push(m_ar_fire), .i_pop(r_last_fire),
            .i_pop_id(M_AXI_RID[m*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
            .o_pop_slave(pop_slave_unused), .o_empty(tracker_empty_unused)
        );
    end endgenerate

    // Per-master FIFO pop: exactly the selected slave's completed AR handshake.
    generate for (m = 0; m < NM; m = m+1) begin : AR_POP
        wire [NS-1:0] hit;
        genvar s;
        for (s = 0; s < NS; s = s+1) begin : CHECK
            assign hit[s] = ar_transfer[s] &&
                            (ar_selected_master[s] == m);
        end
        assign ar_fifo_pop[m] = |hit;
    end endgenerate

    // ----------------------------------------------------------------------
    // Per-slave round-robin AR arbitration (not a global bus bottleneck).
    // ----------------------------------------------------------------------
    genvar s;
    generate for (s = 0; s < NS; s = s+1) begin : ARB_AR
        reg [MASTER_ID_WIDTH-1:0] next_master;
        reg hold_valid;
        reg [MASTER_ID_WIDTH-1:0] hold_master;
        reg [MASTER_ID_WIDTH-1:0] chosen_master;
        reg chosen_valid;
        integer offset;
        integer candidate;
        reg found;

        always @(*) begin
            chosen_master = {MASTER_ID_WIDTH{1'b0}};
            chosen_valid = 1'b0;
            found = 1'b0;
            candidate = 0;
            if (hold_valid) begin
                chosen_master = hold_master;
                chosen_valid = ar_head_valid[hold_master] &&
                               ar_head_slave_bus[hold_master*NS + s];
            end else begin
                for (offset = 0; offset < NM; offset = offset+1) begin
                    candidate = next_master + offset;
                    if (candidate >= NM) candidate = candidate - NM;
                    if (!found && ar_head_valid[candidate] &&
                        ar_head_slave_bus[candidate*NS+s]) begin
                        chosen_master = candidate;
                        chosen_valid = 1'b1;
                        found = 1'b1;
                    end
                end
            end
        end

        assign ar_selected_master[s] = chosen_master;
        assign S_AXI_ARVALID[s] = AXI_ARESETn && chosen_valid;
        assign ar_transfer[s] = S_AXI_ARVALID[s] && S_AXI_ARREADY[s];

        wire [AR_BUNDLE_W-1:0] selected_bundle =
            ar_head_bus[chosen_master*AR_BUNDLE_W +: AR_BUNDLE_W];
        wire [AXI_ID_WIDTH-1:0] id;
        wire [AXI_ADDR_WIDTH-1:0] addr;
        wire [3:0] len;
        wire [2:0] size;
        wire [1:0] burst;
        wire lock;
        wire [3:0] cache;
        wire [2:0] prot;
        wire [NS-1:0] ignored_slave;
        assign {id,addr,len,size,burst,lock,cache,prot,ignored_slave} = selected_bundle;

        assign S_AXI_ARID[s*EXT_ID_WIDTH +: EXT_ID_WIDTH] = {chosen_master, id};
        assign S_AXI_ARADDR[s*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH] = addr;
        assign S_AXI_ARLEN[s*4 +: 4] = len;
        assign S_AXI_ARSIZE[s*3 +: 3] = size;
        assign S_AXI_ARBURST[s*2 +: 2] = burst;
        assign S_AXI_ARLOCK[s] = lock;
        assign S_AXI_ARCACHE[s*4 +: 4] = cache;
        assign S_AXI_ARPROT[s*3 +: 3] = prot;

        // Keep presented AR fields unchanged until handshaken. Rotate after
        // a successful address transfer, not merely on contention/VALID.
        always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
            if (!AXI_ARESETn) begin
                next_master <= {MASTER_ID_WIDTH{1'b0}};
                hold_valid <= 1'b0;
                hold_master <= {MASTER_ID_WIDTH{1'b0}};
            end else if (ar_transfer[s]) begin
                hold_valid <= 1'b0;
                if (chosen_master == NM-1)
                    next_master <= {MASTER_ID_WIDTH{1'b0}};
                else
                    next_master <= chosen_master + 1'b1;
            end else if (S_AXI_ARVALID[s]) begin
                hold_valid <= 1'b1;
                hold_master <= chosen_master;
            end
        end
    end endgenerate

    // ----------------------------------------------------------------------
    // R return path. Extract originating master number from slave RID.
    // Any master ID >= NM is invalid and never accepted.
    // ----------------------------------------------------------------------
    wire [NS*MASTER_ID_WIDTH-1:0] response_owner;
    generate for (s = 0; s < NS; s = s+1) begin : R_OWNER
        assign response_owner[s*MASTER_ID_WIDTH +: MASTER_ID_WIDTH] =
            S_AXI_RID[s*EXT_ID_WIDTH+AXI_ID_WIDTH +: MASTER_ID_WIDTH];
    end endgenerate

    wire [NM*NS-1:0] r_grant_to_master;
    generate for (m = 0; m < NM; m = m+1) begin : ARB_R
        reg [SLAVE_IDX_W-1:0] next_slave;
        reg hold_valid;
        reg [SLAVE_IDX_W-1:0] hold_slave;
        reg [SLAVE_IDX_W-1:0] chosen_slave;
        reg chosen_valid;
        reg found;
        integer offset;
        integer candidate;

        always @(*) begin
            chosen_slave = 0;
            chosen_valid = 1'b0;
            found = 1'b0;
            candidate = 0;
            if (hold_valid) begin
                chosen_slave = hold_slave;
                chosen_valid = S_AXI_RVALID[hold_slave] &&
                  (response_owner[hold_slave*MASTER_ID_WIDTH +: MASTER_ID_WIDTH] == m);
            end else begin
                for (offset = 0; offset < NS; offset = offset+1) begin
                    candidate = next_slave + offset;
                    if (candidate >= NS) candidate = candidate - NS;
                    if (!found && S_AXI_RVALID[candidate] &&
                        response_owner[candidate*MASTER_ID_WIDTH +: MASTER_ID_WIDTH] == m) begin
                        chosen_slave = candidate;
                        chosen_valid = 1'b1;
                        found = 1'b1;
                    end
                end
            end
        end

        assign M_AXI_RVALID[m] = AXI_ARESETn && chosen_valid;
        assign M_AXI_RID[m*AXI_ID_WIDTH +: AXI_ID_WIDTH] =
            S_AXI_RID[chosen_slave*EXT_ID_WIDTH +: AXI_ID_WIDTH];
        assign M_AXI_RDATA[m*AXI_DATA_WIDTH +: AXI_DATA_WIDTH] =
            S_AXI_RDATA[chosen_slave*AXI_DATA_WIDTH +: AXI_DATA_WIDTH];
        assign M_AXI_RRESP[m*2 +: 2] = S_AXI_RRESP[chosen_slave*2 +: 2];
        assign M_AXI_RLAST[m] = S_AXI_RLAST[chosen_slave];

        genvar slave_idx;
        for (slave_idx = 0; slave_idx < NS; slave_idx = slave_idx+1) begin : GRANT
            assign r_grant_to_master[m*NS+slave_idx] = M_AXI_RVALID[m] &&
                  M_AXI_RREADY[m] && (chosen_slave == slave_idx);
        end
        wire r_transfer = M_AXI_RVALID[m] && M_AXI_RREADY[m];

        always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
            if (!AXI_ARESETn) begin
                next_slave <= 0;
                hold_valid <= 1'b0;
                hold_slave <= 0;
            end else if (r_transfer) begin
                hold_valid <= 1'b0;
                if (chosen_slave == NS-1)
                    next_slave <= 0;
                else
                    next_slave <= chosen_slave + 1'b1;
            end else if (M_AXI_RVALID[m]) begin
                hold_valid <= 1'b1;
                hold_slave <= chosen_slave;
            end
        end
    end endgenerate

    generate for (s = 0; s < NS; s = s+1) begin : R_READY
        wire [NM-1:0] grants;
        genvar mi;
        for (mi = 0; mi < NM; mi = mi+1) begin : READY_OR
            assign grants[mi] = r_grant_to_master[mi*NS+s];
        end
        assign S_AXI_RREADY[s] = |grants;
    end endgenerate

`ifndef SYNTHESIS
    initial if (NM < 1 || NS < 1) begin
        $display("ERROR: axi_mm_read_path requires NM >= 1 and NS >= 1");
        $finish;
    end
    generate for (s = 0; s < NS; s = s+1) begin : INVALID_RID_MONITOR
        always @(posedge AXI_ACLK) if (AXI_ARESETn && S_AXI_RVALID[s] &&
            response_owner[s*MASTER_ID_WIDTH +: MASTER_ID_WIDTH] >= NM)
            $display("ERROR: slave %0d returned invalid master identifier", s);
    end endgenerate
`endif
endmodule
