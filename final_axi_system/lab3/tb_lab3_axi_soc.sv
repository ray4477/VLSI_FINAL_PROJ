`timescale 1ns / 1ps

`ifdef LAB3_INTERCONNECT_VERILOG_AXI
    `define LAB3_IMPL_NAME "verilog_axi"
`elsif LAB3_INTERCONNECT_WB2AXIP
    `define LAB3_IMPL_NAME "wb2axip"
`else
    `define LAB3_IMPL_NAME "axi3_project"
`endif

module tb_lab3_axi_soc;
    reg clk = 0;
    reg resetn = 0;
    wire bus_error;
    localparam [31:0] RAM_TEST_ADDR = 32'h0000_0200;
    localparam integer LAB_LOOP_WORD = 82;

    lab3_axi_soc #(.RAM_INIT_FILE("mem.data")) dut (
        .clk(clk), .resetn(resetn), .test(1'b0), .scanin(1'b0),
        .scanout(), .bus_error(bus_error)
    );

    always #1 clk = ~clk;

    integer i;
    initial begin
        // Match the course testbench's architectural register initialization.
        for (i = 0; i < 24; i = i + 1)
            dut.cpu.DP.regfile.STRUCT.regfile.mem_array[i] = 0;
        dut.cpu.DP.regfile.STRUCT.SVC13.Q_temp = 0;
        dut.cpu.DP.regfile.STRUCT.IRQ13.Q_temp = 0;
        dut.cpu.DP.regfile.STRUCT.pcAddr.Q_temp = 0;

        // Replace the example's final loop with a word store/load and loop again.
        #1;
        if (dut.ram.mem[LAB_LOOP_WORD] !== 32'heaff_fffe)
            $fatal(1, "Expected the 83-word Lab 3 Part B image from lab3/images");
        dut.ram.mem[LAB_LOOP_WORD]     = 32'he3a0_8c02; // MOV R8, #0x200
        dut.ram.mem[LAB_LOOP_WORD + 1] = 32'he3a0_405a; // MOV R4, #0x5A
        dut.ram.mem[LAB_LOOP_WORD + 2] = 32'he588_4000; // STR R4, [R8]
        dut.ram.mem[LAB_LOOP_WORD + 3] = 32'he598_5000; // LDR R5, [R8]
        dut.ram.mem[LAB_LOOP_WORD + 4] = 32'heaff_fffe; // B .

        repeat (4) @(negedge clk);
        resetn = 1;
    end

    integer cycle_count = 0;
    integer accelerator_writes = 0;
    integer accelerator_pops = 0;
    always @(posedge clk) begin
        if (resetn)
            cycle_count <= cycle_count + 1;
        if (bus_error)
            $fatal(1, "AXI response error at ARM address %h", dut.arm_addr);
        if (dut.accelerator.select_write)
            accelerator_writes <= accelerator_writes + 1;
        if (dut.accelerator.select_read && dut.accelerator.peripheral_reg == 4)
            accelerator_pops <= accelerator_pops + 1;
    end

    initial begin
        wait (dut.cpu.DP.regfile.STRUCT.regfile.mem_array[5] === 32'h0000_005a);
        if (dut.cpu.DP.regfile.STRUCT.regfile.mem_array[1] !== 32'h0000_3f4c ||
            dut.cpu.DP.regfile.STRUCT.regfile.mem_array[2] !== 32'hffff_ffb1)
            $fatal(1, "ARM registers do not contain the expected TinyML results");
        if (accelerator_writes != 8 || accelerator_pops != 2)
            $fatal(1, "Unexpected TinyML write/pop counts %0d/%0d",
                   accelerator_writes, accelerator_pops);
        if (dut.ram.mem[RAM_TEST_ADDR >> 2] !== 32'h0000_005a)
            $fatal(1, "RAM did not retain the ARM store");
        $display("PASS: ARM boot, TinyML results, and AXI RAM store/load (interconnect=%0s, cycles=%0d)",
                 `LAB3_IMPL_NAME, cycle_count);
        $finish;
    end

    initial begin
        #50000;
        $fatal(1, "Timed out waiting for the ARM/TinyML/RAM program");
    end
endmodule
