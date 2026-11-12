`timescale 1ns / 1ps
// Standalone directed tests for axi_write_path.v (one master, four slaves).
// Drive signals on falling edges; observe completed handshakes on rising edges.
module tb_axi_write_path;
    localparam AW = 32;
    localparam DW = 32;
    localparam IW = 4;
    localparam NS = 4;
    localparam SW = DW/8;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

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

    reg [IW-1:0] m_wid = 0;
    reg [DW-1:0] m_wdata = 0;
    reg [SW-1:0] m_wstrb = 4'b1111;
    reg m_wlast = 0;
    reg m_wvalid = 0;
    wire m_wready;

    wire [IW-1:0] m_bid;
    wire [1:0] m_bresp;
    wire m_bvalid;
    reg m_bready = 0;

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

    wire [NS*IW-1:0] s_wid;
    wire [NS*DW-1:0] s_wdata;
    wire [NS*SW-1:0] s_wstrb;
    wire [NS-1:0] s_wlast;
    wire [NS-1:0] s_wvalid;
    reg [NS-1:0] s_wready = 0;

    reg [NS*IW-1:0] s_bid = 0;
    reg [2*NS-1:0] s_bresp = 0;
    reg [NS-1:0] s_bvalid = 0;
    wire [NS-1:0] s_bready;

    integer checks = 0;
    integer failures = 0;

    axi_write_path #(
        .AXI_ADDR_WIDTH(AW), .AXI_DATA_WIDTH(DW), .AXI_ID_WIDTH(IW),
        .NM(1), .NS(NS)
    ) dut (
        .AXI_ACLK(clk), .AXI_ARESETn(rst_n),
        .M_AXI_AWID(m_awid), .M_AXI_AWADDR(m_awaddr),
        .M_AXI_AWLEN(m_awlen), .M_AXI_AWSIZE(m_awsize),
        .M_AXI_AWBURST(m_awburst), .M_AXI_AWLOCK(m_awlock),
        .M_AXI_AWCACHE(m_awcache), .M_AXI_AWPROT(m_awprot),
        .M_AXI_AWVALID(m_awvalid), .M_AXI_AWREADY(m_awready),
        .M_AXI_WID(m_wid), .M_AXI_WDATA(m_wdata),
        .M_AXI_WSTRB(m_wstrb), .M_AXI_WLAST(m_wlast),
        .M_AXI_WVALID(m_wvalid), .M_AXI_WREADY(m_wready),
        .M_AXI_BID(m_bid), .M_AXI_BRESP(m_bresp),
        .M_AXI_BVALID(m_bvalid), .M_AXI_BREADY(m_bready),
        .S_AXI_AWID(s_awid), .S_AXI_AWADDR(s_awaddr),
        .S_AXI_AWLEN(s_awlen), .S_AXI_AWSIZE(s_awsize),
        .S_AXI_AWBURST(s_awburst), .S_AXI_AWLOCK(s_awlock),
        .S_AXI_AWCACHE(s_awcache), .S_AXI_AWPROT(s_awprot),
        .S_AXI_AWVALID(s_awvalid), .S_AXI_AWREADY(s_awready),
        .S_AXI_WID(s_wid), .S_AXI_WDATA(s_wdata),
        .S_AXI_WSTRB(s_wstrb), .S_AXI_WLAST(s_wlast),
        .S_AXI_WVALID(s_wvalid), .S_AXI_WREADY(s_wready),
        .S_AXI_BID(s_bid), .S_AXI_BRESP(s_bresp),
        .S_AXI_BVALID(s_bvalid), .S_AXI_BREADY(s_bready)
    );

    task check;
        input [8*100-1:0] label;
        input condition;
        begin
            checks = checks + 1;
            if (condition !== 1'b1) begin
                failures = failures + 1;
                $display("FAIL %0t: %0s", $time, label);
            end else begin
                $display("PASS %0t: %0s", $time, label);
            end
        end
    endtask

    task send_aw;
        input [IW-1:0] id;
        input [AW-1:0] addr;
        input [3:0] len;
        begin
            @(negedge clk);
            m_awid = id;
            m_awaddr = addr;
            m_awlen = len;
            m_awvalid = 1'b1;
            #1;
            while (m_awready !== 1'b1) begin
                @(negedge clk);
                #1;
            end
            @(posedge clk); // AW handshake
            @(negedge clk);
            m_awvalid = 1'b0;
        end
    endtask

    task grant_aw;
        input integer slave_index;
        begin
            @(negedge clk);
            s_awready[slave_index] = 1'b1;
            #1;
            check("AWVALID asserted for chosen slave", s_awvalid[slave_index] === 1'b1);
            @(posedge clk); // selected slave accepts AW
            @(negedge clk);
            s_awready[slave_index] = 1'b0;
            #1;
            check("AWVALID deasserted after slave accepted address", s_awvalid === {NS{1'b0}});
        end
    endtask

    task send_w;
        input [IW-1:0] id;
        input [DW-1:0] data;
        input last;
        input integer slave_index;
        begin
            @(negedge clk);
            m_wid = id;
            m_wdata = data;
            m_wlast = last;
            m_wvalid = 1'b1;
            s_wready[slave_index] = 1'b1;
            #1;
            check("WREADY high for active slave", m_wready === 1'b1);
            check("WVALID only at selected slave", s_wvalid === (4'b0001 << slave_index));
            check("WDATA correct at selected slave", s_wdata[slave_index*DW +: DW] === data);
            check("WID correct at selected slave", s_wid[slave_index*IW +: IW] === id);
            check("WLAST forwarded correctly", s_wlast[slave_index] === last);
            @(posedge clk); // W beat accepted
            @(negedge clk);
            m_wvalid = 1'b0;
            s_wready[slave_index] = 1'b0;
        end
    endtask

    task send_b;
        input integer slave_index;
        input [IW-1:0] id;
        input [1:0] resp;
        begin
            @(negedge clk);
            s_bid[slave_index*IW +: IW] = id;
            s_bresp[slave_index*2 +: 2] = resp;
            s_bvalid[slave_index] = 1'b1;
            m_bready = 1'b1;
            #1;
            check("B response valid toward master", m_bvalid === 1'b1);
            check("B ID correctly forwarded", m_bid === id);
            check("B response code correctly forwarded", m_bresp === resp);
            @(posedge clk); // B handshake
            @(negedge clk);
            s_bvalid[slave_index] = 1'b0;
            m_bready = 1'b0;
        end
    endtask

    initial begin
        $dumpfile("write_path.vcd");
        $dumpvars(0, tb_axi_write_path);

        repeat (4) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        #1;
        check("AW tracker empty after reset", dut.aw_trk_empty === 1'b1);
        check("AW FIFO empty after reset", dut.aw_count === 3'd0);

        $display("---- Test 1: queue two AW, send two complete non-interleaved bursts ----");
        send_aw(4'd3, 32'h5000_0000, 4'd1); // Slave 1, 2 beats
        send_aw(4'd6, 32'h9000_0000, 4'd0); // Slave 2, 1 beat
        #1;
        check("Both AW entries queued", dut.aw_count === 3'd2);
        check("First AW presented only to slave 1", s_awvalid === 4'b0010);
        check("First AW address correct", s_awaddr[AW +: AW] === 32'h5000_0000);
        check("First AW LEN correct", s_awlen[4 +: 4] === 4'd1);
        check("Tracker has outstanding writes", dut.aw_trk_empty === 1'b0);

        grant_aw(1);
        // Master presents data but slave stalls the first beat.
        @(negedge clk);
        m_wid = 4'd3;
        m_wdata = 32'hA000_0001;
        m_wlast = 1'b0;
        m_wvalid = 1'b1;
        #1;
        check("WVALID is routed even while slave stalls", s_wvalid === 4'b0010);
        check("WREADY low while destination slave stalls", m_wready === 1'b0);
        @(posedge clk);
        @(negedge clk);
        check("AW head held during W backpressure", dut.aw_count === 3'd2);
        s_wready[1] = 1'b1;
        #1;
        check("WREADY follows selected slave ready", m_wready === 1'b1);
        @(posedge clk);
        @(negedge clk);
        m_wvalid = 1'b0;
        s_wready[1] = 1'b0;
        #1;
        check("AW not removed after nonfinal data beat", dut.aw_count === 3'd2);
        check("Exactly one W beat remains", dut.beats_left === 5'd1);
        send_w(4'd3, 32'hA000_0002, 1'b1, 1);
        #1;
        check("AW head moves to second transaction after WLAST", s_awvalid === 4'b0100);
        check("AW FIFO occupancy decreases after last W beat", dut.aw_count === 3'd1);
        check("No WVALID until second AW is granted", s_wvalid === 4'b0000);

        grant_aw(2);
        // WID and WLAST mismatches must not consume data or pop AW.
        @(negedge clk);
        m_wid = 4'd7;          // Incorrect: active AW has ID 6
        m_wdata = 32'hBAD0_BAAD;
        m_wlast = 1'b1;
        m_wvalid = 1'b1;
        s_wready[2] = 1'b1;
        #1;
        check("Wrong WID is not accepted", m_wready === 1'b0 && s_wvalid === 4'b0000);
        @(negedge clk);
        m_wid = 4'd6;
        m_wlast = 1'b0;       // Incorrect: one-beat AW expects WLAST=1
        #1;
        check("Wrong WLAST is not accepted", m_wready === 1'b0 && s_wvalid === 4'b0000);
        @(negedge clk);
        m_wvalid = 1'b0;
        s_wready[2] = 1'b0;
        check("AW head not popped by invalid W", dut.aw_count === 3'd1);
        send_w(4'd6, 32'hB000_0001, 1'b1, 2);
        #1;
        check("AW FIFO empty after second completed W burst", dut.aw_count === 3'd0);
        check("Tracker still tracks writes awaiting B", dut.aw_trk_empty === 1'b0);

        $display("---- Test 2: B backpressure and held arbitration ----");
        // Slave 2 responds first, while master is stalled. Slave 1 then
        // raises BVALID and is higher priority; held slave 2 must NOT change.
        @(negedge clk);
        s_bid[2*IW +: IW] = 4'd6;
        s_bresp[2*2 +: 2] = 2'b00;
        s_bvalid[2] = 1'b1;
        m_bready = 1'b0;
        #1;
        check("Master observes slave 2 B response", m_bvalid === 1'b1 && m_bid === 4'd6);
        @(posedge clk); // latch selection while stalled
        @(negedge clk);
        s_bid[1*IW +: IW] = 4'd3;
        s_bresp[1*2 +: 2] = 2'b10;
        s_bvalid[1] = 1'b1;
        #1;
        check("Stalled B remains selected despite higher priority arrival", m_bid === 4'd6);
        m_bready = 1'b1;
        #1;
        check("Only slave 2 BREADY asserted while held", s_bready === 4'b0100);
        @(posedge clk); // completes ID 6
        @(negedge clk);
        s_bvalid[2] = 1'b0;
        #1;
        check("Remaining B response now selected", m_bid === 4'd3 && m_bresp === 2'b10);
        check("Slave 1 now receives BREADY", s_bready === 4'b0010);
        @(posedge clk); // completes ID 3
        @(negedge clk);
        s_bvalid[1] = 1'b0;
        m_bready = 1'b0;
        #1;
        check("Write ID tracker empty after both B responses", dut.aw_trk_empty === 1'b1);

        $display("---- Test 3: conflict same ID to different slaves ----");
        send_aw(4'd3, 32'h1000_0000, 4'd0); // Slave 0
        #1;
        check("One accepted AW currently queued", dut.aw_count === 3'd1);
        @(negedge clk);
        m_awid = 4'd3;
        m_awaddr = 32'h5000_0000; // Slave 1, same outstanding ID
        m_awlen = 4'd0;
        m_awvalid = 1'b1;
        #1;
        check("Tracker blocks new same-ID AW to another slave", m_awready === 1'b0);
        repeat (2) @(posedge clk);
        @(negedge clk);
        #1;
        check("Rejected AW did not enter FIFO repeatedly", dut.aw_count === 3'd1);
        m_awvalid = 1'b0;
        grant_aw(0);
        send_w(4'd3, 32'hC000_0001, 1'b1, 0);
        send_b(0, 4'd3, 2'b00);
        #1;
        check("ID tracker retired ID 3", dut.aw_trk_empty === 1'b1);

        // The same ID may now be reused for a different destination.
        send_aw(4'd3, 32'h5000_0000, 4'd0);
        #1;
        check("Same ID allowed again after B completion", dut.aw_count === 3'd1);
        grant_aw(1);
        send_w(4'd3, 32'hD000_0001, 1'b1, 1);
        send_b(1, 4'd3, 2'b00);
        #1;
        check("All write transactions retired", dut.aw_trk_empty === 1'b1);
        check("AW FIFO fully drained", dut.aw_count === 3'd0);

        $display("=============================================");
        $display("WRITE PATH TESTS: %0d PASS, %0d FAIL", checks-failures, failures);
        if (failures == 0)
            $display("ALL TESTS PASSED");
        else
            $display("ERROR: Write path test failures");
        $finish;
    end

    initial begin
        #15000;
        begin
			$display("ERROR: TIMEOUT: Write-path testbench hung");
			$finish;
		end
    end
endmodule
