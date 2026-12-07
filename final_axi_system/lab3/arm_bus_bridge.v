`timescale 1ns / 1ps

// Run AXI on the free-running clock. The ARM uses two non-overlapping
// phases and consumes read data at the rising edge of phi1.
module arm_bus_bridge (
    input  wire        clk,
    input  wire        resetn,
    output reg         arm_resetn,
    output reg         phi1,
    output reg         phi2,
    input  wire [25:0] arm_addr,
    input  wire        arm_read,
    input  wire        arm_write,
    inout  wire [31:0] arm_data,
    output wire        read_start,
    output wire        write_start,
    output wire [31:0] axi_addr,
    output reg  [31:0] write_data,
    input  wire        read_done,
    input  wire [31:0] read_data,
    input  wire [1:0]  read_resp,
    input  wire        write_done,
    input  wire [1:0]  write_resp,
    output reg         bus_error
);
    localparam [2:0] CHECK_READ = 3'd0, WAIT_READ = 3'd1, START_PHI1 = 3'd2,
                     HIGH_PHI1 = 3'd3, CHECK_WRITE = 3'd4, WAIT_WRITE = 3'd5,
                     START_PHI2 = 3'd6, HIGH_PHI2 = 3'd7;

    reg [2:0] state;
    reg [3:0] phase_ticks;
    reg [1:0] boot_cycles;
    reg [31:0] latched_read;
    reg drive_read;

    wire ram_hit = (arm_addr[25:16] == 10'b0);
    wire tinyml_hit = (arm_addr >= 26'h0010000 && arm_addr <= 26'h0010004);

    // Lab software addresses TinyML registers a byte apart. Give each a
    // naturally aligned AXI word in interconnect region 1.
    wire [31:0] mapped_addr = ram_hit ? {6'b0, arm_addr[25:2], 2'b0} :
                              tinyml_hit ? 32'h4000_0000 + {27'b0, arm_addr[2:0], 2'b0} :
                                           32'h4000_0020;
    assign read_start = (state == CHECK_READ) && arm_resetn && arm_read;
    // Write data is captured at CHECK_WRITE, before the AXI command starts.
    reg launch_write;
    reg [31:0] write_addr;
    assign write_start = launch_write;

    // Keep the response on the bus through phi1. The ARM may begin driving
    // the bus during that phase when its registered write control changes.
    assign arm_data = (drive_read && !arm_write) ? latched_read : 32'bz;

    // AXI master samples write_addr one clock after CHECK_WRITE.
    assign axi_addr = write_start ? write_addr : mapped_addr;

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            state <= CHECK_READ;
            phase_ticks <= 0;
            boot_cycles <= 0;
            arm_resetn <= 0;
            phi1 <= 0;
            phi2 <= 0;
            latched_read <= 0;
            drive_read <= 0;
            launch_write <= 0;
            write_addr <= 0;
            write_data <= 0;
            bus_error <= 0;
        end else begin
            launch_write <= 0;
            case (state)
                CHECK_READ: state <= read_start ? WAIT_READ : START_PHI1;

                WAIT_READ: if (read_done) begin
                    latched_read <= (read_resp == 0) ? read_data : 32'b0;
                    drive_read <= 1;
                    if (read_resp != 0) bus_error <= 1;
                    state <= START_PHI1;
                end

                START_PHI1: begin
                    phi1 <= 1;
                    phase_ticks <= 4'd11;
                    state <= HIGH_PHI1;
                end

                HIGH_PHI1: if (phase_ticks == 0) begin
                    phi1 <= 0;
                    drive_read <= 0;
                    state <= CHECK_WRITE;
                end else begin
                    phase_ticks <= phase_ticks - 1'b1;
                end

                CHECK_WRITE: if (arm_resetn && arm_write) begin
                    write_addr <= mapped_addr;
                    write_data <= arm_data;
                    launch_write <= 1;
                    state <= WAIT_WRITE;
                end else begin
                    state <= START_PHI2;
                end

                WAIT_WRITE: if (write_done) begin
                    if (write_resp != 0) bus_error <= 1;
                    state <= START_PHI2;
                end

                START_PHI2: begin
                    phi2 <= 1;
                    phase_ticks <= 4'd11;
                    state <= HIGH_PHI2;
                end

                HIGH_PHI2: if (phase_ticks == 0) begin
                    phi2 <= 0;
                    if (!arm_resetn) begin
                        boot_cycles <= boot_cycles + 1'b1;
                        if (boot_cycles == 1) arm_resetn <= 1;
                    end
                    state <= CHECK_READ;
                end else begin
                    phase_ticks <= phase_ticks - 1'b1;
                end
            endcase
        end
    end
endmodule
