`timescale 1ns / 1ps
// ============================================================================
// AXI3 multi-master AW/W/B write path (development module, not a full crossbar).
//
// * NM parameterized masters; NS parameterized; slave chosen by the top clog2(NS) address bits.
// * Per-master, four-entry AW FIFO and per-master original-ID write tracker.
// * Independent round-robin AW arbitration at each slave, with held selection
//   whenever AWVALID is asserted and the slave does not accept it.
// * One outstanding *active W burst per master* and one per destination slave:
//   after accepting AW, that slave is reserved until the final W handshake.
//   Different masters can write different slaves in parallel. W beats from
//   different bursts never interleave at a given slave.
// * Slave-facing AWID/WID/BID = {master_port, original_axi_id}.
// * Per-master B arbitration across slaves, holding a stalled response stable.
// * AW entry retires at the final matching WLAST handshake; tracker retires
//   only at the accepted B handshake.
//
// This module assumes protocol-compliant sources (stable VALID payload while
// stalled), and matching returned extended BID values from the slave models.
// AXI3 write-data interleaving is deliberately NOT supported.
// ============================================================================
module axi_mm_write_path #(
    parameter AXI_ADDR_WIDTH  = 32,
    parameter AXI_DATA_WIDTH  = 32,
    parameter AXI_ID_WIDTH    = 4,
    parameter NM              = 2,
    parameter NS              = 4,
    parameter MASTER_ID_WIDTH = (NM <= 1) ? 1 : $clog2(NM),
    parameter EXT_ID_WIDTH    = AXI_ID_WIDTH + MASTER_ID_WIDTH
)(
    input  wire AXI_ACLK,
    input  wire AXI_ARESETn,

    input  wire [NM*AXI_ID_WIDTH-1:0]              M_AXI_AWID,
    input  wire [NM*AXI_ADDR_WIDTH-1:0]            M_AXI_AWADDR,
    input  wire [NM*4-1:0]                         M_AXI_AWLEN,
    input  wire [NM*3-1:0]                         M_AXI_AWSIZE,
    input  wire [NM*2-1:0]                         M_AXI_AWBURST,
    input  wire [NM-1:0]                           M_AXI_AWLOCK,
    input  wire [NM*4-1:0]                         M_AXI_AWCACHE,
    input  wire [NM*3-1:0]                         M_AXI_AWPROT,
    input  wire [NM-1:0]                           M_AXI_AWVALID,
    output wire [NM-1:0]                           M_AXI_AWREADY,

    input  wire [NM*AXI_ID_WIDTH-1:0]              M_AXI_WID,
    input  wire [NM*AXI_DATA_WIDTH-1:0]            M_AXI_WDATA,
    input  wire [NM*(AXI_DATA_WIDTH/8)-1:0]        M_AXI_WSTRB,
    input  wire [NM-1:0]                           M_AXI_WLAST,
    input  wire [NM-1:0]                           M_AXI_WVALID,
    output wire [NM-1:0]                           M_AXI_WREADY,

    output wire [NM*AXI_ID_WIDTH-1:0]              M_AXI_BID,
    output wire [NM*2-1:0]                         M_AXI_BRESP,
    output wire [NM-1:0]                           M_AXI_BVALID,
    input  wire [NM-1:0]                           M_AXI_BREADY,

    output wire [NS*EXT_ID_WIDTH-1:0]              S_AXI_AWID,
    output wire [NS*AXI_ADDR_WIDTH-1:0]            S_AXI_AWADDR,
    output wire [NS*4-1:0]                         S_AXI_AWLEN,
    output wire [NS*3-1:0]                         S_AXI_AWSIZE,
    output wire [NS*2-1:0]                         S_AXI_AWBURST,
    output wire [NS-1:0]                           S_AXI_AWLOCK,
    output wire [NS*4-1:0]                         S_AXI_AWCACHE,
    output wire [NS*3-1:0]                         S_AXI_AWPROT,
    output wire [NS-1:0]                           S_AXI_AWVALID,
    input  wire [NS-1:0]                           S_AXI_AWREADY,

    output wire [NS*EXT_ID_WIDTH-1:0]              S_AXI_WID,
    output wire [NS*AXI_DATA_WIDTH-1:0]            S_AXI_WDATA,
    output wire [NS*(AXI_DATA_WIDTH/8)-1:0]        S_AXI_WSTRB,
    output wire [NS-1:0]                           S_AXI_WLAST,
    output wire [NS-1:0]                           S_AXI_WVALID,
    input  wire [NS-1:0]                           S_AXI_WREADY,

    input  wire [NS*EXT_ID_WIDTH-1:0]              S_AXI_BID,
    input  wire [NS*2-1:0]                         S_AXI_BRESP,
    input  wire [NS-1:0]                           S_AXI_BVALID,
    output wire [NS-1:0]                           S_AXI_BREADY
);
    localparam STRB_WIDTH = AXI_DATA_WIDTH/8;
    localparam AW_BUNDLE_W = AXI_ID_WIDTH + AXI_ADDR_WIDTH + 4 + 3 +
                             2 + 1 + 4 + 3 + NS;
    localparam SLAVE_IDX_W = (NS <= 1) ? 1 : $clog2(NS);

    wire [NM*AW_BUNDLE_W-1:0] aw_head_bus;
    wire [NM*NS-1:0]          aw_head_slave_bus;
    wire [NM-1:0]             aw_head_valid;
    wire [NM-1:0]             aw_fifo_pop;
    wire [NM-1:0]             aw_granted;
    wire [NM*5-1:0]           beats_left_bus;
    wire [NM-1:0]             w_allowed;
    wire [NM-1:0]             w_last_fire;
    wire [NS-1:0]             aw_transfer;
    wire [NS-1:0]             w_last_transfer;
    wire [MASTER_ID_WIDTH-1:0] aw_selected_master [0:NS-1];
    wire [NS-1:0]             slave_busy;
    wire [MASTER_ID_WIDTH-1:0] slave_owner [0:NS-1];

    genvar m;
    generate for (m=0; m<NM; m=m+1) begin : MASTER
        wire [NS-1:0] decoded_slave;
        wire decode_ok;
        wire tracker_ok;
        wire fifo_ready;
        wire [2:0] fifo_count_unused;
        wire [NS-1:0] pop_slave_unused;
        wire tracker_empty_unused;
        wire [AW_BUNDLE_W-1:0] live_bundle;
        wire [AXI_ID_WIDTH-1:0] head_id;
        wire [AXI_ADDR_WIDTH-1:0] head_addr_unused;
        wire [3:0] head_len;
        wire [2:0] head_size_unused;
        wire [1:0] head_burst_unused;
        wire head_lock_unused;
        wire [3:0] head_cache_unused;
        wire [2:0] head_prot_unused;
        wire [NS-1:0] head_slave_unused;
        wire [NS-1:0] aw_grants_to_m;
        wire [NS-1:0] w_dest_ready;
        wire m_aw_fire;
        wire m_b_fire;
        wire w_fire;
        wire w_id_match;
        wire w_last_match;
        reg  granted_reg;
        reg [4:0] beats_left_reg;

        addrdecoder #(.NS(NS), .AW(AXI_ADDR_WIDTH)) u_aw_decode (
            .i_addr(M_AXI_AWADDR[m*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
            .o_decode(decoded_slave), .o_addr()
        );
        assign decode_ok = (decoded_slave != {NS{1'b0}}) &&
                           ((decoded_slave & (decoded_slave - 1'b1)) == {NS{1'b0}});
        assign live_bundle = {
            M_AXI_AWID[m*AXI_ID_WIDTH +: AXI_ID_WIDTH],
            M_AXI_AWADDR[m*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH],
            M_AXI_AWLEN[m*4 +: 4], M_AXI_AWSIZE[m*3 +: 3],
            M_AXI_AWBURST[m*2 +: 2], M_AXI_AWLOCK[m],
            M_AXI_AWCACHE[m*4 +: 4], M_AXI_AWPROT[m*3 +: 3],
            decoded_slave
        };

        assign M_AXI_AWREADY[m] = AXI_ARESETn && fifo_ready && decode_ok && tracker_ok;
        assign m_aw_fire = M_AXI_AWVALID[m] && M_AXI_AWREADY[m];

        sync_fifo #(.WIDTH(AW_BUNDLE_W),.PTR_W(2)) u_aw_fifo (
            .i_clk(AXI_ACLK), .i_reset(~AXI_ARESETn),
            .i_wr_valid(AXI_ARESETn && M_AXI_AWVALID[m] && decode_ok && tracker_ok),
            .i_wr_data(live_bundle), .o_wr_ready(fifo_ready),
            .o_rd_valid(aw_head_valid[m]),
            .o_rd_data(aw_head_bus[m*AW_BUNDLE_W +: AW_BUNDLE_W]),
            .i_rd_ready(aw_fifo_pop[m]), .o_count(fifo_count_unused)
        );
        assign aw_head_slave_bus[m*NS +: NS] = aw_head_bus[m*AW_BUNDLE_W +: NS];
        assign {head_id,head_addr_unused,head_len,head_size_unused,
                head_burst_unused,head_lock_unused,head_cache_unused,
                head_prot_unused,head_slave_unused} =
                aw_head_bus[m*AW_BUNDLE_W +: AW_BUNDLE_W];

        axi_id_tracker #(.ID_W(AXI_ID_WIDTH),.NS(NS),.D(4)) u_write_tracker (
            .i_clk(AXI_ACLK), .i_rst_n(AXI_ARESETn),
            .i_req_id(M_AXI_AWID[m*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
            .i_req_slave(decoded_slave), .o_req_ok(tracker_ok),
            .i_push(m_aw_fire), .i_pop(m_b_fire),
            .i_pop_id(M_AXI_BID[m*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
            .o_pop_slave(pop_slave_unused), .o_empty(tracker_empty_unused)
        );

        assign aw_granted[m] = granted_reg;
        assign beats_left_bus[m*5 +: 5] = beats_left_reg;
        assign w_id_match = M_AXI_WID[m*AXI_ID_WIDTH +: AXI_ID_WIDTH] == head_id;
        assign w_last_match = M_AXI_WLAST[m] == (beats_left_reg == 5'd1);
        assign w_allowed[m] = aw_head_valid[m] && granted_reg &&
                              w_id_match && w_last_match;

        genvar s;
        for (s=0; s<NS; s=s+1) begin : DEST
            assign aw_grants_to_m[s] = aw_transfer[s] && (aw_selected_master[s] == m);
            assign w_dest_ready[s] = slave_busy[s] &&
                      (slave_owner[s] == m) && S_AXI_WREADY[s];
        end
        assign M_AXI_WREADY[m] = AXI_ARESETn && w_allowed[m] && (|w_dest_ready);
        assign w_fire = M_AXI_WVALID[m] && M_AXI_WREADY[m];
        assign w_last_fire[m] = w_fire && M_AXI_WLAST[m];
        assign aw_fifo_pop[m] = w_last_fire[m];
        assign m_b_fire = M_AXI_BVALID[m] && M_AXI_BREADY[m];

        always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
            if (!AXI_ARESETn) begin
                granted_reg <= 1'b0;
                beats_left_reg <= 5'd0;
            end else if (|aw_grants_to_m) begin
                granted_reg <= 1'b1;
                beats_left_reg <= {1'b0, head_len} + 5'd1;
            end else if (w_fire) begin
                if (M_AXI_WLAST[m]) begin
                    granted_reg <= 1'b0;
                    beats_left_reg <= 5'd0;
                end else begin
                    beats_left_reg <= beats_left_reg - 5'd1;
                end
            end
        end

`ifndef SYNTHESIS
        always @(posedge AXI_ACLK) if (AXI_ARESETn && M_AXI_WVALID[m] &&
                                            aw_head_valid[m] && granted_reg) begin
            if (!w_id_match)
                $display("[%m] ERROR: WID differs from active AWID");
            if (!w_last_match)
                $display("[%m] ERROR: WLAST does not match AWLEN remaining beats");
        end
`endif
    end endgenerate

    // Each slave accepts a new AW only if it has no currently active W burst.
    // Arbitration pointers are independent: different slaves can accept AW
    // requests from different masters on the same rising edge.
    genvar s;
    generate for (s=0; s<NS; s=s+1) begin : ARB_AW
        reg [MASTER_ID_WIDTH-1:0] next_master;
        reg held;
        reg [MASTER_ID_WIDTH-1:0] held_master;
        reg busy;
        reg [MASTER_ID_WIDTH-1:0] owner;
        reg [MASTER_ID_WIDTH-1:0] chosen_master;
        reg chosen_valid;
        reg found;
        integer offset;
        integer candidate;

        always @(*) begin
            chosen_master = {MASTER_ID_WIDTH{1'b0}};
            chosen_valid = 1'b0;
            found = 1'b0;
            candidate = 0;
            if (!busy) begin
                if (held) begin
                    chosen_master = held_master;
                    chosen_valid = aw_head_valid[held_master] &&
                        !aw_granted[held_master] &&
                        aw_head_slave_bus[held_master*NS+s];
                end else begin
                    for (offset=0; offset<NM; offset=offset+1) begin
                        candidate = next_master + offset;
                        if (candidate >= NM) candidate = candidate - NM;
                        if (!found && aw_head_valid[candidate] &&
                            !aw_granted[candidate] &&
                            aw_head_slave_bus[candidate*NS+s]) begin
                            chosen_master = candidate;
                            chosen_valid = 1'b1;
                            found = 1'b1;
                        end
                    end
                end
            end
        end

        assign aw_selected_master[s] = chosen_master;
        assign slave_busy[s] = busy;
        assign slave_owner[s] = owner;
        assign S_AXI_AWVALID[s] = AXI_ARESETn && !busy && chosen_valid;
        assign aw_transfer[s] = S_AXI_AWVALID[s] && S_AXI_AWREADY[s];

        wire [AW_BUNDLE_W-1:0] bundle =
            aw_head_bus[chosen_master*AW_BUNDLE_W +: AW_BUNDLE_W];
        wire [AXI_ID_WIDTH-1:0] id;
        wire [AXI_ADDR_WIDTH-1:0] addr;
        wire [3:0] len;
        wire [2:0] size;
        wire [1:0] burst;
        wire lock;
        wire [3:0] cache;
        wire [2:0] prot;
        wire [NS-1:0] ignored_dest;
        assign {id,addr,len,size,burst,lock,cache,prot,ignored_dest} = bundle;

        assign S_AXI_AWID[s*EXT_ID_WIDTH +: EXT_ID_WIDTH] = {chosen_master, id};
        assign S_AXI_AWADDR[s*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH] = addr;
        assign S_AXI_AWLEN[s*4 +: 4] = len;
        assign S_AXI_AWSIZE[s*3 +: 3] = size;
        assign S_AXI_AWBURST[s*2 +: 2] = burst;
        assign S_AXI_AWLOCK[s] = lock;
        assign S_AXI_AWCACHE[s*4 +: 4] = cache;
        assign S_AXI_AWPROT[s*3 +: 3] = prot;

        // Slave-reserved W routing, no data interleaving between bursts.
        wire [AXI_ID_WIDTH-1:0] selected_wid =
            M_AXI_WID[owner*AXI_ID_WIDTH +: AXI_ID_WIDTH];
        assign S_AXI_WID[s*EXT_ID_WIDTH +: EXT_ID_WIDTH] = {owner, selected_wid};
        assign S_AXI_WDATA[s*AXI_DATA_WIDTH +: AXI_DATA_WIDTH] =
            M_AXI_WDATA[owner*AXI_DATA_WIDTH +: AXI_DATA_WIDTH];
        assign S_AXI_WSTRB[s*STRB_WIDTH +: STRB_WIDTH] =
            M_AXI_WSTRB[owner*STRB_WIDTH +: STRB_WIDTH];
        assign S_AXI_WLAST[s] = M_AXI_WLAST[owner];
        assign S_AXI_WVALID[s] = AXI_ARESETn && busy &&
                                 M_AXI_WVALID[owner] && w_allowed[owner];
        assign w_last_transfer[s] = S_AXI_WVALID[s] && S_AXI_WREADY[s] && S_AXI_WLAST[s];

        always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
            if (!AXI_ARESETn) begin
                next_master <= {MASTER_ID_WIDTH{1'b0}};
                held <= 1'b0;
                held_master <= {MASTER_ID_WIDTH{1'b0}};
                busy <= 1'b0;
                owner <= {MASTER_ID_WIDTH{1'b0}};
            end else begin
                if (aw_transfer[s]) begin
                    held <= 1'b0;
                    busy <= 1'b1;
                    owner <= chosen_master;
                    if (chosen_master == NM-1)
                        next_master <= {MASTER_ID_WIDTH{1'b0}};
                    else
                        next_master <= chosen_master + 1'b1;
                end else if (S_AXI_AWVALID[s]) begin
                    held <= 1'b1;
                    held_master <= chosen_master;
                end
                if (w_last_transfer[s])
                    busy <= 1'b0;
            end
        end
    end endgenerate

    // Per-master response mux. Prefix of BID determines owning master.
    // A stalled B response locks selection until its handshake.
    wire [NS*MASTER_ID_WIDTH-1:0] response_owner;
    generate for (s=0; s<NS; s=s+1) begin : B_OWNER
        assign response_owner[s*MASTER_ID_WIDTH +: MASTER_ID_WIDTH] =
            S_AXI_BID[s*EXT_ID_WIDTH + AXI_ID_WIDTH +: MASTER_ID_WIDTH];
    end endgenerate

    wire [NM*NS-1:0] b_grant_to_master;
    generate for (m=0; m<NM; m=m+1) begin : ARB_B
        reg [SLAVE_IDX_W-1:0] next_slave;
        reg held;
        reg [SLAVE_IDX_W-1:0] held_slave;
        reg [SLAVE_IDX_W-1:0] chosen_slave;
        reg chosen_valid;
        reg found;
        integer offset;
        integer candidate;

        always @(*) begin
            chosen_slave = {SLAVE_IDX_W{1'b0}};
            chosen_valid = 1'b0;
            found = 1'b0;
            candidate = 0;
            if (held) begin
                chosen_slave = held_slave;
                chosen_valid = S_AXI_BVALID[held_slave] &&
                    response_owner[held_slave*MASTER_ID_WIDTH +: MASTER_ID_WIDTH] == m;
            end else begin
                for (offset=0; offset<NS; offset=offset+1) begin
                    candidate = next_slave + offset;
                    if (candidate >= NS) candidate = candidate - NS;
                    if (!found && S_AXI_BVALID[candidate] &&
                        response_owner[candidate*MASTER_ID_WIDTH +: MASTER_ID_WIDTH] == m) begin
                        chosen_slave = candidate;
                        chosen_valid = 1'b1;
                        found = 1'b1;
                    end
                end
            end
        end
        assign M_AXI_BVALID[m] = AXI_ARESETn && chosen_valid;
        assign M_AXI_BID[m*AXI_ID_WIDTH +: AXI_ID_WIDTH] =
            S_AXI_BID[chosen_slave*EXT_ID_WIDTH +: AXI_ID_WIDTH];
        assign M_AXI_BRESP[m*2 +: 2] = S_AXI_BRESP[chosen_slave*2 +: 2];

        genvar slave_idx;
        for (slave_idx=0; slave_idx<NS; slave_idx=slave_idx+1) begin : GRANTS
            assign b_grant_to_master[m*NS+slave_idx] = M_AXI_BVALID[m] &&
                M_AXI_BREADY[m] && (chosen_slave == slave_idx);
        end
        wire b_transfer = M_AXI_BVALID[m] && M_AXI_BREADY[m];

        always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
            if (!AXI_ARESETn) begin
                next_slave <= {SLAVE_IDX_W{1'b0}};
                held <= 1'b0;
                held_slave <= {SLAVE_IDX_W{1'b0}};
            end else if (b_transfer) begin
                held <= 1'b0;
                if (chosen_slave == NS-1)
                    next_slave <= {SLAVE_IDX_W{1'b0}};
                else
                    next_slave <= chosen_slave + 1'b1;
            end else if (M_AXI_BVALID[m]) begin
                held <= 1'b1;
                held_slave <= chosen_slave;
            end
        end
    end endgenerate

    generate for (s=0; s<NS; s=s+1) begin : B_READY
        wire [NM-1:0] grants;
        genvar mi;
        for (mi=0; mi<NM; mi=mi+1) begin : READY_OR
            assign grants[mi] = b_grant_to_master[mi*NS+s];
        end
        assign S_AXI_BREADY[s] = |grants;
    end endgenerate

`ifndef SYNTHESIS
    initial if (NM < 1 || NS < 1 || AXI_DATA_WIDTH % 8 != 0) begin
        $display("ERROR: axi_mm_write_path requires NM>=1, NS>=1 and byte-aligned data width");
        $finish;
    end
    generate for (s=0; s<NS; s=s+1) begin : INVALID_BID_MONITOR
        always @(posedge AXI_ACLK) if (AXI_ARESETn && S_AXI_BVALID[s] &&
            response_owner[s*MASTER_ID_WIDTH +: MASTER_ID_WIDTH] >= NM)
            $display("ERROR: slave %0d returned invalid master identifier", s);
    end endgenerate
`endif
endmodule
