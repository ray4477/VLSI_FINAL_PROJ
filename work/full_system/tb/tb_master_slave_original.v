`timescale 1ns / 1ps
//=============================================================================
// tb_master_slave.v
// Point-to-point test: axi3_master wired directly to axi3_slave (no
// interconnect). Checks every burst type the pair supports against a
// reference memory model in the testbench.
//
//   Directed tests:
//     1. single-beat write + read
//     2. 4-beat INCR burst
//     3. 16-beat INCR burst (max AXI3 length)
//     4. 4-beat WRAP burst starting mid-line (checks the wrap point)
//     5. 4-beat FIXED burst (only the last beat should remain)
//     6. partial write strobes
//     7. narrow (byte-size) INCR burst filling one word lane by lane
//     8. a write and a read running at the same time
//   Random test:
//     9. NUM_RANDOM random INCR/WRAP/FIXED transactions with random strobes
//
//   Random READY/VALID stalls are injected on all five channels between the
//   master and slave (STALLS=1), and a protocol checker on every channel
//   verifies VALID stays high and the payload stays stable until the
//   handshake.
//
// Run (VCS):  vcs -full64 -f cmd_fl_master_slave -o simv_ms && ./simv_ms
//   +nostall   disable stall injection
//   compile with +define+DUMP to write tb_master_slave.vcd
//=============================================================================
module tb_master_slave;

    localparam AW = 32;
    localparam DW = 32;
    localparam IW = 4;
    localparam SW = DW / 8;
    localparam MEM_ADDR_W = 10;              // 1024 words = 4 KB
    localparam NUM_RANDOM = 200;

    localparam [1:0] FIXED = 2'b00;
    localparam [1:0] INCR  = 2'b01;
    localparam [1:0] WRAP  = 2'b10;

    reg clk   = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    // ------------------------------------------------------------------
    // User-side signals of the master
    // ------------------------------------------------------------------
    reg           write_start = 1'b0;
    reg  [AW-1:0] write_addr  = 0;
    reg  [3:0]    write_len   = 0;
    reg  [2:0]    write_size  = 0;
    reg  [1:0]    write_burst = 0;
    reg  [IW-1:0] write_id    = 0;
    wire [DW-1:0] write_data_in;
    wire [SW-1:0] write_strb_in;
    wire          write_beat_accepted;
    wire          write_busy;
    wire          write_done;
    wire [1:0]    write_resp;

    reg           read_start = 1'b0;
    reg  [AW-1:0] read_addr  = 0;
    reg  [3:0]    read_len   = 0;
    reg  [2:0]    read_size  = 0;
    reg  [1:0]    read_burst = 0;
    reg  [IW-1:0] read_id    = 0;
    wire [DW-1:0] read_data_out;
    wire          read_data_valid;
    wire          read_last;
    wire          read_busy;
    wire          read_done;
    wire [1:0]    read_resp;

    // ------------------------------------------------------------------
    // AXI signals: m_* = master side, s_* = slave side. The two sides are
    // joined through stall gates so we can inject backpressure.
    // ------------------------------------------------------------------
    wire [IW-1:0] awid;   wire [AW-1:0] awaddr; wire [3:0] awlen;
    wire [2:0]    awsize; wire [1:0]    awburst; wire awlock;
    wire [3:0]    awcache; wire [2:0]   awprot;
    wire          m_awvalid, s_awready;

    wire [IW-1:0] wid; wire [DW-1:0] wdata; wire [SW-1:0] wstrb; wire wlast;
    wire          m_wvalid, s_wready;

    wire [IW-1:0] bid; wire [1:0] bresp;
    wire          s_bvalid, m_bready;

    wire [IW-1:0] arid;   wire [AW-1:0] araddr; wire [3:0] arlen;
    wire [2:0]    arsize; wire [1:0]    arburst; wire arlock;
    wire [3:0]    arcache; wire [2:0]   arprot;
    wire          m_arvalid, s_arready;

    wire [IW-1:0] rid; wire [DW-1:0] rdata; wire [1:0] rresp; wire rlast;
    wire          s_rvalid, m_rready;

    // Stall gates (1 = block this channel this cycle)
    reg st_aw = 0, st_w = 0, st_b = 0, st_ar = 0, st_r = 0;
    reg stalls_en = 1'b1;

    wire g_awvalid = m_awvalid & ~st_aw;  wire g_awready = s_awready & ~st_aw;
    wire g_wvalid  = m_wvalid  & ~st_w;   wire g_wready  = s_wready  & ~st_w;
    wire g_bvalid  = s_bvalid  & ~st_b;   wire g_bready  = m_bready  & ~st_b;
    wire g_arvalid = m_arvalid & ~st_ar;  wire g_arready = s_arready & ~st_ar;
    wire g_rvalid  = s_rvalid  & ~st_r;   wire g_rready  = m_rready  & ~st_r;

    // New random stalls every negedge (~25% per channel)
    always @(negedge clk) begin
        if (stalls_en) begin
            st_aw <= ($random & 3) == 0;
            st_w  <= ($random & 3) == 0;
            st_b  <= ($random & 3) == 0;
            st_ar <= ($random & 3) == 0;
            st_r  <= ($random & 3) == 0;
        end else begin
            {st_aw, st_w, st_b, st_ar, st_r} <= 5'b0;
        end
    end

    // ------------------------------------------------------------------
    // DUTs
    // ------------------------------------------------------------------
    axi3_master #(.AXI_ADDR_WIDTH(AW), .AXI_DATA_WIDTH(DW), .AXI_ID_WIDTH(IW)) u_master (
        .AXI_ACLK(clk), .AXI_ARESETn(rst_n),
        .write_start(write_start), .write_addr(write_addr), .write_len(write_len),
        .write_size(write_size), .write_burst(write_burst), .write_id(write_id),
        .write_data_in(write_data_in), .write_strb_in(write_strb_in),
        .write_beat_accepted(write_beat_accepted), .write_busy(write_busy),
        .write_done(write_done), .write_resp(write_resp),
        .read_start(read_start), .read_addr(read_addr), .read_len(read_len),
        .read_size(read_size), .read_burst(read_burst), .read_id(read_id),
        .read_data_out(read_data_out), .read_data_valid(read_data_valid),
        .read_last(read_last), .read_busy(read_busy), .read_done(read_done),
        .read_resp(read_resp),
        .AWID(awid), .AWADDR(awaddr), .AWLEN(awlen), .AWSIZE(awsize), .AWBURST(awburst),
        .AWLOCK(awlock), .AWCACHE(awcache), .AWPROT(awprot),
        .AWVALID(m_awvalid), .AWREADY(g_awready),
        .WID(wid), .WDATA(wdata), .WSTRB(wstrb), .WLAST(wlast),
        .WVALID(m_wvalid), .WREADY(g_wready),
        .BID(bid), .BRESP(bresp), .BVALID(g_bvalid), .BREADY(m_bready),
        .ARID(arid), .ARADDR(araddr), .ARLEN(arlen), .ARSIZE(arsize), .ARBURST(arburst),
        .ARLOCK(arlock), .ARCACHE(arcache), .ARPROT(arprot),
        .ARVALID(m_arvalid), .ARREADY(g_arready),
        .RID(rid), .RDATA(rdata), .RRESP(rresp), .RLAST(rlast),
        .RVALID(g_rvalid), .RREADY(m_rready)
    );

    axi3_slave #(.AXI_ADDR_WIDTH(AW), .AXI_DATA_WIDTH(DW), .AXI_ID_WIDTH(IW),
                 .MEM_ADDR_W(MEM_ADDR_W)) u_slave (
        .AXI_ACLK(clk), .AXI_ARESETn(rst_n),
        .S_AXI_AWID(awid), .S_AXI_AWADDR(awaddr), .S_AXI_AWLEN(awlen),
        .S_AXI_AWSIZE(awsize), .S_AXI_AWBURST(awburst), .S_AXI_AWLOCK(awlock),
        .S_AXI_AWCACHE(awcache), .S_AXI_AWPROT(awprot),
        .S_AXI_AWVALID(g_awvalid), .S_AXI_AWREADY(s_awready),
        .S_AXI_WID(wid), .S_AXI_WDATA(wdata), .S_AXI_WSTRB(wstrb), .S_AXI_WLAST(wlast),
        .S_AXI_WVALID(g_wvalid), .S_AXI_WREADY(s_wready),
        .S_AXI_BID(bid), .S_AXI_BRESP(bresp), .S_AXI_BVALID(s_bvalid), .S_AXI_BREADY(g_bready),
        .S_AXI_ARID(arid), .S_AXI_ARADDR(araddr), .S_AXI_ARLEN(arlen),
        .S_AXI_ARSIZE(arsize), .S_AXI_ARBURST(arburst), .S_AXI_ARLOCK(arlock),
        .S_AXI_ARCACHE(arcache), .S_AXI_ARPROT(arprot),
        .S_AXI_ARVALID(g_arvalid), .S_AXI_ARREADY(s_arready),
        .S_AXI_RID(rid), .S_AXI_RDATA(rdata), .S_AXI_RRESP(rresp), .S_AXI_RLAST(rlast),
        .S_AXI_RVALID(s_rvalid), .S_AXI_RREADY(g_rready)
    );

    // ------------------------------------------------------------------
    // Protocol checkers: once VALID is high it must stay high, with a stable
    // payload, until the (gated) handshake completes.
    // ------------------------------------------------------------------
    axi_hs_check #(.W(IW+AW+4+3+2), .NAME("AW")) chk_aw (clk, rst_n, m_awvalid, g_awready,
        {awid, awaddr, awlen, awsize, awburst});
    axi_hs_check #(.W(IW+DW+SW+1),  .NAME("W"))  chk_w  (clk, rst_n, m_wvalid,  g_wready,
        {wid, wdata, wstrb, wlast});
    axi_hs_check #(.W(IW+2),        .NAME("B"))  chk_b  (clk, rst_n, s_bvalid,  g_bready,
        {bid, bresp});
    axi_hs_check #(.W(IW+AW+4+3+2), .NAME("AR")) chk_ar (clk, rst_n, m_arvalid, g_arready,
        {arid, araddr, arlen, arsize, arburst});
    axi_hs_check #(.W(IW+DW+2+1),   .NAME("R"))  chk_r  (clk, rst_n, s_rvalid,  g_rready,
        {rid, rdata, rresp, rlast});

    // ------------------------------------------------------------------
    // Scoreboard state
    // ------------------------------------------------------------------
    integer pass = 0, fail = 0;

    reg [DW-1:0] ref_mem [0:(1<<MEM_ADDR_W)-1];   // starts X, same as the slave

    reg [DW-1:0] wbuf [0:15];   // write beats for the current write
    reg [SW-1:0] sbuf [0:15];   // strobes for the current write
    reg [DW-1:0] rbuf [0:15];   // beats collected from the current read
    reg          rlbuf [0:15];  // read_last per collected beat
    integer      wbeat = 0;     // index of the beat the master is presenting
    integer      rbeat = 0;     // number of read beats collected

    // The master takes W data straight from these
    assign write_data_in = wbuf[wbeat[3:0]];
    assign write_strb_in = sbuf[wbeat[3:0]];

    always @(posedge clk) if (write_beat_accepted) wbeat <= wbeat + 1;

    always @(posedge clk) if (read_data_valid) begin
        rbuf[rbeat[3:0]]  <= read_data_out;
        rlbuf[rbeat[3:0]] <= read_last;
        rbeat             <= rbeat + 1;
    end

    // ID echo checks, sampled on the actual handshakes
    always @(posedge clk) if (rst_n) begin
        if (g_bvalid && m_bready && bid !== awid) begin
            fail = fail + 1;
            $display("FAIL t=%0t: BID %0d != AWID %0d", $time, bid, awid);
        end
        if (g_rvalid && m_rready && rid !== arid) begin
            fail = fail + 1;
            $display("FAIL t=%0t: RID %0d != ARID %0d", $time, rid, arid);
        end
    end

    // ------------------------------------------------------------------
    // Reference model: address of beat i, from the AXI3 spec
    // ------------------------------------------------------------------
    function [AW-1:0] beat_addr;
        input [AW-1:0] start;
        input [3:0]    len;
        input [2:0]    size;
        input [1:0]    burst;
        input integer  i;
        reg   [AW-1:0] nbytes, total, base;
        begin
            nbytes = 1 << size;
            total  = (len + 1) * nbytes;
            case (burst)
                FIXED: beat_addr = start;
                WRAP: begin
                    base      = start & ~(total - 1);
                    beat_addr = base + (((start - base) + i * nbytes) % total);
                end
                default:    // INCR: first beat may be unaligned, the rest are aligned
                    beat_addr = (i == 0) ? start : ((start & ~(nbytes - 1)) + i * nbytes);
            endcase
        end
    endfunction

    function [MEM_ADDR_W-1:0] widx;
        input [AW-1:0] a;
        begin
            widx = a[2 +: MEM_ADDR_W];
        end
    endfunction

    task check;
        input [8*64-1:0] name;
        input            cond;
        begin
            if (cond) pass = pass + 1;
            else begin
                fail = fail + 1;
                $display("FAIL t=%0t: %0s", $time, name);
            end
        end
    endtask

    // ------------------------------------------------------------------
    // do_write: send one burst using wbuf/sbuf, wait for B, update ref_mem
    // ------------------------------------------------------------------
    task do_write;
        input [AW-1:0] addr;
        input [3:0]    len;
        input [2:0]    size;
        input [1:0]    burst;
        input [IW-1:0] id;
        integer i, b;
        reg [AW-1:0] a;
        begin
            @(negedge clk);
            while (write_busy) @(negedge clk);
            wbeat       = 0;
            write_addr  = addr;
            write_len   = len;
            write_size  = size;
            write_burst = burst;
            write_id    = id;
            write_start = 1'b1;
            @(negedge clk);
            write_start = 1'b0;

            @(posedge clk);
            while (!write_done) @(posedge clk);
            @(negedge clk);

            check("write: BRESP == OKAY", write_resp === 2'b00);
            check("write: beat count == LEN+1", wbeat == len + 1);

            // Apply to the reference model, beat by beat
            for (i = 0; i <= len; i = i + 1) begin
                a = beat_addr(addr, len, size, burst, i);
                for (b = 0; b < SW; b = b + 1)
                    if (sbuf[i][b])
                        ref_mem[widx(a)][b*8 +: 8] = wbuf[i][b*8 +: 8];
            end
        end
    endtask

    // ------------------------------------------------------------------
    // do_read: read one burst into rbuf and compare against ref_mem
    // ------------------------------------------------------------------
    task do_read;
        input [AW-1:0] addr;
        input [3:0]    len;
        input [2:0]    size;
        input [1:0]    burst;
        input [IW-1:0] id;
        integer i, errs;
        reg [AW-1:0] a;
        begin
            @(negedge clk);
            while (read_busy) @(negedge clk);
            rbeat      = 0;
            read_addr  = addr;
            read_len   = len;
            read_size  = size;
            read_burst = burst;
            read_id    = id;
            read_start = 1'b1;
            @(negedge clk);
            read_start = 1'b0;

            @(posedge clk);
            while (!read_done) @(posedge clk);
            @(negedge clk);       // let the collector store the last beat

            check("read: beat count == LEN+1", rbeat == len + 1);
            check("read: RRESP == OKAY", read_resp === 2'b00);

            errs = 0;
            for (i = 0; i <= len; i = i + 1) begin
                a = beat_addr(addr, len, size, burst, i);
                if (rbuf[i] !== ref_mem[widx(a)]) begin
                    errs = errs + 1;
                    $display("       beat %0d @0x%08h: got %08h expected %08h",
                             i, a, rbuf[i], ref_mem[widx(a)]);
                end
                if (rlbuf[i] !== (i == len)) begin
                    errs = errs + 1;
                    $display("       beat %0d: read_last=%b (expected %b)", i, rlbuf[i], i == len);
                end
            end
            check("read: data matches reference", errs == 0);
        end
    endtask

    // Fill wbuf with random data and all-ones strobes
    task fill_random;
        integer i;
        begin
            for (i = 0; i < 16; i = i + 1) begin
                wbuf[i] = $random;
                sbuf[i] = {SW{1'b1}};
            end
        end
    endtask

    // ------------------------------------------------------------------
    // Test sequence
    // ------------------------------------------------------------------
    integer n, k, len_r, burst_r, fail_before;
    reg [AW-1:0] addr_r;

    initial begin
`ifdef DUMP
        $dumpfile("tb_master_slave.vcd");
        $dumpvars(0, tb_master_slave);
`endif
        if ($test$plusargs("nostall")) stalls_en = 1'b0;

        repeat (3) @(posedge clk);
        @(negedge clk) rst_n = 1'b1;
        repeat (2) @(posedge clk);

        // 1. single beat
        $display("[t=%0t] --- 1. single-beat write/read", $time);
        fail_before = fail;
        fill_random;
        do_write(32'h0000_0010, 4'd0, 3'd2, INCR, 4'd1);
        do_read (32'h0000_0010, 4'd0, 3'd2, INCR, 4'd2);
        $display("    %0s", (fail == fail_before) ? "ok" : "FAILED");

        // 2. 4-beat INCR
        $display("[t=%0t] --- 2. 4-beat INCR burst", $time);
        fail_before = fail;
        fill_random;
        do_write(32'h0000_0100, 4'd3, 3'd2, INCR, 4'd3);
        do_read (32'h0000_0100, 4'd3, 3'd2, INCR, 4'd4);
        $display("    %0s", (fail == fail_before) ? "ok" : "FAILED");

        // 3. 16-beat INCR
        $display("[t=%0t] --- 3. 16-beat INCR burst", $time);
        fail_before = fail;
        fill_random;
        do_write(32'h0000_0140, 4'd15, 3'd2, INCR, 4'd5);
        do_read (32'h0000_0140, 4'd15, 3'd2, INCR, 4'd6);
        $display("    %0s", (fail == fail_before) ? "ok" : "FAILED");

        // 4. WRAP starting mid-line: beats land at 0x208, 0x20C, 0x200, 0x204
        $display("[t=%0t] --- 4. 4-beat WRAP burst from 0x208", $time);
        fail_before = fail;
        fill_random;
        do_write(32'h0000_0208, 4'd3, 3'd2, WRAP, 4'd7);
        do_read (32'h0000_0200, 4'd3, 3'd2, INCR, 4'd7);   // read back linearly
        check("wrap: beat 2 landed at 0x200", rbuf[0] === wbuf[2]);
        check("wrap: beat 0 landed at 0x208", rbuf[2] === wbuf[0]);
        do_read (32'h0000_0208, 4'd3, 3'd2, WRAP, 4'd8);   // and as a WRAP read
        $display("    %0s", (fail == fail_before) ? "ok" : "FAILED");

        // 5. FIXED: all beats hit 0x300, last one wins
        $display("[t=%0t] --- 5. 4-beat FIXED burst", $time);
        fail_before = fail;
        fill_random;
        do_write(32'h0000_0300, 4'd3, 3'd2, FIXED, 4'd9);
        do_read (32'h0000_0300, 4'd0, 3'd2, INCR, 4'd9);
        check("fixed: last beat wins", rbuf[0] === wbuf[3]);
        $display("    %0s", (fail == fail_before) ? "ok" : "FAILED");

        // 6. Partial strobes
        $display("[t=%0t] --- 6. partial write strobes", $time);
        fail_before = fail;
        wbuf[0] = 32'hFFFF_FFFF; sbuf[0] = 4'b1111;
        do_write(32'h0000_0380, 4'd0, 3'd2, INCR, 4'd10);
        wbuf[0] = 32'hAABB_CCDD; sbuf[0] = 4'b0011;
        do_write(32'h0000_0380, 4'd0, 3'd2, INCR, 4'd10);
        wbuf[0] = 32'h1122_3344; sbuf[0] = 4'b1000;
        do_write(32'h0000_0380, 4'd0, 3'd2, INCR, 4'd10);
        do_read (32'h0000_0380, 4'd0, 3'd2, INCR, 4'd10);
        check("strobe: word == 0x11FFCCDD", rbuf[0] === 32'h11FF_CCDD);
        $display("    %0s", (fail == fail_before) ? "ok" : "FAILED");

        // 7. Narrow transfers: 4 byte-size beats fill one word lane by lane
        $display("[t=%0t] --- 7. narrow (1-byte) INCR burst", $time);
        fail_before = fail;
        wbuf[0] = 32'h0000_00A1; sbuf[0] = 4'b0001;
        wbuf[1] = 32'h0000_B200; sbuf[1] = 4'b0010;
        wbuf[2] = 32'h00C3_0000; sbuf[2] = 4'b0100;
        wbuf[3] = 32'hD400_0000; sbuf[3] = 4'b1000;
        do_write(32'h0000_0400, 4'd3, 3'd0, INCR, 4'd11);
        do_read (32'h0000_0400, 4'd0, 3'd2, INCR, 4'd11);
        check("narrow: word == 0xD4C3B2A1", rbuf[0] === 32'hD4C3_B2A1);
        $display("    %0s", (fail == fail_before) ? "ok" : "FAILED");

        // 8. Write and read at the same time (different addresses)
        $display("[t=%0t] --- 8. concurrent write + read", $time);
        fail_before = fail;
        fill_random;
        fork
            do_write(32'h0000_0500, 4'd7, 3'd2, INCR, 4'd12);
            do_read (32'h0000_0100, 4'd3, 3'd2, INCR, 4'd13);   // data from test 2
        join
        do_read (32'h0000_0500, 4'd7, 3'd2, INCR, 4'd14);
        $display("    %0s", (fail == fail_before) ? "ok" : "FAILED");

        // 9. Random transactions
        $display("[t=%0t] --- 9. %0d random transactions", $time, NUM_RANDOM);
        fail_before = fail;
        for (n = 0; n < NUM_RANDOM; n = n + 1) begin
            burst_r = $unsigned($random) % 3;
            if (burst_r == WRAP) begin
                k     = $unsigned($random) % 4;              // 2, 4, 8 or 16 beats
                len_r = (2 << k) - 1;
            end else begin
                len_r = $unsigned($random) % 16;
            end
            // word-aligned, kept inside the 4 KB memory so INCR never wraps the index
            addr_r = ($unsigned($random) % ((1 << (MEM_ADDR_W + 2)) - 64)) & ~32'h3;

            for (k = 0; k < 16; k = k + 1) begin
                wbuf[k] = $random;
                sbuf[k] = $random;                           // random strobes
            end

            do_write(addr_r, len_r[3:0], 3'd2, burst_r[1:0], n[IW-1:0]);
            do_read (addr_r, len_r[3:0], 3'd2, burst_r[1:0], n[IW-1:0] + 1'b1);
        end
        $display("    %0s", (fail == fail_before) ? "ok" : "FAILED");

        // ---- Summary ----
        repeat (5) @(posedge clk);
        fail = fail + chk_aw.errors + chk_w.errors + chk_b.errors
                    + chk_ar.errors + chk_r.errors;
        $display("==================================================");
        $display(" tb_master_slave: %0d checks passed, %0d failed (stalls %0s)",
                 pass, fail, stalls_en ? "on" : "off");
        $display(" %0s", (fail == 0) ? "ALL TESTS PASSED" : "*** TEST FAILED ***");
        $display("==================================================");
        $finish;
    end

    // Watchdog
    initial begin
        #2_000_000;
        $display("FAIL: timeout (a handshake is probably stuck)");
        $finish;
    end

endmodule

//=============================================================================
// axi_hs_check: VALID must stay asserted with a stable payload until READY.
//=============================================================================
module axi_hs_check #(
    parameter W    = 8,
    parameter NAME = "CH"
)(
    input wire         clk,
    input wire         rst_n,
    input wire         valid,
    input wire         ready,
    input wire [W-1:0] payload
);
    integer errors = 0;
    reg         prev_wait = 1'b0;   // valid && !ready last cycle
    reg [W-1:0] prev_payload;

    always @(posedge clk) begin
        if (!rst_n) begin
            prev_wait <= 1'b0;
        end else begin
            if (prev_wait && !valid) begin
                errors = errors + 1;
                $display("FAIL t=%0t: %0s VALID dropped before handshake", $time, NAME);
            end
            if (prev_wait && valid && payload !== prev_payload) begin
                errors = errors + 1;
                $display("FAIL t=%0t: %0s payload changed while waiting for READY", $time, NAME);
            end
            prev_wait    <= valid && !ready;
            prev_payload <= payload;
        end
    end
endmodule
