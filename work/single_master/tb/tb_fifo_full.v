`timescale 1ns / 1ps
// FIFO-full and recovery test for the integrated AXI3 working copy.
// Four-entry AR/AW FIFOs: fill, block fifth VALID request, pop one entry,
// admit held fifth on the following clock, drain in order and retire responses.
module tb_fifo_full;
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


    task send_ar;
        input [IW-1:0] id;
        input [AW-1:0] addr;
        input [2:0] expected_count;
        begin
            @(negedge clk);
            m_arid = id; m_araddr = addr; m_arlen = 4'd0; m_arvalid = 1'b1;
            #1;
            check("AR accepts request while FIFO has space", m_arready === 1'b1);
            @(posedge clk);
            #1;
            m_arvalid = 1'b0;
            check("AR FIFO occupancy increases", dut.ar_count === expected_count);
        end
    endtask

    task drain_ar_head;
        input integer destination;
        input [IW-1:0] expected_id;
        input [AW-1:0] expected_addr;
        input [2:0] remaining;
        begin
            @(negedge clk);
            #1;
            check("AR head routes to expected slave", s_arvalid === (4'b0001 << destination));
            check("AR head ID retained in order", s_arid[destination*IW +: IW] === expected_id);
            check("AR head address retained in order", s_araddr[destination*AW +: AW] === expected_addr);
            s_arready = (4'b0001 << destination);
            @(posedge clk);
            #1;
            s_arready = 4'b0000;
            check("AR FIFO count decreases after slave handshake", dut.ar_count === remaining);
        end
    endtask

    task retire_read;
        input integer destination;
        input [IW-1:0] id;
        begin
            @(negedge clk);
            s_rid[destination*IW +: IW] = id;
            s_rdata[destination*DW +: DW] = 32'h10000000 + id;
            s_rresp[destination*2 +: 2] = 2'b00;
            s_rlast[destination] = 1'b1;
            s_rvalid[destination] = 1'b1;
            m_rready = 1'b1;
            #1;
            check("R response reaches master with expected ID", m_rvalid === 1'b1 && m_rid === id && m_rlast === 1'b1);
            check("RREADY only routed to responding slave", s_rready === (4'b0001 << destination));
            @(posedge clk);
            #1;
            s_rvalid = 4'b0000;
            m_rready = 1'b0;
        end
    endtask

    task send_aw;
        input [IW-1:0] id;
        input [AW-1:0] addr;
        input [3:0] len;
        input [2:0] expected_count;
        begin
            @(negedge clk);
            m_awid = id; m_awaddr = addr; m_awlen = len; m_awvalid = 1'b1;
            #1;
            check("AW accepts request while FIFO has space", m_awready === 1'b1);
            @(posedge clk);
            #1;
            m_awvalid = 1'b0;
            check("AW FIFO occupancy increases", dut.u_write_path.aw_count === expected_count);
        end
    endtask

    task finish_one_beat_aw;
        input integer destination;
        input [IW-1:0] expected_id;
        input [AW-1:0] expected_addr;
        input [DW-1:0] payload;
        input [2:0] remaining;
        begin
            @(negedge clk);
            #1;
            check("AW head selects expected slave", s_awvalid === (4'b0001 << destination));
            check("AW head retains ID in order", s_awid[destination*IW +: IW] === expected_id);
            check("AW head retains address in order", s_awaddr[destination*AW +: AW] === expected_addr);
            s_awready = (4'b0001 << destination);
            @(posedge clk);
            #1;
            s_awready = 0;
            check("AW grant set without removing address", dut.u_write_path.aw_granted === 1'b1);
            @(negedge clk);
            m_wid = expected_id; m_wdata = payload; m_wlast = 1'b1; m_wvalid = 1'b1;
            s_wready = (4'b0001 << destination);
            #1;
            check("WVALID only to active destination", s_wvalid === (4'b0001 << destination));
            check("Master WREADY for accepted final beat", m_wready === 1'b1);
            @(posedge clk);
            #1;
            m_wvalid = 1'b0; m_wlast = 1'b0; s_wready = 0;
            check("AW pops only after WLAST handshake", dut.u_write_path.aw_count === remaining);
            check("AW grant clears at end of burst", dut.u_write_path.aw_granted === 1'b0);
        end
    endtask

    task retire_write;
        input integer destination;
        input [IW-1:0] id;
        begin
            @(negedge clk);
            s_bid[destination*IW +: IW] = id;
            s_bresp[destination*2 +: 2] = 2'b00;
            s_bvalid[destination] = 1'b1;
            m_bready = 1'b1;
            #1;
            check("B response reaches master with expected ID", m_bvalid === 1'b1 && m_bid === id);
            check("BREADY only routed to responding slave", s_bready === (4'b0001 << destination));
            @(posedge clk);
            #1;
            s_bvalid = 0;
            m_bready = 1'b0;
        end
    endtask

    integer t;
    initial begin
        $dumpfile("fifo_full.vcd");
        $dumpvars(0, tb_fifo_full);

        repeat (3) @(posedge clk);
        @(negedge clk); rst_n = 1'b1;
        #1;
        check("AR FIFO reset empty", dut.ar_count === 3'd0);
        check("AW FIFO reset empty", dut.u_write_path.aw_count === 3'd0);

        // TEST A: Read-address queue can hold four pending requests.
        // All destination slaves hold ARREADY=0 until the FIFO is full.
        $display("---- AR FIFO full and recovery ----");
        send_ar(4'd1, 32'h10000010, 3'd1); // slave 0
        send_ar(4'd2, 32'h50000020, 3'd2); // slave 1
        send_ar(4'd3, 32'h90000030, 3'd3); // slave 2
        send_ar(4'd4, 32'hD0000040, 3'd4); // slave 3
        check("AR FIFO full and head valid", dut.ar_count === 3'd4 && dut.ar_head_valid === 1'b1);
        check("AR FIFO write READY low when full", dut.ar_fifo_ready === 1'b0);
        check("Original AR head has not been overwritten", dut.ar_head_id === 4'd1 && dut.ar_head_addr === 32'h10000010);

        // Fifth request stays VALID until it really handshakes.
        @(negedge clk);
        m_arid = 4'd5; m_araddr = 32'h50000050; m_arlen = 0; m_arvalid = 1;
        for (t = 0; t < 3; t = t + 1) begin
            #1;
            check("Fifth AR request blocked while FIFO full", m_arready === 1'b0);
            @(posedge clk);
            #1;
            check("Blocked AR request not stored or duplicated", dut.ar_count === 3'd4);
            check("Blocked AR ID not recorded in tracker", dut.mr_tracker.cnt[5] === 3'd0);
            if (t < 2) @(negedge clk);
        end

        // Pop one AR entry while FIFO is full and the fifth remains VALID.
        // This FIFO has no full + simultaneous pop/write lookahead.
        @(negedge clk);
        s_arready[0] = 1'b1;
        #1;
        check("Fifth AR still blocked in same full cycle as pop", m_arready === 1'b0);
        check("First AR presented to slave 0", s_arvalid === 4'b0001);
        @(posedge clk);
        #1;
        s_arready = 0;
        check("AR count is three just after pop", dut.ar_count === 3'd3);
        check("Fifth AR not accidentally accepted on pop edge", dut.mr_tracker.cnt[5] === 3'd0);
        #1;
        check("ARREADY rises after space becomes available", m_arready === 1'b1);
        @(posedge clk);
        #1;
        m_arvalid = 0;
        check("Held fifth AR enters FIFO exactly once", dut.ar_count === 3'd4 && dut.mr_tracker.cnt[5] === 3'd1);
        check("Second AR still oldest after wraparound push", dut.ar_head_id === 4'd2);

        drain_ar_head(1, 4'd2, 32'h50000020, 3'd3);
        drain_ar_head(2, 4'd3, 32'h90000030, 3'd2);
        drain_ar_head(3, 4'd4, 32'hD0000040, 3'd1);
        drain_ar_head(1, 4'd5, 32'h50000050, 3'd0);
        check("AR FIFO fully drained", dut.ar_head_valid === 1'b0 && dut.ar_count === 3'd0);
        check("Read tracker remains busy until R responses", dut.trk_empty === 1'b0);

        retire_read(0, 4'd1);
        retire_read(1, 4'd2);
        retire_read(2, 4'd3);
        retire_read(3, 4'd4);
        retire_read(1, 4'd5);
        check("All five R responses retire read tracker", dut.trk_empty === 1'b1);

        // TEST B: AW queue remains full even after the slave accepts AW.
        // The first entry occupies the head until BOTH W beats complete.
        $display("---- AW FIFO full, AW grant, WLAST pop and recovery ----");
        send_aw(4'd6, 32'h10000060, 4'd1, 3'd1); // slave 0; TWO beats
        send_aw(4'd7, 32'h50000070, 4'd0, 3'd2); // slave 1; one beat
        send_aw(4'd8, 32'h90000080, 4'd0, 3'd3); // slave 2; one beat
        send_aw(4'd9, 32'hD0000090, 4'd0, 3'd4); // slave 3; one beat
        check("AW FIFO full and head valid", dut.u_write_path.aw_count === 3'd4 && dut.u_write_path.aw_head_valid === 1'b1);
        check("AW FIFO READY low when full", dut.u_write_path.aw_fifo_ready === 1'b0);
        check("First AW head retained", dut.u_write_path.aw_head_id === 4'd6);

        @(negedge clk);
        m_awid = 4'd10; m_awaddr = 32'h500000A0; m_awlen = 4'd0; m_awvalid = 1;
        for (t = 0; t < 3; t = t + 1) begin
            #1;
            check("Fifth AW request blocked while FIFO full", m_awready === 1'b0);
            @(posedge clk);
            #1;
            check("Blocked AW request not duplicated", dut.u_write_path.aw_count === 3'd4);
            check("Blocked AW ID not counted", dut.u_write_path.u_aw_tracker.cnt[10] === 3'd0);
            if (t < 2) @(negedge clk);
        end

        // Slave 0 grants AW, but NO FIFO pop yet.
        @(negedge clk);
        s_awready[0] = 1;
        #1;
        check("AWVALID directed only to slave 0", s_awvalid === 4'b0001);
        @(posedge clk);
        #1;
        s_awready = 0;
        check("aw_granted latched", dut.u_write_path.aw_granted === 1'b1);
        check("AW still full after AW address handshake", dut.u_write_path.aw_count === 3'd4);
        check("Fifth AW cannot enter after address grant alone", m_awready === 1'b0);

        // Two-beat W burst. First beat does not pop AW.
        @(negedge clk);
        m_wvalid = 1; m_wid = 4'd6; m_wdata = 32'hC0000001;
        m_wlast = 0; s_wready[0] = 1;
        #1;
        check("First W beat routed to slave 0", s_wvalid === 4'b0001 && m_wready === 1'b1);
        @(posedge clk);
        #1;
        check("AW FIFO still full after non-final W beat", dut.u_write_path.aw_count === 3'd4);
        check("Exactly one W beat remains", dut.u_write_path.beats_left === 5'd1);

        @(negedge clk);
        m_wdata = 32'hC0000002; m_wlast = 1;
        #1;
        check("Fifth AW blocked even with final W ready this cycle", m_awready === 1'b0);
        check("Final W beat ready for slave 0", m_wready === 1'b1 && s_wlast[0] === 1'b1);
        @(posedge clk);
        #1;
        m_wvalid = 0; m_wlast = 0; s_wready = 0;
        check("AW FIFO drops to three after final W handshake", dut.u_write_path.aw_count === 3'd3);
        check("AW grant resets after final W beat", dut.u_write_path.aw_granted === 1'b0);
        check("Held AW ID10 still not accepted on final W edge", dut.u_write_path.u_aw_tracker.cnt[10] === 3'd0);
        #1;
        check("Master AWREADY rises after WLAST frees FIFO slot", m_awready === 1'b1);
        @(posedge clk);
        #1;
        m_awvalid = 0;
        check("Fifth AW accepted exactly once after freed slot", dut.u_write_path.aw_count === 3'd4 && dut.u_write_path.u_aw_tracker.cnt[10] === 3'd1);
        check("AW head advances to ID7", dut.u_write_path.aw_head_id === 4'd7);

        finish_one_beat_aw(1, 4'd7, 32'h50000070, 32'hC0000007, 3'd3);
        finish_one_beat_aw(2, 4'd8, 32'h90000080, 32'hC0000008, 3'd2);
        finish_one_beat_aw(3, 4'd9, 32'hD0000090, 32'hC0000009, 3'd1);
        finish_one_beat_aw(1, 4'd10,32'h500000A0, 32'hC000000A, 3'd0);
        check("AW FIFO fully drained", dut.u_write_path.aw_count === 3'd0 && dut.u_write_path.aw_head_valid === 1'b0);
        check("Write tracker still busy until B responses", dut.u_write_path.aw_trk_empty === 1'b0);

        retire_write(0, 4'd6);
        retire_write(1, 4'd7);
        retire_write(2, 4'd8);
        retire_write(3, 4'd9);
        retire_write(1, 4'd10);
        check("All five B responses retire write tracker", dut.u_write_path.aw_trk_empty === 1'b1);

        $display("===============================================");
        $display("FIFO FULL TESTS: %0d PASS, %0d FAIL", checks-fails, fails);
        if (fails == 0) $display("ALL FIFO FULL TESTS PASSED");
        else $display("FIFO FULL TESTS FAILED");
        $finish;
    end

    initial begin
        #5000;
        $display("ERROR: FIFO FULL TEST TIMEOUT");
        $finish;
    end
endmodule
