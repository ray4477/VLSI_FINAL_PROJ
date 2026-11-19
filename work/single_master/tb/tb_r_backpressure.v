`timescale 1ns / 1ps
// Directed R-channel backpressure test (one master, four slaves).
// A low-priority response is stalled before a high-priority response arrives.
// The master must continue seeing the first response until its handshake.
module tb_r_backpressure;
    localparam AW = 32;
    localparam DW = 32;
    localparam IW = 4;
    localparam NS = 4;
    localparam SW = DW/8;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    // Master AW inputs and handshake output
    reg [IW-1:0] m_awid = 0;
    reg [AW-1:0] m_awaddr = 0;
    reg [3:0] m_awlen = 0;
    reg [2:0] m_awsize = 3'b010;
    reg [1:0] m_awburst = 2'b01;
    reg m_awlock = 0;
    reg [3:0] m_awcache = 0;
    reg [2:0] m_awprot = 0;
    reg m_awvalid = 0;
    wire m_awready;

    // Master W inputs and handshake output
    reg [IW-1:0] m_wid = 0;
    reg [DW-1:0] m_wdata = 0;
    reg [SW-1:0] m_wstrb = 4'b1111;
    reg m_wlast = 0;
    reg m_wvalid = 0;
    wire m_wready;

    // Master B outputs and handshake input
    wire [IW-1:0] m_bid;
    wire [1:0] m_bresp;
    wire m_bvalid;
    reg m_bready = 0;

    // Master AR inputs and handshake output
    reg [IW-1:0] m_arid = 0;
    reg [AW-1:0] m_araddr = 0;
    reg [3:0] m_arlen = 0;
    reg [2:0] m_arsize = 3'b010;
    reg [1:0] m_arburst = 2'b01;
    reg m_arlock = 0;
    reg [3:0] m_arcache = 0;
    reg [2:0] m_arprot = 0;
    reg m_arvalid = 0;
    wire m_arready;

    // Master R outputs and handshake input
    wire [DW-1:0] m_rdata;
    wire [1:0] m_rresp;
    wire m_rlast;
    wire [IW-1:0] m_rid;
    wire m_rvalid;
    reg m_rready = 0;

    // Slave AW
    wire [NS*IW-1:0] s_awid;
    wire [NS*AW-1:0] s_awaddr;
    wire [4*NS-1:0] s_awlen;
    wire [3*NS-1:0] s_awsize;
    wire [2*NS-1:0] s_awburst;
    wire [NS-1:0] s_awlock;
    wire [4*NS-1:0] s_awcache;
    wire [3*NS-1:0] s_awprot;
    wire [NS-1:0] s_awvalid;
    reg [NS-1:0] s_awready = 0;

    // Slave W
    wire [NS*IW-1:0] s_wid;
    wire [NS*DW-1:0] s_wdata;
    wire [NS*SW-1:0] s_wstrb;
    wire [NS-1:0] s_wlast;
    wire [NS-1:0] s_wvalid;
    reg [NS-1:0] s_wready = 0;

    // Slave B
    reg [NS*IW-1:0] s_bid = 0;
    reg [2*NS-1:0] s_bresp = 0;
    reg [NS-1:0] s_bvalid = 0;
    wire [NS-1:0] s_bready;

    // Slave AR
    wire [NS*IW-1:0] s_arid;
    wire [NS*AW-1:0] s_araddr;
    wire [4*NS-1:0] s_arlen;
    wire [3*NS-1:0] s_arsize;
    wire [2*NS-1:0] s_arburst;
    wire [NS-1:0] s_arlock;
    wire [4*NS-1:0] s_arcache;
    wire [3*NS-1:0] s_arprot;
    wire [NS-1:0] s_arvalid;
    reg [NS-1:0] s_arready = 0;

    // Slave R
    reg [NS*DW-1:0] s_rdata = 0;
    reg [2*NS-1:0] s_rresp = 0;
    reg [NS-1:0] s_rlast = 0;
    reg [NS*IW-1:0] s_rid = 0;
    reg [NS-1:0] s_rvalid = 0;
    wire [NS-1:0] s_rready;

    axi_interconnect #(
        .AXI_ADDR_WIDTH(AW), .AXI_DATA_WIDTH(DW), .AXI_ID_WIDTH(IW),
        .NM(1), .NS(NS)
    ) dut (
        .AXI_ACLK(clk), .AXI_ARESETn(rst_n),
        .M_AXI_AWID(m_awid), .M_AXI_AWADDR(m_awaddr), .M_AXI_AWLEN(m_awlen),
        .M_AXI_AWSIZE(m_awsize), .M_AXI_AWBURST(m_awburst),
        .M_AXI_AWLOCK(m_awlock), .M_AXI_AWCACHE(m_awcache), .M_AXI_AWPROT(m_awprot),
        .M_AXI_AWVALID(m_awvalid), .M_AXI_AWREADY(m_awready),
        .M_AXI_WID(m_wid), .M_AXI_WDATA(m_wdata), .M_AXI_WSTRB(m_wstrb),
        .M_AXI_WLAST(m_wlast), .M_AXI_WVALID(m_wvalid), .M_AXI_WREADY(m_wready),
        .M_AXI_BID(m_bid), .M_AXI_BRESP(m_bresp),
        .M_AXI_BVALID(m_bvalid), .M_AXI_BREADY(m_bready),
        .M_AXI_ARID(m_arid), .M_AXI_ARADDR(m_araddr), .M_AXI_ARLEN(m_arlen),
        .M_AXI_ARSIZE(m_arsize), .M_AXI_ARBURST(m_arburst),
        .M_AXI_ARLOCK(m_arlock), .M_AXI_ARCACHE(m_arcache), .M_AXI_ARPROT(m_arprot),
        .M_AXI_ARVALID(m_arvalid), .M_AXI_ARREADY(m_arready),
        .M_AXI_RDATA(m_rdata), .M_AXI_RRESP(m_rresp), .M_AXI_RLAST(m_rlast),
        .M_AXI_RID(m_rid), .M_AXI_RVALID(m_rvalid), .M_AXI_RREADY(m_rready),
        .S_AXI_AWID(s_awid), .S_AXI_AWADDR(s_awaddr), .S_AXI_AWLEN(s_awlen),
        .S_AXI_AWSIZE(s_awsize), .S_AXI_AWBURST(s_awburst),
        .S_AXI_AWLOCK(s_awlock), .S_AXI_AWCACHE(s_awcache), .S_AXI_AWPROT(s_awprot),
        .S_AXI_AWVALID(s_awvalid), .S_AXI_AWREADY(s_awready),
        .S_AXI_WID(s_wid), .S_AXI_WDATA(s_wdata), .S_AXI_WSTRB(s_wstrb),
        .S_AXI_WLAST(s_wlast), .S_AXI_WVALID(s_wvalid), .S_AXI_WREADY(s_wready),
        .S_AXI_BID(s_bid), .S_AXI_BRESP(s_bresp),
        .S_AXI_BVALID(s_bvalid), .S_AXI_BREADY(s_bready),
        .S_AXI_ARID(s_arid), .S_AXI_ARADDR(s_araddr), .S_AXI_ARLEN(s_arlen),
        .S_AXI_ARSIZE(s_arsize), .S_AXI_ARBURST(s_arburst),
        .S_AXI_ARLOCK(s_arlock), .S_AXI_ARCACHE(s_arcache), .S_AXI_ARPROT(s_arprot),
        .S_AXI_ARVALID(s_arvalid), .S_AXI_ARREADY(s_arready),
        .S_AXI_RDATA(s_rdata), .S_AXI_RRESP(s_rresp), .S_AXI_RLAST(s_rlast),
        .S_AXI_RID(s_rid), .S_AXI_RVALID(s_rvalid), .S_AXI_RREADY(s_rready)
    );

    integer checks = 0;
    integer fails = 0;
    task check;
        input [8*110-1:0] label;
        input condition;
        begin
            checks = checks + 1;
            if (condition !== 1'b1) begin
                fails = fails + 1;
                $display("FAIL %0t: %0s", $time, label);
            end else
                $display("PASS %0t: %0s", $time, label);
        end
    endtask

    // This test only exercises R behavior. All unused AW/W/B ports remain idle.
    initial begin
        $dumpfile("r_backpressure.vcd");
        $dumpvars(0, tb_r_backpressure);

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1;
        #1;
        check("R tracker empty after reset", dut.trk_empty === 1'b1);

        // First request: ID 7 to slave 2 (lower priority).
        @(negedge clk);
        m_arid = 4'd7;
        m_araddr = 32'h90000000;
        m_arlen = 0;
        m_arvalid = 1;
        #1;
        check("ID7 AR permitted", m_arready === 1'b1);
        @(posedge clk);
        #1;
        m_arvalid = 0;
        check("ID7 AR sent toward slave 2", s_arvalid === 4'b0100);
        @(negedge clk);
        s_arready[2] = 1;
        @(posedge clk);
        #1;
        s_arready[2] = 0;
        check("ID7 AR popped after slave 2 accepts it", dut.ar_count === 0);

        // Second request: ID 8 to slave 0 (higher priority).
        @(negedge clk);
        m_arid = 4'd8;
        m_araddr = 32'h10000000;
        m_arvalid = 1;
        #1;
        check("ID8 AR permitted", m_arready === 1'b1);
        @(posedge clk);
        #1;
        m_arvalid = 0;
        check("ID8 AR sent toward slave 0", s_arvalid === 4'b0001);
        @(negedge clk);
        s_arready[0] = 1;
        @(posedge clk);
        #1;
        s_arready[0] = 0;
        check("Both address requests have left FIFO", dut.ar_count === 0);
        check("Two reads still outstanding", dut.trk_empty === 1'b0);

        // Slave 2 returns data first. Master cannot accept it yet.
        @(negedge clk);
        m_rready = 0;
        s_rvalid[2] = 1;
        s_rid[2*IW +: IW] = 4'd7;
        s_rdata[2*DW +: DW] = 32'h2222ABCD;
        s_rresp[2*2 +: 2] = 2'b10; // distinguish selected RRESP
        s_rlast[2] = 1;
        #1;
        check("Slave 2 response presented while stalled", m_rvalid === 1'b1 && m_rid === 4'd7 && m_rdata === 32'h2222ABCD);
        check("Slave 2 RRESP and RLAST forwarded", m_rresp === 2'b10 && m_rlast === 1'b1);
        check("No slave RREADY while master stalled", s_rready === 4'b0000);
        @(posedge clk); // stalled response selected at this clock edge
        #1;

        // NEW higher-priority response arrives while slave 2 is stalled.
        // The old combinational-priority arbiter would immediately switch
        // to slave 0, changing master's data/ID without an R handshake.
        @(negedge clk);
        s_rvalid[0] = 1;
        s_rid[0*IW +: IW] = 4'd8;
        s_rdata[0*DW +: DW] = 32'h0000ABCD;
        s_rresp[0*2 +: 2] = 2'b00;
        s_rlast[0] = 1;
        #1;
        check("STABILITY: slave 2 RDATA remains while stalled", m_rdata === 32'h2222ABCD);
        check("STABILITY: slave 2 RID remains while stalled", m_rid === 4'd7);
        check("STABILITY: slave 2 RRESP and RLAST remain", m_rresp === 2'b10 && m_rlast === 1'b1);
        check("Master still sees RVALID and no slave advances", m_rvalid === 1'b1 && s_rready === 4'b0000);
        repeat (2) begin
            @(posedge clk);
            #1;
            check("R output stays on slave 2 through stalled clocks", m_rvalid === 1'b1 && m_rid === 4'd7 && m_rdata === 32'h2222ABCD);
        end

        // Accept the response that was already presented (slave 2).
        @(negedge clk);
        m_rready = 1;
        #1;
        check("Only slave 2 gets RREADY for held beat", s_rready === 4'b0100);
        check("Held slave 2 beat is what master accepts", m_rid === 4'd7 && m_rdata === 32'h2222ABCD);
        @(posedge clk);
        #1;
        m_rready = 0;
        s_rvalid[2] = 0;
        #1;
        check("ID7 retired, ID8 still outstanding", dut.mr_tracker.cnt[7] === 0 && dut.mr_tracker.cnt[8] === 1);

        // Now arbitration may select slave 0, and its beat is accepted.
        check("Waiting slave 0 response appears next", m_rvalid === 1'b1 && m_rid === 4'd8 && m_rdata === 32'h0000ABCD);
        @(negedge clk);
        m_rready = 1;
        #1;
        check("Only slave 0 gets RREADY now", s_rready === 4'b0001);
        @(posedge clk);
        #1;
        m_rready = 0;
        s_rvalid[0] = 0;
        #1;
        check("Both read transactions retired", dut.trk_empty === 1'b1);

        $display("================================================");
        $display("R BACKPRESSURE TESTS: %0d PASS, %0d FAIL", checks-fails, fails);
        if (fails == 0)
            $display("ALL R BACKPRESSURE TESTS PASSED");
        else
            $display("R BACKPRESSURE TEST FAILED");
        $finish;
    end

    initial begin
        #2000;
        $display("TIMEOUT: R backpressure test did not finish");
        $finish;
    end
endmodule
