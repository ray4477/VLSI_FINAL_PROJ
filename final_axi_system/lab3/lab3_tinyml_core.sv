// Adapted from Lab 3 Part B rtl/tinyml.sv to expose transaction readiness.
module lab3_tinyml_core (
    input  logic        PCLK,
    input  logic        PSEL,
    input  logic        PWRITE,
    input  logic [31:0] PWDATA,
    input  logic [25:0] PADDR,
    input  logic        CLEAR_B,
    output logic [31:0] PRDATA,
    output logic        tinyml_afull, tinyml_wfull,
    output logic        command_ready, result_empty
);
    // Bus decode
    logic bus_read, status_read, command_push, busy;

    // FIFO signals
    logic a_wr_en, w_wr_en, acc_wr_en;
    logic a_rd_en, w_rd_en, acc_rd_en;
    logic a_full, w_full, acc_full;
    logic a_empty, w_empty, acc_empty;
    logic [31:0] a_data_out, w_data_out, mac_result, bus_out;

    // MAC controls
    logic mac_valid, clear;

    // FSM and command buffer
    typedef enum logic [1:0] {IDLE, LOAD, COMPUTE, DONE} state_t;
    state_t state, next_state;

    logic [1:0] cmd_buf, cur_len, cnt;
    logic       cmd_pending;
    logic       consume, accept;

    mac_lane mac (PCLK, CLEAR_B, mac_valid, clear, a_data_out, w_data_out, mac_result);

    synchronous_fifo A   (PCLK, CLEAR_B, a_wr_en,   a_rd_en,   PWDATA,     a_data_out, a_full,   a_empty);
    synchronous_fifo W   (PCLK, CLEAR_B, w_wr_en,   w_rd_en,   PWDATA,     w_data_out, w_full,   w_empty);
    synchronous_fifo ACC (PCLK, CLEAR_B, acc_wr_en, acc_rd_en, mac_result, bus_out,    acc_full, acc_empty);

    assign tinyml_afull = a_full;
    assign tinyml_wfull = w_full;
    assign command_ready = !cmd_pending || consume;
    assign result_empty = acc_empty;

    // ---------------- Bus decode ----------------
    assign a_wr_en      = PSEL && PWRITE  && (PADDR[2:0] == 3'b000) && CLEAR_B;
    assign w_wr_en      = PSEL && PWRITE  && (PADDR[2:0] == 3'b001) && CLEAR_B;
    assign command_push = PSEL && PWRITE  && (PADDR[2:0] == 3'b010) && CLEAR_B;
    assign status_read  = PSEL && !PWRITE && (PADDR[2:0] == 3'b011) && CLEAR_B;
    assign bus_read     = PSEL && !PWRITE && (PADDR[2:0] == 3'b100) && CLEAR_B;
    assign acc_rd_en    = bus_read;

    // ---------------- Command buffer (size 1) ----------------
    // The pending command moves to cur_len when the FSM is in IDLE or DONE.
    // A new command can be accepted on that same edge; otherwise it is dropped if the buffer is full.
    assign consume = cmd_pending && (state == IDLE || state == DONE);
    assign accept  = command_push && command_ready;

    // ---------------- FSM next-state ----------------
    always_comb begin
        next_state = state;
        case (state)
            IDLE:    if (cmd_pending) next_state = LOAD;
            LOAD:                     next_state = COMPUTE;
            COMPUTE: if (cnt == 0)    next_state = DONE;
            DONE:    next_state = cmd_pending ? LOAD : IDLE;
        endcase
    end

    // ---------------- State, buffer, counter ----------------
    always_ff @(posedge PCLK) begin
        if (!CLEAR_B) begin
            state       <= IDLE;
            cmd_pending <= 1'b0;
            cmd_buf     <= '0;
            cur_len     <= '0;
            cnt         <= '0;
        end else begin
            state <= next_state;

            if (consume) begin
                cur_len     <= cmd_buf;
                cmd_pending <= 1'b0;
            end
            if (accept) begin                  // wins over consume's clear
                cmd_buf     <= PWDATA[1:0];
                cmd_pending <= 1'b1;
            end

            if (state == LOAD)                     cnt <= cur_len;
            else if (state == COMPUTE && cnt != 0) cnt <= cnt - 1'b1;
        end
    end

    // ---------------- Outputs from state ----------------
    assign mac_valid = (state == COMPUTE);
    assign a_rd_en   = mac_valid;
    assign w_rd_en   = mac_valid;
    assign acc_wr_en = (state == DONE);
    assign clear     = (state == DONE);
    assign busy      = (state == LOAD) || (state == COMPUTE);

    // ---------------- Read data ----------------
    assign PRDATA = (PSEL && !PWRITE) ? (status_read ? {29'b0, acc_full, acc_empty, busy} : bus_out) : 32'bz;
endmodule
