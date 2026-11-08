`timescale 1ns / 1ps
//=============================================================================
// sync_fifo.v
//
// Parameterized synchronous FIFO with AMBA-style valid/ready handshakes on
// both ports. Verilog-2001 (compiles under VCS +v2k).
//
//   write port (producer -> FIFO) : i_wr_valid / i_wr_data / o_wr_ready
//   read  port (FIFO -> consumer) : o_rd_valid / o_rd_data   / i_rd_ready
//
// Handshake rules
//   - a beat is accepted on the write port when i_wr_valid && o_wr_ready
//   - a beat is consumed on the read  port when o_rd_valid && i_rd_ready
//   - o_wr_ready / o_rd_valid depend on occupancy ONLY (never on the other
//     port's valid/ready) -> no combinational loops
//   - a beat is captured on the same posedge it is accepted, so it is safe
//     even if the other port stalls the next cycle
//
// Skid-buffer use
//   - with DEPTH >= 2 (PTR_W >= 1) the FIFO has the skid-buffer property:
//     it accepts a new beat while the previous one is still draining, i.e.
//     it absorbs up to DEPTH-1 beats of backpressure.
//   - o_count exposes occupancy for debug / backpressure decisions.
//
// DEPTH = 2 ** PTR_W (power of two). Synchronous active-high reset.
// Read port is combinational (read-first): o_rd_data is X while empty,
// sample it only while o_rd_valid is high.
//=============================================================================

module sync_fifo #(
    parameter WIDTH = 32,   // data width in bits
    parameter PTR_W = 2     // pointer width; DEPTH = 2 ** PTR_W
)(
    input  wire             i_clk,
    input  wire             i_reset,       // synchronous, active high

    // write port (producer -> FIFO)
    input  wire             i_wr_valid,
    input  wire [WIDTH-1:0] i_wr_data,
    output wire             o_wr_ready,    // high when not full

    // read port (FIFO -> consumer)
    output wire             o_rd_valid,    // high when not empty
    output wire [WIDTH-1:0] o_rd_data,
    input  wire             i_rd_ready,

    // occupancy 0..DEPTH (debug / backpressure)
    output wire [PTR_W:0]   o_count
);

    localparam DEPTH = 1 << PTR_W;

    reg  [WIDTH-1:0] mem [0:DEPTH-1];
    reg  [PTR_W:0]   wr_ptr;
    reg  [PTR_W:0]   rd_ptr;

    wire wr_fire = i_wr_valid && o_wr_ready;
    wire rd_fire = o_rd_valid && i_rd_ready;

    // PTR_W+1-bit (wide) pointers: the difference wraps mod 2**(PTR_W+1)
    // and equals the true occupancy 0..DEPTH. Full = wr_ptr equals rd_ptr
    // with the MSB flipped.
    assign o_count    = wr_ptr - rd_ptr;
    assign o_rd_valid = (wr_ptr != rd_ptr);
    assign o_wr_ready = (wr_ptr != {~rd_ptr[PTR_W], rd_ptr[PTR_W-1:0]});

    assign o_rd_data  = mem[rd_ptr[PTR_W-1:0]];

    always @(posedge i_clk) begin
        if (i_reset) begin
            wr_ptr <= {1'b0, {PTR_W{1'b0}}};
            rd_ptr <= {1'b0, {PTR_W{1'b0}}};
        end else begin
            if (wr_fire) begin
                mem[wr_ptr[PTR_W-1:0]] <= i_wr_data;
                wr_ptr <= wr_ptr + 1'b1;
            end
            if (rd_fire)
                rd_ptr <= rd_ptr + 1'b1;
        end
    end

endmodule
