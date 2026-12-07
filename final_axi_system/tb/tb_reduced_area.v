`timescale 1ns / 1ps
// Directed tests for the reduced-area changes:
//   1. axi_id_tracker: 4-slot associative table (max 4 distinct IDs in flight)
//   2. sync_fifo with PTR_W=1 (the 2-deep AW FIFO)
// Part 1 is directed corner cases followed by a randomized run checked against a
// behavioural reference model.
module tb_reduced_area;
    localparam ID_W = 4, NS = 4, D = 4, SLOTS = 4, N_ID = 16;

    reg clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    // ---------------- tracker DUT ----------------
    reg  [ID_W-1:0] req_id = 0, pop_id = 0;
    reg  [NS-1:0]   req_slave = 4'b0001;
    reg             push = 0, pop = 0;
    wire            req_ok, empty;
    wire [NS-1:0]   pop_slave;

    axi_id_tracker #(.ID_W(ID_W), .NS(NS), .D(D)) dut (
        .i_clk(clk), .i_rst_n(rst_n),
        .i_req_id(req_id), .i_req_slave(req_slave), .o_req_ok(req_ok), .i_push(push),
        .i_pop(pop), .i_pop_id(pop_id), .o_pop_slave(pop_slave), .o_empty(empty));

    integer pass = 0, fail = 0;
    task check(input [511:0] msg, input cond);
        begin
            if (cond) pass = pass + 1;
            else begin fail = fail + 1; $display("FAIL: %0s (t=%0t)", msg, $time); end
        end
    endtask

    // slave index -> one-hot
    function [NS-1:0] oh(input integer s);
        oh = 1 << s;
    endfunction

    // Drive for one clock; inputs change at negedge, state updates at posedge.
    task step(input p, input [ID_W-1:0] pid, input [NS-1:0] ps,
              input q, input [ID_W-1:0] qid);
        begin
            @(negedge clk);
            push = p; req_id = pid; req_slave = ps; pop = q; pop_id = qid;
            @(posedge clk); #1;
            push = 0; pop = 0;
        end
    endtask
    task do_push(input [ID_W-1:0] id, input integer s);
        step(1, id, oh(s), 0, 0);
    endtask
    task do_pop(input [ID_W-1:0] id);
        step(0, 0, 4'b0001, 1, id);
    endtask
    // Query permission for (id, slave) with no push, after settling
    task query(input [ID_W-1:0] id, input integer s);
        begin
            @(negedge clk);
            req_id = id; req_slave = oh(s); push = 0; pop = 0; #1;
        end
    endtask

    // ---------------- reference model ----------------
    integer mcnt   [0:N_ID-1];
    reg [NS-1:0] mslave [0:N_ID-1];
    integer i, distinct;
    task model_reset;
        begin for (i = 0; i < N_ID; i = i + 1) begin mcnt[i] = 0; mslave[i] = 0; end end
    endtask
    function integer model_distinct(input dummy);
        integer k;
        begin
            model_distinct = 0;
            for (k = 0; k < N_ID; k = k + 1) if (mcnt[k] != 0) model_distinct = model_distinct + 1;
        end
    endfunction
    function model_ok(input [ID_W-1:0] id, input [NS-1:0] s);
        begin
            if (mcnt[id] != 0) model_ok = (mslave[id] == s) && (mcnt[id] < D);
            else               model_ok = (model_distinct(0) < SLOTS);
        end
    endfunction

    // ---------------- FIFO DUT (2 deep) ----------------
    reg         f_wv = 0, f_rr = 0;
    reg  [7:0]  f_wd = 0;
    wire        f_wready, f_rvalid;
    wire [7:0]  f_rd;
    wire [1:0]  f_cnt;
    sync_fifo #(.WIDTH(8), .PTR_W(1)) fifo (
        .i_clk(clk), .i_reset(~rst_n),
        .i_wr_valid(f_wv), .i_wr_data(f_wd), .o_wr_ready(f_wready),
        .o_rd_valid(f_rvalid), .o_rd_data(f_rd), .i_rd_ready(f_rr), .o_count(f_cnt));

    task f_write(input [7:0] d);
        begin
            @(negedge clk); f_wv = 1; f_wd = d; f_rr = 0;
            @(posedge clk); #1; f_wv = 0;
        end
    endtask
    task f_read;
        begin
            @(negedge clk); f_rr = 1; f_wv = 0;
            @(posedge clk); #1; f_rr = 0;
        end
    endtask

    integer n, rid, rs, tries, pushed, popped;
    reg [ID_W-1:0] cid;
    reg [NS-1:0]   cs;
    reg exp_ok;
    reg do_p, do_q;

    initial begin
        model_reset;
        repeat (3) @(posedge clk);
        @(negedge clk) rst_n = 1;
        @(negedge clk);

        // ===== T1: reset state =====
        $display("T1: reset state");
        query(5, 0);
        check("empty after reset", empty === 1'b1);
        check("any ID ok after reset", req_ok === 1'b1);

        // ===== T2: fill 4 distinct IDs, each to a different slave =====
        $display("T2: fill 4 slots");
        do_push(1, 0); do_push(2, 1); do_push(3, 2); do_push(4, 3);
        query(5, 0);
        check("not empty", empty === 1'b0);
        check("5th distinct ID blocked", req_ok === 1'b0);
        query(9, 3);
        check("5th distinct ID blocked (other ID/slave)", req_ok === 1'b0);
        query(1, 0);
        check("existing ID, same slave: ok", req_ok === 1'b1);
        query(1, 1);
        check("existing ID, different slave: blocked", req_ok === 1'b0);

        // ===== T3: pop frees a slot; pop slave lookup =====
        $display("T3: free slot and reuse");
        @(negedge clk); pop_id = 3; #1;
        check("pop_slave of ID3 = slave2", pop_slave === oh(2));
        pop_id = 1; #1;
        check("pop_slave of ID1 = slave0", pop_slave === oh(0));
        do_pop(3);
        query(5, 0);
        check("new ID ok after slot freed", req_ok === 1'b1);
        query(3, 1);
        check("freed ID to different slave ok", req_ok === 1'b1);
        do_push(5, 0);
        query(6, 0);
        check("table full again with ID5", req_ok === 1'b0);
        @(negedge clk); pop_id = 5; #1;
        check("pop_slave of reused slot = slave0", pop_slave === oh(0));
        pop_id = 2; #1;
        check("other slots intact (ID2 -> slave1)", pop_slave === oh(1));
        pop_id = 4; #1;
        check("other slots intact (ID4 -> slave3)", pop_slave === oh(3));

        // ===== T4: counter reaches D =====
        $display("T4: per-ID counter limit");
        do_push(1, 0); do_push(1, 0); do_push(1, 0);   // ID1 count = 4
        query(1, 0);
        check("ID1 at D: blocked", req_ok === 1'b0);
        do_pop(1);
        query(1, 0);
        check("ID1 below D: ok", req_ok === 1'b1);
        do_pop(1); do_pop(1); do_pop(1);               // ID1 drained, slot free
        query(7, 0);
        check("ID1 slot released after drain", req_ok === 1'b1);

        // ===== T5: same-cycle push + pop =====
        $display("T5: same-cycle push/pop");
        // table now: ID2(1), ID4(1), ID5(1); ID1 and 3 free
        step(1, 2, oh(1), 1, 2);           // push and pop ID2 together: net 1
        query(2, 1);
        check("ID2 still outstanding (count 1)", req_ok === 1'b1);
        @(negedge clk); pop_id = 2; #1;
        check("ID2 slave retained", pop_slave === oh(1));
        do_pop(2);                         // now drained
        @(negedge clk); pop_id = 4; #1;
        check("ID4 untouched", pop_slave === oh(3));

        // pop freeing a slot does not allow a new ID in the same cycle
        do_push(1, 0); do_push(3, 2);      // table: 4, 5, 1, 3 -> full
        query(8, 0);
        check("full table blocks new ID", req_ok === 1'b0);
        @(negedge clk); pop = 1; pop_id = 3; req_id = 8; req_slave = oh(0); #1;
        check("same-cycle pop does not unblock new ID", req_ok === 1'b0);
        pop = 0;
        do_pop(3);
        query(8, 0);
        check("new ID ok in the following cycle", req_ok === 1'b1);

        // ===== T6: drain =====
        $display("T6: drain to empty");
        do_pop(1); do_pop(4); do_pop(5);
        @(negedge clk); #1;
        check("empty after all popped", empty === 1'b1);

        // ===== T7: randomized vs reference model =====
        $display("T7: randomized vs model");
        model_reset;
        @(negedge clk) rst_n = 0; @(negedge clk) rst_n = 1;
        pushed = 0; popped = 0;
        for (n = 0; n < 40000; n = n + 1) begin
            @(negedge clk);
            // choose a request biased toward few IDs so the table fills
            cid = (($random & 3) == 0) ? ($random & 15) : ($random & 7);
            rs  = $random & 3; if (rs < 0) rs = -rs;
            cs  = oh(rs);
            // choose a pop among outstanding IDs
            rid = $random & 15;
            tries = 0;
            while (mcnt[rid] == 0 && tries < 16) begin rid = (rid + 1) & 15; tries = tries + 1; end
            do_q = (mcnt[rid] != 0) && (($random & 3) != 0);
            exp_ok = model_ok(cid, cs);
            req_id = cid; req_slave = cs; pop_id = rid[ID_W-1:0];
            do_p = (($random & 3) != 0) && exp_ok;
            push = do_p; pop = do_q;
            #1;
            check("rand: o_req_ok matches model", req_ok === exp_ok);
            if (do_q) check("rand: o_pop_slave matches model", pop_slave === mslave[rid]);
            check("rand: o_empty matches model", empty === (model_distinct(0) == 0));
            @(posedge clk);
            if (do_p) begin
                mslave[cid] = cs; mcnt[cid] = mcnt[cid] + 1; pushed = pushed + 1;
            end
            if (do_q) begin
                mcnt[rid] = mcnt[rid] - 1; popped = popped + 1;
            end
            #1 push = 0; pop = 0;
        end
        $display("   random run: %0d pushes, %0d pops", pushed, popped);
        check("random run exercised pushes", pushed > 1000);

        // ===== T8: 2-deep FIFO =====
        $display("T8: 2-deep FIFO (PTR_W=1)");
        @(negedge clk) rst_n = 0; @(negedge clk) rst_n = 1; @(negedge clk);
        check("fifo empty after reset", f_rvalid === 1'b0 && f_wready === 1'b1);
        f_write(8'hA1);
        check("one entry: not full", f_wready === 1'b1 && f_rvalid === 1'b1 && f_cnt === 2'd1);
        f_write(8'hB2);
        check("two entries: full", f_wready === 1'b0 && f_cnt === 2'd2);
        f_write(8'hC3);                       // must be dropped (wr_ready low)
        check("write while full ignored", f_cnt === 2'd2);
        check("head is first written", f_rd === 8'hA1);
        f_read;
        check("after pop: head is second", f_rd === 8'hB2 && f_wready === 1'b1 && f_cnt === 2'd1);
        f_write(8'hD4);                       // wraps pointers
        check("refill to full", f_wready === 1'b0 && f_cnt === 2'd2);
        f_read;
        check("order kept across pointer wrap (D4)", f_rd === 8'hD4);
        f_read;
        check("empty again", f_rvalid === 1'b0 && f_cnt === 2'd0);
        // simultaneous read+write at full keeps ordering
        f_write(8'h11); f_write(8'h22);
        @(negedge clk); f_rr = 1; f_wv = 1; f_wd = 8'h33;   // full: write blocked, read passes
        @(posedge clk); #1; f_rr = 0; f_wv = 0;
        check("full+read: write was not accepted", f_cnt === 2'd1 && f_rd === 8'h22);

        $display("====================================");
        $display("REDUCED-AREA DIRECTED TESTS: %0d PASS, %0d FAIL", pass, fail);
        if (fail == 0) $display("ALL REDUCED-AREA TESTS PASSED");
        else           $display("*** REDUCED-AREA TESTS FAILED ***");
        $finish;
    end

    initial begin #50000000; $display("FAIL: global timeout"); $finish; end
endmodule
