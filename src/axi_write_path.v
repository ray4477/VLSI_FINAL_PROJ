`timescale 1ns / 1ps
// The purpose of this code is to implement the write channel communication between the master and the slave through the interconnect 
// The implementation is analog to the read channel communication in axi_interconnect.v
// Major difference is in datapath. For write, it is master to interconnect AW (handshake), then interconnect to slave AW (handshake)
// then interconnect to slave W (handshake), then slave to interconnect B (handshake)

module axi_write_path #(
    parameter AXI_ADDR_WIDTH = 32,
    parameter AXI_DATA_WIDTH = 32,
    parameter AXI_ID_WIDTH   = 4,
    parameter NM             = 1,
    parameter NS             = 4
)(
    input  wire                                 AXI_ACLK,
    input  wire                                 AXI_ARESETn,

    // Master -> interconnect: write addresses
    input  wire [NM*AXI_ID_WIDTH-1:0]           M_AXI_AWID,
    input  wire [NM*AXI_ADDR_WIDTH-1:0]         M_AXI_AWADDR,
    input  wire [4*NM-1:0]                     M_AXI_AWLEN,     // this is data beats - 1 (according to AXI3)
    input  wire [3*NM-1:0]                     M_AXI_AWSIZE,
    input  wire [2*NM-1:0]                     M_AXI_AWBURST,
    input  wire [NM-1:0]                       M_AXI_AWLOCK,
    input  wire [4*NM-1:0]                     M_AXI_AWCACHE,
    input  wire [3*NM-1:0]                     M_AXI_AWPROT,
    input  wire [NM-1:0]                       M_AXI_AWVALID,
    output wire [NM-1:0]                       M_AXI_AWREADY,

    // Master -> interconnect: write data
    input  wire [NM*AXI_ID_WIDTH-1:0]           M_AXI_WID,
    input  wire [NM*AXI_DATA_WIDTH-1:0]         M_AXI_WDATA,
    input  wire [NM*(AXI_DATA_WIDTH/8)-1:0]     M_AXI_WSTRB,
    input  wire [NM-1:0]                       M_AXI_WLAST,
    input  wire [NM-1:0]                       M_AXI_WVALID,
    output wire [NM-1:0]                       M_AXI_WREADY,

    // Interconnect -> master: write response
    output wire [NM*AXI_ID_WIDTH-1:0]           M_AXI_BID,
    output wire [2*NM-1:0]                     M_AXI_BRESP,
    output wire [NM-1:0]                       M_AXI_BVALID,
    input  wire [NM-1:0]                       M_AXI_BREADY,

    // Interconnect -> slaves: write addresses
    output wire [NS*AXI_ID_WIDTH-1:0]           S_AXI_AWID,
    output wire [NS*AXI_ADDR_WIDTH-1:0]         S_AXI_AWADDR,
    output wire [4*NS-1:0]                     S_AXI_AWLEN,
    output wire [3*NS-1:0]                     S_AXI_AWSIZE,
    output wire [2*NS-1:0]                     S_AXI_AWBURST,
    output wire [NS-1:0]                       S_AXI_AWLOCK,
    output wire [4*NS-1:0]                     S_AXI_AWCACHE,
    output wire [3*NS-1:0]                     S_AXI_AWPROT,
    output wire [NS-1:0]                       S_AXI_AWVALID,
    input  wire [NS-1:0]                       S_AXI_AWREADY,

    // Interconnect -> slaves: write data
    output wire [NS*AXI_ID_WIDTH-1:0]           S_AXI_WID,
    output wire [NS*AXI_DATA_WIDTH-1:0]         S_AXI_WDATA,
    output wire [NS*(AXI_DATA_WIDTH/8)-1:0]     S_AXI_WSTRB,
    output wire [NS-1:0]                       S_AXI_WLAST,
    output wire [NS-1:0]                       S_AXI_WVALID,
    input  wire [NS-1:0]                       S_AXI_WREADY,

    // Slaves -> interconnect: write response
    input  wire [NS*AXI_ID_WIDTH-1:0]           S_AXI_BID,
    input  wire [2*NS-1:0]                     S_AXI_BRESP,
    input  wire [NS-1:0]                       S_AXI_BVALID,
    output wire [NS-1:0]                       S_AXI_BREADY
);

    localparam AW_BUNDLE_W = AXI_ID_WIDTH + AXI_ADDR_WIDTH
                            + 4 + 3 + 2 + 1 + 4 + 3 + NS;

    wire [NS-1:0] aw_slave;
    wire          aw_tracker_ready;
    wire          aw_fifo_ready;
    wire          aw_head_valid;
    wire [AW_BUNDLE_W-1:0] aw_head_bundle;
    wire [2:0]    aw_count;
    wire          aw_rd_fire;
    wire          m_aw_fire;
    wire          aw_trk_empty;

    wire [AXI_ID_WIDTH-1:0]   aw_head_id;
    wire [AXI_ADDR_WIDTH-1:0] aw_head_addr;
    wire [3:0]               aw_head_len;
    wire [2:0]               aw_head_size;
    wire [1:0]               aw_head_burst;
    wire                     aw_head_lock;
    wire [3:0]               aw_head_cache;
    wire [2:0]               aw_head_prot;
    wire [NS-1:0]            aw_head_slave;

	//instantiate an address decoder, purpose is to take the AW address, figure out which slave it is targeting (aw_slave)
    addrdecoder #(.NS(NS), .AW(AXI_ADDR_WIDTH)) u_aw_decoder (
        .i_addr(M_AXI_AWADDR[0 +: AXI_ADDR_WIDTH]),
        .o_decode(aw_slave),
        .o_addr()
    );

    // aw_decode_valid ensures that at least one and only one slave is selected
    wire aw_decode_valid = (aw_slave != {NS{1'b0}}) &&
                           ((aw_slave & (aw_slave - 1'b1)) == {NS{1'b0}});
						   
	// aw_prermitted is asserted if the ID tracker permits the request, and aw_decode_valid is 1
    wire aw_permitted = aw_tracker_ready && aw_decode_valid;
	
	// if there is room in the FIFO and aw_permitted is 1, then we can say the interconnect is ready to receive the bundle from the master 
    assign M_AXI_AWREADY[0] = aw_fifo_ready && aw_permitted;
	
	// if the master has valid AW data, and the interconnect is ready to receive it, then fire signal is asserted, this is true for every handshake 
    assign m_aw_fire = M_AXI_AWVALID[0] && M_AXI_AWREADY[0];

	// this is the bundle that will be sent on the AW channel from the master to the FIFO in the interconnect 
    wire [AW_BUNDLE_W-1:0] m_aw_bundle = {
        M_AXI_AWID[0 +: AXI_ID_WIDTH],
        M_AXI_AWADDR[0 +: AXI_ADDR_WIDTH],
        M_AXI_AWLEN[0 +: 4],
        M_AXI_AWSIZE[0 +: 3],
        M_AXI_AWBURST[0 +: 2],
        M_AXI_AWLOCK[0],
        M_AXI_AWCACHE[0 +: 4],
        M_AXI_AWPROT[0 +: 3],
        aw_slave
    };

	//fifo
    sync_fifo #(.WIDTH(AW_BUNDLE_W), .PTR_W(2)) u_aw_fifo (
        .i_clk(AXI_ACLK),
        .i_reset(~AXI_ARESETn),
        .i_wr_valid(M_AXI_AWVALID[0] && aw_permitted), // it will also continuously monitor in i_wr_valid if the master has valid data to send on AW channel and whether the ID tracker is permitting it to receive that new data
        .i_wr_data(m_aw_bundle), // the fifo will receive the bundle as shown above in its i_wr_data input
        .o_wr_ready(aw_fifo_ready), // if internally its memory is not full, then it will keep output o_wr_ready to 1, this indicates FIFO has room to receive new request 
        .o_rd_valid(aw_head_valid), // if it has some valid data in its memory, it will keep o_rd_valid to 1
        .o_rd_data(aw_head_bundle), // if it has some valid data in its memory, it will show up as o_rd_data (the location is determined by its internal read pointer)
        .i_rd_ready(aw_rd_fire), // the fifo will monitor this input to see if the master or the slave is ready for data 
        .o_count(aw_count)
    );

	// this is the unpacking of the bundled signal from the interconnect to the slave side 
    assign {aw_head_id, aw_head_addr, aw_head_len, aw_head_size,
            aw_head_burst, aw_head_lock, aw_head_cache, aw_head_prot,
            aw_head_slave} = aw_head_bundle;

    // id tracker
    wire [AXI_ID_WIDTH-1:0] b_m_id;
    wire b_m_fire;
    wire [NS-1:0] b_pop_slave;
    axi_id_tracker #(.ID_W(AXI_ID_WIDTH), .NS(NS), .D(4)) u_aw_tracker (
        .i_clk(AXI_ACLK),
        .i_rst_n(AXI_ARESETn),
        .i_req_id(M_AXI_AWID[0 +: AXI_ID_WIDTH]), // this input on the AW channel from the master tells the id tracker which id is being used
        .i_req_slave(aw_slave), // this is from the output of the decoder telling the id tracker which slave is being targeted
        .o_req_ok(aw_tracker_ready), //this output indicates whether the ID tracker permits this request, this goes to the FIFO and also determines interconnect ready or not
        .i_push(m_aw_fire), // this input is high if the master has valid data to send on AW channel and the interconnect is ready to receive it, it pushes the AW bundle into memory and increments write pointer
        .i_pop(b_m_fire), // this input is high if the slave and interconnect handshake completes on the B channel indicating successful write, it then increments read pointer  
        .i_pop_id(b_m_id), // this is to indicate which ID to track 
        .o_pop_slave(b_pop_slave), // not needed
        .o_empty(aw_trk_empty)
    );

    // AW -> W: Hold the AW FIFO head until its entire W burst is accepted.
    // aw_granted prevents the selected slave receiving AW twice.

    reg        aw_granted;
    reg [4:0]  beats_left;     // 1..16 W beats for active AW

    assign S_AXI_AWVALID = aw_head_slave &
                             {NS{aw_head_valid && !aw_granted}};
    assign S_AXI_AWID    = {NS{aw_head_id}};
    assign S_AXI_AWADDR  = {NS{aw_head_addr}};
    assign S_AXI_AWLEN   = {NS{aw_head_len}};
    assign S_AXI_AWSIZE  = {NS{aw_head_size}};
    assign S_AXI_AWBURST = {NS{aw_head_burst}};
    assign S_AXI_AWLOCK  = {NS{aw_head_lock}};
    assign S_AXI_AWCACHE = {NS{aw_head_cache}};
    assign S_AXI_AWPROT  = {NS{aw_head_prot}};

    wire aw_slave_fire = aw_head_valid && !aw_granted &&
                         (|(S_AXI_AWREADY & aw_head_slave));

    wire w_id_match = (M_AXI_WID[0 +: AXI_ID_WIDTH] == aw_head_id);
    wire w_last_expected = (beats_left == 5'd1);
    wire w_last_match = (M_AXI_WLAST[0] == w_last_expected);
    wire w_allowed = aw_head_valid && aw_granted &&
                     w_id_match && w_last_match;

    // Only the AW head's destination sees WVALID. Unselected slaves ignore
    // the broadcast WID, WDATA, WSTRB, and WLAST fields.
    assign S_AXI_WVALID = aw_head_slave & {NS{M_AXI_WVALID[0] && w_allowed}};
    assign S_AXI_WID    = {NS{M_AXI_WID[0 +: AXI_ID_WIDTH]}};
    assign S_AXI_WDATA  = {NS{M_AXI_WDATA[0 +: AXI_DATA_WIDTH]}};
    assign S_AXI_WSTRB  = {NS{M_AXI_WSTRB[0 +: AXI_DATA_WIDTH/8]}};
    assign S_AXI_WLAST  = {NS{M_AXI_WLAST[0]}};

    assign M_AXI_WREADY[0] = w_allowed &&
                             (|(S_AXI_WREADY & aw_head_slave));
    wire w_fire = M_AXI_WVALID[0] && M_AXI_WREADY[0];

    // Pop only after a genuine final W handshake; unlike the saved reference,
    // this cannot pop before the destination accepted its AW address.
    assign aw_rd_fire = w_fire && M_AXI_WLAST[0];

    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn) begin
            aw_granted <= 1'b0;
            beats_left <= 5'd0;
        end else if (aw_slave_fire) begin
            aw_granted <= 1'b1;
            beats_left <= {1'b0, aw_head_len} + 5'd1;
        end else if (w_fire) begin
            if (M_AXI_WLAST[0]) begin
                aw_granted <= 1'b0;
                beats_left <= 5'd0;
            end else begin
                beats_left <= beats_left - 5'd1;
            end
        end
    end

    // B: fixed-priority response mux. Hold selection while the master stalls
    // so that newly arriving, higher-priority responses cannot replace a
    // response already presented under VALID && !READY.
    reg [NS-1:0] b_priority;
    reg          b_found;
    integer      k;
    always @* begin
        b_priority = {NS{1'b0}};
        b_found = 1'b0;
        for (k = 0; k < NS; k = k + 1) begin
            if (!b_found && S_AXI_BVALID[k]) begin
                b_priority[k] = 1'b1;
                b_found = 1'b1;
            end
        end
    end

    reg          b_hold;
    reg [NS-1:0] b_hold_sel;
    wire [NS-1:0] b_sel = b_hold ? b_hold_sel : b_priority;
    wire          b_valid_selected = |(S_AXI_BVALID & b_sel);

    reg [AXI_ID_WIDTH-1:0] bid_mux;
    reg [1:0]              bresp_mux;
    integer                j;
    always @* begin
        bid_mux = {AXI_ID_WIDTH{1'b0}};
        bresp_mux = 2'b00;
        for (j = 0; j < NS; j = j + 1) begin
            if (b_sel[j]) begin
                bid_mux = S_AXI_BID[j*AXI_ID_WIDTH +: AXI_ID_WIDTH];
                bresp_mux = S_AXI_BRESP[j*2 +: 2];
            end
        end
    end

    assign M_AXI_BVALID[0] = b_valid_selected;
    assign M_AXI_BID[0 +: AXI_ID_WIDTH] = bid_mux;
    assign M_AXI_BRESP[0 +: 2] = bresp_mux;
    assign S_AXI_BREADY = b_sel & {NS{M_AXI_BREADY[0]}};

    assign b_m_id = M_AXI_BID[0 +: AXI_ID_WIDTH];
    assign b_m_fire = M_AXI_BVALID[0] && M_AXI_BREADY[0];

    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn) begin
            b_hold <= 1'b0;
            b_hold_sel <= {NS{1'b0}};
        end else if (b_hold) begin
            if (b_m_fire)
                b_hold <= 1'b0;
        end else if (b_valid_selected && !M_AXI_BREADY[0]) begin
            b_hold <= 1'b1;
            b_hold_sel <= b_sel;
        end
    end

`ifndef SYNTHESIS
    // Diagnostics for protocol violations in the driving master/slaves.
    always @(posedge AXI_ACLK) if (AXI_ARESETn) begin
        if (M_AXI_WVALID[0] && aw_head_valid && aw_granted && !w_id_match)
            $display("[%m] ERROR: WID does not match active AWID");
        if (M_AXI_WVALID[0] && aw_head_valid && aw_granted && !w_last_match)
            $display("[%m] ERROR: WLAST does not agree with AWLEN");
        if (b_m_fire && b_pop_slave !== b_sel)
            $display("[%m] ERROR: B response came from wrong slave for BID=%0d", b_m_id);
    end
`endif
endmodule
