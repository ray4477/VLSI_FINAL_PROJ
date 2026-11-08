//=============================================================================
// tb_addrdecoder.v -- self-checking testbench for addrdecoder.v
//
// Address map under test (mirrors the DUT's default SLAVE_ADDR map):
//   NS = 4, AW = 32, contiguous 1 GiB regions covering the whole space
//     slave 0 : 0x00000000 .. 0x3FFFFFFF
//     slave 1 : 0x40000000 .. 0x7FFFFFFF
//     slave 2 : 0x80000000 .. 0xBFFFFFFF
//     slave 3 : 0xC0000000 .. 0xFFFFFFFF
//
// Checked for every stimulus address:
//   1. exactly one slave bit is asserted (one-hot, no X on [NS-1:0])
//   2. the asserted bit is the slave that owns the region
//   3. o_addr passes i_addr through unchanged
//
// Pure Verilog-2001 (no SystemVerilog constructs); compiles under VCS.
//
// Build & run (from vlsi1/project):
//   vcs -full64 +v2k -top tb_addrdecoder -o tb_build/simv \
//       -cdir tb_build/csrc src/addrdecoder.v tb/tb_addrdecoder.v
//   ./tb_build/simv
//=============================================================================

`timescale 1ns / 1ps

module tb_addrdecoder;

    // ------------------------------------------------------ configuration
    parameter AW     = 32;
    parameter NS     = 4;
    parameter REGION = 32'h40000000;  // 1 GiB per slave

    // ------------------------------------------------------ DUT interface
    reg          i_clk   = 1'b0;
    reg          i_reset = 1'b0;
    reg  [AW-1:0] i_addr = 32'h0;
    wire [NS:0]   o_decode;
    wire [AW-1:0] o_addr;

    addrdecoder #(.NS(NS), .AW(AW))   // SLAVE_ADDR left at DUT default
    dut (
        .i_clk   (i_clk),
        .i_reset (i_reset),
        .i_addr  (i_addr),
        .o_decode(o_decode),
        .o_addr  (o_addr)
    );

    // ------------------------------------------------------ bookkeeping
    integer total_checks;
    integer num_errors;
    reg     quiet;   // suppress PASS lines (used by the sweep)

    // ------------------------------------------------------ expected slave
    function integer expected_slave;
        input [AW-1:0] a;
        integer k;
        reg [AW:0] ab, base, top;  // AW+1 bits: top region (k==NS-1) won't wrap
        begin
            expected_slave = -1;
            ab = {1'b0, a};
            for (k = 0; k < NS; k = k + 1) begin
                base = {1'b0, k}     * {1'b0, REGION};
                top  = {1'b0, k + 1} * {1'b0, REGION};
                if (ab >= base && ab < top)
                    expected_slave = k;
            end
        end
    endfunction

    // ------------------------------------------------------ check task
    task check_sel;
        input [AW-1:0] a;
        input integer   exp;
        integer k;
        integer nsel;
        integer sel;
        begin
            i_addr = a;
            #1;   // settle (DUT is purely combinational)
            nsel = 0;
            sel  = -1;
            for (k = 0; k < NS; k = k + 1) begin
                if (o_decode[k] === 1'b1) begin
                    nsel = nsel + 1;
                    sel  = k;
                end
                else if (o_decode[k] !== 1'b0)
                    nsel = -1;   // X on a decode bit -> invalid
            end
            total_checks = total_checks + 1;
            if (nsel == 1 && sel == exp && o_addr === a) begin
                if (!quiet)
                    $display("PASS  [t=%0t] addr=0x%08h  -> slave %0d", $time, a, sel);
            end
            else begin
                num_errors = num_errors + 1;
                $display("FAIL  [t=%0t] addr=0x%08h  expected slave %0d, got %0d select(s), decode=%b, o_addr=0x%08h",
                         $time, a, exp, nsel, o_decode[NS-1:0], o_addr);
            end
        end
    endtask

    // ------------------------------------------------------ stimulus
    integer a;

    initial begin
        total_checks = 0;
        num_errors   = 0;
        quiet        = 1'b0;

        // Decoder is combinational; reset/clock driven for completeness
        // in case the DUT becomes registered later.
        i_reset = 1'b1; #10; i_reset = 1'b0; #10;
        repeat (2) begin #5; i_clk = ~i_clk; end
        #5;

        $display("==========================================================");
        $display(" addrdecoder TB : %0d slaves x 1 GiB, AW=%0d", NS, AW);
        $display("==========================================================");

        // 1) Per slave: base, +4, +1MiB, middle, last byte of region
        check_sel(32'h00000000, 0);
        check_sel(32'h00000004, 0);
        check_sel(32'h00100000, 0);
        check_sel(32'h20000000, 0);
        check_sel(32'h3FFFFFFF, 0);

        check_sel(32'h40000000, 1);
        check_sel(32'h40000004, 1);
        check_sel(32'h40100000, 1);
        check_sel(32'h60000000, 1);
        check_sel(32'h7FFFFFFF, 1);

        check_sel(32'h80000000, 2);
        check_sel(32'h80000004, 2);
        check_sel(32'h80100000, 2);
        check_sel(32'hA0000000, 2);
        check_sel(32'hBFFFFFFF, 2);

        check_sel(32'hC0000000, 3);
        check_sel(32'hC0000004, 3);
        check_sel(32'hC0100000, 3);
        check_sel(32'hE0000000, 3);
        check_sel(32'hFFFFFFFF, 3);

        // 2) Arbitrary interior addresses
        check_sel(32'h12345678, 0);
        check_sel(32'h56781234, 1);
        check_sel(32'hABCD8000, 2);
        check_sel(32'hDEADBEEF, 3);

        // 3) Deterministic sweep: 64 points, 512 MiB stride (FAILs only)
        quiet = 1'b1;
        for (a = 0; a < 64; a = a + 1)
            check_sel({a[5:0], 26'h0}, expected_slave({a[5:0], 26'h0}));
        quiet = 1'b0;

        // 4) One-time report on the [NS] bit (above the slave bits)
        i_addr = 32'h0; #1;
        if (o_decode[NS] !== 1'b0)
            $display("NOTE  o_decode[%0d] (bit above the %0d slave bits) is not 0 (=%b) - DUT never drives it",
                     NS, NS, o_decode[NS]);

        // ------------------------------------------------------ summary
        $display("==========================================================");
        $display(" %0d/%0d checks passed, %0d failed",
                 total_checks - num_errors, total_checks, num_errors);
        if (num_errors == 0)
            $display(" *** TEST PASSED ***");
        else
            $display(" *** TEST FAILED ***");
        $display("==========================================================");
        $finish;
    end

    // Watchdog
    initial begin
        #100000;
        $display(" *** TIMEOUT - simulation did not reach $finish ***");
        $finish;
    end

endmodule
