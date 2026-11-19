`timescale 1ns / 1ps
//=============================================================================
// tb_ar_r_smoke.v
// End-to-end smoke test for the AXI interconnect AR+R path with tracker.
//
//   Phase 1: AR (ID 7) -> slave 1. Verify routing, tracker push.
//   Phase 2: AR (ID 5) -> slave 2 while ID 7 still outstanding.
//   Phase 3: both slaves drive R beats SIMULTANEOUSLY. Verify fixed-priority
//            mux (slave 1 first, slave 2 second), data/ID/RLAST on master
//            port, and tracker table fully cleared after both pops.
//
// Handshake discipline: a beat driven at a negedge is accepted at the next
// posedge; the driver drops its valid only on the FOLLOWING negedge so the
// DUT always samples the pre-edge value (no same-edge drive race).
//=============================================================================
module tb_ar_r_smoke;

    localparam AW = 32;
    localparam DW = 32;
    localparam IW = 4;
    localparam NM = 1;
    localparam NS = 4;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    // master AR
    reg  [IW-1:0] m_arid;
    reg  [AW-1:0] m_araddr;
    reg  [3:0]    m_arlen;
    reg  [2:0]    m_arsize;
    reg  [1:0]    m_arburst;
    reg           m_arvalid = 1'b0;
    wire          m_arready;

    // master R
    wire [DW-1:0] m_rdata;
    wire [1:0]    m_rresp;
    wire          m_rlast;
    wire [IW-1:0] m_rid;
    wire          m_rvalid;
    reg           m_rready = 1'b0;

    // slave AR
    wire [NS-1:0]     s_arvalid;
    reg  [NS-1:0]     s_arready = {NS{1'b0}};
    wire [NS*AW-1:0]  s_araddr;
    wire [NS*IW-1:0]  s_arid;

    // slave R
    reg  [NS-1:0]    s_rvalid = {NS{1'b0}};
    wire [NS-1:0]    s_rready;
    reg  [NS*DW-1:0] s_rdata = {NS*DW{1'b0}};
    reg  [2*NS-1:0]  s_rresp = {2*NS{1'b0}};
    reg  [NS-1:0]    s_rlast = {NS{1'b0}};
    reg  [NS*IW-1:0] s_rid   = {NS*IW{1'b0}};

    integer pass, fail;

    axi_interconnect #(.AXI_ADDR_WIDTH(AW), .AXI_DATA_WIDTH(DW), .AXI_ID_WIDTH(IW),
                       .NM(NM), .NS(NS))
    dut (
        .AXI_ACLK(clk),
        .AXI_ARESETn(rst_n),
        // AR in
        .M_AXI_ARID(m_arid),
        .M_AXI_ARADDR(m_araddr),
        .M_AXI_ARLEN(m_arlen),
        .M_AXI_ARSIZE(m_arsize),
        .M_AXI_ARBURST(m_arburst),
        .M_AXI_ARVALID(m_arvalid),
        .M_AXI_ARREADY(m_arready),
        // R out
        .M_AXI_RDATA(m_rdata),
        .M_AXI_RRESP(m_rresp),
        .M_AXI_RLAST(m_rlast),
        .M_AXI_RID(m_rid),
        .M_AXI_RVALID(m_rvalid),
        .M_AXI_RREADY(m_rready),
        // slave AR
        .S_AXI_ARVALID(s_arvalid),
        .S_AXI_ARREADY(s_arready),
        .S_AXI_ARADDR(s_araddr),
        .S_AXI_ARID(s_arid),
        // slave R
        .S_AXI_RDATA(s_rdata),
        .S_AXI_RRESP(s_rresp),
        .S_AXI_RLAST(s_rlast),
        .S_AXI_RID(s_rid),
        .S_AXI_RVALID(s_rvalid),
        .S_AXI_RREADY(s_rready)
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
        m_arid = 0; m_araddr = 0; m_arlen = 0; m_arsize = 0; m_arburst = 0;

        repeat (3) @(posedge clk);
        neg_sync;
        rst_n = 1'b1;
        pos_sync; neg_sync;
        check("tracker empty after reset", dut.trk_empty === 1'b1);

        // ---- Phase 1: AR1 -> slave 1, ID 7 ----
        m_arid = 4'b0111;
        m_araddr = 32'h5000_0000;
        m_arlen = 4'd0; m_arsize = 3'b010; m_arburst = 2'b01;
        m_arvalid = 1'b1;
        m_rready = 1'b1;   // master always accepts R

        #1;
        if (m_arready !== 1'b1) begin
            wait (m_arready === 1'b1);
            #1;
        end
        pos_sync;            // AR1 fire edge
        neg_sync;
        m_arvalid = 1'b0;    // drop valid AFTER the edge (no same-edge race)
        check("trk not empty after AR1 push", dut.trk_empty === 1'b0);
        check("S_ARVALID only slave1", s_arvalid === 4'b0010);
        check("S_ARADDR[1] == 0x5000_0000", s_araddr[1*AW +: AW] === 32'h5000_0000);
        check("S_ARID[1] == 7", s_arid[1*IW +: IW] === 4'b0111);

        pos_sync; pos_sync; neg_sync;
        s_arready[1] = 1'b1;
        pos_sync;            // AR1 pop edge (slave samples the beat here)
        neg_sync;
        check("S_ARVALID dropped after pop", s_arvalid === 4'b0000);
        check("fifo empty (count==0)", dut.ar_count === 3'd0);

        // ---- Phase 2: AR2 -> slave 2, ID 5 (AR1 still outstanding) ----
        m_arid = 4'b0101;
        m_araddr = 32'h9000_0000;
        m_arvalid = 1'b1;
        pos_sync;            // AR2 fire edge
        neg_sync;
        m_arvalid = 1'b0;    // drop valid AFTER the edge
        check("S_ARVALID only slave2", s_arvalid === 4'b0100);
        check("S_ARADDR[2] == 0x9000_0000", s_araddr[2*AW +: AW] === 32'h9000_0000);
        check("S_ARID[2] == 5", s_arid[2*IW +: IW] === 4'b0101);
        check("trk still not empty", dut.trk_empty === 1'b0);
        pos_sync; pos_sync; neg_sync;
        s_arready[2] = 1'b1;
        pos_sync;            // AR2 pop edge
        neg_sync;
        check("S_ARVALID dropped after pop2", s_arvalid === 4'b0000);
        check("fifo empty (count==0)", dut.ar_count === 3'd0);

        // ---- Phase 3: both slaves drive R beats simultaneously ----
        s_rdata[1*DW +: DW] = 32'hDEAD_BEEF;
        s_rresp[1*2 +: 2]   = 2'b00;
        s_rlast[1]          = 1'b1;
        s_rid[1*IW +: IW]   = 4'b0111;
        s_rdata[2*DW +: DW] = 32'h1234_5678;
        s_rresp[2*2 +: 2]   = 2'b00;
        s_rlast[2]          = 1'b1;
        s_rid[2*IW +: IW]   = 4'b0101;
        pos_sync; pos_sync; pos_sync; neg_sync;
        s_rvalid[1] = 1'b1;
        s_rvalid[2] = 1'b1;
        #1;
        check("M_RVALID high", m_rvalid === 1'b1);
        check("priority: slave1 first", s_rready === 4'b0010);
        check("M_RDATA = slave1 data", m_rdata === 32'hDEAD_BEEF);
        check("M_RID = 7", m_rid === 4'b0111);
        check("M_RLAST = 1", m_rlast === 1'b1);

        pos_sync;            // beat 1 accepted (tracker pop ID7)
        neg_sync;
        s_rvalid[1] = 1'b0;  // compliant slave: drop RVALID after the edge
        #1;
        check("priority: slave2 next", s_rready === 4'b0100);
        check("M_RDATA = slave2 data", m_rdata === 32'h1234_5678);
        check("M_RID = 5", m_rid === 4'b0101);
        pos_sync;            // beat 2 accepted next edge (tracker pop ID5)
        neg_sync;
        s_rvalid[2] = 1'b0;  // compliant slave: drop RVALID after the edge
        neg_sync;
        check("tracker empty after both pops", dut.trk_empty === 1'b1);
        check("no slave RREADY stuck", s_rready === 4'b0000);

        $display("==== tb_ar_r_smoke: %0d PASS, %0d FAIL ====", pass, fail);
        if (fail == 0) $display("ALL PASS");
        $finish;
    end

    // tracker input trace
    initial begin
        repeat (4) @(posedge clk);
        forever begin
            @(posedge clk);
            #1;
            if ($time >= 80 && $time <= 190)
                $display("TRK t=%0d ipush=%b ipop=%b ipopid=%0d cnt5=%d cnt7=%d oempty=%b mfire=%b rlast_f=%b",
                         $time, dut.mr_tracker.i_push, dut.mr_tracker.i_pop,
                         dut.mr_tracker.i_pop_id, dut.mr_tracker.cnt[5],
                         dut.mr_tracker.cnt[7], dut.trk_empty, dut.m_ar_fire,
                         dut.r_m_last);
        end
    end

    integer wd;
    initial begin
        wd = 0;
        forever begin
            @(posedge clk);
            wd = wd + 1;
            if (wd > 500) begin
                $display("TIMEOUT: test hung");
                $display("==== tb_ar_r_smoke: %0d PASS, %0d FAIL (TIMEOUT) ====", pass, fail);
                $finish;
            end
        end
    end

endmodule
