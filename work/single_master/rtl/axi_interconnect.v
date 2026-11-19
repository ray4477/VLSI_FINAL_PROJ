module axi_interconnect#(
    parameter AXI_ADDR_WIDTH = 32,
    parameter AXI_DATA_WIDTH = 32,
    parameter AXI_ID_WIDTH = 4,

    parameter NM = 1, // Number of masters
    parameter NS = 4 // Number of slaves
)(
    // Global signals
    input  wire                              AXI_ACLK,
    input  wire                              AXI_ARESETn,

    // Write Address (WA) : master -> xbar
    input  wire [NM*AXI_ID_WIDTH    -1:0]    M_AXI_AWID,
    input  wire [NM*AXI_ADDR_WIDTH  -1:0]    M_AXI_AWADDR,
    input  wire [4*NM -1:0]                  M_AXI_AWLEN,      // 4b: 0=>1 .. 15=>16 transfers
    input  wire [3*NM -1:0]                  M_AXI_AWSIZE,     // 3b: log2(bytes)
    input  wire [2*NM -1:0]                  M_AXI_AWBURST,    // 2b: FIXED/INCR/WRAP
    input  wire [NM -1:0]                    M_AXI_AWLOCK,     // 1b: 0 normal / 1 exclusive
    input  wire [4*NM -1:0]                  M_AXI_AWCACHE,
    input  wire [3*NM -1:0]                  M_AXI_AWPROT,
    input  wire [NM -1:0]                    M_AXI_AWVALID,
    output wire [NM -1:0]                    M_AXI_AWREADY,

    // Write Data (W) : master -> xbar
    input  wire [NM*AXI_ID_WIDTH     -1:0]   M_AXI_WID,
    input  wire [NM*AXI_DATA_WIDTH   -1:0]   M_AXI_WDATA,
    input  wire [NM*(AXI_DATA_WIDTH/8) -1:0] M_AXI_WSTRB,      // 1 bit / data byte
    input  wire [NM -1:0]                    M_AXI_WLAST,
    input  wire [NM -1:0]                    M_AXI_WVALID,
    output wire [NM -1:0]                    M_AXI_WREADY,

    // Write Response (B) : xbar -> master
    output wire [NM*AXI_ID_WIDTH   -1:0]     M_AXI_BID,
    output wire [2*NM -1:0]                  M_AXI_BRESP,      // 2b: OKAY/EXOKAY/SLVERR/DECERR
    output wire [NM -1:0]                    M_AXI_BVALID,
    input  wire [NM -1:0]                    M_AXI_BREADY,

    // Read Address (AR) : master -> xbar
    input  wire [NM*AXI_ID_WIDTH    -1:0]    M_AXI_ARID,
    input  wire [NM*AXI_ADDR_WIDTH  -1:0]    M_AXI_ARADDR,
    input  wire [4*NM -1:0]                  M_AXI_ARLEN,
    input  wire [3*NM -1:0]                  M_AXI_ARSIZE,
    input  wire [2*NM -1:0]                  M_AXI_ARBURST,
    input  wire [NM -1:0]                    M_AXI_ARLOCK,
    input  wire [4*NM -1:0]                  M_AXI_ARCACHE,
    input  wire [3*NM -1:0]                  M_AXI_ARPROT,
    input  wire [NM -1:0]                    M_AXI_ARVALID,
    output wire [NM -1:0]                    M_AXI_ARREADY,

    // Read Data (R) : xbar -> master
    output wire [NM*AXI_DATA_WIDTH -1:0]     M_AXI_RDATA,
    output wire [2*NM -1:0]                  M_AXI_RRESP,
    output wire [NM -1:0]                    M_AXI_RLAST,
    output wire [NM*AXI_ID_WIDTH   -1:0]     M_AXI_RID,
    output wire [NM -1:0]                    M_AXI_RVALID,
    input  wire [NM -1:0]                    M_AXI_RREADY,


    //
    // Slave connections
    //

    // Write Address (AW) : xbar -> slave
    output wire [NS*AXI_ID_WIDTH    -1:0]    S_AXI_AWID,
    output wire [NS*AXI_ADDR_WIDTH  -1:0]    S_AXI_AWADDR,
    output wire [4*NS -1:0]                  S_AXI_AWLEN,
    output wire [3*NS -1:0]                  S_AXI_AWSIZE,
    output wire [2*NS -1:0]                  S_AXI_AWBURST,
    output wire [NS -1:0]                    S_AXI_AWLOCK,
    output wire [4*NS -1:0]                  S_AXI_AWCACHE,
    output wire [3*NS -1:0]                  S_AXI_AWPROT,
    output wire [NS -1:0]                    S_AXI_AWVALID,
    input  wire [NS -1:0]                    S_AXI_AWREADY,

    // Write Data (W) : xbar -> slave
    output wire [NS*AXI_ID_WIDTH     -1:0]   S_AXI_WID,
    output wire [NS*AXI_DATA_WIDTH   -1:0]   S_AXI_WDATA,
    output wire [NS*(AXI_DATA_WIDTH/8) -1:0] S_AXI_WSTRB,
    output wire [NS -1:0]                    S_AXI_WLAST,
    output wire [NS -1:0]                    S_AXI_WVALID,
    input  wire [NS -1:0]                    S_AXI_WREADY,

    // Write Response (B) : slave -> xbar
    input  wire [NS*AXI_ID_WIDTH   -1:0]     S_AXI_BID,
    input  wire [2*NS -1:0]                  S_AXI_BRESP,
    input  wire [NS -1:0]                    S_AXI_BVALID,
    output wire [NS -1:0]                    S_AXI_BREADY,

    // Read Address (AR) : xbar -> slave
    output wire [NS*AXI_ID_WIDTH    -1:0]    S_AXI_ARID,
    output wire [NS*AXI_ADDR_WIDTH  -1:0]    S_AXI_ARADDR,
    output wire [4*NS -1:0]                  S_AXI_ARLEN,
    output wire [3*NS -1:0]                  S_AXI_ARSIZE,
    output wire [2*NS -1:0]                  S_AXI_ARBURST,
    output wire [NS -1:0]                    S_AXI_ARLOCK,
    output wire [4*NS -1:0]                  S_AXI_ARCACHE,
    output wire [3*NS -1:0]                  S_AXI_ARPROT,
    output wire [NS -1:0]                    S_AXI_ARVALID,
    input  wire [NS -1:0]                    S_AXI_ARREADY,

    // Read Data (R) : slave -> xbar
    input  wire [NS*AXI_DATA_WIDTH -1:0]     S_AXI_RDATA,
    input  wire [2*NS -1:0]                  S_AXI_RRESP,
    input  wire [NS -1:0]                    S_AXI_RLAST,
    input  wire [NS*AXI_ID_WIDTH   -1:0]     S_AXI_RID,
    input  wire [NS -1:0]                    S_AXI_RVALID,
    output wire [NS -1:0]                    S_AXI_RREADY

);

    // =============
    // Read Address (AR) channel : master -> sync_fifo -> selected slave
    //
    //   write side : M_AXI_ARVALID + bundle  <->  o_wr_ready (= M_AXI_ARREADY)
    //   read  side : head bundle + o_rd_valid <->  i_rd_ready (= arready on target)
    //
    // The FIFO is read-first: while o_rd_valid is high the head beat is
    // presented combinationally, and a pop (o_rd_valid && i_rd_ready)
    // advances the head at the same posedge the slave sampled it.
    // o_wr_ready / o_rd_valid depend on occupancy only -> no comb loop,
    // and master -> fifo -> slave is acyclic -> no deadlock on AR alone.
    // =============

    integer iN, iM;

    // Full AR beat from master : {id, addr, len, size, burst, lock, cache, prot, slave one-hot}
    localparam AR_BUNDLE_W = AXI_ID_WIDTH + AXI_ADDR_WIDTH + 4 + 3 + 2 + 1 + 4 + 3 + NS;

    wire  [NS-1:0]           ar_slave;
    wire                    tracker_id_ready;
    wire [AR_BUNDLE_W-1:0]  ar_head_bundle;
    wire                    ar_head_valid;
    wire                    ar_fifo_ready;
    wire                    ar_rd_fire;
    wire                    m_ar_fire;
    wire [2:0]              ar_count;

    // Unpack the head beat
    wire [AXI_ID_WIDTH-1:0]  ar_head_id;
    wire [AXI_ADDR_WIDTH-1:0] ar_head_addr;
    wire [3:0]               ar_head_len;
    wire [2:0]               ar_head_size;
    wire [1:0]               ar_head_burst;
    wire                     ar_head_lock;
    wire [3:0]               ar_head_cache;
    wire [2:0]               ar_head_prot;
    wire [NS-1:0]            ar_head_slave;

    // R-channel completion signals
    wire                      r_m_fire;
    wire                      r_m_last;
    wire [AXI_ID_WIDTH-1:0]   r_m_id;
    wire [NS-1:0]             r_pop_slave;
    wire                      trk_empty;

    assign m_ar_fire = M_AXI_ARVALID[0] & M_AXI_ARREADY[0];

    // TODO: replace zeroes with master index when we get around to multiple masters
    wire [AR_BUNDLE_W-1:0] m_ar_bundle = {
        M_AXI_ARID    [0*AXI_ID_WIDTH   +: AXI_ID_WIDTH],
        M_AXI_ARADDR  [0*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH],
        M_AXI_ARLEN   [0*4 +: 4],
        M_AXI_ARSIZE  [0*3 +: 3],
        M_AXI_ARBURST [0*2 +: 2],
        M_AXI_ARLOCK  [0],
        M_AXI_ARCACHE [0*4 +: 4],
        M_AXI_ARPROT  [0*3 +: 3],
        ar_slave      [NS-1:0]
    };

    assign {ar_head_id, ar_head_addr, ar_head_len, ar_head_size,
            ar_head_burst, ar_head_lock, ar_head_cache, ar_head_prot, ar_head_slave} = ar_head_bundle;

    addrdecoder #(.NS(NS), .AW(AXI_ADDR_WIDTH))
    u_dec_live (
        .i_addr(M_AXI_ARADDR[0*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
        .o_decode(ar_slave)
    );

    wire m_arready_f = ar_fifo_ready & tracker_id_ready;
    assign M_AXI_ARREADY[0] = ar_fifo_ready & tracker_id_ready;

    // completion signals (when a R burst is complete, we decrement the ID associated with the slave)
    assign r_m_id   = M_AXI_RID[0*AXI_ID_WIDTH +: AXI_ID_WIDTH];
    assign r_m_fire = M_AXI_RVALID[0] & M_AXI_RREADY[0];
    assign r_m_last = r_m_fire & M_AXI_RLAST[0];
    axi_id_tracker #(.ID_W(AXI_ID_WIDTH), .NS(NS), .D(4))
    mr_tracker (
        .i_clk(AXI_ACLK), .i_rst_n(AXI_ARESETn),
        .i_push(m_ar_fire),
        .i_req_id(M_AXI_ARID[0*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
        .i_req_slave(ar_slave),
        .i_pop(r_m_last),
        .i_pop_id(r_m_id),
        .o_req_ok(tracker_id_ready),
        .o_pop_slave(r_pop_slave),
        .o_empty(trk_empty)
    );

    // Fire only when the desired slave is ready and we have a queued beat
    assign ar_rd_fire = ar_head_valid & |(S_AXI_ARREADY & ar_head_slave);
    sync_fifo #(.WIDTH(AR_BUNDLE_W), .PTR_W(2)) m_arfifo (
        .i_clk      (AXI_ACLK),
        .i_reset    (~AXI_ARESETn),   // fifo i_reset is active-high
        .i_wr_valid (M_AXI_ARVALID[0] & tracker_id_ready), // gate FIFO push by tracker permission
        .i_wr_data  (m_ar_bundle),
        .o_wr_ready (ar_fifo_ready),
        .o_rd_valid (ar_head_valid),
        .o_rd_data  (ar_head_bundle),
        .i_rd_ready (ar_rd_fire),
        .o_count    (ar_count)
    );

    

    // Slave-facing AR: broadcast the head to all slave ports, valid only
    // on the decoded target, and only while the FIFO is non-empty.
    // TODO: arbitration will need to change this here
    assign S_AXI_ARVALID  = ar_head_slave & {NS{ar_head_valid}};
    assign S_AXI_ARID     = { {NS{ar_head_id}} };
    assign S_AXI_ARADDR   = { {NS{ar_head_addr}} };
    assign S_AXI_ARLEN    = { {NS{ar_head_len}} };
    assign S_AXI_ARSIZE   = { {NS{ar_head_size}} };
    assign S_AXI_ARBURST  = { {NS{ar_head_burst}} };
    assign S_AXI_ARLOCK   = { {NS{ar_head_lock}} };
    assign S_AXI_ARCACHE  = { {NS{ar_head_cache}} };
    assign S_AXI_ARPROT   = { {NS{ar_head_prot}} };


    //
    // Read data channel (R)    
    //

    // R-response arbitration: fixed priority for *new* selections, but keep
    // a previously presented response selected while the master stalls.
    // Without r_hold, a newly-valid higher-priority slave could change
    // M_AXI_RDATA/RID/RRESP/RLAST while M_AXI_RVALID && !M_AXI_RREADY.
    reg  [NS-1:0] r_priority;
    reg           r_priority_found;
    reg           r_hold;
    reg  [NS-1:0] r_hold_sel;
    wire [NS-1:0] r_sel = r_hold ? r_hold_sel : r_priority;
    wire          r_valid_selected = |(S_AXI_RVALID & r_sel);
    integer r_priority_idx;

    always @(*) begin
        r_priority = {NS{1'b0}};
        r_priority_found = 1'b0;
        for (r_priority_idx = 0; r_priority_idx < NS; r_priority_idx = r_priority_idx + 1) begin
            if (!r_priority_found && S_AXI_RVALID[r_priority_idx]) begin
                r_priority[r_priority_idx] = 1'b1;
                r_priority_found = 1'b1;
            end
        end
    end

    // Lock the slave chosen for a stalled beat. Unlock on its handshake;
    // the next beat can be arbitrated independently (read interleaving).
    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn) begin
            r_hold <= 1'b0;
            r_hold_sel <= {NS{1'b0}};
        end else if (r_m_fire) begin
            r_hold <= 1'b0;
        end else if (r_valid_selected && !M_AXI_RREADY[0]) begin
            r_hold <= 1'b1;
            r_hold_sel <= r_sel;
        end
    end

    // Mux read signals based on the selected slave.
    reg  [AXI_DATA_WIDTH-1:0] rdata_mux;
    reg  [1:0]                rresp_mux;
    reg                       rlast_mux;
    reg  [AXI_ID_WIDTH-1:0]   rid_mux;
    integer r_mux_idx;
    always @(*) begin
        rdata_mux = {AXI_DATA_WIDTH{1'b0}};
        rresp_mux = 2'b00;
        rlast_mux = 1'b0;
        rid_mux   = {AXI_ID_WIDTH{1'b0}};
        for (r_mux_idx = 0; r_mux_idx < NS; r_mux_idx = r_mux_idx + 1)
            if (r_sel[r_mux_idx]) begin
                rdata_mux = S_AXI_RDATA [r_mux_idx*AXI_DATA_WIDTH +: AXI_DATA_WIDTH];
                rresp_mux = S_AXI_RRESP [r_mux_idx*2            +: 2];
                rlast_mux = S_AXI_RLAST [r_mux_idx];
                rid_mux   = S_AXI_RID   [r_mux_idx*AXI_ID_WIDTH +: AXI_ID_WIDTH];
            end
    end

    assign M_AXI_RVALID[0] = r_valid_selected;
    assign M_AXI_RDATA  [0*AXI_DATA_WIDTH +: AXI_DATA_WIDTH] = rdata_mux;
    assign M_AXI_RRESP  [0*2            +: 2]                = rresp_mux;
    assign M_AXI_RLAST  [0]                                  = rlast_mux;
    assign M_AXI_RID    [0*AXI_ID_WIDTH +: AXI_ID_WIDTH]     = rid_mux;

    // Only selected slave receives RREADY. If the master is stalled, no
    // slave advances; held selection keeps the master's fields stable.
    genvar gr;
    generate
        for (gr = 0; gr < NS; gr = gr + 1) begin : gen_rready
            assign S_AXI_RREADY[gr] = M_AXI_RREADY[0] & r_sel[gr];
        end
    endgenerate

    // ========================================================================
    // WRITE PATH INTEGRATION (WORKING COPY ONLY)
    // This instance drives AW, W, and B. Existing logic above drives AR and R.
    // No other logic in this module drives AW/W/B; no double drivers.
    // Read and write have independent FIFO and ID tracker instances.
    // ========================================================================
    axi_write_path #(
        .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
        .AXI_ID_WIDTH(AXI_ID_WIDTH),
        .NM(NM),
        .NS(NS)
    ) u_write_path (
        .AXI_ACLK(AXI_ACLK),
        .AXI_ARESETn(AXI_ARESETn),
        .M_AXI_AWID(M_AXI_AWID),
        .M_AXI_AWADDR(M_AXI_AWADDR),
        .M_AXI_AWLEN(M_AXI_AWLEN),
        .M_AXI_AWSIZE(M_AXI_AWSIZE),
        .M_AXI_AWBURST(M_AXI_AWBURST),
        .M_AXI_AWLOCK(M_AXI_AWLOCK),
        .M_AXI_AWCACHE(M_AXI_AWCACHE),
        .M_AXI_AWPROT(M_AXI_AWPROT),
        .M_AXI_AWVALID(M_AXI_AWVALID),
        .M_AXI_AWREADY(M_AXI_AWREADY),
        .M_AXI_WID(M_AXI_WID),
        .M_AXI_WDATA(M_AXI_WDATA),
        .M_AXI_WSTRB(M_AXI_WSTRB),
        .M_AXI_WLAST(M_AXI_WLAST),
        .M_AXI_WVALID(M_AXI_WVALID),
        .M_AXI_WREADY(M_AXI_WREADY),
        .M_AXI_BID(M_AXI_BID),
        .M_AXI_BRESP(M_AXI_BRESP),
        .M_AXI_BVALID(M_AXI_BVALID),
        .M_AXI_BREADY(M_AXI_BREADY),
        .S_AXI_AWID(S_AXI_AWID),
        .S_AXI_AWADDR(S_AXI_AWADDR),
        .S_AXI_AWLEN(S_AXI_AWLEN),
        .S_AXI_AWSIZE(S_AXI_AWSIZE),
        .S_AXI_AWBURST(S_AXI_AWBURST),
        .S_AXI_AWLOCK(S_AXI_AWLOCK),
        .S_AXI_AWCACHE(S_AXI_AWCACHE),
        .S_AXI_AWPROT(S_AXI_AWPROT),
        .S_AXI_AWVALID(S_AXI_AWVALID),
        .S_AXI_AWREADY(S_AXI_AWREADY),
        .S_AXI_WID(S_AXI_WID),
        .S_AXI_WDATA(S_AXI_WDATA),
        .S_AXI_WSTRB(S_AXI_WSTRB),
        .S_AXI_WLAST(S_AXI_WLAST),
        .S_AXI_WVALID(S_AXI_WVALID),
        .S_AXI_WREADY(S_AXI_WREADY),
        .S_AXI_BID(S_AXI_BID),
        .S_AXI_BRESP(S_AXI_BRESP),
        .S_AXI_BVALID(S_AXI_BVALID),
        .S_AXI_BREADY(S_AXI_BREADY)
    );

endmodule
