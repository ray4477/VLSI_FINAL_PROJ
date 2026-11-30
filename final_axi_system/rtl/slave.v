`timescale 1ns / 1ps
//=============================================================================
// axi3_slave
// Simple AXI3 memory slave for use behind axi_interconnect / axi_write_path.
//
//   - One port of the interconnect's S_AXI_* bus (unpacked, single slave).
//   - Word-addressed internal memory of 2**MEM_ADDR_W words; the address is
//     taken from the low bits of AxADDR, so the decoder's upper "slave select"
//     bits are ignored.
//   - Supports bursts of 1..16 beats (AxLEN), FIXED / INCR / WRAP, AxSIZE up
//     to the bus width, and byte strobes on writes.
//   - One write and one read transaction in flight at a time (write and read
//     sides are independent of each other).
//   - BID echoes AWID, RID echoes ARID, responses are always OKAY.
//   - VALID outputs never depend combinationally on READY inputs, and RDATA
//     is registered so it is held stable while RVALID && !RREADY.
//=============================================================================
module axi3_slave #(
    parameter AXI_ADDR_WIDTH = 32,
    parameter AXI_DATA_WIDTH = 32,
    parameter AXI_ID_WIDTH   = 4,
    parameter MEM_ADDR_W     = 10      // 2**MEM_ADDR_W words of storage
)(
    input  wire                          AXI_ACLK,
    input  wire                          AXI_ARESETn,

    // Write address channel
    input  wire [AXI_ID_WIDTH-1:0]       S_AXI_AWID,
    input  wire [AXI_ADDR_WIDTH-1:0]     S_AXI_AWADDR,
    input  wire [3:0]                    S_AXI_AWLEN,
    input  wire [2:0]                    S_AXI_AWSIZE,
    input  wire [1:0]                    S_AXI_AWBURST,
    input  wire                          S_AXI_AWLOCK,
    input  wire [3:0]                    S_AXI_AWCACHE,
    input  wire [2:0]                    S_AXI_AWPROT,
    input  wire                          S_AXI_AWVALID,
    output wire                          S_AXI_AWREADY,

    // Write data channel
    input  wire [AXI_ID_WIDTH-1:0]       S_AXI_WID,
    input  wire [AXI_DATA_WIDTH-1:0]     S_AXI_WDATA,
    input  wire [AXI_DATA_WIDTH/8-1:0]   S_AXI_WSTRB,
    input  wire                          S_AXI_WLAST,
    input  wire                          S_AXI_WVALID,
    output wire                          S_AXI_WREADY,

    // Write response channel
    output reg  [AXI_ID_WIDTH-1:0]       S_AXI_BID,
    output wire [1:0]                    S_AXI_BRESP,
    output wire                          S_AXI_BVALID,
    input  wire                          S_AXI_BREADY,

    // Read address channel
    input  wire [AXI_ID_WIDTH-1:0]       S_AXI_ARID,
    input  wire [AXI_ADDR_WIDTH-1:0]     S_AXI_ARADDR,
    input  wire [3:0]                    S_AXI_ARLEN,
    input  wire [2:0]                    S_AXI_ARSIZE,
    input  wire [1:0]                    S_AXI_ARBURST,
    input  wire                          S_AXI_ARLOCK,
    input  wire [3:0]                    S_AXI_ARCACHE,
    input  wire [2:0]                    S_AXI_ARPROT,
    input  wire                          S_AXI_ARVALID,
    output wire                          S_AXI_ARREADY,

    // Read data channel
    output reg  [AXI_ID_WIDTH-1:0]       S_AXI_RID,
    output wire [AXI_DATA_WIDTH-1:0]     S_AXI_RDATA,
    output wire [1:0]                    S_AXI_RRESP,
    output wire                          S_AXI_RLAST,
    output wire                          S_AXI_RVALID,
    input  wire                          S_AXI_RREADY
);

    localparam STRB_W   = AXI_DATA_WIDTH / 8;
    // log2(bytes per word): 32b -> 2, 64b -> 3, ...
    localparam WORD_LSB = (STRB_W >= 128) ? 7 : (STRB_W >= 64) ? 6 :
                          (STRB_W >= 32)  ? 5 : (STRB_W >= 16) ? 4 :
                          (STRB_W >= 8)   ? 3 : (STRB_W >= 4)  ? 2 :
                          (STRB_W >= 2)   ? 1 : 0;

    localparam [1:0] BURST_FIXED = 2'b00;
    localparam [1:0] BURST_INCR  = 2'b01;
    localparam [1:0] BURST_WRAP  = 2'b10;

    localparam [1:0] RESP_OKAY   = 2'b00;

    // Backing store lives in slave_mem (behavioral array, or the OpenRAM
    // SRAM macro when USE_SRAM_MACRO is defined). See u_mem below.

    // ------------------------------------------------------------------
    // Next beat address (AXI3 address calculation)
    // ------------------------------------------------------------------
    function [AXI_ADDR_WIDTH-1:0] next_addr;
        input [AXI_ADDR_WIDTH-1:0] addr;
        input [1:0]                burst;
        input [2:0]                size;
        input [3:0]                len;
        reg   [AXI_ADDR_WIDTH-1:0] incr;
        reg   [AXI_ADDR_WIDTH-1:0] wrap_mask;
        begin
            incr      = {{(AXI_ADDR_WIDTH-1){1'b0}}, 1'b1} << size;
            wrap_mask = (({{(AXI_ADDR_WIDTH-5){1'b0}}, 1'b0, len} + 1) << size) - 1;
            case (burst)
                BURST_FIXED: next_addr = addr;
                BURST_WRAP:  next_addr = (addr & ~wrap_mask) | ((addr + incr) & wrap_mask);
                default:     next_addr = (addr & ~(incr - 1)) + incr;   // INCR (aligned)
            endcase
        end
    endfunction

    function [MEM_ADDR_W-1:0] word_idx;
        input [AXI_ADDR_WIDTH-1:0] addr;
        begin
            word_idx = addr[WORD_LSB +: MEM_ADDR_W];
        end
    endfunction

    // ------------------------------------------------------------------
    // Write side: IDLE -> (AW) -> DATA -> (W ... WLAST) -> RESP -> (B)
    // ------------------------------------------------------------------
    localparam [1:0] WS_IDLE = 2'd0;
    localparam [1:0] WS_DATA = 2'd1;
    localparam [1:0] WS_RESP = 2'd2;

    reg [1:0]                wr_state;
    reg [AXI_ADDR_WIDTH-1:0] wr_addr;
    reg [3:0]                wr_len;
    reg [2:0]                wr_size;
    reg [1:0]                wr_burst;

    assign S_AXI_AWREADY = (wr_state == WS_IDLE);
    assign S_AXI_WREADY  = (wr_state == WS_DATA);
    assign S_AXI_BVALID  = (wr_state == WS_RESP);
    assign S_AXI_BRESP   = RESP_OKAY;

    wire aw_fire = S_AXI_AWVALID & S_AXI_AWREADY;
    wire w_fire  = S_AXI_WVALID  & S_AXI_WREADY;
    wire b_fire  = S_AXI_BVALID  & S_AXI_BREADY;

    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn) begin
            wr_state  <= WS_IDLE;
            wr_addr   <= {AXI_ADDR_WIDTH{1'b0}};
            wr_len    <= 4'd0;
            wr_size   <= 3'd0;
            wr_burst  <= 2'd0;
            S_AXI_BID <= {AXI_ID_WIDTH{1'b0}};
        end else begin
            case (wr_state)
                WS_IDLE: if (aw_fire) begin
                    wr_addr   <= S_AXI_AWADDR;
                    wr_len    <= S_AXI_AWLEN;
                    wr_size   <= S_AXI_AWSIZE;
                    wr_burst  <= S_AXI_AWBURST;
                    S_AXI_BID <= S_AXI_AWID;
                    wr_state  <= WS_DATA;
                end

                WS_DATA: if (w_fire) begin
                    wr_addr <= next_addr(wr_addr, wr_burst, wr_size, wr_len);
                    if (S_AXI_WLAST)
                        wr_state <= WS_RESP;
                end

                WS_RESP: if (b_fire)
                    wr_state <= WS_IDLE;

                default: wr_state <= WS_IDLE;
            endcase
        end
    end

    // ------------------------------------------------------------------
    // Read side: IDLE -> (AR) -> DATA -> (R ... RLAST) -> IDLE
    // ------------------------------------------------------------------
    localparam RS_IDLE = 1'b0;
    localparam RS_DATA = 1'b1;

    reg                      rd_state;
    reg [AXI_ADDR_WIDTH-1:0] rd_addr;
    reg [3:0]                rd_len;
    reg [2:0]                rd_size;
    reg [1:0]                rd_burst;
    reg [3:0]                rd_beats_left;   // beats remaining after current

    assign S_AXI_ARREADY = (rd_state == RS_IDLE);
    assign S_AXI_RVALID  = (rd_state == RS_DATA);
    assign S_AXI_RLAST   = (rd_state == RS_DATA) && (rd_beats_left == 4'd0);
    assign S_AXI_RRESP   = RESP_OKAY;

    wire ar_fire = S_AXI_ARVALID & S_AXI_ARREADY;
    wire r_fire  = S_AXI_RVALID  & S_AXI_RREADY;

    wire [AXI_ADDR_WIDTH-1:0] rd_addr_nxt = next_addr(rd_addr, rd_burst, rd_size, rd_len);

    // ------------------------------------------------------------------
    // Memory: synchronous write + read ports.
    //   Write: each W beat writes wr_addr (byte strobes -> write mask).
    //   Read : first beat is read on the AR handshake, each later beat on
    //          the R handshake that retires the previous beat. slave_mem
    //          shows the word the next cycle and holds it until the next
    //          read, so RDATA stays stable while RVALID && !RREADY.
    // ------------------------------------------------------------------
    wire                      mem_re    = ar_fire | (r_fire && (rd_beats_left != 4'd0));
    wire [MEM_ADDR_W-1:0]     mem_raddr = ar_fire ? word_idx(S_AXI_ARADDR)
                                                  : word_idx(rd_addr_nxt);

    slave_mem #(
        .AW (MEM_ADDR_W),
        .DW (AXI_DATA_WIDTH)
    ) u_mem (
        .clk   (AXI_ACLK),
        .rst_n (AXI_ARESETn),
        .we    (w_fire),
        .wmask (S_AXI_WSTRB),
        .waddr (word_idx(wr_addr)),
        .wdata (S_AXI_WDATA),
        .re    (mem_re),
        .raddr (mem_raddr),
        .rdata (S_AXI_RDATA)
    );

    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn) begin
            rd_state      <= RS_IDLE;
            rd_addr       <= {AXI_ADDR_WIDTH{1'b0}};
            rd_len        <= 4'd0;
            rd_size       <= 3'd0;
            rd_burst      <= 2'd0;
            rd_beats_left <= 4'd0;
            S_AXI_RID     <= {AXI_ID_WIDTH{1'b0}};
        end else begin
            case (rd_state)
                RS_IDLE: if (ar_fire) begin
                    rd_addr       <= S_AXI_ARADDR;
                    rd_len        <= S_AXI_ARLEN;
                    rd_size       <= S_AXI_ARSIZE;
                    rd_burst      <= S_AXI_ARBURST;
                    rd_beats_left <= S_AXI_ARLEN;
                    S_AXI_RID     <= S_AXI_ARID;
                    rd_state      <= RS_DATA;
                end

                RS_DATA: if (r_fire) begin
                    if (rd_beats_left == 4'd0) begin
                        rd_state <= RS_IDLE;
                    end else begin
                        rd_addr       <= rd_addr_nxt;
                        rd_beats_left <= rd_beats_left - 4'd1;
                    end
                end

                // default: rd_state <= RS_IDLE;
            endcase
        end
    end

`ifndef SYNTHESIS
    // Catch masters that don't match WLAST to AWLEN.
    reg [4:0] w_beat_cnt;
    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn)
            w_beat_cnt <= 5'd0;
        else if (aw_fire)
            w_beat_cnt <= 5'd0;
        else if (w_fire) begin
            if (S_AXI_WLAST && (w_beat_cnt != {1'b0, wr_len}))
                $display("[%m] ERROR t=%0t: WLAST on beat %0d, AWLEN=%0d",
                         $time, w_beat_cnt, wr_len);
            w_beat_cnt <= w_beat_cnt + 5'd1;
        end
    end

    // AXI rule: RDATA must hold while RVALID && !RREADY (checks slave_mem's
    // hold behavior, especially with the SRAM macro).
    reg                      r_stalled;
    reg [AXI_DATA_WIDTH-1:0] r_stall_data;
    integer                  r_stall_cycles = 0;
    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn) begin
            r_stalled <= 1'b0;
        end else begin
            if (r_stalled && (S_AXI_RDATA !== r_stall_data))
                $display("[%m] ERROR t=%0t: RDATA changed during R stall (%h -> %h)",
                         $time, r_stall_data, S_AXI_RDATA);
            r_stalled    <= S_AXI_RVALID && !S_AXI_RREADY;
            r_stall_data <= S_AXI_RDATA;
            if (S_AXI_RVALID && !S_AXI_RREADY)
                r_stall_cycles = r_stall_cycles + 1;
        end
    end
`endif

endmodule