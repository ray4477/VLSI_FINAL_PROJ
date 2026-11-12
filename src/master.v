
module axi3_master#(

    parameter AXI_ADDR_WIDTH = 32,
    parameter AXI_DATA_WIDTH = 32,
    parameter AXI_ID_WIDTH = 4
)(

    //input signals
    
    input wire AXI_ACLK,
    input wire AXI_ARESETn,



    // User interface
    input wire        write_start,
    input wire        read_start,
    input wire [AXI_ADDR_WIDTH - 1:0] addr_in,
    input wire [AXI_DATA_WIDTH - 1:0] write_data_in,
    output reg [AXI_DATA_WIDTH - 1:0] read_data_out,
    output reg        write_done,
    output reg        read_done,

    // Write address channel
    output reg [31:0] AWADDR,
    output wire [3:0] AWID,
    output reg        AWVALID,
    input  wire       AWREADY,

    // Write data channel
    output reg [31:0] WDATA,
    output wire [3:0] WID,
    output wire [3:0] WSTRB,
    output reg        WVALID,
    input  wire       WREADY,
    output wire       WLAST,

    // Write response channel
    input  wire [3:0] BID,
    input  wire [1:0] BRESP,
    input  wire       BVALID,
    output wire      BREADY,

    // Read address channel
    output reg [31:0] ARADDR,
    output wire [3:0] ARID,
    output reg        ARVALID,
    input  wire       ARREADY,

    // Read data channel
    input  wire [3:0] RID,
    input  wire [31:0] RDATA,
    input  wire [1:0] RRESP,
    input  wire       RLAST,
    input  wire       RVALID,
    output wire      RREADY
);

    // Simplification: fixed transaction ID 0
    assign AWID = 4'd0;
    assign WID  = 4'd0;
    assign ARID = 4'd0;

    // Single-beat transfers
    assign WSTRB = 4'b1111;
    assign WLAST = 1'b1;

    // Write FSM
    localparam WR_IDLE = 2'd0;
    localparam WR_SEND = 2'd1;
    localparam WR_RESP = 2'd2;

    reg [1:0] wr_state;

    assign BREADY = (wr_state == WR_RESP);

    //on every rising clock edge check signals
    //fsm
    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn) begin
            wr_state   <= WR_IDLE;
            AWVALID    <= 0;
            WVALID     <= 0;
            AWADDR     <= 0;
            WDATA      <= 0;
            write_done <= 0;
        end else begin
            write_done <= 0;

            // depending o
            case (wr_state)
                WR_IDLE: begin
                    if (write_start) begin
                        AWADDR  <= addr_in;
                        WDATA   <= write_data_in;
                        AWVALID <= 1;
                        WVALID  <= 1;
                        wr_state <= WR_SEND;
                    end
                end

                WR_SEND: begin
                    if (AWVALID && AWREADY)
                        AWVALID <= 0;

                    if (WVALID && WREADY)
                        WVALID <= 0;

                    if (!AWVALID && !WVALID)
                        wr_state <= WR_RESP;
                end

                WR_RESP: begin
                    if (BVALID && BREADY) begin
                        write_done <= 1;
                        wr_state <= WR_IDLE;
                    end
                end

                default: wr_state <= WR_IDLE;
            endcase
        end
    end

    // Read FSM
    localparam RD_IDLE = 2'd0;
    localparam RD_ADDR = 2'd1;
    localparam RD_DATA = 2'd2;

    reg [1:0] rd_state;

    assign RREADY = (rd_state == RD_DATA);

    always @(posedge AXI_ACLK or negedge AXI_ARESETn) begin
        if (!AXI_ARESETn) begin
            rd_state      <= RD_IDLE;
            ARVALID       <= 0;
            ARADDR        <= 0;
            read_data_out <= 0;
            read_done     <= 0;
        end else begin
            read_done <= 0;

            case (rd_state)
                RD_IDLE: begin
                    if (read_start) begin
                        ARADDR   <= addr_in;
                        ARVALID  <= 1;
                        rd_state <= RD_ADDR;
                    end
                end

                RD_ADDR: begin
                    if (ARVALID && ARREADY) begin
                        ARVALID <= 0;
                        rd_state <= RD_DATA;
                    end
                end

                RD_DATA: begin
                    if (RVALID && RREADY) begin
                        read_data_out <= RDATA;

                        if (RLAST) begin
                            read_done <= 1;
                            rd_state <= RD_IDLE;
                        end
                    end
                end

                default: rd_state <= RD_IDLE;
            endcase
        end
    end

endmodule

