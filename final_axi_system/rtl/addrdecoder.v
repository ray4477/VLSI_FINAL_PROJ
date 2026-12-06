`timescale 1ns / 1ps
// Address decoder: slave g owns the address window whose top SEL_W bits equal g,
// where SEL_W = clog2(NS). With NS=4 this is the original top-two-bits map
// (00,01,10,11). NS=1 maps every address to slave 0. For NS that is not a
// power of two, the unused top-bit patterns decode to nothing (unmapped).
module addrdecoder#(
    parameter   NS = 4,
    parameter   AW = 32
)(
    input wire [AW-1:0] i_addr,

    output wire [NS-1:0] o_decode,
    output wire [AW-1:0] o_addr
);

    localparam SEL_W = (NS <= 1) ? 0 : $clog2(NS);

    assign o_addr = i_addr;

    genvar g;
    generate
        for (g = 0; g < NS; g = g + 1) begin : gen_dec
            if (SEL_W == 0) begin : one_slave
                assign o_decode[g] = 1'b1;
            end else begin : multi_slave
                assign o_decode[g] = (i_addr[AW-1 -: SEL_W] == g);
            end
        end
    endgenerate

endmodule
