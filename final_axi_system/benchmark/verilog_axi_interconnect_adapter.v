`timescale 1ns / 1ps
`default_nettype wire
// ============================================================================
// Drop-in AXI3-interface adapter around alexforencich/verilog-axi axi_crossbar.
// Matches the parameters, port names, and top-bit address map of
// axi_mm_interconnect so it can be swapped directly into tb_bus_benchmark and
// lab3_axi_soc.
// ============================================================================
module verilog_axi_interconnect_adapter #(
    parameter AXI_ADDR_WIDTH  = 32,
    parameter AXI_DATA_WIDTH  = 32,
    parameter AXI_ID_WIDTH    = 4,
    parameter NM              = 2,
    parameter NS              = 4,
    parameter MASTER_ID_WIDTH = (NM <= 1) ? 1 : $clog2(NM),
    parameter EXT_ID_WIDTH    = AXI_ID_WIDTH + MASTER_ID_WIDTH,
    parameter KEEP_REG        = 0
)(
    input  wire                                        AXI_ACLK,
    input  wire                                        AXI_ARESETn,
    input  wire [NM*AXI_ID_WIDTH-1:0]                  M_AXI_ARID,
    input  wire [NM*AXI_ADDR_WIDTH-1:0]                M_AXI_ARADDR,
    input  wire [NM*4-1:0]                             M_AXI_ARLEN,
    input  wire [NM*3-1:0]                             M_AXI_ARSIZE,
    input  wire [NM*2-1:0]                             M_AXI_ARBURST,
    input  wire [NM-1:0]                               M_AXI_ARLOCK,
    input  wire [NM*4-1:0]                             M_AXI_ARCACHE,
    input  wire [NM*3-1:0]                             M_AXI_ARPROT,
    input  wire [NM-1:0]                               M_AXI_ARVALID,
    output wire [NM-1:0]                               M_AXI_ARREADY,
    output wire [NM*AXI_ID_WIDTH-1:0]                  M_AXI_RID,
    output wire [NM*AXI_DATA_WIDTH-1:0]                M_AXI_RDATA,
    output wire [NM*2-1:0]                             M_AXI_RRESP,
    output wire [NM-1:0]                               M_AXI_RLAST,
    output wire [NM-1:0]                               M_AXI_RVALID,
    input  wire [NM-1:0]                               M_AXI_RREADY,
    output wire [NS*EXT_ID_WIDTH-1:0]                  S_AXI_ARID,
    output wire [NS*AXI_ADDR_WIDTH-1:0]                S_AXI_ARADDR,
    output wire [NS*4-1:0]                             S_AXI_ARLEN,
    output wire [NS*3-1:0]                             S_AXI_ARSIZE,
    output wire [NS*2-1:0]                             S_AXI_ARBURST,
    output wire [NS-1:0]                               S_AXI_ARLOCK,
    output wire [NS*4-1:0]                             S_AXI_ARCACHE,
    output wire [NS*3-1:0]                             S_AXI_ARPROT,
    output wire [NS-1:0]                               S_AXI_ARVALID,
    input  wire [NS-1:0]                               S_AXI_ARREADY,
    input  wire [NS*EXT_ID_WIDTH-1:0]                  S_AXI_RID,
    input  wire [NS*AXI_DATA_WIDTH-1:0]                S_AXI_RDATA,
    input  wire [NS*2-1:0]                             S_AXI_RRESP,
    input  wire [NS-1:0]                               S_AXI_RLAST,
    input  wire [NS-1:0]                               S_AXI_RVALID,
    output wire [NS-1:0]                               S_AXI_RREADY,
    input  wire [NM*AXI_ID_WIDTH-1:0]                  M_AXI_AWID,
    input  wire [NM*AXI_ADDR_WIDTH-1:0]                M_AXI_AWADDR,
    input  wire [NM*4-1:0]                             M_AXI_AWLEN,
    input  wire [NM*3-1:0]                             M_AXI_AWSIZE,
    input  wire [NM*2-1:0]                             M_AXI_AWBURST,
    input  wire [NM-1:0]                               M_AXI_AWLOCK,
    input  wire [NM*4-1:0]                             M_AXI_AWCACHE,
    input  wire [NM*3-1:0]                             M_AXI_AWPROT,
    input  wire [NM-1:0]                               M_AXI_AWVALID,
    output wire [NM-1:0]                               M_AXI_AWREADY,
    input  wire [NM*AXI_ID_WIDTH-1:0]                  M_AXI_WID,
    input  wire [NM*AXI_DATA_WIDTH-1:0]                M_AXI_WDATA,
    input  wire [NM*(AXI_DATA_WIDTH/8)-1:0]            M_AXI_WSTRB,
    input  wire [NM-1:0]                               M_AXI_WLAST,
    input  wire [NM-1:0]                               M_AXI_WVALID,
    output wire [NM-1:0]                               M_AXI_WREADY,
    output wire [NM*AXI_ID_WIDTH-1:0]                  M_AXI_BID,
    output wire [NM*2-1:0]                             M_AXI_BRESP,
    output wire [NM-1:0]                               M_AXI_BVALID,
    input  wire [NM-1:0]                               M_AXI_BREADY,
    output wire [NS*EXT_ID_WIDTH-1:0]                  S_AXI_AWID,
    output wire [NS*AXI_ADDR_WIDTH-1:0]                S_AXI_AWADDR,
    output wire [NS*4-1:0]                             S_AXI_AWLEN,
    output wire [NS*3-1:0]                             S_AXI_AWSIZE,
    output wire [NS*2-1:0]                             S_AXI_AWBURST,
    output wire [NS-1:0]                               S_AXI_AWLOCK,
    output wire [NS*4-1:0]                             S_AXI_AWCACHE,
    output wire [NS*3-1:0]                             S_AXI_AWPROT,
    output wire [NS-1:0]                               S_AXI_AWVALID,
    input  wire [NS-1:0]                               S_AXI_AWREADY,
    output wire [NS*EXT_ID_WIDTH-1:0]                  S_AXI_WID,
    output wire [NS*AXI_DATA_WIDTH-1:0]                S_AXI_WDATA,
    output wire [NS*(AXI_DATA_WIDTH/8)-1:0]            S_AXI_WSTRB,
    output wire [NS-1:0]                               S_AXI_WLAST,
    output wire [NS-1:0]                               S_AXI_WVALID,
    input  wire [NS-1:0]                               S_AXI_WREADY,
    input  wire [NS*EXT_ID_WIDTH-1:0]                  S_AXI_BID,
    input  wire [NS*2-1:0]                             S_AXI_BRESP,
    input  wire [NS-1:0]                               S_AXI_BVALID,
    output wire [NS-1:0]                               S_AXI_BREADY
);
    localparam STRB_W          = AXI_DATA_WIDTH / 8;
    localparam SEL_W           = (NS <= 1) ? 0 : $clog2(NS);
    localparam [31:0] SLAVE_AW = AXI_ADDR_WIDTH - SEL_W;
    localparam XBAR_M_ID_WIDTH = (NM <= 1) ? AXI_ID_WIDTH : (AXI_ID_WIDTH + $clog2(NM));

    wire rst = ~AXI_ARESETn;

    wire [NM*8-1:0]               xbar_s_awlen;
    wire [NM*8-1:0]               xbar_s_arlen;
    wire [NS*8-1:0]               xbar_m_awlen;
    wire [NS*8-1:0]               xbar_m_arlen;
    wire [NS*XBAR_M_ID_WIDTH-1:0] xbar_m_awid;
    wire [NS*XBAR_M_ID_WIDTH-1:0] xbar_m_arid;
    wire [NS*XBAR_M_ID_WIDTH-1:0] xbar_m_bid;
    wire [NS*XBAR_M_ID_WIDTH-1:0] xbar_m_rid;

    // AXI4 has no WID; slaves in this system ignore S_AXI_WID.
    assign S_AXI_WID = {NS*EXT_ID_WIDTH{1'b0}};

    genvar m, s;
    generate
        for (m = 0; m < NM; m = m + 1) begin : gen_m_len
            assign xbar_s_awlen[m*8 +: 8] = {4'b0000, M_AXI_AWLEN[m*4 +: 4]};
            assign xbar_s_arlen[m*8 +: 8] = {4'b0000, M_AXI_ARLEN[m*4 +: 4]};
        end

        for (s = 0; s < NS; s = s + 1) begin : gen_s_adapt
            assign S_AXI_AWLEN[s*4 +: 4] = xbar_m_awlen[s*8 +: 4];
            assign S_AXI_ARLEN[s*4 +: 4] = xbar_m_arlen[s*8 +: 4];

            // Gate slave response IDs with VALID to avoid X-propagation into
            // axi_crossbar's b_select/r_select shifts when a target is idle.
            assign xbar_m_bid[s*XBAR_M_ID_WIDTH +: XBAR_M_ID_WIDTH] =
                S_AXI_BVALID[s] ? S_AXI_BID[s*EXT_ID_WIDTH +: XBAR_M_ID_WIDTH]
                                : {XBAR_M_ID_WIDTH{1'b0}};
            assign xbar_m_rid[s*XBAR_M_ID_WIDTH +: XBAR_M_ID_WIDTH] =
                S_AXI_RVALID[s] ? S_AXI_RID[s*EXT_ID_WIDTH +: XBAR_M_ID_WIDTH]
                                : {XBAR_M_ID_WIDTH{1'b0}};

            if (EXT_ID_WIDTH > XBAR_M_ID_WIDTH) begin : gen_pad_id
                assign S_AXI_AWID[s*EXT_ID_WIDTH +: EXT_ID_WIDTH] = {
                    {(EXT_ID_WIDTH - XBAR_M_ID_WIDTH){1'b0}},
                    xbar_m_awid[s*XBAR_M_ID_WIDTH +: XBAR_M_ID_WIDTH]
                };
                assign S_AXI_ARID[s*EXT_ID_WIDTH +: EXT_ID_WIDTH] = {
                    {(EXT_ID_WIDTH - XBAR_M_ID_WIDTH){1'b0}},
                    xbar_m_arid[s*XBAR_M_ID_WIDTH +: XBAR_M_ID_WIDTH]
                };
            end else begin : gen_direct_id
                assign S_AXI_AWID[s*EXT_ID_WIDTH +: EXT_ID_WIDTH] =
                    xbar_m_awid[s*XBAR_M_ID_WIDTH +: EXT_ID_WIDTH];
                assign S_AXI_ARID[s*EXT_ID_WIDTH +: EXT_ID_WIDTH] =
                    xbar_m_arid[s*XBAR_M_ID_WIDTH +: EXT_ID_WIDTH];
            end
        end
    endgenerate

    axi_crossbar #(
        .S_COUNT         (NM),
        .M_COUNT         (NS),
        .DATA_WIDTH      (AXI_DATA_WIDTH),
        .ADDR_WIDTH      (AXI_ADDR_WIDTH),
        .STRB_WIDTH      (STRB_W),
        .S_ID_WIDTH      (AXI_ID_WIDTH),
        .M_ID_WIDTH      (XBAR_M_ID_WIDTH),
        .AWUSER_ENABLE   (0),
        .WUSER_ENABLE    (0),
        .BUSER_ENABLE    (0),
        .ARUSER_ENABLE   (0),
        .RUSER_ENABLE    (0),
        .S_THREADS       ({NM{32'd2}}),
        .S_ACCEPT        ({NM{32'd4}}),
        .M_REGIONS       (1),
        .M_BASE_ADDR     (0),
        .M_ADDR_WIDTH    ({NS{SLAVE_AW}}),
        .M_CONNECT_READ  ({NS{{NM{1'b1}}}}),
        .M_CONNECT_WRITE ({NS{{NM{1'b1}}}}),
        .M_ISSUE         ({NS{32'd4}}),
        .M_SECURE        ({NS{1'b0}}),
        .S_AW_REG_TYPE   ({NM{2'd0}}),
        .S_W_REG_TYPE    ({NM{2'd0}}),
        .S_B_REG_TYPE    (KEEP_REG ? {NM{2'd1}} : {NM{2'd0}}),
        .S_AR_REG_TYPE   ({NM{2'd0}}),
        .S_R_REG_TYPE    (KEEP_REG ? {NM{2'd2}} : {NM{2'd0}}),
        .M_AW_REG_TYPE   (KEEP_REG ? {NS{2'd1}} : {NS{2'd0}}),
        .M_W_REG_TYPE    (KEEP_REG ? {NS{2'd2}} : {NS{2'd0}}),
        .M_B_REG_TYPE    ({NS{2'd0}}),
        .M_AR_REG_TYPE   (KEEP_REG ? {NS{2'd1}} : {NS{2'd0}}),
        .M_R_REG_TYPE    ({NS{2'd0}})
    ) u_xbar (
        .clk            (AXI_ACLK),
        .rst            (rst),
        // Master-facing (verilog-axi slave interfaces)
        .s_axi_awid     (M_AXI_AWID),
        .s_axi_awaddr   (M_AXI_AWADDR),
        .s_axi_awlen    (xbar_s_awlen),
        .s_axi_awsize   (M_AXI_AWSIZE),
        .s_axi_awburst  (M_AXI_AWBURST),
        .s_axi_awlock   (M_AXI_AWLOCK),
        .s_axi_awcache  (M_AXI_AWCACHE),
        .s_axi_awprot   (M_AXI_AWPROT),
        .s_axi_awqos    ({NM{4'b0000}}),
        .s_axi_awuser   ({NM{1'b0}}),
        .s_axi_awvalid  (M_AXI_AWVALID),
        .s_axi_awready  (M_AXI_AWREADY),
        .s_axi_wdata    (M_AXI_WDATA),
        .s_axi_wstrb    (M_AXI_WSTRB),
        .s_axi_wlast    (M_AXI_WLAST),
        .s_axi_wuser    ({NM{1'b0}}),
        .s_axi_wvalid   (M_AXI_WVALID),
        .s_axi_wready   (M_AXI_WREADY),
        .s_axi_bid      (M_AXI_BID),
        .s_axi_bresp    (M_AXI_BRESP),
        .s_axi_buser    (),
        .s_axi_bvalid   (M_AXI_BVALID),
        .s_axi_bready   (M_AXI_BREADY),
        .s_axi_arid     (M_AXI_ARID),
        .s_axi_araddr   (M_AXI_ARADDR),
        .s_axi_arlen    (xbar_s_arlen),
        .s_axi_arsize   (M_AXI_ARSIZE),
        .s_axi_arburst  (M_AXI_ARBURST),
        .s_axi_arlock   (M_AXI_ARLOCK),
        .s_axi_arcache  (M_AXI_ARCACHE),
        .s_axi_arprot   (M_AXI_ARPROT),
        .s_axi_arqos    ({NM{4'b0000}}),
        .s_axi_aruser   ({NM{1'b0}}),
        .s_axi_arvalid  (M_AXI_ARVALID),
        .s_axi_arready  (M_AXI_ARREADY),
        .s_axi_rid      (M_AXI_RID),
        .s_axi_rdata    (M_AXI_RDATA),
        .s_axi_rresp    (M_AXI_RRESP),
        .s_axi_rlast    (M_AXI_RLAST),
        .s_axi_ruser    (),
        .s_axi_rvalid   (M_AXI_RVALID),
        .s_axi_rready   (M_AXI_RREADY),
        // Slave-facing (verilog-axi master interfaces)
        .m_axi_awid     (xbar_m_awid),
        .m_axi_awaddr   (S_AXI_AWADDR),
        .m_axi_awlen    (xbar_m_awlen),
        .m_axi_awsize   (S_AXI_AWSIZE),
        .m_axi_awburst  (S_AXI_AWBURST),
        .m_axi_awlock   (S_AXI_AWLOCK),
        .m_axi_awcache  (S_AXI_AWCACHE),
        .m_axi_awprot   (S_AXI_AWPROT),
        .m_axi_awqos    (),
        .m_axi_awregion (),
        .m_axi_awuser   (),
        .m_axi_awvalid  (S_AXI_AWVALID),
        .m_axi_awready  (S_AXI_AWREADY),
        .m_axi_wdata    (S_AXI_WDATA),
        .m_axi_wstrb    (S_AXI_WSTRB),
        .m_axi_wlast    (S_AXI_WLAST),
        .m_axi_wuser    (),
        .m_axi_wvalid   (S_AXI_WVALID),
        .m_axi_wready   (S_AXI_WREADY),
        .m_axi_bid      (xbar_m_bid),
        .m_axi_bresp    (S_AXI_BRESP),
        .m_axi_buser    ({NS{1'b0}}),
        .m_axi_bvalid   (S_AXI_BVALID),
        .m_axi_bready   (S_AXI_BREADY),
        .m_axi_arid     (xbar_m_arid),
        .m_axi_araddr   (S_AXI_ARADDR),
        .m_axi_arlen    (xbar_m_arlen),
        .m_axi_arsize   (S_AXI_ARSIZE),
        .m_axi_arburst  (S_AXI_ARBURST),
        .m_axi_arlock   (S_AXI_ARLOCK),
        .m_axi_arcache  (S_AXI_ARCACHE),
        .m_axi_arprot   (S_AXI_ARPROT),
        .m_axi_arqos    (),
        .m_axi_arregion (),
        .m_axi_aruser   (),
        .m_axi_arvalid  (S_AXI_ARVALID),
        .m_axi_arready  (S_AXI_ARREADY),
        .m_axi_rid      (xbar_m_rid),
        .m_axi_rdata    (S_AXI_RDATA),
        .m_axi_rresp    (S_AXI_RRESP),
        .m_axi_rlast    (S_AXI_RLAST),
        .m_axi_ruser    ({NS{1'b0}}),
        .m_axi_rvalid   (S_AXI_RVALID),
        .m_axi_rready   (S_AXI_RREADY)
    );
endmodule
`default_nettype wire
