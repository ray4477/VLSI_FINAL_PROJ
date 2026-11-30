`timescale 1ns / 1ps
// slave_mem
// Backing store for axi3_slave: one write port + one read port, synchronous.
//   Write: on the rising edge where we=1, bytes with wmask[b]=1 are written.
//   Read : raddr is sampled on the rising edge where re=1; rdata shows that
//          word during the following cycle and HOLDS it until the next read.
//          (axi3_slave relies on this to keep RDATA stable while RREADY=0.)
// Two implementations behind the same ports:
//   default         : behavioral reg array (simulation, or flop-based synthesis)
//   USE_SRAM_MACRO  : OpenRAM sram_256x32_1rw1r hard macro (FreePDK45)
//                     port 0 (rw) does writes, port 1 (r) does reads.
//                     The macro's dout is only valid for the cycle after a
//                     read (it goes X after every clock edge), so a hold
//                     register keeps rdata stable afterwards.
module slave_mem #(
    parameter AW = 8,            // address bits (2**AW words)
    parameter DW = 32            // data bits
)(
    input  wire              clk,
    input  wire              rst_n,

    input  wire              we,
    input  wire [DW/8-1:0]   wmask,
    input  wire [AW-1:0]     waddr,
    input  wire [DW-1:0]     wdata,

    input  wire              re,
    input  wire [AW-1:0]     raddr,
    output wire [DW-1:0]     rdata
);

`ifdef USE_SRAM_MACRO
    // The generated macro is fixed at 256 x 32 with an 8-bit write mask.
`ifndef SYNTHESIS
    initial begin
        if (AW != 8 || DW != 32) begin
            $display("ERROR: slave_mem: USE_SRAM_MACRO requires AW=8, DW=32 (got AW=%0d DW=%0d)", AW, DW);
            $finish;
        end
    end
`endif

    wire [DW-1:0] dout1;

    sram_256x32_1rw1r u_sram (
        // port 0: write
        .clk0   (clk),
        .csb0   (~we),
        .web0   (~we),
        .wmask0 (wmask),
        .addr0  (waddr),
        .din0   (wdata),
        .dout0  (),
        // port 1: read
        .clk1   (clk),
        .csb1   (~re),
        .addr1  (raddr),
        .dout1  (dout1)
    );
`ifndef SYNTHESIS
    // OpenRAM's behavioral model prints every access by default
    defparam u_sram.VERBOSE = 0;
`endif

    // dout1 is valid only in the cycle right after a read: pass it through
    // then, and capture it at the end of that cycle for later cycles.
    reg          rd_pending;
    reg [DW-1:0] rdata_hold;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_pending <= 1'b0;
            rdata_hold <= {DW{1'b0}};
        end else begin
            rd_pending <= re;
            if (rd_pending)
                rdata_hold <= dout1;
        end
    end
    assign rdata = rd_pending ? dout1 : rdata_hold;

`else
    reg [DW-1:0] mem [0:(1<<AW)-1];
    reg [DW-1:0] rdata_q;
    integer b;

    always @(posedge clk) begin
        if (we)
            for (b = 0; b < DW/8; b = b + 1)
                if (wmask[b])
                    mem[waddr][b*8 +: 8] <= wdata[b*8 +: 8];
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            rdata_q <= {DW{1'b0}};
        else if (re)
            rdata_q <= mem[raddr];
    end
    assign rdata = rdata_q;
`endif

endmodule
