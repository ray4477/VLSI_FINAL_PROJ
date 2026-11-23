`timescale 1ns / 1ps
`ifndef MM_TEST_NM
 `define MM_TEST_NM 2
`endif
// End-to-end verification using REAL teammate axi3_master and axi3_slave
// instances through our parameterized five-channel interconnect.
module tb_axi_full_system;
    localparam NM = `MM_TEST_NM;
    localparam NS = 4;
    localparam AW = 32;
    localparam DW = 32;
    localparam IW = 4;
    localparam SW = DW/8;
    localparam BEATS_PER_MASTER = 16;

    reg clk = 0;
    reg rst_n = 0;
    always #5 clk = ~clk;

    reg [NM-1:0] write_start = 0, read_start = 0;
    reg [NM*AW-1:0] write_addr = 0, read_addr = 0;
    reg [NM*4-1:0] write_len = 0, read_len = 0;
    reg [NM*3-1:0] write_size = 0, read_size = 0;
    reg [NM*2-1:0] write_burst = 0, read_burst = 0;
    reg [NM*IW-1:0] write_id = 0, read_id = 0;
    wire [NM*DW-1:0] write_data_in;
    wire [NM*SW-1:0] write_strb_in;
    wire [NM-1:0] write_beat_accepted, write_busy, write_done;
    wire [NM*2-1:0] write_resp;
    wire [NM*DW-1:0] read_data_out;
    wire [NM-1:0] read_data_valid, read_last, read_busy, read_done;
    wire [NM*2-1:0] read_resp;

    reg [DW-1:0] wbuf [0:NM*BEATS_PER_MASTER-1];
    reg [DW-1:0] rbuf [0:NM*BEATS_PER_MASTER-1];
    integer widx [0:NM-1];
    integer ridx [0:NM-1];
    integer wdone_cnt [0:NM-1];
    integer rdone_cnt [0:NM-1];
    integer rlast_cnt [0:NM-1];
    reg [3:0] expected_rlen [0:NM-1];
    integer pass = 0, fail = 0;

    genvar gm;
    generate for (gm=0; gm<NM; gm=gm+1) begin : DATA_SOURCE
        assign write_data_in[gm*DW +: DW] = wbuf[gm*BEATS_PER_MASTER + widx[gm]];
        assign write_strb_in[gm*SW +: SW] = {SW{1'b1}};
    end endgenerate

    axi_full_system #(.AXI_ADDR_WIDTH(AW), .AXI_DATA_WIDTH(DW),
                      .AXI_ID_WIDTH(IW), .NM(NM), .NS(NS)) dut (
        .AXI_ACLK(clk), .AXI_ARESETn(rst_n),
        .write_start(write_start), .write_addr(write_addr),
        .write_len(write_len), .write_size(write_size),
        .write_burst(write_burst), .write_id(write_id),
        .write_data_in(write_data_in), .write_strb_in(write_strb_in),
        .write_beat_accepted(write_beat_accepted),
        .write_busy(write_busy), .write_done(write_done),
        .write_resp(write_resp),
        .read_start(read_start), .read_addr(read_addr),
        .read_len(read_len), .read_size(read_size),
        .read_burst(read_burst), .read_id(read_id),
        .read_data_out(read_data_out), .read_data_valid(read_data_valid),
        .read_last(read_last), .read_busy(read_busy),
        .read_done(read_done), .read_resp(read_resp)
    );

    // Sample accepted W beats at active edge; master advances on same edge.
    integer m;
    always @(posedge clk) if (rst_n) begin
        for (m=0; m<NM; m=m+1)
            if (write_beat_accepted[m]) widx[m] <= widx[m] + 1;
    end

    // Master read_data_valid/write_done/read_done are registered pulses.
    // Sample at falling edge after nonblocking updates have settled.
    integer n;
    always @(negedge clk) if (rst_n) begin
        for (n=0; n<NM; n=n+1) begin
            if (read_data_valid[n]) begin
                if (ridx[n] < BEATS_PER_MASTER)
                    rbuf[n*BEATS_PER_MASTER + ridx[n]] = read_data_out[n*DW +: DW];
                else begin
                    fail = fail + 1;
                    $display("FAIL: extra R beat for master %0d",n);
                end
                if (read_last[n] !== (ridx[n] == expected_rlen[n])) begin
                    fail = fail + 1;
                    $display("FAIL: incorrect RLAST for master %0d beat %0d",n,ridx[n]);
                end
                if (read_resp[n*2 +: 2] !== 2'b00) begin
                    fail = fail + 1;
                    $display("FAIL: RRESP for master %0d",n);
                end
                if (read_last[n]) rlast_cnt[n] = rlast_cnt[n] + 1;
                ridx[n] = ridx[n] + 1;
            end
            if (read_done[n]) rdone_cnt[n] = rdone_cnt[n] + 1;
            if (write_done[n]) begin
                if (write_resp[n*2 +: 2] !== 2'b00) begin
                    fail = fail + 1;
                    $display("FAIL: BRESP for master %0d",n);
                end
                wdone_cnt[n] = wdone_cnt[n] + 1;
            end
        end
    end

    task check;
        input [8*96-1:0] message;
        input condition;
        begin
            if (condition === 1'b1) pass = pass + 1;
            else begin
                fail = fail + 1;
                $display("FAIL: %0s",message);
            end
        end
    endtask

    task setup_write;
        input integer master_idx;
        input [AW-1:0] address;
        input [3:0] beats_minus_one;
        input [DW-1:0] data_base;
        integer j;
        begin
            if (write_busy[master_idx] !== 1'b0) begin
                fail=fail+1; $display("FAIL: master %0d busy at new write",master_idx);
            end
            write_addr[master_idx*AW +: AW] = address;
            write_len[master_idx*4 +: 4] = beats_minus_one;
            write_size[master_idx*3 +: 3] = 3'd2;
            write_burst[master_idx*2 +: 2] = 2'b01; // INCR
            write_id[master_idx*IW +: IW] = 4'd3; // same original ID across masters
            widx[master_idx] = 0;
            for (j=0; j<BEATS_PER_MASTER; j=j+1)
                wbuf[master_idx*BEATS_PER_MASTER+j] = data_base + j;
        end
    endtask

    task setup_read;
        input integer master_idx;
        input [AW-1:0] address;
        input [3:0] beats_minus_one;
        integer j;
        begin
            if (read_busy[master_idx] !== 1'b0) begin
                fail=fail+1; $display("FAIL: master %0d busy at new read",master_idx);
            end
            read_addr[master_idx*AW +: AW] = address;
            read_len[master_idx*4 +: 4] = beats_minus_one;
            read_size[master_idx*3 +: 3] = 3'd2;
            read_burst[master_idx*2 +: 2] = 2'b01;
            read_id[master_idx*IW +: IW] = 4'd3;
            expected_rlen[master_idx] = beats_minus_one;
            ridx[master_idx] = 0;
            for(j=0;j<BEATS_PER_MASTER;j=j+1)
                rbuf[master_idx*BEATS_PER_MASTER+j] = 32'hDEAD_DEAD;
        end
    endtask

    task wait_all_writes;
        input integer done_target;
        integer t,k;
        reg ready;
        begin
            t=0; ready=0;
            while(!ready && t<1000) begin
                @(posedge clk); #1;
                ready=1;
                for(k=0;k<NM;k=k+1)
                    if(wdone_cnt[k]<done_target) ready=0;
                t=t+1;
            end
            check("all write responses delivered",ready);
        end
    endtask

    task wait_all_reads;
        input integer done_target;
        integer t,k;
        reg ready;
        begin
            t=0; ready=0;
            while(!ready && t<1000) begin
                @(posedge clk); #1;
                ready=1;
                for(k=0;k<NM;k=k+1)
                    if(rdone_cnt[k]<done_target) ready=0;
                t=t+1;
            end
            check("all read bursts delivered",ready);
        end
    endtask

    task check_readback;
        input integer master_idx;
        input integer beats;
        input [DW-1:0] data_base;
        integer j;
        begin
            if(ridx[master_idx] !== beats) begin
                fail=fail+1;
                $display("FAIL: master %0d read %0d beats, expected %0d", master_idx,ridx[master_idx],beats);
            end else pass=pass+1;
            if(rlast_cnt[master_idx] < 1) begin
                fail=fail+1; $display("FAIL: master %0d missing RLAST",master_idx);
            end else pass=pass+1;
            for(j=0;j<beats;j=j+1) begin
                if(rbuf[master_idx*BEATS_PER_MASTER+j] !== data_base+j) begin
                    fail=fail+1;
                    $display("FAIL: master %0d read beat %0d got %h expected %h",
                      master_idx,j,rbuf[master_idx*BEATS_PER_MASTER+j],data_base+j);
                end else pass=pass+1;
            end
        end
    endtask

    integer k;
    integer timeout;
    reg finished;
    initial begin
        if (NM<2 || NM>4) begin
            $display("ERROR: This TB covers NM=2,3,4"); $finish;
        end
        $dumpfile("full_system.vcd");
        $dumpvars(0,tb_axi_full_system);
        for (k=0;k<NM;k=k+1) begin
            widx[k]=0; ridx[k]=0; wdone_cnt[k]=0; rdone_cnt[k]=0;
            rlast_cnt[k]=0; expected_rlen[k]=0;
        end
        repeat(5) @(posedge clk);
        @(negedge clk) rst_n=1;
        repeat(2) @(negedge clk);

        // Phase 1: every master writes/reads a DIFFERENT slave in parallel.
        $display("TEST A: parallel master writes and reads to distinct slaves");
        @(negedge clk);
        for(k=0;k<NM;k=k+1) begin
            setup_write(k,(k << 30) | (32'h00000100+k*64),0,32'h11110000+k*256);
            write_start[k]=1;
        end
        @(negedge clk) write_start=0;
        wait_all_writes(1);
        for(k=0;k<NM;k=k+1) check("single-beat W accepted",widx[k]==1);
        @(negedge clk);
        for(k=0;k<NM;k=k+1) begin
            setup_read(k,(k << 30) | (32'h00000100+k*64),0);
            read_start[k]=1;
        end
        @(negedge clk) read_start=0;
        wait_all_reads(1);
        for(k=0;k<NM;k=k+1) check_readback(k,1,32'h11110000+k*256);

        // Phase 2: all masters target slave 1, using the SAME original ID=3.
        // Four-beat bursts test AW ownership, W ordering, B/R routing and memory.
        $display("TEST B: contention, repeated ID=3, 4-beat INCR bursts");
        @(negedge clk);
        for(k=0;k<NM;k=k+1) begin
            setup_write(k,32'h40000200+k*128,3,32'h22220000+k*256);
            write_start[k]=1;
        end
        @(negedge clk) write_start=0;
        wait_all_writes(2);
        for(k=0;k<NM;k=k+1) check("four W beats transferred",widx[k]==4);
        @(negedge clk);
        for(k=0;k<NM;k=k+1) begin
            setup_read(k,32'h40000200+k*128,3);
            read_start[k]=1;
            rlast_cnt[k]=0;
        end
        @(negedge clk) read_start=0;
        wait_all_reads(2);
        for(k=0;k<NM;k=k+1) check_readback(k,4,32'h22220000+k*256);

        // Phase 3: a READ and WRITE from different masters at the same time.
        $display("TEST C: simultaneous read (M0) and 8-beat write (M%0d)",NM-1);
        @(negedge clk);
        setup_read(0,32'h40000200,3);
        setup_write(NM-1,32'h80000300,7,32'h33330000+(NM-1)*256);
        rlast_cnt[0]=0;
        read_start[0]=1;
        write_start[NM-1]=1;
        @(negedge clk);
        read_start=0;
        write_start=0;
        timeout=0;
        finished=0;
        while(!finished && timeout<1000) begin
            @(posedge clk); #1;
            finished = (rdone_cnt[0]>=3 && wdone_cnt[NM-1]>=3);
            timeout=timeout+1;
        end
        check("overlapped read/write completed",finished);
        check_readback(0,4,32'h22220000);
        check("8 W beats accepted",widx[NM-1]==8);
        @(negedge clk);
        setup_read(NM-1,32'h80000300,7);
        read_start[NM-1]=1;
        rlast_cnt[NM-1]=0;
        @(negedge clk) read_start=0;
        timeout=0; finished=0;
        while(!finished && timeout<1000) begin
            @(posedge clk); #1;
            finished=(rdone_cnt[NM-1]>=3);
            timeout=timeout+1;
        end
        check("8-beat write readback completed",finished);
        check_readback(NM-1,8,32'h33330000+(NM-1)*256);

        // Retain the original point-to-point testbench separately.
        $display("====================================");
        $display("FULL SYSTEM TESTS (NM=%0d): %0d PASS, %0d FAIL", NM,pass,fail);
        if(fail==0) $display("ALL MASTER-INTERCONNECT-SLAVE TESTS PASSED");
        else $display("*** FULL SYSTEM TEST FAILED ***");
        $finish;
    end
    initial begin
        #200000;
        $display("FAIL: full-system global timeout");
        $finish;
    end
endmodule
