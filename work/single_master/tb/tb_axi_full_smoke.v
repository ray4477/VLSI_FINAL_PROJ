`timescale 1ns / 1ps
// Combined AR/R + AW/W/B smoke test for the WORKING COPY of axi_interconnect.
// One master, four slaves. Read and write requests launch together; the read
// finishes while a two-beat write is stalled. A later same-ID AR conflict tests
// that the corrected AR FIFO does not capture a rejected request.
module tb_axi_full_smoke;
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

    initial begin
        $dumpfile("full_path.vcd");
        $dumpvars(0, tb_axi_full_smoke);
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1;
        #1;
        check("read tracker empty on reset", dut.trk_empty === 1'b1);
        check("write tracker empty on reset", dut.u_write_path.aw_trk_empty === 1'b1);

        // Issue a read (slave 1, ID 7) and a write (slave 2, ID 3)
        // simultaneously. Independent AR and AW handshakes are expected.
        @(negedge clk);
        m_arid = 4'd7;
        m_araddr = 32'h50000000;
        m_arlen = 4'd0;
        m_arvalid = 1;
        m_awid = 4'd3;
        m_awaddr = 32'h90000000;
        m_awlen = 4'd1;    // Two write-data beats
        m_awvalid = 1;
        #1;
        check("both AR and AW accepted independently", m_arready && m_awready);
        @(posedge clk);
        #1;
        m_arvalid = 0;
        m_awvalid = 0;
        check("read request routed to slave 1", s_arvalid === 4'b0010);
        check("write request routed to slave 2", s_awvalid === 4'b0100);
        check("read tracker incremented", dut.trk_empty === 1'b0);
        check("write tracker incremented", dut.u_write_path.aw_trk_empty === 1'b0);

        // Slaves accept both addresses in the same cycle.
        @(negedge clk);
        s_arready[1] = 1;
        s_awready[2] = 1;
        @(posedge clk);
        #1;
        s_arready = 0;
        s_awready = 0;
        check("AR FIFO drained on slave AR handshake", dut.ar_count === 3'd0);
        check("AW FIFO retains address after slave AW handshake", dut.u_write_path.aw_count === 3'd1);
        check("write AW granted", dut.u_write_path.aw_granted === 1'b1);

        // Present read response while write data is stalled.
        @(negedge clk);
        m_rready = 1;
        s_rvalid[1] = 1;
        s_rdata[1*DW +: DW] = 32'hDEADBEEF;
        s_rid[1*IW +: IW] = 4'd7;
        s_rlast[1] = 1;
        m_wvalid = 1;
        m_wid = 4'd3;
        m_wdata = 32'hA0000001;
        m_wlast = 0;
        s_wready = 0;
        #1;
        check("read response forwarded while W stalled", m_rvalid && m_rdata === 32'hDEADBEEF && m_rid === 4'd7);
        check("write data only valid for slave 2", s_wvalid === 4'b0100);
        check("write handshake blocked by slave stall", m_wready === 1'b0);
        @(posedge clk);   // Read completes. Write remains stalled.
        #1;
        s_rvalid = 0;
        check("read tracker retired independently", dut.trk_empty === 1'b1);
        check("write tracker still outstanding", dut.u_write_path.aw_trk_empty === 1'b0);

        // Accept first write beat.
        @(negedge clk);
        s_wready[2] = 1;
        #1;
        check("WREADY follows selected slave", m_wready === 1'b1);
        @(posedge clk);
        #1;
        check("one write beat remains", dut.u_write_path.beats_left === 5'd1);
        check("AW FIFO still retains active burst", dut.u_write_path.aw_count === 3'd1);

        // Accept second (last) write beat.
        @(negedge clk);
        m_wdata = 32'hA0000002;
        m_wlast = 1;
        #1;
        check("final W beat forwarded to slave 2", s_wvalid === 4'b0100 && s_wlast[2] === 1'b1);
        @(posedge clk);
        #1;
        m_wvalid = 0;
        s_wready = 0;
        check("AW FIFO popped after last W handshake", dut.u_write_path.aw_count === 3'd0);
        check("aw_granted cleared after last W handshake", dut.u_write_path.aw_granted === 1'b0);
        check("write remains outstanding until B", dut.u_write_path.aw_trk_empty === 1'b0);

        // Slave 2 returns B response. Stall it for one cycle, then accept.
        @(negedge clk);
        s_bid[2*IW +: IW] = 4'd3;
        s_bresp[2*2 +: 2] = 2'b00;
        s_bvalid[2] = 1;
        m_bready = 0;
        #1;
        check("B response routed back to master", m_bvalid && m_bid === 4'd3 && m_bresp === 2'b00);
        check("B response stalled while master not ready", s_bready === 4'b0000);
        @(negedge clk);
        m_bready = 1;
        #1;
        check("BREADY directed only to slave 2", s_bready === 4'b0100);
        @(posedge clk);
        #1;
        s_bvalid = 0;
        m_bready = 0;
        check("write tracker retired on B handshake", dut.u_write_path.aw_trk_empty === 1'b1);

        // Regression: same ID, different slave must be blocked, and the AR
        // FIFO MUST NOT write the unaccepted request. Keep VALID asserted
        // until the previous same-ID response arrives (AXI-compliant driver).
        @(negedge clk);
        m_arid = 4'd4;
        m_araddr = 32'h10000000; // slave 0
        m_arvalid = 1;
        #1;
        check("first ID4 read permitted", m_arready === 1'b1);
        @(posedge clk);
        #1;
        m_arvalid = 0;
        @(negedge clk);
        s_arready[0] = 1;
        @(posedge clk);
        #1;
        s_arready[0] = 0;
        check("first ID4 AR has left FIFO", dut.ar_count === 3'd0);
        @(negedge clk);
        m_araddr = 32'h50000000; // same ID4, different slave 1
        m_arvalid = 1;
        #1;
        check("conflicting second ID4 read blocked", m_arready === 1'b0);
        repeat (3) begin
            @(posedge clk);
            #1;
            check("blocked AR not incorrectly pushed into FIFO", dut.ar_count === 3'd0);
        end
        // Complete original ID4 from slave 0 while second ARVALID is held.
        @(negedge clk);
        s_rdata[0*DW +: DW] = 32'h12345678;
        s_rid[0*IW +: IW] = 4'd4;
        s_rlast[0] = 1;
        s_rvalid[0] = 1;
        #1;
        check("original ID4 response visible", m_rvalid && m_rid === 4'd4);
        @(posedge clk);
        #1;
        s_rvalid[0] = 0;
        check("conflicting AR now permitted", m_arready === 1'b1);
        @(posedge clk); // same-ID second AR now accepted
        #1;
        m_arvalid = 0;
        check("second ID4 request reaches AR FIFO", dut.ar_count === 3'd1);
        @(negedge clk);
        s_arready[1] = 1;
        @(posedge clk);
        #1;
        s_arready[1] = 0;
        check("second ID4 AR forwarded and popped", dut.ar_count === 3'd0);
        @(negedge clk);
        s_rdata[1*DW +: DW] = 32'hCAFEBABE;
        s_rid[1*IW +: IW] = 4'd4;
        s_rlast[1] = 1;
        s_rvalid[1] = 1;
        @(posedge clk);
        #1;
        s_rvalid[1] = 0;
        check("all reads retired", dut.trk_empty === 1'b1);
        check("all writes retired", dut.u_write_path.aw_trk_empty === 1'b1);

        $display("================================================");
        $display("COMBINED AXI TESTS: %0d PASS, %0d FAIL", checks-fails, fails);
        if (fails == 0) $display("ALL COMBINED TESTS PASSED");
        $finish;
    end

    initial begin
        #4000;
        $display("TIMEOUT: combined interconnect test did not finish");
        $finish;
    end
endmodule
