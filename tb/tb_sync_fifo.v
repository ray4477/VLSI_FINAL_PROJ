`timescale 1ns / 1ps
//=============================================================================
// tb_sync_fifo.v
//
// Self-checking testbench for sync_fifo (Verilog-2001, VCS +v2k).
//
// Coverage:
//   - reset state (empty, ready)
//   - fill to full, count tracking, wr_ready drops
//   - write attempt while full (must not fire / overwrite)
//   - FIFO ordering (first-in first-out)
//   - simultaneous write+read fire in the same cycle
//   - skid behaviour: accept DEPTH-1 beats while consumer is stalled
//   - back-to-back drain (rd_ready held high)
//   - boundary walk: continuous wr+rd traffic across full/empty edges
//=============================================================================

module tb_sync_fifo;

    // ------------------------------------------------------ configuration
    parameter WIDTH = 8;
    parameter PTR_W = 2;                    // DEPTH = 4
    localparam DEPTH = 1 << PTR_W;

    // ------------------------------------------------------ DUT interface
    reg                  i_clk      = 1'b0;
    reg                  i_reset    = 1'b1;
    reg                  i_wr_valid = 1'b0;
    reg  [WIDTH-1:0]     i_wr_data  = {WIDTH{1'b0}};
    reg                  i_rd_ready = 1'b0;
    wire                 o_wr_ready;
    wire                 o_rd_valid;
    wire [WIDTH-1:0]     o_rd_data;
    wire [PTR_W:0]       o_count;

    sync_fifo #(.WIDTH(WIDTH), .PTR_W(PTR_W))
    dut (
        .i_clk     (i_clk),
        .i_reset   (i_reset),
        .i_wr_valid(i_wr_valid),
        .i_wr_data (i_wr_data),
        .o_wr_ready(o_wr_ready),
        .o_rd_valid(o_rd_valid),
        .o_rd_data (o_rd_data),
        .i_rd_ready(i_rd_ready),
        .o_count   (o_count)
    );

    always #5 i_clk = ~i_clk;

    // ------------------------------------------------------ expected-data queue
    localparam MAXQ = 64;
    reg  [WIDTH-1:0] exp_q [0:MAXQ-1];
    integer q_head = 0;
    integer q_tail = 0;

    task push_exp;
        input [WIDTH-1:0] d;
        begin
            exp_q[q_tail % MAXQ] = d;
            q_tail = q_tail + 1;
        end
    endtask

    task pop_exp;
        output [WIDTH-1:0] d;
        begin
            d = exp_q[q_head % MAXQ];
            q_head = q_head + 1;
        end
    endtask

    // ------------------------------------------------------ stimulus helpers
    // one accepted write (assumes not full); data recorded in exp queue
    task wr1;
        input [WIDTH-1:0] d;
        begin
            @(negedge i_clk);
            i_wr_valid = 1'b1;
            i_wr_data  = d;
            i_rd_ready = 1'b0;
            @(negedge i_clk);
            i_wr_valid = 1'b0;
            push_exp(d);
        end
    endtask

    // one accepted read (assumes not empty); returns the popped beat
    task rd1;
        output [WIDTH-1:0] d;
        begin
            @(negedge i_clk);
            d = o_rd_data;
            i_rd_ready = 1'b1;
            i_wr_valid = 1'b0;
            @(negedge i_clk);
            i_rd_ready = 1'b0;
        end
    endtask

    // ------------------------------------------------------ self-check
    integer n_pass = 0;
    integer n_fail = 0;

    task check1;
        input        cond;
        input [319:0] msg;
        begin
            if (cond) begin
                n_pass = n_pass + 1;
                $display("PASS  [%0t] %0s", $time, msg);
            end else begin
                n_fail = n_fail + 1;
                $display("FAIL  [%0t] %0s", $time, msg);
            end
        end
    endtask

    // ------------------------------------------------------ scratch regs
    integer k;
    reg  [WIDTH-1:0] x, e, d;

    // ------------------------------------------------------ main
    initial begin
        $display("==========================================================");
        $display(" sync_fifo TB : WIDTH=%0d DEPTH=%0d", WIDTH, DEPTH);
        $display("==========================================================");

        // ---- phase 0: reset
        i_reset    = 1'b1;
        i_wr_valid = 1'b0;
        i_rd_ready = 1'b0;
        repeat (3) @(negedge i_clk);
        i_reset = 1'b0;
        @(negedge i_clk);
        check1(o_wr_ready === 1'b1, "reset: wr_ready high (not full)");
        check1(o_rd_valid === 1'b0, "reset: rd_valid low (empty)");
        check1(o_count === 0,       "reset: count == 0");

        // ---- phase 1: fill to full
        for (k = 0; k < DEPTH; k = k + 1) begin
            wr1(k[WIDTH-1:0]);
            @(negedge i_clk);
            check1(o_count === k + 1,              "fill: count tracks");
            check1(o_wr_ready === (k < DEPTH - 1), "fill: wr_ready until full");
        end
        check1(o_wr_ready === 1'b0, "full: wr_ready low");
        check1(o_count === DEPTH,   "full: count == DEPTH");

        // ---- phase 2: write while full must not fire
        @(negedge i_clk);
        i_wr_valid = 1'b1;
        i_wr_data  = {WIDTH{1'b1}};
        i_rd_ready = 1'b0;
        @(negedge i_clk); @(negedge i_clk);
        i_wr_valid = 1'b0;
        check1(o_count === DEPTH, "full: no overwrite while full");

        // ---- phase 3: read one, refit to full
        rd1(x);
        pop_exp(e);
        check1(x === e,               "order: first read returns first write");
        check1(o_count === DEPTH - 1, "count: one after read");
        wr1(8'h55);
        check1(o_count === DEPTH,   "refit: full after one more write");
        check1(o_wr_ready === 1'b0, "refit: wr_ready low at full");

        // ---- phase 4: drain everything, in order
        for (k = 0; k < DEPTH; k = k + 1) begin
            rd1(x);
            pop_exp(e);
            check1(x === e, "drain: data in FIFO order");
        end
        check1(o_rd_valid === 1'b0, "drain: rd_valid low when empty");
        check1(o_count === 0,       "drain: count 0");

        // ---- phase 5: simultaneous write+read in the same cycle
        wr1(8'hA1);                    // FIFO [A1]; queue head -> A1
        @(negedge i_clk);
        d = o_rd_data;                 // beat about to be popped = A1
        i_wr_valid = 1'b1;
        i_wr_data  = 8'hA2;
        i_rd_ready = 1'b1;
        @(negedge i_clk);              // posedge popped A1, wrote A2
        i_wr_valid = 1'b0;
        i_rd_ready = 1'b0;
        pop_exp(e);
        check1(d === e, "sim: old beat (A1) popped in order");
        push_exp(8'hA2);               // A2 is now in the FIFO
        check1(o_count === 1, "sim: count unchanged (1 in, 1 out)");
        rd1(x);
        pop_exp(e);
        check1(x === e, "sim: new beat (A2) served in order");

        // ---- phase 6: skid - consumer stalled, absorb DEPTH-1 more beats
        wr1(8'hB0);
        d = 8'hB1;
        for (k = 0; k < DEPTH - 1; k = k + 1) begin
            @(negedge i_clk);
            i_wr_valid = 1'b1;
            i_wr_data  = d;
            i_rd_ready = 1'b0;
            @(negedge i_clk);
            i_wr_valid = 1'b0;
            push_exp(d);
            d = d + 1'b1;
            check1(o_count === k + 2, "skid: count tracks while stalled");
        end
        check1(o_wr_ready === 1'b0, "skid: full after last accepted beat");
        // back-to-back drain: hold rd_ready high, FIFO pops every posedge.
        // 1 negedge per iteration so the o_rd_data capture aligns with the pop.
        @(negedge i_clk);
        i_rd_ready = 1'b1;
        i_wr_valid = 1'b0;
        for (k = 0; k < DEPTH; k = k + 1) begin
            d = o_rd_data;          // beat about to be popped at the next posedge
            pop_exp(e);
            check1(d === e, "skid drain: beat in order");
            @(negedge i_clk);
        end
        i_rd_ready = 1'b0;
        check1(o_rd_valid === 1'b0, "skid drain: empty at end");

        // ---- phase 7: boundary walk - continuous wr+rd traffic
        @(negedge i_clk);
        i_wr_valid = 1'b1;
        i_rd_ready = 1'b1;
        d = 8'hC0;
        for (k = 0; k < 16; k = k + 1) begin
            i_wr_data = d;                    // beat presented at next posedge
            if (o_wr_ready) push_exp(d);      // ...and accepted there
            if (o_rd_valid) begin             // a beat pops there
                pop_exp(e);
                check1(o_rd_data === e, "walk: popped data in order");
            end
            d = d + 1'b1;
            @(negedge i_clk);
        end
        i_wr_valid = 1'b0;
        i_rd_ready = 1'b0;
        rd1(x);
        pop_exp(e);
        check1(x === e,     "walk: final beat drained in order");
        check1(o_count === 0, "walk: FIFO empty at end");

        // ---- summary
        $display("==========================================================");
        $display(" %0d/%0d checks passed, %0d failed", n_pass, n_pass + n_fail, n_fail);
        if (n_fail == 0)
            $display(" *** TEST PASSED ***");
        else
            $display(" *** TEST FAILED ***");
        $display("==========================================================");
        $finish;
    end

    // ------------------------------------------------------ watchdog
    initial begin
        #50000;
        $display("FAIL  [watchdog] simulation timed out");
        $finish;
    end

endmodule
