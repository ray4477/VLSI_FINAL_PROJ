`timescale 1ns / 1ps
//=============================================================================
// axi3_master
// Simple AXI3 master with burst support, matching what axi3_slave supports.
//
//   - Bursts of 1..16 beats (LEN = beats - 1), FIXED / INCR / WRAP, AxSIZE up
//     to the bus width, per-beat write strobes, user-selected IDs.
//   - One write and one read transaction in flight at a time (the write and
//     read sides are independent and may run concurrently).
//   - AW and the first W beat are issued together; W does not wait for AW
//     (legal AXI -- the interconnect will hold WREADY low until AW is through).
//   - LOCK/CACHE/PROT are driven as normal, non-cacheable, unprivileged.
//
// User write interface:
//   Pulse write_start (while !write_busy) with write_addr/len/size/burst/id.
//   Drive beat 0 on write_data_in/write_strb_in at the same time. Each cycle
//   write_beat_accepted is high, the current beat was taken -- present the next
//   beat on the following cycle. Hold the beat stable otherwise.
//   write_done pulses when the B response arrives; write_resp holds BRESP.
//
// User read interface:
//   Pulse read_start (while !read_busy) with read_addr/len/size/burst/id.
//   read_data_valid pulses once per beat with read_data_out (read_last marks
//   the final beat). read_done pulses with the final beat; read_resp holds the
//   RRESP of the most recent beat.
//=============================================================================
module axi3_master #(
    parameter AXI_ADDR_WIDTH = 32,
    parameter AXI_DATA_WIDTH = 32,
    parameter AXI_ID_WIDTH   = 4
)(
    input  wire                          AXI_ACLK,
    input  wire                          AXI_ARESETn,

    // ---------------- User write interface ----------------
    input  wire                          write_start,
    input  wire [AXI_ADDR_WIDTH-1:0]     write_addr,
    input  wire [3:0]                    write_len,     // beats - 1
    input  wire [2:0]                    write_size,    // log2(bytes per beat)
    input  wire [1:0]                    write_burst,   // 00 FIXED, 01 INCR, 10 WRAP
    input  wire [AXI_ID_WIDTH-1:0]       write_id,
    input  wire [AXI_DATA_WIDTH-1:0]     write_data_in,
    input  wire [AXI_DATA_WIDTH/8-1:0]   write_strb_in,
    output wire                          write_beat_accepted,
    output wire                          write_busy,
    output reg                           write_done,
    output reg  [1:0]                    write_resp,

    // ---------------- User read interface -----------------
    input  wire                          read_start,
    input  wire [AXI_ADDR_WIDTH-1:0]     read_addr,
    input  wire [3:0]                    read_len,
    input  wire [2:0]                    read_size,
    input  wire [1:0]                    read_burst,
    input  wire [AXI_ID_WIDTH-1:0]       read_id,
    output reg  [AXI_DATA_WIDTH-1:0]     read_data_out,
    output reg                           read_data_valid,
    output reg                           read_last,
    output wire                          read_busy,
    output reg                           read_done,
    output reg  [1:0]                    read_resp,

    // ---------------- Write address channel ---------------
    output reg  [AXI_ID_WIDTH-1:0]       AWID,
    output reg  [AXI_ADDR_WIDTH-1:0]     AWADDR,
    output reg  [3:0]                    AWLEN,
    output reg  [2:0]                    AWSIZE,
    output reg  [1:0]                    AWBURST,
    output wire                          AWLOCK,
    output wire [3:0]                    AWCACHE,
    output wire [2:0]                    AWPROT,
    output reg                           AWVALID,
    input  wire                          AWREADY,

    // ---------------- Write data channel ------------------
    output wire [AXI_ID_WIDTH-1:0]       WID,
    output wire [AXI_DATA_WIDTH-1:0]     WDATA,
    output wire [AXI_DATA_WIDTH/8-1:0]   WSTRB,
    output wire                          WLAST,
    output reg                           WVALID,
    input  wire                          WREADY,

    // ---------------- Write response channel --------------
    input  wire [AXI_ID_WIDTH-1:0]       BID,
    input  wire [1:0]                    BRESP,
    input  wire                          BVALID,
    output wire                          BREADY,

    // ---------------- Read address channel ----------------
    output reg  [AXI_ID_WIDTH-1:0]       ARID,
    output reg  [AXI_ADDR_WIDTH-1:0]     ARADDR,
    output reg  [3:0]                    ARLEN,
    output reg  [2:0]                    ARSIZE,
    output reg  [1:0]                    ARBURST,
    output wire                          ARLOCK,
    output wire [3:0]                    ARCACHE,
    output wire [2:0]                    ARPROT,
    output reg                           ARVALID,
    input  wire                          ARREADY,

    // ---------------- Read data channel -------------------
    input  wire [AXI_ID_WIDTH-1:0]       RID,
    input  wire [AXI_DATA_WIDTH-1:0]     RDATA,
    input  wire [1:0]                    RRESP,
    input  wire                          RLAST,
    input  wire                          RVALID,
    output wire                          RREADY
);

    // Normal access, non-cacheable, unprivileged/secure/data
    assign AWLOCK  = 1'b0;
    assign AWCACHE = 4'b0000;
    assign AWPROT  = 3'b000;
    assign ARLOCK  = 1'b0;
    assign ARCACHE = 4'b0000;
    assign ARPROT  = 3'b000;

    // =================================================================
    // Write side
    //   IDLE --write_start--> ACTIVE (AW and W beats) --both done--> RESP
    //   RESP --B handshake--> IDLE
    // =================================================================
    localparam [1:0] WR_IDLE   = 2'd0;
    localparam [1:0] WR_ACTIVE = 2'd1;
    localparam [1:0] WR_RESP   = 2'd2;

    reg [1:0] wr_state;
    reg [3:0] w_beat;      // index of the beat currently on W
    reg       aw_done;     // AW handshake has completed
    reg       w_done;      // last W beat has been accepted

    wire aw_fire = AWVALID & AWREADY;
    wire w_fire  = WVALID  & WREADY;
    wire b_fire  = BVALID  & BREADY;

    // W payload comes straight from the user; WID always matches AWID.
    assign WID    = AWID;
    assign WDATA  = write_data_in;
    assign WSTRB  = write_strb_in;
    assign WLAST  = (w_beat == AWLEN);

    assign BREADY              = (wr_state == WR_RESP);
    assign write_busy          = (wr_state != WR_IDLE);
    assign write_beat_accepted = w_fire;

    wire aw_complete = aw_done | aw_fire;
    wire w_complete  = w_done  | (w_fire & WLAST);

    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn) begin
            wr_state   <= WR_IDLE;
            AWID       <= {AXI_ID_WIDTH{1'b0}};
            AWADDR     <= {AXI_ADDR_WIDTH{1'b0}};
            AWLEN      <= 4'd0;
            AWSIZE     <= 3'd0;
            AWBURST    <= 2'd0;
            AWVALID    <= 1'b0;
            WVALID     <= 1'b0;
            w_beat     <= 4'd0;
            aw_done    <= 1'b0;
            w_done     <= 1'b0;
            write_done <= 1'b0;
            write_resp <= 2'b00;
        end else begin
            write_done <= 1'b0;

            case (wr_state)
                WR_IDLE: if (write_start) begin
                    AWID     <= write_id;
                    AWADDR   <= write_addr;
                    AWLEN    <= write_len;
                    AWSIZE   <= write_size;
                    AWBURST  <= write_burst;
                    AWVALID  <= 1'b1;
                    WVALID   <= 1'b1;
                    w_beat   <= 4'd0;
                    aw_done  <= 1'b0;
                    w_done   <= 1'b0;
                    wr_state <= WR_ACTIVE;
                end

                WR_ACTIVE: begin
                    if (aw_fire) begin
                        AWVALID <= 1'b0;
                        aw_done <= 1'b1;
                    end

                    if (w_fire) begin
                        if (WLAST) begin
                            WVALID <= 1'b0;
                            w_done <= 1'b1;
                        end else begin
                            w_beat <= w_beat + 4'd1;
                        end
                    end

                    if (aw_complete && w_complete)
                        wr_state <= WR_RESP;
                end

                WR_RESP: if (b_fire) begin
                    write_resp <= BRESP;
                    write_done <= 1'b1;
                    wr_state   <= WR_IDLE;
                end

                default: wr_state <= WR_IDLE;
            endcase
        end
    end

    // =================================================================
    // Read side
    //   IDLE --read_start--> ADDR --AR handshake--> DATA --RLAST beat--> IDLE
    // =================================================================
    localparam [1:0] RD_IDLE = 2'd0;
    localparam [1:0] RD_ADDR = 2'd1;
    localparam [1:0] RD_DATA = 2'd2;

    reg [1:0] rd_state;

    wire ar_fire = ARVALID & ARREADY;
    wire r_fire  = RVALID  & RREADY;

    assign RREADY    = (rd_state == RD_DATA);
    assign read_busy = (rd_state != RD_IDLE);

    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn) begin
            rd_state        <= RD_IDLE;
            ARID            <= {AXI_ID_WIDTH{1'b0}};
            ARADDR          <= {AXI_ADDR_WIDTH{1'b0}};
            ARLEN           <= 4'd0;
            ARSIZE          <= 3'd0;
            ARBURST         <= 2'd0;
            ARVALID         <= 1'b0;
            read_data_out   <= {AXI_DATA_WIDTH{1'b0}};
            read_data_valid <= 1'b0;
            read_last       <= 1'b0;
            read_done       <= 1'b0;
            read_resp       <= 2'b00;
        end else begin
            read_data_valid <= 1'b0;
            read_last       <= 1'b0;
            read_done       <= 1'b0;

            case (rd_state)
                RD_IDLE: if (read_start) begin
                    ARID     <= read_id;
                    ARADDR   <= read_addr;
                    ARLEN    <= read_len;
                    ARSIZE   <= read_size;
                    ARBURST  <= read_burst;
                    ARVALID  <= 1'b1;
                    rd_state <= RD_ADDR;
                end

                RD_ADDR: if (ar_fire) begin
                    ARVALID  <= 1'b0;
                    rd_state <= RD_DATA;
                end

                RD_DATA: if (r_fire) begin
                    read_data_out   <= RDATA;
                    read_data_valid <= 1'b1;
                    read_last       <= RLAST;
                    read_resp       <= RRESP;
                    if (RLAST) begin
                        read_done <= 1'b1;
                        rd_state  <= RD_IDLE;
                    end
                end

                default: rd_state <= RD_IDLE;
            endcase
        end
    end

`ifndef SYNTHESIS
    // Catch illegal requests from the user side.
    localparam STRB_W = AXI_DATA_WIDTH / 8;
    always @(posedge AXI_ACLK) if (AXI_ARESETn) begin
        if (write_start && !write_busy) begin
            if ((1 << write_size) > STRB_W)
                $display("[%m] ERROR t=%0t: write_size %0d wider than bus", $time, write_size);
            if (write_burst == 2'b10 && !(write_len == 1 || write_len == 3 || write_len == 7 || write_len == 15))
                $display("[%m] ERROR t=%0t: WRAP burst needs 2/4/8/16 beats (len=%0d)", $time, write_len);
            if (write_burst == 2'b11)
                $display("[%m] ERROR t=%0t: reserved AWBURST 2'b11", $time);
        end
        if (read_start && !read_busy) begin
            if ((1 << read_size) > STRB_W)
                $display("[%m] ERROR t=%0t: read_size %0d wider than bus", $time, read_size);
            if (read_burst == 2'b10 && !(read_len == 1 || read_len == 3 || read_len == 7 || read_len == 15))
                $display("[%m] ERROR t=%0t: WRAP burst needs 2/4/8/16 beats (len=%0d)", $time, read_len);
            if (read_burst == 2'b11)
                $display("[%m] ERROR t=%0t: reserved ARBURST 2'b11", $time);
        end
        if (r_fire && RID !== ARID)
            $display("[%m] ERROR t=%0t: RID %0d != ARID %0d", $time, RID, ARID);
        if (b_fire && BID !== AWID)
            $display("[%m] ERROR t=%0t: BID %0d != AWID %0d", $time, BID, AWID);
    end
`endif

endmodule
