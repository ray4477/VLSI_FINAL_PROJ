`timescale 1ns / 1ps
module addrdecoder#(
    parameter   NS = 4,
    parameter   AW = 32,
    //parameter   DW = ???,

    // Address masks used to decode/select target slave 
    parameter   [NS*AW-1:0] SLAVE_ADDR = {
        { 2'b11, {(AW-2){1'b0}} },
        { 2'b10, {(AW-2){1'b0}} },
        { 2'b01, {(AW-2){1'b0}} },
        { 2'b00, {(AW-2){1'b0}} }
    },

    parameter [NS*AW-1:0] ADDR_MASK = { // What bits are used as addr bits for each slave
        (NS){2'b11, {(AW-2){1'b0}}} // top two bits
    }

)(
    
    input wire [AW-1:0] i_addr,

    output wire [NS-1:0] o_decode,
    output wire [AW-1:0] o_addr

);

    assign o_addr = i_addr;

    // Continuous assign per slave bit.
    genvar g;
    generate
        for (g = 0; g < NS; g = g + 1) begin : gen_dec
            assign o_decode[g] = (((i_addr ^ SLAVE_ADDR[g*AW +: AW]) & ADDR_MASK[g*AW +: AW]) == 0);
        end
    endgenerate

endmodule