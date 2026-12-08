`timescale 1ns / 1ps
`default_nettype wire
// ============================================================================
// Drop-in AXI3-interface adapter around ZipCPU/wb2axip axixbar.
// Matches the parameters, port names, and top-bit address map of
// axi_mm_interconnect so it can be swapped directly into tb_bus_benchmark and
// lab3_axi_soc.
// ============================================================================
module wb2axip_interconnect_adapter #(
    parameter AXI_ADDR_WIDTH  = 32,
    parameter AXI_DATA_WIDTH  = 32,
    parameter AXI_ID_WIDTH    = 4,
    parameter NM              = 2,
    parameter NS              = 4,
    parameter MASTER_ID_WIDTH = (NM <= 1) ? 1 : $clog2(NM),
    parameter EXT_ID_WIDTH    = AXI_ID_WIDTH + MASTER_ID_WIDTH,
    parameter LGMAXBURST      = 3,
    parameter OPT_LINGER      = 4,
    parameter [0:0] OPT_LOWPOWER = 1'b0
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
    localparam SEL_W = (NS <= 1) ? 0 : $clog2(NS);

    function [NS*AXI_ADDR_WIDTH-1:0] calc_slave_addr;
        input dummy;
        integer idx;
        reg [AXI_ADDR_WIDTH-1:0] base;
        begin
            calc_slave_addr = {NS*AXI_ADDR_WIDTH{1'b0}};
            for (idx = 0; idx < NS; idx = idx + 1) begin
                if (SEL_W > 0) begin
                    base = idx;
                    base = base << (AXI_ADDR_WIDTH - SEL_W);
                end else begin
                    base = {AXI_ADDR_WIDTH{1'b0}};
                end
                calc_slave_addr[idx*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH] = base;
            end
        end
    endfunction

    function [NS*AXI_ADDR_WIDTH-1:0] calc_slave_mask;
        input dummy;
        integer idx;
        reg [AXI_ADDR_WIDTH-1:0] mask;
        begin
            calc_slave_mask = {NS*AXI_ADDR_WIDTH{1'b0}};
            if (SEL_W > 0)
                mask = ({AXI_ADDR_WIDTH{1'b1}}) << (AXI_ADDR_WIDTH - SEL_W);
            else
                mask = {AXI_ADDR_WIDTH{1'b0}};
            for (idx = 0; idx < NS; idx = idx + 1)
                calc_slave_mask[idx*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH] = mask;
        end
    endfunction

    localparam [NS*AXI_ADDR_WIDTH-1:0] SLAVE_ADDR = calc_slave_addr(1'b0);
    localparam [NS*AXI_ADDR_WIDTH-1:0] SLAVE_MASK = calc_slave_mask(1'b0);

    wire [NM*8-1:0]            xbar_s_awlen;
    wire [NM*8-1:0]            xbar_s_arlen;
    wire [NS*8-1:0]            xbar_m_awlen;
    wire [NS*8-1:0]            xbar_m_arlen;
    wire [NS*AXI_ID_WIDTH-1:0] xbar_m_awid;
    wire [NS*AXI_ID_WIDTH-1:0] xbar_m_arid;
    wire [NS*AXI_ID_WIDTH-1:0] xbar_m_bid;
    wire [NS*AXI_ID_WIDTH-1:0] xbar_m_rid;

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

            // axixbar keeps C_AXI_ID_WIDTH unchanged on its slave-facing ports;
            // zero-extend to EXT_ID_WIDTH on outputs and slice low bits on return.
            assign xbar_m_bid[s*AXI_ID_WIDTH +: AXI_ID_WIDTH] =
                S_AXI_BVALID[s] ? S_AXI_BID[s*EXT_ID_WIDTH +: AXI_ID_WIDTH]
                                : {AXI_ID_WIDTH{1'b0}};
            assign xbar_m_rid[s*AXI_ID_WIDTH +: AXI_ID_WIDTH] =
                S_AXI_RVALID[s] ? S_AXI_RID[s*EXT_ID_WIDTH +: AXI_ID_WIDTH]
                                : {AXI_ID_WIDTH{1'b0}};

            if (EXT_ID_WIDTH > AXI_ID_WIDTH) begin : gen_pad_id
                assign S_AXI_AWID[s*EXT_ID_WIDTH +: EXT_ID_WIDTH] = {
                    {(EXT_ID_WIDTH - AXI_ID_WIDTH){1'b0}},
                    xbar_m_awid[s*AXI_ID_WIDTH +: AXI_ID_WIDTH]
                };
                assign S_AXI_ARID[s*EXT_ID_WIDTH +: EXT_ID_WIDTH] = {
                    {(EXT_ID_WIDTH - AXI_ID_WIDTH){1'b0}},
                    xbar_m_arid[s*AXI_ID_WIDTH +: AXI_ID_WIDTH]
                };
            end else begin : gen_direct_id
                assign S_AXI_AWID[s*EXT_ID_WIDTH +: EXT_ID_WIDTH] =
                    xbar_m_awid[s*AXI_ID_WIDTH +: EXT_ID_WIDTH];
                assign S_AXI_ARID[s*EXT_ID_WIDTH +: EXT_ID_WIDTH] =
                    xbar_m_arid[s*AXI_ID_WIDTH +: EXT_ID_WIDTH];
            end
        end
    endgenerate

    axixbar #(
        .C_AXI_DATA_WIDTH (AXI_DATA_WIDTH),
        .C_AXI_ADDR_WIDTH (AXI_ADDR_WIDTH),
        .C_AXI_ID_WIDTH   (AXI_ID_WIDTH),
        .NM               (NM),
        .NS               (NS),
        .SLAVE_ADDR       (SLAVE_ADDR),
        .SLAVE_MASK       (SLAVE_MASK),
        .OPT_LOWPOWER     (OPT_LOWPOWER),
        .OPT_LINGER       (OPT_LINGER),
        .OPT_QOS          (1'b0),
        .LGMAXBURST       (LGMAXBURST)
    ) u_xbar (
        .S_AXI_ACLK    (AXI_ACLK),
        .S_AXI_ARESETN (AXI_ARESETn),
        // Master-facing (wb2axip S_AXI_* ports)
        .S_AXI_AWVALID (M_AXI_AWVALID),
        .S_AXI_AWREADY (M_AXI_AWREADY),
        .S_AXI_AWID    (M_AXI_AWID),
        .S_AXI_AWADDR  (M_AXI_AWADDR),
        .S_AXI_AWLEN   (xbar_s_awlen),
        .S_AXI_AWSIZE  (M_AXI_AWSIZE),
        .S_AXI_AWBURST (M_AXI_AWBURST),
        .S_AXI_AWLOCK  (M_AXI_AWLOCK),
        .S_AXI_AWCACHE (M_AXI_AWCACHE),
        .S_AXI_AWPROT  (M_AXI_AWPROT),
        .S_AXI_AWQOS   ({NM{4'b0000}}),
        .S_AXI_WVALID  (M_AXI_WVALID),
        .S_AXI_WREADY  (M_AXI_WREADY),
        .S_AXI_WDATA   (M_AXI_WDATA),
        .S_AXI_WSTRB   (M_AXI_WSTRB),
        .S_AXI_WLAST   (M_AXI_WLAST),
        .S_AXI_BVALID  (M_AXI_BVALID),
        .S_AXI_BREADY  (M_AXI_BREADY),
        .S_AXI_BID     (M_AXI_BID),
        .S_AXI_BRESP   (M_AXI_BRESP),
        .S_AXI_ARVALID (M_AXI_ARVALID),
        .S_AXI_ARREADY (M_AXI_ARREADY),
        .S_AXI_ARID    (M_AXI_ARID),
        .S_AXI_ARADDR  (M_AXI_ARADDR),
        .S_AXI_ARLEN   (xbar_s_arlen),
        .S_AXI_ARSIZE  (M_AXI_ARSIZE),
        .S_AXI_ARBURST (M_AXI_ARBURST),
        .S_AXI_ARLOCK  (M_AXI_ARLOCK),
        .S_AXI_ARCACHE (M_AXI_ARCACHE),
        .S_AXI_ARPROT  (M_AXI_ARPROT),
        .S_AXI_ARQOS   ({NM{4'b0000}}),
        .S_AXI_RVALID  (M_AXI_RVALID),
        .S_AXI_RREADY  (M_AXI_RREADY),
        .S_AXI_RID     (M_AXI_RID),
        .S_AXI_RDATA   (M_AXI_RDATA),
        .S_AXI_RRESP   (M_AXI_RRESP),
        .S_AXI_RLAST   (M_AXI_RLAST),
        // Slave-facing (wb2axip M_AXI_* ports)
        .M_AXI_AWVALID (S_AXI_AWVALID),
        .M_AXI_AWREADY (S_AXI_AWREADY),
        .M_AXI_AWID    (xbar_m_awid),
        .M_AXI_AWADDR  (S_AXI_AWADDR),
        .M_AXI_AWLEN   (xbar_m_awlen),
        .M_AXI_AWSIZE  (S_AXI_AWSIZE),
        .M_AXI_AWBURST (S_AXI_AWBURST),
        .M_AXI_AWLOCK  (S_AXI_AWLOCK),
        .M_AXI_AWCACHE (S_AXI_AWCACHE),
        .M_AXI_AWPROT  (S_AXI_AWPROT),
        .M_AXI_AWQOS   (),
        .M_AXI_WVALID  (S_AXI_WVALID),
        .M_AXI_WREADY  (S_AXI_WREADY),
        .M_AXI_WDATA   (S_AXI_WDATA),
        .M_AXI_WSTRB   (S_AXI_WSTRB),
        .M_AXI_WLAST   (S_AXI_WLAST),
        .M_AXI_BVALID  (S_AXI_BVALID),
        .M_AXI_BREADY  (S_AXI_BREADY),
        .M_AXI_BID     (xbar_m_bid),
        .M_AXI_BRESP   (S_AXI_BRESP),
        .M_AXI_ARVALID (S_AXI_ARVALID),
        .M_AXI_ARREADY (S_AXI_ARREADY),
        .M_AXI_ARID    (xbar_m_arid),
        .M_AXI_ARADDR  (S_AXI_ARADDR),
        .M_AXI_ARLEN   (xbar_m_arlen),
        .M_AXI_ARSIZE  (S_AXI_ARSIZE),
        .M_AXI_ARBURST (S_AXI_ARBURST),
        .M_AXI_ARLOCK  (S_AXI_ARLOCK),
        .M_AXI_ARCACHE (S_AXI_ARCACHE),
        .M_AXI_ARPROT  (S_AXI_ARPROT),
        .M_AXI_ARQOS   (),
        .M_AXI_RVALID  (S_AXI_RVALID),
        .M_AXI_RREADY  (S_AXI_RREADY),
        .M_AXI_RID     (xbar_m_rid),
        .M_AXI_RDATA   (S_AXI_RDATA),
        .M_AXI_RRESP   (S_AXI_RRESP),
        .M_AXI_RLAST   (S_AXI_RLAST)
    );
endmodule
`default_nettype wire
