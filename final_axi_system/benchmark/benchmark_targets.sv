`timescale 1ns/1ps

// Both targets use the same single-cycle word store with independent read
// and write ports. During a stall cycle neither target admits a memory beat.
module benchmark_memory (
    input wire clk, read_en, write_en,
    input wire [10:0] read_word, write_word,
    input wire [31:0] write_data,
    output reg [31:0] read_data
);
    reg [31:0] words [0:2047];

    always @(posedge clk) begin
        if (read_en) read_data <= words[read_word];
        if (write_en) words[write_word] <= write_data;
    end
endmodule

// A memory target for the benchmark's aligned, full-word INCR AXI traffic.
module benchmark_axi_target (
    input wire clk, resetn, service,
    input wire [4:0] awid, arid,
    input wire [31:0] awaddr, araddr, wdata,
    input wire [3:0] arlen,
    input wire awvalid, wvalid, wlast, bready, arvalid, rready,
    output wire awready, wready, arready,
    output reg [4:0] bid, rid,
    output reg bvalid, rvalid, rlast,
    output wire [31:0] rdata
);
    reg writing, reading;
    reg [10:0] write_word, read_word;
    reg [3:0] read_left;
    assign awready = !writing && !bvalid;
    assign wready = writing && service;
    assign arready = !reading && !rvalid;

    wire write_en = wvalid && wready;
    wire read_en = reading && service && (!rvalid || rready);
    benchmark_memory memory (
        .clk(clk), .read_en(read_en), .write_en(write_en),
        .read_word(read_word), .write_word(write_word),
        .write_data(wdata), .read_data(rdata)
    );

    always @(posedge clk) begin
        if (!resetn) begin
            writing <= 0;
            reading <= 0;
            bvalid <= 0;
            rvalid <= 0;
            rlast <= 0;
            bid <= 0;
            rid <= 0;
        end else begin
            if (awvalid && awready) begin
                writing <= 1;
                write_word <= awaddr[12:2];
                bid <= awid;
            end
            if (bvalid && bready) bvalid <= 0;
            if (write_en) begin
                write_word <= write_word + 1'b1;
                if (wlast) begin
                    writing <= 0;
                    bvalid <= 1;
                end
            end

            if (arvalid && arready) begin
                reading <= 1;
                read_word <= araddr[12:2];
                read_left <= arlen;
                rid <= arid;
            end
            if (rvalid && rready) rvalid <= 0;
            if (read_en) begin
                rvalid <= 1;
                rlast <= read_left == 0;
                if (read_left == 0) reading <= 0;
                read_word <= read_word + 1'b1;
                read_left <= read_left - 1'b1;
            end
        end
    end
endmodule

// Two-master pipelined Wishbone reference with one populated target.
// Round-robin ownership lasts for CYC, which the driver holds for one group.
module benchmark_wishbone_target (
    input wire clk, resetn, service,
    input wire [1:0] cyc, stb, we,
    input wire [1:0][31:0] addr, write_data,
    output wire [1:0] stall, ack,
    output wire [31:0] read_data
);
    reg owned, owner, preferred;
    reg [1:0] next_ack;
    wire selected = owned && cyc[owner] ? owner : (cyc[preferred] ? preferred : !preferred);
    wire accepted = cyc[selected] && stb[selected] && service;
    wire [10:0] word_addr = addr[selected] >> 2;

    assign stall[0] = !service || selected != 0;
    assign stall[1] = !service || selected != 1;
    assign ack = next_ack & cyc;

    benchmark_memory memory (
        .clk(clk), .read_en(accepted && !we[selected]), .write_en(accepted && we[selected]),
        .read_word(word_addr), .write_word(word_addr),
        .write_data(write_data[selected]), .read_data(read_data)
    );

    always @(posedge clk) begin
        if (!resetn) begin
            owned <= 0;
            owner <= 0;
            preferred <= 0;
            next_ack <= 0;
        end else begin
            next_ack <= accepted ? (2'b01 << selected) : 2'b00;
            if ((!owned || !cyc[owner]) && cyc[selected]) begin
                owned <= 1;
                owner <= selected;
                preferred <= !selected;
            end else if (!cyc[owner]) begin
                owned <= 0;
            end
        end
    end
endmodule
