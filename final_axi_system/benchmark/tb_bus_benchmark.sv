`timescale 1ns/1ps

module tb_bus_benchmark;
    localparam GROUPS = 32;
    localparam CLOCK_PERIOD = 10;
    reg clk = 0;
    reg resetn = 0;
    always #(CLOCK_PERIOD / 2) clk = !clk;

    reg wishbone;
    reg stall_mode = 0;
    integer phase = 0;
    always @(posedge clk) begin
        if (!resetn || !stall_mode || phase == 7) phase <= 0;
        else phase <= phase + 1;
    end
    // Two consecutive blocked cycles out of every eight.
    wire service = !stall_mode || phase < 6;

    reg [1:0] awvalid = 0, wvalid = 0, wlast = 0, arvalid = 0;
    reg [1:0][31:0] awaddr = 0, araddr = 0, wdata = 0;
    reg [1:0][3:0] awlen = 0, arlen = 0;
    wire [1:0] awready, wready, bvalid, arready, rvalid, rlast;
    wire [1:0][3:0] bid, rid;
    wire [1:0][1:0] bresp, rresp;
    wire [1:0][31:0] rdata;

    wire [3:0] s_awvalid, s_wvalid, s_wlast, s_bready, s_arvalid, s_rready;
    wire [3:0][31:0] s_awaddr, s_araddr, s_wdata;
    wire [3:0][4:0] s_awid, s_arid;
    wire [3:0][3:0] s_arlen;
    wire s_awready, s_wready, s_bvalid, s_arready, s_rvalid, s_rlast;
    wire [4:0] s_bid, s_rid;
    wire [31:0] s_rdata;

`ifdef BENCH_INTERCONNECT_VERILOG_AXI
    `define BENCH_AXI_IMPL_NAME "verilog_axi"
    verilog_axi_interconnect_adapter #(.NM(2), .NS(4)) axi (
`elsif BENCH_INTERCONNECT_WB2AXIP
    `define BENCH_AXI_IMPL_NAME "wb2axip"
    wb2axip_interconnect_adapter #(.NM(2), .NS(4)) axi (
`else
    `define BENCH_AXI_IMPL_NAME "axi3_project"
    axi_mm_interconnect #(.NM(2), .NS(4)) axi (
`endif
        .AXI_ACLK(clk), .AXI_ARESETn(resetn),
        .M_AXI_AWID(8'h21), .M_AXI_AWADDR(awaddr), .M_AXI_AWLEN(awlen),
        .M_AXI_AWSIZE({2{3'd2}}), .M_AXI_AWBURST({2{2'b01}}),
        .M_AXI_AWLOCK(2'b0), .M_AXI_AWCACHE(8'b0), .M_AXI_AWPROT(6'b0),
        .M_AXI_AWVALID(awvalid), .M_AXI_AWREADY(awready),
        .M_AXI_WID(8'h21), .M_AXI_WDATA(wdata), .M_AXI_WSTRB(8'hff),
        .M_AXI_WLAST(wlast), .M_AXI_WVALID(wvalid), .M_AXI_WREADY(wready),
        .M_AXI_BID(bid), .M_AXI_BRESP(bresp), .M_AXI_BVALID(bvalid), .M_AXI_BREADY(2'b11),
        .M_AXI_ARID(8'h21), .M_AXI_ARADDR(araddr), .M_AXI_ARLEN(arlen),
        .M_AXI_ARSIZE({2{3'd2}}), .M_AXI_ARBURST({2{2'b01}}),
        .M_AXI_ARLOCK(2'b0), .M_AXI_ARCACHE(8'b0), .M_AXI_ARPROT(6'b0),
        .M_AXI_ARVALID(arvalid), .M_AXI_ARREADY(arready),
        .M_AXI_RID(rid), .M_AXI_RDATA(rdata), .M_AXI_RRESP(rresp),
        .M_AXI_RLAST(rlast), .M_AXI_RVALID(rvalid), .M_AXI_RREADY(2'b11),
        .S_AXI_AWID(s_awid), .S_AXI_AWADDR(s_awaddr),
        .S_AXI_AWVALID(s_awvalid), .S_AXI_AWREADY({3'b0, s_awready}),
        .S_AXI_WDATA(s_wdata), .S_AXI_WLAST(s_wlast),
        .S_AXI_WVALID(s_wvalid), .S_AXI_WREADY({3'b0, s_wready}),
        .S_AXI_BID({15'b0, s_bid}), .S_AXI_BRESP(8'b0),
        .S_AXI_BVALID({3'b0, s_bvalid}), .S_AXI_BREADY(s_bready),
        .S_AXI_ARID(s_arid), .S_AXI_ARADDR(s_araddr), .S_AXI_ARLEN(s_arlen),
        .S_AXI_ARVALID(s_arvalid), .S_AXI_ARREADY({3'b0, s_arready}),
        .S_AXI_RID({15'b0, s_rid}), .S_AXI_RDATA({96'b0, s_rdata}), .S_AXI_RRESP(8'b0),
        .S_AXI_RLAST({3'b0, s_rlast}), .S_AXI_RVALID({3'b0, s_rvalid}), .S_AXI_RREADY(s_rready)
    );

    benchmark_axi_target axi_ram (
        .clk(clk), .resetn(resetn), .service(service),
        .awid(s_awid[0]), .awaddr(s_awaddr[0]), .awvalid(s_awvalid[0]), .awready(s_awready),
        .wdata(s_wdata[0]), .wvalid(s_wvalid[0]), .wlast(s_wlast[0]), .wready(s_wready),
        .bid(s_bid), .bvalid(s_bvalid), .bready(s_bready[0]),
        .arid(s_arid[0]), .araddr(s_araddr[0]), .arlen(s_arlen[0]),
        .arvalid(s_arvalid[0]), .arready(s_arready),
        .rid(s_rid), .rdata(s_rdata), .rvalid(s_rvalid), .rlast(s_rlast), .rready(s_rready[0])
    );

    reg [1:0] wb_cyc = 0, wb_stb = 0, wb_we = 0;
    reg [1:0][31:0] wb_addr, wb_write_data;
    wire [1:0] wb_stall, wb_ack;
    wire [31:0] wb_read_data;

    benchmark_wishbone_target wb_ram (
        .clk(clk), .resetn(resetn), .service(service), .cyc(wb_cyc), .stb(wb_stb), .we(wb_we),
        .addr(wb_addr), .write_data(wb_write_data), .stall(wb_stall), .ack(wb_ack),
        .read_data(wb_read_data)
    );

    function automatic integer cycle_now();
        return int'($time / CLOCK_PERIOD);
    endfunction

    function automatic [31:0] word_data(input integer seed, input integer address);
        return 32'hace00000 ^ (seed << 13) ^ address;
    endfunction

    // Launches on the falling edge before the first sampled request cycle.
    // Returns the inclusive number of sampled cycles through the last response.
    task automatic transfer(
        input integer m, address, words, seed,
        input bit writing,
        output integer latency
    );
        integer first_cycle, completed, issued;
        bit address_sent;
        @(negedge clk);
        first_cycle = cycle_now();
        completed = 0;
        issued = 0;
        address_sent = 0;
        if (wishbone) begin
            wb_cyc[m] = 1;
            wb_stb[m] = 1;
            wb_we[m] = writing;
            wb_addr[m] = address;
            wb_write_data[m] = word_data(seed, address);
        end else if (writing) begin
            awaddr[m] = address;
            awlen[m] = words - 1;
            awvalid[m] = 1;
            wdata[m] = word_data(seed, address);
            wlast[m] = (words == 1);
            wvalid[m] = 1;
        end else begin
            araddr[m] = address;
            arlen[m] = words - 1;
            arvalid[m] = 1;
        end

        while (completed < words) begin
            @(posedge clk);
            if (wishbone) begin
                if (wb_stb[m] && !wb_stall[m]) issued++;
                if (wb_ack[m]) begin
                    if (issued <= completed)
                        $fatal(1, "Unexpected Wishbone ACK for master %0d", m);
                    if (!writing && wb_read_data !== word_data(seed, address + 4 * completed))
                        $fatal(1, "Wishbone read mismatch for master %0d at byte address %h", m,
                               address + 4 * completed);
                    completed++;
                end
            end else if (writing) begin
                if (awvalid[m] && awready[m]) address_sent = 1;
                if (wvalid[m] && wready[m]) issued++;
                if (bvalid[m]) begin
                    if (!address_sent || issued != words || bresp[m] !== 2'b00 || bid[m] !== (m + 1))
                        $fatal(1, "Invalid AXI write response for master %0d", m);
                    completed = words;
                end
            end else begin
                if (arvalid[m] && arready[m]) address_sent = 1;
                if (rvalid[m]) begin
                    if (!address_sent || rresp[m] !== 2'b00 || rid[m] !== (m + 1) ||
                        rlast[m] !== (completed == words - 1) ||
                        rdata[m] !== word_data(seed, address + 4 * completed))
                        $fatal(1, "Invalid AXI read response for master %0d at byte address %h", m,
                               address + 4 * completed);
                    completed++;
                end
            end
            latency = cycle_now() - first_cycle + 1;
            if (latency > 4096)
                $fatal(1, "Transfer timeout for master %0d at byte address %h", m, address);

            @(negedge clk);
            if (wishbone) begin
                wb_stb[m] = issued < words;
                wb_addr[m] = address + 4 * issued;
                wb_write_data[m] = word_data(seed, address + 4 * issued);
                wb_cyc[m] = completed < words;
            end else if (writing) begin
                awvalid[m] = !address_sent;
                wvalid[m] = issued < words;
                wlast[m] = issued == words - 1;
                wdata[m] = word_data(seed, address + 4 * issued);
            end else begin
                arvalid[m] = !address_sent;
            end
        end
    endtask

    function automatic integer group_address(input integer m, group_index, words);
        return m * 4096 + group_index * words * 4;
    endfunction

    integer min_cycles [0:1], sum_cycles [0:1], max_cycles [0:1], finish_cycle [0:1];

    task automatic stream(input integer m, words, seed, input bit writing);
        integer latency;
        for (integer group_index = 0; group_index < GROUPS; group_index++) begin
            transfer(m, group_address(m, group_index, words), words, seed, writing, latency);
            if (min_cycles[m] == 0 || latency < min_cycles[m]) min_cycles[m] = latency;
            if (latency > max_cycles[m]) max_cycles[m] = latency;
            sum_cycles[m] += latency;
        end
        finish_cycle[m] = cycle_now() - 1;
    endtask

    task automatic workload(
        input string name,
        input integer masters, words, seed,
        input bit write0, write1, stalled
    );
        integer latency, start_cycle, end_cycle, write_bytes, read_bytes;
        // Seed read streams through the bus before the timed interval.
        for (integer m = 0; m < masters; m++) begin
            if (!(m == 0 ? write0 : write1)) begin
                for (integer group_index = 0; group_index < GROUPS; group_index++)
                    transfer(m, group_address(m, group_index, words), words, seed, 1, latency);
            end
        end
        for (integer m = 0; m < 2; m++) begin
            min_cycles[m] = 0;
            sum_cycles[m] = 0;
            max_cycles[m] = 0;
            finish_cycle[m] = 0;
        end

        stall_mode = stalled;
        start_cycle = cycle_now() + 1;
        fork
            stream(0, words, seed, write0);
            if (masters == 2) stream(1, words, seed, write1);
        join
        end_cycle = finish_cycle[0] > finish_cycle[1] ? finish_cycle[0] : finish_cycle[1];
        stall_mode = 0;

        // Verify write streams through the bus after the timed interval.
        for (integer m = 0; m < masters; m++) begin
            if (m == 0 ? write0 : write1) begin
                for (integer group_index = 0; group_index < GROUPS; group_index++)
                    transfer(m, group_address(m, group_index, words), words, seed, 0, latency);
            end
        end
        write_bytes = (int'(write0) + ((masters == 2) ? int'(write1) : 0)) * GROUPS * words * 4;
        read_bytes = masters * GROUPS * words * 4 - write_bytes;

        $display("BENCH,%0s,%0s,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",
                 wishbone ? "wishbone_b4_reference" : `BENCH_AXI_IMPL_NAME, name, masters, words,
                 GROUPS, int'(stalled), end_cycle - start_cycle + 1, read_bytes, write_bytes,
                 min_cycles[0], sum_cycles[0], max_cycles[0],
                 min_cycles[1], sum_cycles[1], max_cycles[1]);
    endtask

    initial begin
        wishbone = $test$plusargs("wishbone");
        repeat (4) @(negedge clk);
        resetn = 1;
        workload("single_read",      1,  1, 1, 0, 0, 0);
        workload("single_write",     1,  1, 2, 1, 0, 0);
        workload("sequential_read",  1, 16, 3, 0, 0, 0);
        workload("sequential_write", 1, 16, 4, 1, 0, 0);
        workload("contended_read",   2, 16, 5, 0, 0, 0);
        workload("contended_write",  2, 16, 6, 1, 1, 0);
        workload("mixed",            2, 16, 7, 0, 1, 0);
        workload("mixed_stalled",    2, 16, 8, 0, 1, 1);
        $display("BENCH_PASS");
        $finish;
    end
endmodule
