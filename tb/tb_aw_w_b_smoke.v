`timescale 1ns / 1ps
//=============================================================================
// tb_aw_w_b_smoke.v
// End-to-end smoke test for the AXI interconnect AW+W+B path with tracker.
//
//   Phase 1: Queue AW1 (ID 3 -> slave 1, 2 beats) and AW2 (ID 6 -> slave 2,
//            1 beat). Verify the head (slave 1) is presented and slave 2 is
//            held in the FIFO (not presented).
//   Phase 2: Slave 1 accepts the AW; stream W to slave 1 (2 beats, WLAST on
//            beat 2). Verify W is routed ONLY to the head, and the head
//            advances to slave 2 after the pop.
//   Phase 3: Slave 2 accepts the AW; stream W to slave 2 (1 beat). Pop.
//   Phase 4: Both slaves issue B simultaneously. Verify fixed-priority B mux
//            (slave 1 first), BID/BRESP on the master port, and the tracker
//            table fully cleared after both B pops.
//
// Handshake discipline mirrors tb_ar_r_smoke.v: a beat driven at a negedge is
// accepted at the next posedge; the driver drops its valid only on the
// FOLLOWING negedge (no same-edge drive race).
//=============================================================================
module tb_aw_w_b_smoke;

    localparam AW = 32;
    localparam DW = 32;
    localparam IW = 4;
    localparam NM = 1;
    localparam NS = 4;
    localparam SW = DW/8;   // write strobe width

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    // master AW
    reg  [IW-1:0] m_awid;
    reg  [AW-1:0] m_awaddr;
    reg  [3:0]    m_awlen;
    reg  [2:0]    m_awsize;
    reg  [1:0]    m_awburst;
    reg           m_awvalid = 1'b0;
    wire          m_awready;

    // master W
    reg  [IW-1:0] m_wid;
    reg  [DW-1:0] m_wdata;
    reg  [SW-1:0] m_wstrb;
    reg           m_wlast  = 1'b0;
    reg           m_wvalid = 1'b0;
    wire          m_wready;

    // master B
    wire [IW-1:0] m_bid;
    wire [1:0]    m_bresp;
    wire          m_bvalid;
    reg           m_bready = 1'b1;   // master always accepts B

    // slave AW
    wire [NS-1:0]    s_awvalid;
    reg  [NS-1:0]    s_awready = {NS{1'b0}};
    wire [NS*AW-1:0] s_awaddr;
    wire [NS*IW-1:0] s_awid;

    // slave W
    wire [NS*IW-1:0] s_wid;
    wire [NS*DW-1:0] s_wdata;
    wire [NS*SW-1:0] s_wstrb;
    wire [NS-1:0]    s_wlast;
    wire [NS-1:0]    s_wvalid;
    reg  [NS-1:0]    s_wready = {NS{1'b0}};

    // slave B
    reg  [NS*IW-1:0] s_bid    = {NS*IW{1'b0}};
    reg  [2*NS-1:0]  s_bresp  = {2*NS{1'b0}};
    reg  [NS-1:0]    s_bvalid = {NS{1'b0}};
    wire [NS-1:0]    s_bready;

    integer pass, fail;

    axi_interconnect #(.AXI_ADDR_WIDTH(AW), .AXI_DATA_WIDTH(DW), .AXI_ID_WIDTH(IW),
                       .NM(NM), .NS(NS))
    dut (
        .AXI_ACLK(clk),
        .AXI_ARESETn(rst_n),
        // AW in
        .M_AXI_AWID(m_awid),
        .M_AXI_AWADDR(m_awaddr),
        .M_AXI_AWLEN(m_awlen),
        .M_AXI_AWSIZE(m_awsize),
        .M_AXI_AWBURST(m_awburst),
        .M_AXI_AWVALID(m_awvalid),
        .M_AXI_AWREADY(m_awready),
        // W in
        .M_AXI_WID(m_wid),
        .M_AXI_WDATA(m_wdata),
        .M_AXI_WSTRB(m_wstrb),
        .M_AXI_WLAST(m_wlast),
        .M_AXI_WVALID(m_wvalid),
        .M_AXI_WREADY(m_wready),
        // B out
        .M_AXI_BID(m_bid),
        .M_AXI_BRESP(m_bresp),
        .M_AXI_BVALID(m_bvalid),
        .M_AXI_BREADY(m_bready),
        // slave AW
        .S_AXI_AWVALID(s_awvalid),
        .S_AXI_AWREADY(s_awready),
        .S_AXI_AWADDR(s_awaddr),
        .S_AXI_AWID(s_awid),
        // slave W
        .S_AXI_WID(s_wid),
        .S_AXI_WDATA(s_wdata),
        .S_AXI_WSTRB(s_wstrb),
        .S_AXI_WLAST(s_wlast),
        .S_AXI_WVALID(s_wvalid),
        .S_AXI_WREADY(s_wready),
        // slave B
        .S_AXI_BID(s_bid),
        .S_AXI_BRESP(s_bresp),
        .S_AXI_BVALID(s_bvalid),
        .S_AXI_BREADY(s_bready)
        // AR/R ports left unconnected (not under test)
    );

    task check(input [255:0] name, input cond);
        begin
            if (cond) begin pass = pass + 1; $display("PASS t=%0d: %0s", $time, name); end
            else      begin fail = fail + 1; $display("FAIL t=%0d: %0s", $time, name); end
        end
    endtask

    task neg_sync; begin @(negedge clk); end endtask
    task pos_sync; begin @(posedge clk); end endtask

    initial begin
        pass = 0; fail = 0;
        m_awid = 0; m_awaddr = 0; m_awlen = 0; m_awsize = 0; m_awburst = 0;
        m_wid = 0; m_wdata = 0; m_wstrb = 0;

        repeat (3) @(posedge clk);
        neg_sync;
        rst_n = 1'b1;
        pos_sync; neg_sync;
        check("aw tracker empty after reset", dut.aw_trk_empty === 1'b1);

        // ---- Phase 1: queue AW1 (ID3 -> slave1, 2 beats) + AW2 (ID6 -> slave2, 1 beat)
        m_awid   = 4'b0011;
        m_awaddr = 32'h5000_0000;        // slave 1
        m_awlen  = 4'd1;                 // 2 beats
        m_awsize = 3'b010; m_awburst = 2'b01;
        m_awvalid = 1'b1;
        #1;
        if (m_awready !== 1'b1) begin wait (m_awready === 1'b1); #1; end
        pos_sync;                        // AW1 fire edge
        neg_sync;
        m_awvalid = 1'b0;                // drop AFTER the edge

        m_awid   = 4'b0110;
        m_awaddr = 32'h9000_0000;        // slave 2
        m_awlen  = 4'd0;                 // 1 beat
        m_awvalid = 1'b1;
        pos_sync;                        // AW2 fire edge
        neg_sync;
        m_awvalid = 1'b0;

        check("S_AWVALID head = slave1 only", s_awvalid === 4'b0010);
        check("S_AWADDR[1] == 0x5000_0000", s_awaddr[1*AW +: AW] === 32'h5000_0000);
        check("S_AWID[1] == 3", s_awid[1*IW +: IW] === 4'b0011);
        check("aw fifo count == 2", dut.aw_count === 3'd2);
        check("aw tracker not empty", dut.aw_trk_empty === 1'b0);

        // ---- Phase 2: slave 1 accepts AW1; stream W to slave 1 (2 beats)
        neg_sync;
        s_awready[1] = 1'b1;
        pos_sync;                        // AW1 granted (aw_granted -> 1)
        neg_sync;
        s_awready[1] = 1'b0;
        s_wready[1]  = 1'b1;
        check("S_AWVALID dropped after grant", s_awvalid === 4'b0000);

        m_wdata = 32'hA000_0001; m_wstrb = 4'b1111; m_wlast = 1'b0; m_wvalid = 1'b1;
        #1;
        check("W routed to slave1 only", s_wvalid === 4'b0010);
        check("slave2 W held (queued, not head)", s_wvalid[2] === 1'b0);
        wait (m_wready === 1'b1);
        pos_sync;                        // beat 1 accepted
        neg_sync;
        m_wvalid = 1'b0;

        m_wdata = 32'hA000_0002; m_wlast = 1'b1; m_wvalid = 1'b1;
        wait (m_wready === 1'b1);
        pos_sync;                        // beat 2 accepted (WLAST -> pop)
        neg_sync;
        m_wvalid = 1'b0;

        check("head advanced to slave2", s_awvalid === 4'b0100);
        check("S_AWADDR[2] == 0x9000_0000", s_awaddr[2*AW +: AW] === 32'h9000_0000);
        check("aw fifo count == 1", dut.aw_count === 3'd1);
        s_wready[1] = 1'b0;

        // ---- Phase 3: slave 2 accepts AW2; stream W to slave 2 (1 beat)
        neg_sync;
        s_awready[2] = 1'b1;
        pos_sync;                        // AW2 granted
        neg_sync;
        s_awready[2] = 1'b0;
        s_wready[2]  = 1'b1;

        m_wdata = 32'hB000_0001; m_wstrb = 4'b1111; m_wlast = 1'b1; m_wvalid = 1'b1;
        #1;
        check("W routed to slave2 only", s_wvalid === 4'b0100);
        wait (m_wready === 1'b1);
        pos_sync;                        // accepted (WLAST -> pop)
        neg_sync;
        m_wvalid = 1'b0;

        check("aw fifo empty", dut.aw_count === 3'd0);
        check("S_AWVALID dropped (empty)", s_awvalid === 4'b0000);
        s_wready[2] = 1'b0;

        // ---- Phase 4: both slaves issue B simultaneously
        s_bid  [1*IW +: IW] = 4'b0011;
        s_bresp[1*2 +: 2]   = 2'b00;
        s_bid  [2*IW +: IW] = 4'b0110;
        s_bresp[2*2 +: 2]   = 2'b00;
        pos_sync; pos_sync; neg_sync;
        s_bvalid[1] = 1'b1;
        s_bvalid[2] = 1'b1;
        #1;
        check("M_BVALID high", m_bvalid === 1'b1);
        check("B priority: slave1 first", s_bready === 4'b0010);
        check("M_BID = 3", m_bid === 4'b0011);
        check("M_BRESP = OKAY", m_bresp === 2'b00);
        pos_sync;                        // B1 accepted (tracker pop ID3)
        neg_sync;
        s_bvalid[1] = 1'b0;              // compliant slave: drop BVALID after edge
        #1;
        check("B priority: slave2 next", s_bready === 4'b0100);
        check("M_BID = 6", m_bid === 4'b0110);
        pos_sync;                        // B2 accepted (tracker pop ID6)
        neg_sync;
        s_bvalid[2] = 1'b0;
        neg_sync;
        check("aw tracker empty after both pops", dut.aw_trk_empty === 1'b1);
        check("no slave BREADY stuck", s_bready === 4'b0000);

        $display("==== tb_aw_w_b_smoke: %0d PASS, %0d FAIL ====", pass, fail);
        if (fail == 0) $display("ALL PASS");
        $finish;
    end

    // watchdog
    integer wd;
    initial begin
        wd = 0;
        forever begin
            @(posedge clk);
            wd = wd + 1;
            if (wd > 800) begin
                $display("TIMEOUT: test hung");
                $display("==== tb_aw_w_b_smoke: %0d PASS, %0d FAIL (TIMEOUT) ====", pass, fail);
                $finish;
            end
        end
    end

endmodule
