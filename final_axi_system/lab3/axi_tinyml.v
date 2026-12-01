`timescale 1ns / 1ps

// Single-word AXI3 MMIO target. A rejected burst still completes every beat.
module axi_tinyml #(
    parameter ID_WIDTH = 5
)(
    input  wire                clk,
    input  wire                resetn,
    input  wire [ID_WIDTH-1:0] awid,
    input  wire [31:0]         awaddr,
    input  wire [3:0]          awlen,
    input  wire [2:0]          awsize,
    input  wire                awvalid,
    output wire                awready,
    input  wire [31:0]         wdata,
    input  wire [3:0]          wstrb,
    input  wire                wlast,
    input  wire                wvalid,
    output wire                wready,
    output reg  [ID_WIDTH-1:0] bid,
    output reg  [1:0]          bresp,
    output wire                bvalid,
    input  wire                bready,
    input  wire [ID_WIDTH-1:0] arid,
    input  wire [31:0]         araddr,
    input  wire [3:0]          arlen,
    input  wire [2:0]          arsize,
    input  wire                arvalid,
    output wire                arready,
    output reg  [ID_WIDTH-1:0] rid,
    output reg  [31:0]         rdata,
    output reg  [1:0]          rresp,
    output wire                rlast,
    output wire                rvalid,
    input  wire                rready
);
    localparam [1:0] IDLE = 0, WRITE = 1, WRITE_RESPONSE = 2, READ_RESPONSE = 3;
    localparam [1:0] OKAY = 2'b00, SLVERR = 2'b10, DECERR = 2'b11;
    reg [1:0] state;
    reg [3:0] beats_left;
    reg [2:0] write_reg;

    wire [2:0] aw_reg = awaddr[4:2];
    wire [2:0] ar_reg = araddr[4:2];
    wire aw_mapped = (awaddr[31:5] == 27'h2000000 && aw_reg <= 4);
    wire ar_mapped = (araddr[31:5] == 27'h2000000 && ar_reg <= 4);
    wire aw_supported = awaddr[1:0] == 0 && awsize == 2 && awlen == 0 && aw_reg <= 2;
    wire ar_supported = araddr[1:0] == 0 && arsize == 2 && arlen == 0 && ar_reg >= 3;

    assign awready = resetn && (state == IDLE);
    assign arready = resetn && (state == IDLE) && !awvalid;
    assign wready  = resetn && (state == WRITE);
    assign bvalid  = (state == WRITE_RESPONSE);
    assign rvalid  = (state == READ_RESPONSE);
    assign rlast   = rvalid && (beats_left == 0);

    wire a_full, w_full, command_ready, result_empty;
    wire write_ready = (write_reg == 0) ? !a_full :
                       (write_reg == 1) ? !w_full : command_ready;
    wire write_fire = wvalid && wready;
    wire read_fire = arvalid && arready;
    wire write_ok = wstrb == 4'hf && wlast && write_ready;
    wire read_ok = ar_supported && (ar_reg != 4 || !result_empty);
    wire select_write = write_fire && (bresp == OKAY) && write_ok;
    wire select_read = read_fire && ar_mapped && read_ok;
    wire [31:0] peripheral_read;
    wire [2:0] peripheral_reg = select_write ? write_reg : ar_reg;

    lab3_tinyml_core tinyml (
        .PCLK(clk), .CLEAR_B(resetn),
        .PSEL(select_write || select_read), .PWRITE(select_write),
        .PADDR({23'h2000, peripheral_reg}), .PWDATA(wdata),
        .PRDATA(peripheral_read), .tinyml_afull(a_full), .tinyml_wfull(w_full),
        .command_ready(command_ready), .result_empty(result_empty)
    );

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            state <= IDLE;
            beats_left <= 0;
            write_reg <= 0;
            bid <= 0;
            bresp <= OKAY;
            rid <= 0;
            rresp <= OKAY;
            rdata <= 0;
        end else begin
            case (state)
                IDLE: if (awvalid && awready) begin
                    state <= WRITE;
                    bid <= awid;
                    write_reg <= aw_reg;
                    beats_left <= awlen;
                    bresp <= !aw_mapped ? DECERR : aw_supported ? OKAY : SLVERR;
                end else if (read_fire) begin
                    state <= READ_RESPONSE;
                    rid <= arid;
                    beats_left <= arlen;
                    rresp <= !ar_mapped ? DECERR : read_ok ? OKAY : SLVERR;
                    rdata <= select_read ? peripheral_read : 32'b0;
                end

                WRITE: if (write_fire) begin
                    if (bresp == OKAY && !write_ok) bresp <= SLVERR;
                    if (beats_left == 0) state <= WRITE_RESPONSE;
                    else beats_left <= beats_left - 1'b1;
                end

                WRITE_RESPONSE: if (bready) state <= IDLE;

                READ_RESPONSE: if (rready) begin
                    if (rlast) state <= IDLE;
                    else beats_left <= beats_left - 1'b1;
                end
            endcase
        end
    end
endmodule
