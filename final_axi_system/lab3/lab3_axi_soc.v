`timescale 1ns / 1ps

// Lab 3 Part B integrated with the existing AXI3-subset interconnect.
module lab3_axi_soc #(
    parameter RAM_INIT_FILE = ""
)(
    input  wire clk,
    input  wire resetn,
    input  wire test,
    input  wire scanin,
    output wire scanout,
    output wire bus_error
);
    localparam NM = 1, NS = 4;
    localparam AXI_ADDR_WIDTH = 32, AXI_DATA_WIDTH = 32;
    localparam AXI_ID_WIDTH = 4, EXT_ID_WIDTH = 5;

    wire phi1, phi2, arm_resetn;
    wire [25:0] arm_addr;
    wire [31:0] arm_data;
    wire arm_read, arm_write;
    wire read_start, write_start, read_done, write_done;
    wire [31:0] axi_addr, write_data, read_data;
    wire [1:0] read_resp, write_resp;

    arm cpu (
        .phi1(phi1), .phi2(phi2), .clear(arm_resetn),
        .test(test), .scanin(scanin), .scanout(scanout),
        .addressBus(arm_addr), .dataBus(arm_data), .en_buses_bar(),
        .memoryRead(arm_read), .memoryWrite(arm_write),
        .mem_req_bar(), .mem_write_read(), .mem_word_byte(), .mode_bar()
    );

    arm_bus_bridge bridge (
        .clk(clk), .resetn(resetn), .arm_resetn(arm_resetn),
        .phi1(phi1), .phi2(phi2), .arm_addr(arm_addr),
        .arm_read(arm_read), .arm_write(arm_write), .arm_data(arm_data),
        .read_start(read_start), .write_start(write_start), .axi_addr(axi_addr),
        .write_data(write_data), .read_done(read_done), .read_data(read_data),
        .read_resp(read_resp), .write_done(write_done), .write_resp(write_resp),
        .bus_error(bus_error)
    );

    wire [NM*AXI_ID_WIDTH-1:0]      m_axi_arid;
    wire [NM*AXI_ADDR_WIDTH-1:0]    m_axi_araddr;
    wire [NM*4-1:0]                 m_axi_arlen;
    wire [NM*3-1:0]                 m_axi_arsize;
    wire [NM*2-1:0]                 m_axi_arburst;
    wire [NM-1:0]                   m_axi_arlock;
    wire [NM*4-1:0]                 m_axi_arcache;
    wire [NM*3-1:0]                 m_axi_arprot;
    wire [NM-1:0]                   m_axi_arvalid;
    wire [NM-1:0]                   m_axi_arready;
    wire [NM*AXI_ID_WIDTH-1:0]      m_axi_rid;
    wire [NM*AXI_DATA_WIDTH-1:0]    m_axi_rdata;
    wire [NM*2-1:0]                 m_axi_rresp;
    wire [NM-1:0]                   m_axi_rlast;
    wire [NM-1:0]                   m_axi_rvalid;
    wire [NM-1:0]                   m_axi_rready;
    wire [NS*EXT_ID_WIDTH-1:0]      s_axi_arid;
    wire [NS*AXI_ADDR_WIDTH-1:0]    s_axi_araddr;
    wire [NS*4-1:0]                 s_axi_arlen;
    wire [NS*3-1:0]                 s_axi_arsize;
    wire [NS*2-1:0]                 s_axi_arburst;
    wire [NS-1:0]                   s_axi_arlock;
    wire [NS*4-1:0]                 s_axi_arcache;
    wire [NS*3-1:0]                 s_axi_arprot;
    wire [NS-1:0]                   s_axi_arvalid;
    wire [NS-1:0]                   s_axi_arready;
    wire [NS*EXT_ID_WIDTH-1:0]      s_axi_rid;
    wire [NS*AXI_DATA_WIDTH-1:0]    s_axi_rdata;
    wire [NS*2-1:0]                 s_axi_rresp;
    wire [NS-1:0]                   s_axi_rlast;
    wire [NS-1:0]                   s_axi_rvalid;
    wire [NS-1:0]                   s_axi_rready;
    wire [NM*AXI_ID_WIDTH-1:0]      m_axi_awid;
    wire [NM*AXI_ADDR_WIDTH-1:0]    m_axi_awaddr;
    wire [NM*4-1:0]                 m_axi_awlen;
    wire [NM*3-1:0]                 m_axi_awsize;
    wire [NM*2-1:0]                 m_axi_awburst;
    wire [NM-1:0]                   m_axi_awlock;
    wire [NM*4-1:0]                 m_axi_awcache;
    wire [NM*3-1:0]                 m_axi_awprot;
    wire [NM-1:0]                   m_axi_awvalid;
    wire [NM-1:0]                   m_axi_awready;
    wire [NM*AXI_ID_WIDTH-1:0]      m_axi_wid;
    wire [NM*AXI_DATA_WIDTH-1:0]    m_axi_wdata;
    wire [NM*(AXI_DATA_WIDTH/8)-1:0] m_axi_wstrb;
    wire [NM-1:0]                   m_axi_wlast;
    wire [NM-1:0]                   m_axi_wvalid;
    wire [NM-1:0]                   m_axi_wready;
    wire [NM*AXI_ID_WIDTH-1:0]      m_axi_bid;
    wire [NM*2-1:0]                 m_axi_bresp;
    wire [NM-1:0]                   m_axi_bvalid;
    wire [NM-1:0]                   m_axi_bready;
    wire [NS*EXT_ID_WIDTH-1:0]      s_axi_awid;
    wire [NS*AXI_ADDR_WIDTH-1:0]    s_axi_awaddr;
    wire [NS*4-1:0]                 s_axi_awlen;
    wire [NS*3-1:0]                 s_axi_awsize;
    wire [NS*2-1:0]                 s_axi_awburst;
    wire [NS-1:0]                   s_axi_awlock;
    wire [NS*4-1:0]                 s_axi_awcache;
    wire [NS*3-1:0]                 s_axi_awprot;
    wire [NS-1:0]                   s_axi_awvalid;
    wire [NS-1:0]                   s_axi_awready;
    wire [NS*EXT_ID_WIDTH-1:0]      s_axi_wid;
    wire [NS*AXI_DATA_WIDTH-1:0]    s_axi_wdata;
    wire [NS*(AXI_DATA_WIDTH/8)-1:0] s_axi_wstrb;
    wire [NS-1:0]                   s_axi_wlast;
    wire [NS-1:0]                   s_axi_wvalid;
    wire [NS-1:0]                   s_axi_wready;
    wire [NS*EXT_ID_WIDTH-1:0]      s_axi_bid;
    wire [NS*2-1:0]                 s_axi_bresp;
    wire [NS-1:0]                   s_axi_bvalid;
    wire [NS-1:0]                   s_axi_bready;

    axi3_master initiator (
        .AXI_ACLK(clk),
        .AXI_ARESETn(resetn),
        .write_start(write_start),
        .write_addr(axi_addr),
        .write_len(4'd0),
        .write_size(3'd2),
        .write_burst(2'b01),
        .write_id(4'd0),
        .write_data_in(write_data),
        .write_strb_in(4'hf),
        .write_beat_accepted(),
        .write_busy(),
        .write_done(write_done),
        .write_resp(write_resp),
        .read_start(read_start),
        .read_addr(axi_addr),
        .read_len(4'd0),
        .read_size(3'd2),
        .read_burst(2'b01),
        .read_id(4'd0),
        .read_data_out(read_data),
        .read_data_valid(),
        .read_last(),
        .read_busy(),
        .read_done(read_done),
        .read_resp(read_resp),
        .ARID(m_axi_arid),
        .ARADDR(m_axi_araddr),
        .ARLEN(m_axi_arlen),
        .ARSIZE(m_axi_arsize),
        .ARBURST(m_axi_arburst),
        .ARLOCK(m_axi_arlock),
        .ARCACHE(m_axi_arcache),
        .ARPROT(m_axi_arprot),
        .ARVALID(m_axi_arvalid),
        .ARREADY(m_axi_arready),
        .RID(m_axi_rid),
        .RDATA(m_axi_rdata),
        .RRESP(m_axi_rresp),
        .RLAST(m_axi_rlast),
        .RVALID(m_axi_rvalid),
        .RREADY(m_axi_rready),
        .AWID(m_axi_awid),
        .AWADDR(m_axi_awaddr),
        .AWLEN(m_axi_awlen),
        .AWSIZE(m_axi_awsize),
        .AWBURST(m_axi_awburst),
        .AWLOCK(m_axi_awlock),
        .AWCACHE(m_axi_awcache),
        .AWPROT(m_axi_awprot),
        .AWVALID(m_axi_awvalid),
        .AWREADY(m_axi_awready),
        .WID(m_axi_wid),
        .WDATA(m_axi_wdata),
        .WSTRB(m_axi_wstrb),
        .WLAST(m_axi_wlast),
        .WVALID(m_axi_wvalid),
        .WREADY(m_axi_wready),
        .BID(m_axi_bid),
        .BRESP(m_axi_bresp),
        .BVALID(m_axi_bvalid),
        .BREADY(m_axi_bready)
    );

`ifdef LAB3_INTERCONNECT_VERILOG_AXI
    verilog_axi_interconnect_adapter #(.NM(NM), .NS(NS)) fabric (
`elsif LAB3_INTERCONNECT_WB2AXIP
    wb2axip_interconnect_adapter #(.NM(NM), .NS(NS)) fabric (
`else
    axi_mm_interconnect #(.NM(NM), .NS(NS)) fabric (
`endif
        .AXI_ACLK(clk),
        .AXI_ARESETn(resetn),
        .M_AXI_ARID(m_axi_arid),
        .M_AXI_ARADDR(m_axi_araddr),
        .M_AXI_ARLEN(m_axi_arlen),
        .M_AXI_ARSIZE(m_axi_arsize),
        .M_AXI_ARBURST(m_axi_arburst),
        .M_AXI_ARLOCK(m_axi_arlock),
        .M_AXI_ARCACHE(m_axi_arcache),
        .M_AXI_ARPROT(m_axi_arprot),
        .M_AXI_ARVALID(m_axi_arvalid),
        .M_AXI_ARREADY(m_axi_arready),
        .M_AXI_RID(m_axi_rid),
        .M_AXI_RDATA(m_axi_rdata),
        .M_AXI_RRESP(m_axi_rresp),
        .M_AXI_RLAST(m_axi_rlast),
        .M_AXI_RVALID(m_axi_rvalid),
        .M_AXI_RREADY(m_axi_rready),
        .S_AXI_ARID(s_axi_arid),
        .S_AXI_ARADDR(s_axi_araddr),
        .S_AXI_ARLEN(s_axi_arlen),
        .S_AXI_ARSIZE(s_axi_arsize),
        .S_AXI_ARBURST(s_axi_arburst),
        .S_AXI_ARLOCK(s_axi_arlock),
        .S_AXI_ARCACHE(s_axi_arcache),
        .S_AXI_ARPROT(s_axi_arprot),
        .S_AXI_ARVALID(s_axi_arvalid),
        .S_AXI_ARREADY(s_axi_arready),
        .S_AXI_RID(s_axi_rid),
        .S_AXI_RDATA(s_axi_rdata),
        .S_AXI_RRESP(s_axi_rresp),
        .S_AXI_RLAST(s_axi_rlast),
        .S_AXI_RVALID(s_axi_rvalid),
        .S_AXI_RREADY(s_axi_rready),
        .M_AXI_AWID(m_axi_awid),
        .M_AXI_AWADDR(m_axi_awaddr),
        .M_AXI_AWLEN(m_axi_awlen),
        .M_AXI_AWSIZE(m_axi_awsize),
        .M_AXI_AWBURST(m_axi_awburst),
        .M_AXI_AWLOCK(m_axi_awlock),
        .M_AXI_AWCACHE(m_axi_awcache),
        .M_AXI_AWPROT(m_axi_awprot),
        .M_AXI_AWVALID(m_axi_awvalid),
        .M_AXI_AWREADY(m_axi_awready),
        .M_AXI_WID(m_axi_wid),
        .M_AXI_WDATA(m_axi_wdata),
        .M_AXI_WSTRB(m_axi_wstrb),
        .M_AXI_WLAST(m_axi_wlast),
        .M_AXI_WVALID(m_axi_wvalid),
        .M_AXI_WREADY(m_axi_wready),
        .M_AXI_BID(m_axi_bid),
        .M_AXI_BRESP(m_axi_bresp),
        .M_AXI_BVALID(m_axi_bvalid),
        .M_AXI_BREADY(m_axi_bready),
        .S_AXI_AWID(s_axi_awid),
        .S_AXI_AWADDR(s_axi_awaddr),
        .S_AXI_AWLEN(s_axi_awlen),
        .S_AXI_AWSIZE(s_axi_awsize),
        .S_AXI_AWBURST(s_axi_awburst),
        .S_AXI_AWLOCK(s_axi_awlock),
        .S_AXI_AWCACHE(s_axi_awcache),
        .S_AXI_AWPROT(s_axi_awprot),
        .S_AXI_AWVALID(s_axi_awvalid),
        .S_AXI_AWREADY(s_axi_awready),
        .S_AXI_WID(s_axi_wid),
        .S_AXI_WDATA(s_axi_wdata),
        .S_AXI_WSTRB(s_axi_wstrb),
        .S_AXI_WLAST(s_axi_wlast),
        .S_AXI_WVALID(s_axi_wvalid),
        .S_AXI_WREADY(s_axi_wready),
        .S_AXI_BID(s_axi_bid),
        .S_AXI_BRESP(s_axi_bresp),
        .S_AXI_BVALID(s_axi_bvalid),
        .S_AXI_BREADY(s_axi_bready)
    );

    axi3_slave #(
        .AXI_ID_WIDTH(EXT_ID_WIDTH), .MEM_ADDR_W(14), .INIT_FILE(RAM_INIT_FILE)
    ) ram (
        .AXI_ACLK(clk),
        .AXI_ARESETn(resetn),
        .S_AXI_AWID(s_axi_awid[0 +: EXT_ID_WIDTH]),
        .S_AXI_AWADDR(s_axi_awaddr[0 +: 32]),
        .S_AXI_AWLEN(s_axi_awlen[0 +: 4]),
        .S_AXI_AWSIZE(s_axi_awsize[0 +: 3]),
        .S_AXI_AWBURST(s_axi_awburst[0 +: 2]),
        .S_AXI_AWLOCK(s_axi_awlock[0]),
        .S_AXI_AWCACHE(s_axi_awcache[0 +: 4]),
        .S_AXI_AWPROT(s_axi_awprot[0 +: 3]),
        .S_AXI_AWVALID(s_axi_awvalid[0]),
        .S_AXI_AWREADY(s_axi_awready[0]),
        .S_AXI_WID(s_axi_wid[0 +: EXT_ID_WIDTH]),
        .S_AXI_WDATA(s_axi_wdata[0 +: 32]),
        .S_AXI_WSTRB(s_axi_wstrb[0 +: 4]),
        .S_AXI_WLAST(s_axi_wlast[0]),
        .S_AXI_WVALID(s_axi_wvalid[0]),
        .S_AXI_WREADY(s_axi_wready[0]),
        .S_AXI_BID(s_axi_bid[0 +: EXT_ID_WIDTH]),
        .S_AXI_BRESP(s_axi_bresp[0 +: 2]),
        .S_AXI_BVALID(s_axi_bvalid[0]),
        .S_AXI_BREADY(s_axi_bready[0]),
        .S_AXI_ARID(s_axi_arid[0 +: EXT_ID_WIDTH]),
        .S_AXI_ARADDR(s_axi_araddr[0 +: 32]),
        .S_AXI_ARLEN(s_axi_arlen[0 +: 4]),
        .S_AXI_ARSIZE(s_axi_arsize[0 +: 3]),
        .S_AXI_ARBURST(s_axi_arburst[0 +: 2]),
        .S_AXI_ARLOCK(s_axi_arlock[0]),
        .S_AXI_ARCACHE(s_axi_arcache[0 +: 4]),
        .S_AXI_ARPROT(s_axi_arprot[0 +: 3]),
        .S_AXI_ARVALID(s_axi_arvalid[0]),
        .S_AXI_ARREADY(s_axi_arready[0]),
        .S_AXI_RID(s_axi_rid[0 +: EXT_ID_WIDTH]),
        .S_AXI_RDATA(s_axi_rdata[0 +: 32]),
        .S_AXI_RRESP(s_axi_rresp[0 +: 2]),
        .S_AXI_RLAST(s_axi_rlast[0]),
        .S_AXI_RVALID(s_axi_rvalid[0]),
        .S_AXI_RREADY(s_axi_rready[0])
    );

    axi_tinyml #(.ID_WIDTH(EXT_ID_WIDTH)) accelerator (
        .clk(clk),
        .resetn(resetn),
        .arid(s_axi_arid[EXT_ID_WIDTH +: EXT_ID_WIDTH]),
        .araddr(s_axi_araddr[32 +: 32]),
        .arlen(s_axi_arlen[4 +: 4]),
        .arsize(s_axi_arsize[3 +: 3]),
        .arvalid(s_axi_arvalid[1]),
        .arready(s_axi_arready[1]),
        .rid(s_axi_rid[EXT_ID_WIDTH +: EXT_ID_WIDTH]),
        .rdata(s_axi_rdata[32 +: 32]),
        .rresp(s_axi_rresp[2 +: 2]),
        .rlast(s_axi_rlast[1]),
        .rvalid(s_axi_rvalid[1]),
        .rready(s_axi_rready[1]),
        .awid(s_axi_awid[EXT_ID_WIDTH +: EXT_ID_WIDTH]),
        .awaddr(s_axi_awaddr[32 +: 32]),
        .awlen(s_axi_awlen[4 +: 4]),
        .awsize(s_axi_awsize[3 +: 3]),
        .awvalid(s_axi_awvalid[1]),
        .awready(s_axi_awready[1]),
        .wdata(s_axi_wdata[32 +: 32]),
        .wstrb(s_axi_wstrb[4 +: 4]),
        .wlast(s_axi_wlast[1]),
        .wvalid(s_axi_wvalid[1]),
        .wready(s_axi_wready[1]),
        .bid(s_axi_bid[EXT_ID_WIDTH +: EXT_ID_WIDTH]),
        .bresp(s_axi_bresp[2 +: 2]),
        .bvalid(s_axi_bvalid[1]),
        .bready(s_axi_bready[1])
    );

    // The bridge routes all ARM transactions to regions 0 and 1.
    assign s_axi_arready[NS-1:2] = 2'b00;
    assign s_axi_rid[NS*EXT_ID_WIDTH-1:2*EXT_ID_WIDTH] = {(NS-2)*EXT_ID_WIDTH{1'b0}};
    assign s_axi_rdata[NS*AXI_DATA_WIDTH-1:2*AXI_DATA_WIDTH] = {(NS-2)*AXI_DATA_WIDTH{1'b0}};
    assign s_axi_rresp[NS*2-1:2*2] = {(NS-2)*2{1'b0}};
    assign s_axi_rlast[NS-1:2] = 2'b00;
    assign s_axi_rvalid[NS-1:2] = 2'b00;
    assign s_axi_awready[NS-1:2] = 2'b00;
    assign s_axi_wready[NS-1:2] = 2'b00;
    assign s_axi_bid[NS*EXT_ID_WIDTH-1:2*EXT_ID_WIDTH] = {(NS-2)*EXT_ID_WIDTH{1'b0}};
    assign s_axi_bresp[NS*2-1:2*2] = {(NS-2)*2{1'b0}};
    assign s_axi_bvalid[NS-1:2] = 2'b00;
endmodule
