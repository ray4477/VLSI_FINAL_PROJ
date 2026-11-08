
    // =============
    // Write Address (AW) + Write Data (W) + Write Response (B) channels
    //
    //   Mirrors the AR/R path:
    //     - AW FIFO queues write requests (master -> fifo -> selected slave)
    //     - aw_id_tracker tracks outstanding write IDs, gates M_AXI_AWREADY,
    //       retires on the master-side B handshake (BVALID & BREADY, BID)
    //     - B responses are muxed back to the master (fixed priority)
    //
    //   THE NEW WRINKLE vs reads: the W data channel is a SINGLE shared
    //   stream with no address. A W beat can only be correlated to an AW by
    //   ORDER, so the interconnect feeds W strictly to the FIFO head and pops
    //   the head only when that write's WLAST is accepted. This serializes
    //   the W data path (one write's data at a time) but is the correct,
    //   simple form.
    // =============

    localparam AW_BUNDLE_W = AXI_ID_WIDTH + AXI_ADDR_WIDTH + 4 + 3 + 2 + 1 + 4 + 3 + NS;

    wire  [NS-1:0]           aw_slave;
    wire                    aw_tracker_ready;
    wire [AW_BUNDLE_W-1:0]  aw_head_bundle;
    wire                    aw_head_valid;
    wire                    aw_fifo_ready;
    wire                    aw_rd_fire;
    wire                    m_aw_fire;
    wire [2:0]              aw_count;

    wire [AXI_ID_WIDTH-1:0]  aw_head_id;
    wire [AXI_ADDR_WIDTH-1:0] aw_head_addr;
    wire [3:0]               aw_head_len;
    wire [2:0]               aw_head_size;
    wire [1:0]               aw_head_burst;
    wire                     aw_head_lock;
    wire [3:0]               aw_head_cache;
    wire [2:0]               aw_head_prot;
    wire [NS-1:0]            aw_head_slave;

    wire [AXI_ID_WIDTH-1:0]   b_m_id;
    wire                      b_m_fire;
    wire [NS-1:0]             b_pop_slave;
    wire                      aw_trk_empty;

    assign m_aw_fire = M_AXI_AWVALID[0] & M_AXI_AWREADY[0];

    wire [AW_BUNDLE_W-1:0] m_aw_bundle = {
        M_AXI_AWID    [0*AXI_ID_WIDTH   +: AXI_ID_WIDTH],
        M_AXI_AWADDR  [0*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH],
        M_AXI_AWLEN   [0*4 +: 4],
        M_AXI_AWSIZE  [0*3 +: 3],
        M_AXI_AWBURST [0*2 +: 2],
        M_AXI_AWLOCK  [0],
        M_AXI_AWCACHE [0*4 +: 4],
        M_AXI_AWPROT  [0*3 +: 3],
        aw_slave      [NS-1:0]
    };

    assign {aw_head_id, aw_head_addr, aw_head_len, aw_head_size,
            aw_head_burst, aw_head_lock, aw_head_cache, aw_head_prot, aw_head_slave} = aw_head_bundle;

    addrdecoder #(.NS(NS), .AW(AXI_ADDR_WIDTH))
    u_dec_aw (
        .i_addr(M_AXI_AWADDR[0*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
        .o_decode(aw_slave)
    );

    assign M_AXI_AWREADY[0] = aw_fifo_ready & aw_tracker_ready;

    // B completion: retire the write tracker on the master-side B handshake.
    assign b_m_id   = M_AXI_BID[0*AXI_ID_WIDTH +: AXI_ID_WIDTH];
    assign b_m_fire = M_AXI_BVALID[0] & M_AXI_BREADY[0];
    axi_id_tracker #(.ID_W(AXI_ID_WIDTH), .NS(NS), .D(4))
    aw_tracker (
        .i_clk(AXI_ACLK), .i_rst_n(AXI_ARESETn),
        .i_push(m_aw_fire),
        .i_req_id(M_AXI_AWID[0*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
        .i_req_slave(aw_slave),
        .i_pop(b_m_fire),
        .i_pop_id(b_m_id),
        .o_req_ok(aw_tracker_ready),
        .o_pop_slave(b_pop_slave),
        .o_empty(aw_trk_empty)
    );

    // ---- AW head presentation + W serialization ---------------------------
    // Present the head AW to its slave until the slave accepts it (aw_granted),
    // then deassert S_AWVALID (no duplicate AW beat). Feed the W stream to the
    // head slave, only after the head AW is granted (so the slave has the
    // address before data). Pop the FIFO head when the head write's WLAST is
    // accepted.
    reg  aw_granted;
    wire aw_aw_fire = aw_head_valid & ~aw_granted & |(S_AXI_AWREADY & aw_head_slave);
    assign aw_rd_fire = aw_head_valid & M_AXI_WVALID[0] & M_AXI_WLAST[0]
                                & |(S_AXI_WREADY & aw_head_slave);

    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn)
            aw_granted <= 1'b0;
        else if (aw_rd_fire)
            aw_granted <= 1'b0;   // head popped; next write starts fresh
        else if (aw_aw_fire)
            aw_granted <= 1'b1;   // slave accepted the head AW
    end

    sync_fifo #(.WIDTH(AW_BUNDLE_W), .PTR_W(2)) m_awfifo (
        .i_clk      (AXI_ACLK),
        .i_reset    (~AXI_ARESETn),
        .i_wr_valid (M_AXI_AWVALID[0]),
        .i_wr_data  (m_aw_bundle),
        .o_wr_ready (aw_fifo_ready),
        .o_rd_valid (aw_head_valid),
        .o_rd_data  (aw_head_bundle),
        .i_rd_ready (aw_rd_fire),
        .o_count    (aw_count)
    );

    // Slave-facing AW: present the head to the target slave until granted.
    assign S_AXI_AWVALID = aw_head_slave & {NS{aw_head_valid & ~aw_granted}};
    assign S_AXI_AWID    = { {NS{aw_head_id}} };
    assign S_AXI_AWADDR  = { {NS{aw_head_addr}} };
    assign S_AXI_AWLEN   = { {NS{aw_head_len}} };
    assign S_AXI_AWSIZE  = { {NS{aw_head_size}} };
    assign S_AXI_AWBURST = { {NS{aw_head_burst}} };
    assign S_AXI_AWLOCK  = { {NS{aw_head_lock}} };
    assign S_AXI_AWCACHE = { {NS{aw_head_cache}} };
    assign S_AXI_AWPROT  = { {NS{aw_head_prot}} };

    // Slave-facing W: feed the shared W stream to the head slave only, after
    // the head AW is granted. M_WREADY is the head slave's WREADY.
    assign S_AXI_WVALID = aw_head_slave & {NS{M_AXI_WVALID[0] & aw_head_valid & aw_granted}};
    assign S_AXI_WID    = { {NS{M_AXI_WID[0*AXI_ID_WIDTH +: AXI_ID_WIDTH]}} };
    assign S_AXI_WDATA  = { {NS{M_AXI_WDATA[0*AXI_DATA_WIDTH +: AXI_DATA_WIDTH]}} };
    assign S_AXI_WSTRB  = { {NS{M_AXI_WSTRB[0*(AXI_DATA_WIDTH/8) +: (AXI_DATA_WIDTH/8)]}} };
    assign S_AXI_WLAST  = {NS{M_AXI_WLAST[0]}};
    assign M_AXI_WREADY[0] = aw_head_valid & aw_granted & |(S_AXI_WREADY & aw_head_slave);

    // ---- B response mux (mirror of the R mux) ----------------------------
    reg  [NS-1:0] b_sel;
    reg  [NS:0]   b_hi;
    integer       b;
    always @(*) begin
        b_hi = {NS+1{1'b0}};
        for (b = 0; b < NS; b = b + 1) begin
            b_sel[b]  = S_AXI_BVALID[b] & ~b_hi[b];
            b_hi[b+1] = b_hi[b] | S_AXI_BVALID[b];
        end
    end

    reg  [AXI_ID_WIDTH-1:0] bid_mux;
    reg  [1:0]              bresp_mux;
    always @(*) begin
        bid_mux   = {AXI_ID_WIDTH{1'b0}};
        bresp_mux = 2'b00;
        for (b = 0; b < NS; b = b + 1)
            if (b_sel[b]) begin
                bid_mux   = S_AXI_BID   [b*AXI_ID_WIDTH +: AXI_ID_WIDTH];
                bresp_mux = S_AXI_BRESP [b*2            +: 2];
            end
    end

    assign M_AXI_BVALID[0] = |S_AXI_BVALID;
    assign M_AXI_BID  [0*AXI_ID_WIDTH +: AXI_ID_WIDTH] = bid_mux;
    assign M_AXI_BRESP[0*2            +: 2]            = bresp_mux;

    genvar gb;
    generate
        for (gb = 0; gb < NS; gb = gb + 1) begin : gen_bready
            assign S_AXI_BREADY[gb] = M_AXI_BREADY[0] & b_sel[gb];
        end
    endgenerate
