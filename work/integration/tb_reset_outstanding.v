`timescale 1ns / 1ps
// Reset while requests, data bursts, and responses are outstanding.
// Keep the same integrated RTL and testbench-style port connections.
module tb_reset_outstanding;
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
    integer phase = 0;

    task check;
        input [8*110-1:0] message;
        input condition;
        begin
            checks = checks + 1;
            if (condition !== 1'b1) begin
                fails = fails + 1;
                $display("FAIL t=%0t phase=%0d: %0s", $time, phase, message);
            end else begin
                $display("PASS t=%0t: %0s", $time, message);
            end
        end
    endtask

    // All request drivers change at a falling edge to avoid clock races.
    task send_ar;
        input [IW-1:0] id;
        input [AW-1:0] address;
        input [3:0] len;
        begin
            @(negedge clk);
            m_arid = id;
            m_araddr = address;
            m_arlen = len;
            m_arvalid = 1'b1;
            #1;
            check("Master AR accepted", m_arready === 1'b1);
            @(posedge clk);
            #1;
            @(negedge clk);
            m_arvalid = 1'b0;
        end
    endtask

    task send_aw;
        input [IW-1:0] id;
        input [AW-1:0] address;
        input [3:0] len;
        begin
            @(negedge clk);
            m_awid = id;
            m_awaddr = address;
            m_awlen = len;
            m_awvalid = 1'b1;
            #1;
            check("Master AW accepted", m_awready === 1'b1);
            @(posedge clk);
            #1;
            @(negedge clk);
            m_awvalid = 1'b0;
        end
    endtask

    task accept_ar;
        input integer slave_idx;
        begin
            @(negedge clk);
            s_arready = (4'b0001 << slave_idx);
            #1;
            check("ARVALID only for intended slave", s_arvalid === (4'b0001 << slave_idx));
            @(posedge clk);
            #1;
            @(negedge clk);
            s_arready = 4'b0000;
        end
    endtask

    task accept_aw;
        input integer slave_idx;
        begin
            @(negedge clk);
            s_awready = (4'b0001 << slave_idx);
            #1;
            check("AWVALID only for intended slave", s_awvalid === (4'b0001 << slave_idx));
            @(posedge clk);
            #1;
            check("AW granted after slave address handshake", dut.u_write_path.aw_granted === 1'b1);
            @(negedge clk);
            s_awready = 4'b0000;
        end
    endtask

    task send_w;
        input [IW-1:0] id;
        input [DW-1:0] data;
        input last;
        input integer slave_idx;
        begin
            @(negedge clk);
            m_wid = id;
            m_wdata = data;
            m_wlast = last;
            m_wvalid = 1'b1;
            s_wready = (4'b0001 << slave_idx);
            #1;
            check("WVALID only for active slave", s_wvalid === (4'b0001 << slave_idx));
            check("Master sees WREADY on accepted W beat", m_wready === 1'b1);
            check("Selected slave sees correct WDATA", s_wdata[slave_idx*DW +: DW] === data);
            @(posedge clk);
            #1;
            @(negedge clk);
            m_wvalid = 1'b0;
            m_wlast = 1'b0;
            s_wready = 4'b0000;
        end
    endtask

    task apply_midflight_reset;
        begin
            // Any externally driven R/B VALID must also be withdrawn during
            // reset: an AXI interconnect cannot cancel another device's VALID.
            @(negedge clk);
            rst_n = 1'b0;
            m_awvalid = 1'b0;
            m_arvalid = 1'b0;
            m_wvalid = 1'b0;
            m_wlast = 1'b0;
            m_rready = 1'b0;
            m_bready = 1'b0;
            s_awready = 4'b0000;
            s_arready = 4'b0000;
            s_wready = 4'b0000;
            s_rvalid = 4'b0000;
            s_rlast = 4'b0000;
            s_bvalid = 4'b0000;
            #1;
            check("Async reset clears read tracker", dut.trk_empty === 1'b1);
            check("Async reset clears write tracker", dut.u_write_path.aw_trk_empty === 1'b1);
            check("Async reset clears aw_granted", dut.u_write_path.aw_granted === 1'b0);
            check("Async reset clears beats_left", dut.u_write_path.beats_left === 5'd0);
            check("Async reset clears R hold", dut.r_hold === 1'b0);
            check("Async reset clears B hold", dut.u_write_path.b_hold === 1'b0);

            // sync_fifo.v has a synchronous reset: allow a rising edge.
            @(posedge clk);
            #1;
            check("AR FIFO cleared at reset clock", dut.ar_count === 3'd0);
            check("AW FIFO cleared at reset clock", dut.u_write_path.aw_count === 3'd0);
            check("Read tracker still empty", dut.trk_empty === 1'b1);
            check("Write tracker still empty", dut.u_write_path.aw_trk_empty === 1'b1);
            check("No valid slave-facing AR after reset", s_arvalid === 4'b0000);
            check("No valid slave-facing AW after reset", s_awvalid === 4'b0000);
            check("No valid slave-facing W after reset", s_wvalid === 4'b0000);
            check("No master-facing RVALID after reset", m_rvalid === 1'b0);
            check("No master-facing BVALID after reset", m_bvalid === 1'b0);
            @(posedge clk);
            #1;
            @(negedge clk);
            rst_n = 1'b1;
            #1;
            check("Read tracker empty after reset release", dut.trk_empty === 1'b1);
            check("Write tracker empty after reset release", dut.u_write_path.aw_trk_empty === 1'b1);
        end
    endtask

    // Fresh read response, accepted at the master's interface.
    task complete_read;
        input integer slave_idx;
        input [IW-1:0] id;
        input [DW-1:0] data;
        begin
            @(negedge clk);
            s_rvalid[slave_idx] = 1'b1;
            s_rid[slave_idx*IW +: IW] = id;
            s_rdata[slave_idx*DW +: DW] = data;
            s_rresp[slave_idx*2 +: 2] = 2'b00;
            s_rlast[slave_idx] = 1'b1;
            m_rready = 1'b1;
            #1;
            check("Recovered read RVALID", m_rvalid === 1'b1);
            check("Recovered read RID", m_rid === id);
            check("Recovered read data", m_rdata === data);
            check("Recovered read RLAST", m_rlast === 1'b1);
            check("RREADY only to responding slave", s_rready === (4'b0001 << slave_idx));
            @(posedge clk);
            #1;
            check("Read tracker retires after accepted RLAST", dut.trk_empty === 1'b1);
            @(negedge clk);
            s_rvalid = 4'b0000;
            s_rlast = 4'b0000;
            m_rready = 1'b0;
        end
    endtask

    task complete_write_response;
        input integer slave_idx;
        input [IW-1:0] id;
        begin
            @(negedge clk);
            s_bvalid[slave_idx] = 1'b1;
            s_bid[slave_idx*IW +: IW] = id;
            s_bresp[slave_idx*2 +: 2] = 2'b00;
            m_bready = 1'b1;
            #1;
            check("Recovered BVALID", m_bvalid === 1'b1);
            check("Recovered BID", m_bid === id);
            check("Recovered BRESP", m_bresp === 2'b00);
            check("BREADY only to responding slave", s_bready === (4'b0001 << slave_idx));
            @(posedge clk);
            #1;
            check("Write tracker retires after B handshake", dut.u_write_path.aw_trk_empty === 1'b1);
            @(negedge clk);
            s_bvalid = 4'b0000;
            m_bready = 1'b0;
        end
    endtask

    initial begin
        $dumpfile("reset_outstanding.vcd");
        $dumpvars(0, tb_reset_outstanding);

        // Initial reset (the FIFO reset is synchronous).
        repeat (3) @(posedge clk);
        #1;
        check("Initial AR FIFO empty", dut.ar_count === 3'd0);
        check("Initial AW FIFO empty", dut.u_write_path.aw_count === 3'd0);
        @(negedge clk);
        rst_n = 1'b1;

        phase = 1;
        $display("---- Test 1: reset with queued AR/AW, partial W, and stalled R ----");
        // Read 7: give slave 2 the AR address, but stall its R response.
        send_ar(4'd7, 32'h90000000, 4'd0);
        accept_ar(2);
        check("First read is outstanding", dut.trk_empty === 1'b0);

        // Write 3: slave 1 accepts AW for a three-beat burst.
        send_aw(4'd3, 32'h50000000, 4'd2);
        accept_aw(1);
        check("Three W beats pending", dut.u_write_path.beats_left === 5'd3);

        // Buffer another read and write request while the relevant slaves stall.
        send_ar(4'd8, 32'hD0000000, 4'd0);
        send_aw(4'd4, 32'h10000000, 4'd0);
        check("Second AR still in FIFO", dut.ar_count === 3'd1);
        check("Second AW queued behind active write", dut.u_write_path.aw_count === 3'd2);

        // Accept only the first of the three W beats.
        send_w(4'd3, 32'hABCD0001, 1'b0, 1);
        check("Partial burst has two beats remaining", dut.u_write_path.beats_left === 5'd2);
        check("AW remains granted during partial burst", dut.u_write_path.aw_granted === 1'b1);

        // Stall slave 2's R response at the master so r_hold is exercised.
        @(negedge clk);
        s_rvalid[2] = 1'b1;
        s_rid[2*IW +: IW] = 4'd7;
        s_rdata[2*DW +: DW] = 32'h12345678;
        s_rresp[2*2 +: 2] = 2'b00;
        s_rlast[2] = 1'b1;
        m_rready = 1'b0;
        #1;
        check("R response presented but not accepted", m_rvalid === 1'b1 && m_rready === 1'b0);
        @(posedge clk);
        #1;
        check("R selection held under backpressure", dut.r_hold === 1'b1);
        check("Read tracker remains busy", dut.trk_empty === 1'b0);
        check("Write tracker remains busy", dut.u_write_path.aw_trk_empty === 1'b0);

        apply_midflight_reset();

        phase = 2;
        $display("---- Test 2: new transactions work after first reset; then stall R and B ----");
        // Reuse the same IDs after reset, proving old transactions are gone.
        send_ar(4'd7, 32'h50000000, 4'd0);
        accept_ar(1);
        send_aw(4'd3, 32'h90000000, 4'd0);
        accept_aw(2);
        send_w(4'd3, 32'h5555AAAA, 1'b1, 2);
        check("Completed W leaves tracker busy until B", dut.u_write_path.aw_trk_empty === 1'b0);
        check("AW FIFO empty after last W beat", dut.u_write_path.aw_count === 3'd0);

        // R and B responses are presented, but master is stalled on both.
        @(negedge clk);
        s_rvalid[1] = 1'b1;
        s_rid[IW +: IW] = 4'd7;
        s_rdata[DW +: DW] = 32'hCAFEBABE;
        s_rresp[2 +: 2] = 2'b00;
        s_rlast[1] = 1'b1;
        s_bvalid[2] = 1'b1;
        s_bid[2*IW +: IW] = 4'd3;
        s_bresp[2*2 +: 2] = 2'b00;
        m_rready = 1'b0;
        m_bready = 1'b0;
        #1;
        check("R and B both valid toward stalled master", m_rvalid === 1'b1 && m_bvalid === 1'b1);
        @(posedge clk);
        #1;
        check("R arbitration hold set", dut.r_hold === 1'b1);
        check("B arbitration hold set", dut.u_write_path.b_hold === 1'b1);
        check("Both trackers outstanding before reset", dut.trk_empty === 1'b0 && dut.u_write_path.aw_trk_empty === 1'b0);

        apply_midflight_reset();

        phase = 3;
        $display("---- Test 3: fresh read and write complete normally after second reset ----");
        send_ar(4'd7, 32'h10000000, 4'd0);
        accept_ar(0);
        send_aw(4'd3, 32'hD0000000, 4'd0);
        accept_aw(3);
        send_w(4'd3, 32'hFACEB00C, 1'b1, 3);
        complete_read(0, 4'd7, 32'hCAFE1234);
        complete_write_response(3, 4'd3);
        check("All AR and AW queues drained", dut.ar_count === 3'd0 && dut.u_write_path.aw_count === 3'd0);
        check("Both trackers empty after recovery", dut.trk_empty === 1'b1 && dut.u_write_path.aw_trk_empty === 1'b1);

        $display("====================================================");
        $display("RESET OUTSTANDING TESTS: %0d PASS, %0d FAIL", checks-fails, fails);
        if (fails == 0)
            $display("ALL RESET OUTSTANDING TESTS PASSED");
        else
            $display("RESET OUTSTANDING TESTS FAILED");
        $finish;
    end

    // Simulation-time timeout avoids an infinite wait in task handshakes.
    initial begin
        #4000;
        $display("FAIL: TIMEOUT waiting for reset-outstanding test completion");
        $finish;
    end
endmodule
