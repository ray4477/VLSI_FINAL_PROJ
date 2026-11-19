`timescale 1ns / 1ps
// Directed long-burst and backpressure test for the integrated AXI3 working copy.
// Eight-beat and 16-beat concurrent read/write bursts, scoreboard checks,
// stalls, last-beat timing, AW FIFO lifetime, and response retirement.
module tb_long_bursts;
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

    // -------- Self-checking scoreboard / test setup --------
    integer checks = 0;
    integer fails = 0;
    integer phase = 0;
    integer w_accepted = 0;
    integer r_accepted = 0;
    integer w_stall_cycles = 0;
    integer r_stall_cycles = 0;
    integer both_channels_valid = 0;
    integer both_handshake = 0;
    integer w_expected_beats = 0;
    integer r_expected_beats = 0;
    integer w_dest = 0;
    integer r_dest = 0;
    reg [IW-1:0] w_expected_id = 0;
    reg [IW-1:0] r_expected_id = 0;
    reg [DW-1:0] w_base = 0;
    reg [DW-1:0] r_base = 0;

    reg w_was_stalled = 0;
    reg r_was_stalled = 0;
    reg [DW-1:0] prev_wdata, prev_rdata;
    reg [IW-1:0] prev_wid, prev_rid;
    reg [SW-1:0] prev_wstrb;
    reg [1:0] prev_rresp;
    reg prev_wlast, prev_rlast;

    task check;
        input [8*120-1:0] label;
        input condition;
        begin
            checks = checks + 1;
            if (condition !== 1'b1) begin
                fails = fails + 1;
                $display("FAIL %0t phase=%0d: %0s", $time, phase, label);
            end
        end
    endtask

    // Observe all accepted beats, including ones the driver is not
    // explicitly waiting for. Any unexpected duplicate fails the scoreboard.
    always @(posedge clk) begin
        if (!rst_n) begin
            w_was_stalled = 0;
            r_was_stalled = 0;
        end else if (phase != 0) begin
            if (m_wvalid && m_rvalid)
                both_channels_valid = both_channels_valid + 1;
            if (m_wvalid && m_wready && m_rvalid && m_rready)
                both_handshake = both_handshake + 1;

            // Sender is required to hold W beat fields while VALID and !READY.
            if (w_was_stalled) begin
                check("Master keeps WVALID while stalled", m_wvalid === 1'b1);
                check("Master WDATA stable while stalled", m_wdata === prev_wdata);
                check("Master WID stable while stalled", m_wid === prev_wid);
                check("Master WSTRB stable while stalled", m_wstrb === prev_wstrb);
                check("Master WLAST stable while stalled", m_wlast === prev_wlast);
            end
            w_was_stalled = m_wvalid && !m_wready;
            if (w_was_stalled) begin
                w_stall_cycles = w_stall_cycles + 1;
                prev_wdata = m_wdata; prev_wid = m_wid;
                prev_wstrb = m_wstrb; prev_wlast = m_wlast;
                check("Write cannot advance when WREADY low", s_wready[w_dest] === 1'b0);
            end

            // Receiver must see stable R response during backpressure.
            if (r_was_stalled) begin
                check("Master-facing RVALID held while stalled", m_rvalid === 1'b1);
                check("Master-facing RDATA stable", m_rdata === prev_rdata);
                check("Master-facing RID stable", m_rid === prev_rid);
                check("Master-facing RRESP stable", m_rresp === prev_rresp);
                check("Master-facing RLAST stable", m_rlast === prev_rlast);
            end
            r_was_stalled = m_rvalid && !m_rready;
            if (r_was_stalled) begin
                r_stall_cycles = r_stall_cycles + 1;
                prev_rdata = m_rdata; prev_rid = m_rid;
                prev_rresp = m_rresp; prev_rlast = m_rlast;
                check("All slave RREADY remain low under stall", s_rready === {NS{1'b0}});
            end

            if (|(s_wvalid & s_wready))
                check("Slave-side W handshake agrees with master side", m_wvalid && m_wready);
            if (|(s_rvalid & s_rready))
                check("Slave-side R handshake agrees with master side", m_rvalid && m_rready);

            if (m_wvalid && m_wready) begin
                check("W transfer does not exceed expected burst", w_accepted < w_expected_beats);
                check("WVALID routed only to selected slave", s_wvalid === (4'b0001 << w_dest));
                check("Selected slave WREADY asserted", s_wready[w_dest] === 1'b1);
                check("WID matches active AWID", s_wid[w_dest*IW +: IW] === w_expected_id);
                check("WDATA matches expected beat", s_wdata[w_dest*DW +: DW] === (w_base + w_accepted));
                check("WSTRB correctly forwarded", s_wstrb[w_dest*SW +: SW] ===
                      ((w_accepted % 2 == 0) ? 4'hF : 4'h5));
                check("WLAST only on final W beat", s_wlast[w_dest] === (w_accepted == w_expected_beats-1));
                check("AW FIFO head remains active through W beat", dut.u_write_path.aw_head_valid === 1'b1);
                check("Beat counter before accepted beat is correct", dut.u_write_path.beats_left === (w_expected_beats-w_accepted));
                w_accepted = w_accepted + 1;
            end

            if (m_rvalid && m_rready) begin
                check("R transfer does not exceed expected burst", r_accepted < r_expected_beats);
                check("RREADY only to selected responding slave", s_rready === (4'b0001 << r_dest));
                check("RID matches read request", m_rid === r_expected_id);
                check("RDATA matches expected beat", m_rdata === (r_base + r_accepted));
                check("RRESP is OKAY", m_rresp === 2'b00);
                check("RLAST only on final R beat", m_rlast === (r_accepted == r_expected_beats-1));
                r_accepted = r_accepted + 1;
            end
        end
    end

    task set_case;
        input integer test_number;
        input integer nbeats;
        input [IW-1:0] write_id;
        input integer write_slave;
        input [DW-1:0] write_base;
        input [IW-1:0] read_id;
        input integer read_slave;
        input [DW-1:0] read_base;
        begin
            phase = test_number;
            w_expected_beats = nbeats; r_expected_beats = nbeats;
            w_expected_id = write_id; r_expected_id = read_id;
            w_dest = write_slave; r_dest = read_slave;
            w_base = write_base; r_base = read_base;
            w_accepted = 0; r_accepted = 0;
            w_stall_cycles = 0; r_stall_cycles = 0;
            both_channels_valid = 0; both_handshake = 0;
            w_was_stalled = 0; r_was_stalled = 0;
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
            check("AW accepted at master interface", m_awready === 1'b1);
            @(posedge clk); #1;
            m_awvalid = 1'b0;
            check("AW FIFO now contains one pending burst", dut.u_write_path.aw_count === 3'd1);
            check("Write tracker has one outstanding transaction", dut.u_write_path.aw_trk_empty === 1'b0);
        end
    endtask

    task send_ar;
        input [IW-1:0] id;
        input [AW-1:0] addr;
        input [3:0] len;
        begin
            @(negedge clk);
            m_arid = id;
            m_araddr = addr;
            m_arlen = len;
            m_arvalid = 1'b1;
            #1;
            check("AR accepted at master interface", m_arready === 1'b1);
            @(posedge clk); #1;
            m_arvalid = 1'b0;
            check("AR FIFO now contains one pending burst", dut.ar_count === 3'd1);
            check("Read tracker has one outstanding transaction", dut.trk_empty === 1'b0);
        end
    endtask

    task grant_aw;
        input integer slave_num;
        input [IW-1:0] id;
        input [3:0] len;
        begin
            @(negedge clk);
            s_awready = (4'b0001 << slave_num);
            #1;
            check("AWVALID targets intended slave", s_awvalid === (4'b0001 << slave_num));
            check("Slave AWID correct", s_awid[slave_num*IW +: IW] === id);
            check("Slave AWLEN correct", s_awlen[slave_num*4 +: 4] === len);
            @(posedge clk); #1;
            s_awready = 0;
            check("aw_granted set after slave AW handshake", dut.u_write_path.aw_granted === 1'b1);
            check("AW FIFO retained while awaiting write data", dut.u_write_path.aw_count === 3'd1);
            check("Initial beats_left equals AWLEN+1", dut.u_write_path.beats_left === (len+1));
        end
    endtask

    task grant_ar;
        input integer slave_num;
        input [IW-1:0] id;
        input [3:0] len;
        begin
            @(negedge clk);
            s_arready = (4'b0001 << slave_num);
            #1;
            check("ARVALID targets intended slave", s_arvalid === (4'b0001 << slave_num));
            check("Slave ARID correct", s_arid[slave_num*IW +: IW] === id);
            check("Slave ARLEN correct", s_arlen[slave_num*4 +: 4] === len);
            @(posedge clk); #1;
            s_arready = 0;
            check("AR FIFO popped on slave AR handshake", dut.ar_count === 3'd0);
            check("Read tracker remains outstanding after AR pop", dut.trk_empty === 1'b0);
        end
    endtask

    // Drive all nbeats W beats in order, with deterministic per-beat
    // backpressure. The master holds its fields until a valid handshake.
    task drive_w;
        input integer nbeats;
        input [IW-1:0] id;
        input integer slave_num;
        input [DW-1:0] payload_base;
        integer idx, wait_count, k;
        begin
            for (idx = 0; idx < nbeats; idx = idx + 1) begin
                @(negedge clk);
                m_wid = id; m_wdata = payload_base + idx;
                m_wstrb = ((idx % 2) == 0) ? 4'hF : 4'h5;
                m_wlast = (idx == nbeats-1);
                m_wvalid = 1'b1;
                s_wready = 0;
                // Vary the number of stalled cycles for different beats.
                wait_count = (idx % 3 == 0) ? 2 : ((idx % 3 == 1) ? 1 : 0);
                for (k = 0; k < wait_count; k = k + 1) begin
                    #1;
                    check("Master WREADY low during deliberate stall", m_wready === 1'b0);
                    @(posedge clk); #1;
                    check("W beat counter unchanged during stall", dut.u_write_path.beats_left === (nbeats-idx));
                    if (k < wait_count-1)
                        @(negedge clk);
                end
                @(negedge clk);
                s_wready = (4'b0001 << slave_num);
                #1;
                check("Master WREADY high when selected slave ready", m_wready === 1'b1);
                check("Selected slave sees valid W beat", s_wvalid === (4'b0001 << slave_num));
                @(posedge clk); #1;
                check("beats_left decrements only after accepted W beat", dut.u_write_path.beats_left ===
                      ((idx == nbeats-1) ? 0 : (nbeats-idx-1)));
                check("AW FIFO stays until final accepted W beat", dut.u_write_path.aw_count ===
                      ((idx == nbeats-1) ? 3'd0 : 3'd1));
            end
            @(negedge clk);
            m_wvalid = 1'b0; m_wlast = 1'b0; s_wready = 0;
        end
    endtask

    // Model a slave that sends nbeats R data; data and metadata remain
    // unchanged for any number of clock cycles while master RREADY=0.
    task drive_r;
        input integer nbeats;
        input [IW-1:0] id;
        input integer slave_num;
        input [DW-1:0] payload_base;
        integer idx, wait_count, k;
        begin
            for (idx = 0; idx < nbeats; idx = idx + 1) begin
                @(negedge clk);
                s_rid[slave_num*IW +: IW] = id;
                s_rdata[slave_num*DW +: DW] = payload_base + idx;
                s_rresp[slave_num*2 +: 2] = 2'b00;
                s_rlast[slave_num] = (idx == nbeats-1);
                s_rvalid[slave_num] = 1'b1;
                m_rready = 1'b0;
                wait_count = (idx % 4 == 0) ? 3 : ((idx % 4 == 1) ? 1 : 0);
                for (k = 0; k < wait_count; k = k + 1) begin
                    #1;
                    check("Master RVALID remains asserted during backpressure", m_rvalid === 1'b1);
                    check("No slave RREADY during backpressure", s_rready === 4'b0000);
                    @(posedge clk); #1;
                    check("R transaction outstanding before last beat", dut.trk_empty === 1'b0);
                    if (k < wait_count-1)
                        @(negedge clk);
                end
                @(negedge clk);
                m_rready = 1'b1;
                #1;
                check("Slave receives RREADY when master becomes ready", s_rready === (4'b0001 << slave_num));
                check("Read response reaches master", m_rvalid === 1'b1);
                @(posedge clk); #1;
                check("Read tracker retires only on final accepted RLAST", dut.trk_empty ===
                      ((idx == nbeats-1) ? 1'b1 : 1'b0));
            end
            @(negedge clk);
            s_rvalid = 0; s_rlast = 0; m_rready = 1'b0;
        end
    endtask

    task complete_b;
        input integer slave_num;
        input [IW-1:0] id;
        begin
            @(negedge clk);
            s_bid[slave_num*IW +: IW] = id;
            s_bresp[slave_num*2 +: 2] = 2'b00;
            s_bvalid[slave_num] = 1'b1;
            m_bready = 1'b0;
            repeat (2) begin
                @(posedge clk); #1;
                check("BVALID maintained under master backpressure", m_bvalid === 1'b1);
                check("BID maintained under backpressure", m_bid === id);
                check("Write tracker still outstanding while B stalled", dut.u_write_path.aw_trk_empty === 1'b0);
            end
            @(negedge clk); m_bready = 1'b1;
            #1;
            check("Selected slave receives BREADY", s_bready === (4'b0001 << slave_num));
            check("B response ID forwarded", m_bid === id);
            @(posedge clk); #1;
            s_bvalid = 0; m_bready = 0;
            check("Write tracker retires on accepted B", dut.u_write_path.aw_trk_empty === 1'b1);
        end
    endtask

    // Timeout is an ordinary time delay, so it fires even if a testbench
    // handshake unexpectedly never arrives (unless sim time itself stops).
    initial begin
        #10000;
        $display("TIMEOUT: longer-burst test did not complete");
        $finish;
    end

    initial begin
        $dumpfile("long_bursts.vcd");
        $dumpvars(0, tb_long_bursts);
        repeat (3) @(posedge clk);
        @(negedge clk); rst_n = 1'b1;
        #1;
        check("Read tracker empty after reset", dut.trk_empty === 1'b1);
        check("Write tracker empty after reset", dut.u_write_path.aw_trk_empty === 1'b1);

        $display("---- Test 1: simultaneous 8-beat read/write bursts with stalls ----");
        set_case(1, 8, 4'd3, 2, 32'hA5000000, 4'd7, 1, 32'hB6000000);
        send_aw(4'd3, 32'h90000040, 4'd7);  // write to slave 2
        send_ar(4'd7, 32'h50000080, 4'd7);  // read from slave 1
        grant_aw(2, 4'd3, 4'd7);
        grant_ar(1, 4'd7, 4'd7);
        fork
            drive_w(8, 4'd3, 2, 32'hA5000000);
            drive_r(8, 4'd7, 1, 32'hB6000000);
        join
        #1;
        check("Exactly eight W beats accepted", w_accepted == 8);
        check("Exactly eight R beats accepted", r_accepted == 8);
        check("W backpressure exercised", w_stall_cycles > 0);
        check("R backpressure exercised", r_stall_cycles > 0);
        check("R and W data were valid simultaneously", both_channels_valid > 0);
        check("AW FIFO empty after final W beat", dut.u_write_path.aw_count === 3'd0);
        check("AW grant cleared after final W beat", dut.u_write_path.aw_granted === 1'b0);
        check("Write ID still outstanding until B response", dut.u_write_path.aw_trk_empty === 1'b0);
        check("Read ID retired after final R beat", dut.trk_empty === 1'b1);
        complete_b(2, 4'd3);

        $display("---- Test 2: maximum AXI3 16-beat read/write bursts ----");
        set_case(2, 16, 4'd9, 0, 32'hC7000000, 4'd10, 3, 32'hD8000000);
        send_aw(4'd9, 32'h100000C0, 4'd15); // slave 0
        send_ar(4'd10, 32'hD0000100, 4'd15); // slave 3
        grant_aw(0, 4'd9, 4'd15);
        grant_ar(3, 4'd10, 4'd15);
        fork
            drive_w(16, 4'd9, 0, 32'hC7000000);
            drive_r(16, 4'd10, 3, 32'hD8000000);
        join
        #1;
        check("Exactly sixteen W beats accepted", w_accepted == 16);
        check("Exactly sixteen R beats accepted", r_accepted == 16);
        check("Maximum burst saw W stalls", w_stall_cycles > 0);
        check("Maximum burst saw R stalls", r_stall_cycles > 0);
        check("AW FIFO emptied after 16th W beat", dut.u_write_path.aw_count === 3'd0);
        check("Read ID retired after 16th R beat", dut.trk_empty === 1'b1);
        check("Write ID still pending after 16th W beat", dut.u_write_path.aw_trk_empty === 1'b0);
        complete_b(0, 4'd9);

        check("Final AW FIFO empty", dut.u_write_path.aw_count === 3'd0);
        check("Final AR FIFO empty", dut.ar_count === 3'd0);
        check("Final write tracker empty", dut.u_write_path.aw_trk_empty === 1'b1);
        check("Final read tracker empty", dut.trk_empty === 1'b1);
        $display("====================================================");
        $display("LONG BURST TESTS: %0d PASS, %0d FAIL", checks-fails, fails);
        if (fails == 0) $display("ALL LONG BURST TESTS PASSED");
        else $display("LONG BURST TESTS FAILED");
        $finish;
    end
endmodule
