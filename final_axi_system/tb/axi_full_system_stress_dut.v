`timescale 1ns / 1ps
// Whole-system integration: original teammate master/slave RTL + verified
// multi-master AXI interconnect. No modifications to those source modules.
// Each master is driven by a simple user-side command interface.
module axi_full_system_stress_dut #(
    parameter AXI_ADDR_WIDTH = 32,
    parameter AXI_DATA_WIDTH = 32,
    parameter AXI_ID_WIDTH = 4,
    parameter NM = 2,
    parameter NS = 4,
    parameter MEM_ADDR_W = 10,
    parameter MASTER_ID_WIDTH = (NM <= 1) ? 1 : $clog2(NM),
    parameter EXT_ID_WIDTH = AXI_ID_WIDTH + MASTER_ID_WIDTH
)(
    input wire AXI_ACLK,
    input wire AXI_ARESETn,
    // TEST-ONLY: per-slave address handshake stall; not part of production RTL.
    input wire [NS-1:0] tb_stall_aw,
    input wire [NS-1:0] tb_stall_w,   // TEST ONLY: W-channel backpressure
    input wire [NM-1:0] write_start,
    input wire [NM*AXI_ADDR_WIDTH-1:0] write_addr,
    input wire [NM*4-1:0] write_len,
    input wire [NM*3-1:0] write_size,
    input wire [NM*2-1:0] write_burst,
    input wire [NM*AXI_ID_WIDTH-1:0] write_id,
    input wire [NM*AXI_DATA_WIDTH-1:0] write_data_in,
    input wire [NM*(AXI_DATA_WIDTH/8)-1:0] write_strb_in,
    output wire [NM-1:0] write_beat_accepted,
    output wire [NM-1:0] write_busy,
    output wire [NM-1:0] write_done,
    output wire [NM*2-1:0] write_resp,
    input wire [NM-1:0] read_start,
    input wire [NM*AXI_ADDR_WIDTH-1:0] read_addr,
    input wire [NM*4-1:0] read_len,
    input wire [NM*3-1:0] read_size,
    input wire [NM*2-1:0] read_burst,
    input wire [NM*AXI_ID_WIDTH-1:0] read_id,
    output wire [NM*AXI_DATA_WIDTH-1:0] read_data_out,
    output wire [NM-1:0] read_data_valid,
    output wire [NM-1:0] read_last,
    output wire [NM-1:0] read_busy,
    output wire [NM-1:0] read_done,
    output wire [NM*2-1:0] read_resp
);

    // Flattened bus: master m occupies bit range m*WIDTH +: WIDTH,
    // slave s similarly. Slave transaction IDs include the master port.
    wire [NM*AXI_ID_WIDTH-1:0] M_AXI_ARID;
    wire [NM*AXI_ADDR_WIDTH-1:0] M_AXI_ARADDR;
    wire [NM*4-1:0] M_AXI_ARLEN;
    wire [NM*3-1:0] M_AXI_ARSIZE;
    wire [NM*2-1:0] M_AXI_ARBURST;
    wire [NM-1:0] M_AXI_ARLOCK;
    wire [NM*4-1:0] M_AXI_ARCACHE;
    wire [NM*3-1:0] M_AXI_ARPROT;
    wire [NM-1:0] M_AXI_ARVALID;
    wire [NM-1:0] M_AXI_ARREADY;
    wire [NM*AXI_ID_WIDTH-1:0] M_AXI_RID;
    wire [NM*AXI_DATA_WIDTH-1:0] M_AXI_RDATA;
    wire [NM*2-1:0] M_AXI_RRESP;
    wire [NM-1:0] M_AXI_RLAST;
    wire [NM-1:0] M_AXI_RVALID;
    wire [NM-1:0] M_AXI_RREADY;
    wire [NS*EXT_ID_WIDTH-1:0] S_AXI_ARID;
    wire [NS*AXI_ADDR_WIDTH-1:0] S_AXI_ARADDR;
    wire [NS*4-1:0] S_AXI_ARLEN;
    wire [NS*3-1:0] S_AXI_ARSIZE;
    wire [NS*2-1:0] S_AXI_ARBURST;
    wire [NS-1:0] S_AXI_ARLOCK;
    wire [NS*4-1:0] S_AXI_ARCACHE;
    wire [NS*3-1:0] S_AXI_ARPROT;
    wire [NS-1:0] S_AXI_ARVALID;
    wire [NS-1:0] S_AXI_ARREADY;
    wire [NS*EXT_ID_WIDTH-1:0] S_AXI_RID;
    wire [NS*AXI_DATA_WIDTH-1:0] S_AXI_RDATA;
    wire [NS*2-1:0] S_AXI_RRESP;
    wire [NS-1:0] S_AXI_RLAST;
    wire [NS-1:0] S_AXI_RVALID;
    wire [NS-1:0] S_AXI_RREADY;
    wire [NM*AXI_ID_WIDTH-1:0] M_AXI_AWID;
    wire [NM*AXI_ADDR_WIDTH-1:0] M_AXI_AWADDR;
    wire [NM*4-1:0] M_AXI_AWLEN;
    wire [NM*3-1:0] M_AXI_AWSIZE;
    wire [NM*2-1:0] M_AXI_AWBURST;
    wire [NM-1:0] M_AXI_AWLOCK;
    wire [NM*4-1:0] M_AXI_AWCACHE;
    wire [NM*3-1:0] M_AXI_AWPROT;
    wire [NM-1:0] M_AXI_AWVALID;
    wire [NM-1:0] M_AXI_AWREADY;
    wire [NM*AXI_ID_WIDTH-1:0] M_AXI_WID;
    wire [NM*AXI_DATA_WIDTH-1:0] M_AXI_WDATA;
    wire [NM*(AXI_DATA_WIDTH/8)-1:0] M_AXI_WSTRB;
    wire [NM-1:0] M_AXI_WLAST;
    wire [NM-1:0] M_AXI_WVALID;
    wire [NM-1:0] M_AXI_WREADY;
    wire [NM*AXI_ID_WIDTH-1:0] M_AXI_BID;
    wire [NM*2-1:0] M_AXI_BRESP;
    wire [NM-1:0] M_AXI_BVALID;
    wire [NM-1:0] M_AXI_BREADY;
    wire [NS*EXT_ID_WIDTH-1:0] S_AXI_AWID;
    wire [NS*AXI_ADDR_WIDTH-1:0] S_AXI_AWADDR;
    wire [NS*4-1:0] S_AXI_AWLEN;
    wire [NS*3-1:0] S_AXI_AWSIZE;
    wire [NS*2-1:0] S_AXI_AWBURST;
    wire [NS-1:0] S_AXI_AWLOCK;
    wire [NS*4-1:0] S_AXI_AWCACHE;
    wire [NS*3-1:0] S_AXI_AWPROT;
    wire [NS-1:0] S_AXI_AWVALID;
    wire [NS-1:0] S_AXI_AWREADY;
    // Gate *both* handshake directions at the module boundary. This keeps the
    // interconnect from observing AWREADY and the slave from observing AWVALID
    // while stalled. Unlike hierarchical force on a port, this is robust in
    // older Icarus versions and prevents mismatched acceptance.
    wire [NS-1:0] slave_AWREADY_raw;
    wire [NS-1:0] slave_AWVALID_gated;
    assign S_AXI_AWREADY = slave_AWREADY_raw & ~tb_stall_aw;
    assign slave_AWVALID_gated = S_AXI_AWVALID & ~tb_stall_aw;
    wire [NS*EXT_ID_WIDTH-1:0] S_AXI_WID;
    wire [NS*AXI_DATA_WIDTH-1:0] S_AXI_WDATA;
    wire [NS*(AXI_DATA_WIDTH/8)-1:0] S_AXI_WSTRB;
    wire [NS-1:0] S_AXI_WLAST;
    wire [NS-1:0] S_AXI_WVALID;
    wire [NS-1:0] S_AXI_WREADY;
    // TEST-ONLY W-channel gate: block both directions of the handshake.
    // This prevents old-Icarus port aliasing from making one side accept
    // a beat while a hierarchical force only changes the visible net.
    wire [NS-1:0] slave_WREADY_raw;
    wire [NS-1:0] slave_WVALID_gated;
    assign S_AXI_WREADY = slave_WREADY_raw & ~tb_stall_w;
    assign slave_WVALID_gated = S_AXI_WVALID & ~tb_stall_w;
    wire [NS*EXT_ID_WIDTH-1:0] S_AXI_BID;
    wire [NS*2-1:0] S_AXI_BRESP;
    wire [NS-1:0] S_AXI_BVALID;
    wire [NS-1:0] S_AXI_BREADY;

    genvar gm;
    generate for (gm=0; gm<NM; gm=gm+1) begin : GEN_MASTERS
        axi3_master #(
            .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
            .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
            .AXI_ID_WIDTH(AXI_ID_WIDTH)
        ) u_master (
            .AXI_ACLK(AXI_ACLK), .AXI_ARESETn(AXI_ARESETn),
            .write_start(write_start[gm]),
            .write_addr(write_addr[gm*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
            .write_len(write_len[gm*4 +: 4]),
            .write_size(write_size[gm*3 +: 3]),
            .write_burst(write_burst[gm*2 +: 2]),
            .write_id(write_id[gm*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
            .write_data_in(write_data_in[gm*AXI_DATA_WIDTH +: AXI_DATA_WIDTH]),
            .write_strb_in(write_strb_in[gm*(AXI_DATA_WIDTH/8) +: (AXI_DATA_WIDTH/8)]),
            .write_beat_accepted(write_beat_accepted[gm]),
            .write_busy(write_busy[gm]),
            .write_done(write_done[gm]),
            .write_resp(write_resp[gm*2 +: 2]),
            .read_start(read_start[gm]),
            .read_addr(read_addr[gm*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
            .read_len(read_len[gm*4 +: 4]),
            .read_size(read_size[gm*3 +: 3]),
            .read_burst(read_burst[gm*2 +: 2]),
            .read_id(read_id[gm*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
            .read_data_out(read_data_out[gm*AXI_DATA_WIDTH +: AXI_DATA_WIDTH]),
            .read_data_valid(read_data_valid[gm]),
            .read_last(read_last[gm]),
            .read_busy(read_busy[gm]),
            .read_done(read_done[gm]),
            .read_resp(read_resp[gm*2 +: 2]),
            .AWID(M_AXI_AWID[gm*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
            .AWADDR(M_AXI_AWADDR[gm*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
            .AWLEN(M_AXI_AWLEN[gm*4 +: 4]),
            .AWSIZE(M_AXI_AWSIZE[gm*3 +: 3]),
            .AWBURST(M_AXI_AWBURST[gm*2 +: 2]),
            .AWLOCK(M_AXI_AWLOCK[gm]),
            .AWCACHE(M_AXI_AWCACHE[gm*4 +: 4]),
            .AWPROT(M_AXI_AWPROT[gm*3 +: 3]),
            .AWVALID(M_AXI_AWVALID[gm]),
            .AWREADY(M_AXI_AWREADY[gm]),
            .WID(M_AXI_WID[gm*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
            .WDATA(M_AXI_WDATA[gm*AXI_DATA_WIDTH +: AXI_DATA_WIDTH]),
            .WSTRB(M_AXI_WSTRB[gm*(AXI_DATA_WIDTH/8) +: (AXI_DATA_WIDTH/8)]),
            .WLAST(M_AXI_WLAST[gm]),
            .WVALID(M_AXI_WVALID[gm]),
            .WREADY(M_AXI_WREADY[gm]),
            .BID(M_AXI_BID[gm*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
            .BRESP(M_AXI_BRESP[gm*2 +: 2]),
            .BVALID(M_AXI_BVALID[gm]),
            .BREADY(M_AXI_BREADY[gm]),
            .ARID(M_AXI_ARID[gm*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
            .ARADDR(M_AXI_ARADDR[gm*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
            .ARLEN(M_AXI_ARLEN[gm*4 +: 4]),
            .ARSIZE(M_AXI_ARSIZE[gm*3 +: 3]),
            .ARBURST(M_AXI_ARBURST[gm*2 +: 2]),
            .ARLOCK(M_AXI_ARLOCK[gm]),
            .ARCACHE(M_AXI_ARCACHE[gm*4 +: 4]),
            .ARPROT(M_AXI_ARPROT[gm*3 +: 3]),
            .ARVALID(M_AXI_ARVALID[gm]),
            .ARREADY(M_AXI_ARREADY[gm]),
            .RID(M_AXI_RID[gm*AXI_ID_WIDTH +: AXI_ID_WIDTH]),
            .RDATA(M_AXI_RDATA[gm*AXI_DATA_WIDTH +: AXI_DATA_WIDTH]),
            .RRESP(M_AXI_RRESP[gm*2 +: 2]),
            .RLAST(M_AXI_RLAST[gm]),
            .RVALID(M_AXI_RVALID[gm]),
            .RREADY(M_AXI_RREADY[gm])
        );
    end endgenerate

    axi_mm_interconnect #(
        .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH), .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
        .AXI_ID_WIDTH(AXI_ID_WIDTH), .NM(NM), .NS(NS),
        .MASTER_ID_WIDTH(MASTER_ID_WIDTH), .EXT_ID_WIDTH(EXT_ID_WIDTH)
    ) u_interconnect (
        .AXI_ACLK(AXI_ACLK), .AXI_ARESETn(AXI_ARESETn),
        .M_AXI_ARID(M_AXI_ARID),
        .M_AXI_ARADDR(M_AXI_ARADDR),
        .M_AXI_ARLEN(M_AXI_ARLEN),
        .M_AXI_ARSIZE(M_AXI_ARSIZE),
        .M_AXI_ARBURST(M_AXI_ARBURST),
        .M_AXI_ARLOCK(M_AXI_ARLOCK),
        .M_AXI_ARCACHE(M_AXI_ARCACHE),
        .M_AXI_ARPROT(M_AXI_ARPROT),
        .M_AXI_ARVALID(M_AXI_ARVALID),
        .M_AXI_ARREADY(M_AXI_ARREADY),
        .M_AXI_RID(M_AXI_RID),
        .M_AXI_RDATA(M_AXI_RDATA),
        .M_AXI_RRESP(M_AXI_RRESP),
        .M_AXI_RLAST(M_AXI_RLAST),
        .M_AXI_RVALID(M_AXI_RVALID),
        .M_AXI_RREADY(M_AXI_RREADY),
        .S_AXI_ARID(S_AXI_ARID),
        .S_AXI_ARADDR(S_AXI_ARADDR),
        .S_AXI_ARLEN(S_AXI_ARLEN),
        .S_AXI_ARSIZE(S_AXI_ARSIZE),
        .S_AXI_ARBURST(S_AXI_ARBURST),
        .S_AXI_ARLOCK(S_AXI_ARLOCK),
        .S_AXI_ARCACHE(S_AXI_ARCACHE),
        .S_AXI_ARPROT(S_AXI_ARPROT),
        .S_AXI_ARVALID(S_AXI_ARVALID),
        .S_AXI_ARREADY(S_AXI_ARREADY),
        .S_AXI_RID(S_AXI_RID),
        .S_AXI_RDATA(S_AXI_RDATA),
        .S_AXI_RRESP(S_AXI_RRESP),
        .S_AXI_RLAST(S_AXI_RLAST),
        .S_AXI_RVALID(S_AXI_RVALID),
        .S_AXI_RREADY(S_AXI_RREADY),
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

    genvar gs;
    generate for (gs=0; gs<NS; gs=gs+1) begin : GEN_SLAVES
        // IMPORTANT: slave-facing IDs are wider than master-facing IDs.
        axi3_slave #(
            .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
            .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
            .AXI_ID_WIDTH(EXT_ID_WIDTH),
            .MEM_ADDR_W(MEM_ADDR_W)
        ) u_slave (
            .AXI_ACLK(AXI_ACLK), .AXI_ARESETn(AXI_ARESETn),
            .S_AXI_AWID(S_AXI_AWID[gs*EXT_ID_WIDTH +: EXT_ID_WIDTH]),
            .S_AXI_AWADDR(S_AXI_AWADDR[gs*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
            .S_AXI_AWLEN(S_AXI_AWLEN[gs*4 +: 4]),
            .S_AXI_AWSIZE(S_AXI_AWSIZE[gs*3 +: 3]),
            .S_AXI_AWBURST(S_AXI_AWBURST[gs*2 +: 2]),
            .S_AXI_AWLOCK(S_AXI_AWLOCK[gs]),
            .S_AXI_AWCACHE(S_AXI_AWCACHE[gs*4 +: 4]),
            .S_AXI_AWPROT(S_AXI_AWPROT[gs*3 +: 3]),
            .S_AXI_AWVALID(slave_AWVALID_gated[gs]),
            .S_AXI_AWREADY(slave_AWREADY_raw[gs]),
            .S_AXI_WID(S_AXI_WID[gs*EXT_ID_WIDTH +: EXT_ID_WIDTH]),
            .S_AXI_WDATA(S_AXI_WDATA[gs*AXI_DATA_WIDTH +: AXI_DATA_WIDTH]),
            .S_AXI_WSTRB(S_AXI_WSTRB[gs*(AXI_DATA_WIDTH/8) +: (AXI_DATA_WIDTH/8)]),
            .S_AXI_WLAST(S_AXI_WLAST[gs]),
            .S_AXI_WVALID(slave_WVALID_gated[gs]),
            .S_AXI_WREADY(slave_WREADY_raw[gs]),
            .S_AXI_BID(S_AXI_BID[gs*EXT_ID_WIDTH +: EXT_ID_WIDTH]),
            .S_AXI_BRESP(S_AXI_BRESP[gs*2 +: 2]),
            .S_AXI_BVALID(S_AXI_BVALID[gs]),
            .S_AXI_BREADY(S_AXI_BREADY[gs]),
            .S_AXI_ARID(S_AXI_ARID[gs*EXT_ID_WIDTH +: EXT_ID_WIDTH]),
            .S_AXI_ARADDR(S_AXI_ARADDR[gs*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
            .S_AXI_ARLEN(S_AXI_ARLEN[gs*4 +: 4]),
            .S_AXI_ARSIZE(S_AXI_ARSIZE[gs*3 +: 3]),
            .S_AXI_ARBURST(S_AXI_ARBURST[gs*2 +: 2]),
            .S_AXI_ARLOCK(S_AXI_ARLOCK[gs]),
            .S_AXI_ARCACHE(S_AXI_ARCACHE[gs*4 +: 4]),
            .S_AXI_ARPROT(S_AXI_ARPROT[gs*3 +: 3]),
            .S_AXI_ARVALID(S_AXI_ARVALID[gs]),
            .S_AXI_ARREADY(S_AXI_ARREADY[gs]),
            .S_AXI_RID(S_AXI_RID[gs*EXT_ID_WIDTH +: EXT_ID_WIDTH]),
            .S_AXI_RDATA(S_AXI_RDATA[gs*AXI_DATA_WIDTH +: AXI_DATA_WIDTH]),
            .S_AXI_RRESP(S_AXI_RRESP[gs*2 +: 2]),
            .S_AXI_RLAST(S_AXI_RLAST[gs]),
            .S_AXI_RVALID(S_AXI_RVALID[gs]),
            .S_AXI_RREADY(S_AXI_RREADY[gs])
        );
    end endgenerate

`ifndef SYNTHESIS
    initial if (NM < 2 || NS != 4) begin
        $display("ERROR: full-system initial verification targets NM >= 2, NS == 4");
        $finish;
    end
`endif
endmodule
