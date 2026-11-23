`timescale 1ns / 1ps
`ifndef MM_TEST_NM
 `define MM_TEST_NM 2
`endif
// End-to-end stress test: ORIGINAL axi3_master, full AXI interconnect,
// ORIGINAL axi3_slave memory models. No RTL modifications or test-only slaves.
// Verilog-2005 compatible (Icarus -g2005, -DMM_TEST_NM=2/3/4).
module tb_axi_full_system_stress;
    localparam NM = `MM_TEST_NM;
    localparam NS = 4;
    localparam AW = 32;
    localparam DW = 32;
    localparam IW = 4;
    localparam SW = DW/8;
    localparam BMAX = 16;
    localparam RANDOM_ROUNDS = 24;

    reg clk = 0;
    reg rst_n = 0;
    reg [NS-1:0] tb_stall_aw = 0; // test-only AW handshake stall
    reg [NS-1:0] tb_stall_w = 0;  // test-only W handshake stall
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

    reg [DW-1:0] wbuf [0:NM*BMAX-1];
    reg [SW-1:0] sbuf [0:NM*BMAX-1];
    reg [DW-1:0] expected_prev [0:NM*BMAX-1];
    reg [DW-1:0] expected_read [0:NM*BMAX-1];
    reg [DW-1:0] rbuf [0:NM*BMAX-1];
    reg [AW-1:0] prev_addr [0:NM-1];
    reg [3:0] prev_len [0:NM-1];
    reg [1:0] prev_burst [0:NM-1];
    reg [IW-1:0] prev_id [0:NM-1];
    integer widx [0:NM-1];
    integer ridx [0:NM-1];
    integer write_done_count [0:NM-1];
    integer read_done_count [0:NM-1];
    integer write_goal [0:NM-1];
    integer read_goal [0:NM-1];
    integer write_beats [0:NM-1];
    integer read_beats [0:NM-1];
    integer read_last_count [0:NM-1];
    integer seed = 32'h159B53;
    integer pass_count = 0;
    integer fail_count = 0;
    integer timeout_count;
    integer x, y;

    genvar g;
    generate for (g=0; g<NM; g=g+1) begin : SOURCES
        assign write_data_in[g*DW +: DW] = wbuf[g*BMAX + widx[g]];
        assign write_strb_in[g*SW +: SW] = sbuf[g*BMAX + widx[g]];
    end endgenerate

    axi_full_system_stress_dut #(.AXI_ADDR_WIDTH(AW), .AXI_DATA_WIDTH(DW),
                      .AXI_ID_WIDTH(IW), .NM(NM), .NS(NS)) dut (
        .AXI_ACLK(clk), .AXI_ARESETn(rst_n),
        .tb_stall_aw(tb_stall_aw),
        .tb_stall_w(tb_stall_w),
        .write_start(write_start), .write_addr(write_addr),
        .write_len(write_len), .write_size(write_size),
        .write_burst(write_burst), .write_id(write_id),
        .write_data_in(write_data_in), .write_strb_in(write_strb_in),
        .write_beat_accepted(write_beat_accepted),
        .write_busy(write_busy), .write_done(write_done), .write_resp(write_resp),
        .read_start(read_start), .read_addr(read_addr),
        .read_len(read_len), .read_size(read_size),
        .read_burst(read_burst), .read_id(read_id),
        .read_data_out(read_data_out), .read_data_valid(read_data_valid),
        .read_last(read_last), .read_busy(read_busy),
        .read_done(read_done), .read_resp(read_resp)
    );

    // Advance the supplied W beat ONLY after a real master W handshake.
    integer pm;
    always @(posedge clk) if (rst_n) begin
        for (pm=0;pm<NM;pm=pm+1) begin
            if (write_beat_accepted[pm]) begin
                if (widx[pm] >= BMAX) begin
                    fail_count=fail_count+1;
                    $display("FAIL: write beat overflow M%0d", pm);
                end else
                    widx[pm] <= widx[pm]+1;
            end
        end
    end

    // The user-side output pulses are registered; sample on falling edge.
    integer nm;
    always @(negedge clk) if (rst_n) begin
        for(nm=0;nm<NM;nm=nm+1) begin
            if (read_data_valid[nm]) begin
                if (ridx[nm]>=BMAX) begin
                    fail_count=fail_count+1;
                    $display("FAIL: read beat overflow M%0d",nm);
                end else begin
                    rbuf[nm*BMAX+ridx[nm]] = read_data_out[nm*DW +: DW];
                    if (read_last[nm] !== (ridx[nm] == read_beats[nm]-1)) begin
                        fail_count=fail_count+1;
                        $display("FAIL: unexpected RLAST M%0d beat=%0d length=%0d",nm,ridx[nm],read_beats[nm]);
                    end
                    if (read_resp[nm*2 +: 2] !== 2'b00) begin
                        fail_count=fail_count+1;
                        $display("FAIL: RRESP M%0d",nm);
                    end
                    if (read_last[nm]) read_last_count[nm]=read_last_count[nm]+1;
                    ridx[nm]=ridx[nm]+1;
                end
            end
            if (read_done[nm]) read_done_count[nm]=read_done_count[nm]+1;
            if (write_done[nm]) begin
                if (write_resp[nm*2 +: 2] !== 2'b00) begin
                    fail_count=fail_count+1;
                    $display("FAIL: BRESP M%0d",nm);
                end
                write_done_count[nm]=write_done_count[nm]+1;
            end
        end
    end

    task ck;
        input [8*120-1:0] msg;
        input condition;
        begin
            if (condition === 1'b1) pass_count=pass_count+1;
            else begin
                fail_count=fail_count+1;
                $display("FAIL: %0s",msg);
            end
        end
    endtask

    // Use a private 64-byte range per master, with a new 256-byte window
    // each round. All writes in one round are independent even on same slave.
    // The 4 KiB slave memories can wrap across distant rounds; we verify each
    // round before reusing an address window.
    function [AW-1:0] make_addr;
        input integer round_num;
        input integer master_num;
        input integer slave_num;
        input integer wrap_burst;
        reg [AW-1:0] lowbits;
        begin
            lowbits = (32'h100 + ((round_num%16)*256) + master_num*64) & 32'hFFF;
            if (wrap_burst != 0) lowbits=lowbits+4; // valid 4-beat WRAP start
            make_addr = (slave_num << 30) | lowbits;
        end
    endfunction

    function [31:0] pattern;
        input integer round_num;
        input integer master_num;
        input integer beat_num;
        begin
            pattern = 32'hAC000000 ^ (round_num << 16) ^ (master_num << 12)
                                 ^ (beat_num * 32'h00010103);
        end
    endfunction

    task configure_write;
        input integer master_num;
        input integer round_num;
        input integer slave_num;
        input integer beats;
        input [1:0] burst_type;
        input integer same_id;
        integer j, base;
        reg [AW-1:0] addr;
        reg [IW-1:0] idval;
        begin
            if (write_busy[master_num] !== 1'b0) begin
                $display("FAIL: write M%0d busy before launch",master_num);
                fail_count=fail_count+1;
            end
            addr = make_addr(round_num,master_num,slave_num,(burst_type==2'b10));
            idval = same_id ? 4'd3 : ((round_num+master_num) & 4'hF);
            write_addr[master_num*AW +: AW] = addr;
            write_len[master_num*4 +:4] = beats-1;
            write_size[master_num*3 +:3] = 3'd2;
            write_burst[master_num*2 +:2] = burst_type;
            write_id[master_num*IW +:IW] = idval;
            widx[master_num] = 0;
            write_beats[master_num] = beats;
            write_goal[master_num] = write_done_count[master_num]+1;
            prev_addr[master_num] = addr;
            prev_len[master_num] = beats-1;
            prev_burst[master_num] = burst_type;
            prev_id[master_num] = idval;
            base=master_num*BMAX;
            for(j=0;j<BMAX;j=j+1) begin
                wbuf[base+j] = pattern(round_num,master_num,j);
                sbuf[base+j] = 4'hF;
            end
            for(j=0;j<beats;j=j+1) begin
                if (burst_type==2'b00)
                    expected_prev[base+j] = wbuf[base+beats-1];
                else
                    expected_prev[base+j] = wbuf[base+j];
            end
        end
    endtask

    task configure_read_prev;
        input integer master_num;
        integer j,base;
        begin
            if (read_busy[master_num] !== 1'b0) begin
                $display("FAIL: read M%0d busy before launch",master_num);
                fail_count=fail_count+1;
            end
            read_addr[master_num*AW +: AW] = prev_addr[master_num];
            read_len[master_num*4 +:4] = prev_len[master_num];
            read_size[master_num*3 +:3] = 3'd2;
            read_burst[master_num*2 +:2] = prev_burst[master_num];
            read_id[master_num*IW +: IW] = prev_id[master_num];
            read_beats[master_num] = prev_len[master_num]+1;
            read_goal[master_num] = read_done_count[master_num]+1;
            ridx[master_num] = 0;
            read_last_count[master_num] = 0;
            base=master_num*BMAX;
            for(j=0;j<BMAX;j=j+1) begin
                rbuf[base+j] = 32'hDEADDEAD;
                expected_read[base+j] = expected_prev[base+j];
            end
        end
    endtask

    task all_writes_done;
        integer t,k;
        reg complete;
        begin
            t=0; complete=0;
            while(!complete && t<6000) begin
                @(posedge clk); #1;
                complete=1;
                for(k=0;k<NM;k=k+1)
                    if(write_done_count[k]<write_goal[k]) complete=0;
                t=t+1;
            end
            if(!complete) begin
                fail_count=fail_count+1;
                $display("FAIL: timeout waiting write responses");
                $finish;
            end
            ck("all master write responses arrived", complete);
            for(k=0;k<NM;k=k+1)
                ck("exact write beat count", widx[k]==write_beats[k]);
        end
    endtask

    task all_reads_done;
        integer t,k;
        reg complete;
        begin
            t=0; complete=0;
            while(!complete && t<6000) begin
                @(posedge clk); #1;
                complete=1;
                for(k=0;k<NM;k=k+1)
                    if(read_done_count[k]<read_goal[k]) complete=0;
                t=t+1;
            end
            if(!complete) begin
                fail_count=fail_count+1;
                $display("FAIL: timeout waiting read responses");
                $finish;
            end
            ck("all master read responses arrived",complete);
            for(k=0;k<NM;k=k+1) begin
                ck("read beat count",ridx[k]==read_beats[k]);
                ck("one accepted RLAST",read_last_count[k]==1);
                for(t=0;t<read_beats[k];t=t+1) begin
                    if(rbuf[k*BMAX+t] !== expected_read[k*BMAX+t]) begin
                        fail_count=fail_count+1;
                        $display("FAIL: data mismatch M%0d beat%0d got=%h expected=%h",k,t,
                            rbuf[k*BMAX+t],expected_read[k*BMAX+t]);
                    end else pass_count=pass_count+1;
                end
            end
        end
    endtask

    task fire_all_writes;
        begin
            write_start={NM{1'b1}};
            @(negedge clk) write_start=0;
        end
    endtask
    task fire_all_reads;
        begin
            read_start={NM{1'b1}};
            @(negedge clk) read_start=0;
        end
    endtask

    // Stress stage 1: use an explicit test-only handshake gate.
    // The original port-force diagnostic could block the displayed READY
    // value without preventing both sides from observing a handshake.
    integer stage_m;
    integer saved_widx [0:NM-1];
    reg monitor_aw_stall = 1'b0;
    integer stall_aw_handshakes = 0;
    integer stall_w_handshakes = 0;
    integer stall_monitor_m;
    integer active_w_master;
    integer w_progress_cycles;
    reg monitor_w_stall = 1'b0;
    integer gated_w_handshakes = 0;
    integer gated_monitor_m;
    always @(posedge clk) if (rst_n && monitor_w_stall) begin
        for (gated_monitor_m=0; gated_monitor_m<NM; gated_monitor_m=gated_monitor_m+1)
            if (write_beat_accepted[gated_monitor_m]) begin
                gated_w_handshakes = gated_w_handshakes + 1;
                $display("DIAG t=%0t: M%0d accepted W with slave-1 W gate active; IC_WREADY1=%b M_WREADY=%b",
                    $time, gated_monitor_m, dut.S_AXI_WREADY[1],
                    dut.M_AXI_WREADY[gated_monitor_m]);
            end
    end
    always @(posedge clk) if (rst_n && monitor_aw_stall) begin
        if (dut.S_AXI_AWVALID[1] && dut.S_AXI_AWREADY[1]) begin
            stall_aw_handshakes = stall_aw_handshakes + 1;
            $display("DIAG t=%0t: unexpected interconnect slave-1 AW handshake during gated stall", $time);
        end
        for (stall_monitor_m=0; stall_monitor_m<NM; stall_monitor_m=stall_monitor_m+1)
            if (write_beat_accepted[stall_monitor_m]) begin
                stall_w_handshakes = stall_w_handshakes + 1;
                $display("DIAG t=%0t: master %0d W accepted during gated slave-1 AW stall; IC_AWREADY1=%b, IC_AWVALID1=%b, M_AWREADY=%b, M_WREADY=%b",
                    $time, stall_monitor_m, dut.S_AXI_AWREADY[1],
                    dut.S_AXI_AWVALID[1], dut.M_AXI_AWREADY[stall_monitor_m],
                    dut.M_AXI_WREADY[stall_monitor_m]);
            end
    end
    initial begin
        if(NM<2 || NM>4) begin
            $display("FAIL: stress test supports NM=2,3,4");
            $finish;
        end
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1) begin
            widx[stage_m]=0; ridx[stage_m]=0;
            write_done_count[stage_m]=0; read_done_count[stage_m]=0;
            read_last_count[stage_m]=0; write_goal[stage_m]=0;
            read_goal[stage_m]=0; read_beats[stage_m]=0;
            write_beats[stage_m]=0;
        end
        $dumpfile("full_system_stress.vcd");
        $dumpvars(0,tb_axi_full_system_stress);
        repeat(5) @(negedge clk);
        rst_n=1;
        repeat(3) @(negedge clk);

        $display("STRESS A: %0d masters, same slave, 16-beat write bursts, AW/W/B stalls",NM);
        // Every write in stress A targets slave 1. The TEST-ONLY wrapper
        // masks slave-AWVALID and interconnect-AWREADY together, ensuring
        // neither endpoint can see an AW handshake during a stall. No force
        // of output wires or module ports (port-alias-dependent) is used.
        stall_aw_handshakes = 0;
        stall_w_handshakes = 0;
        tb_stall_aw[1] = 1'b1;
        monitor_aw_stall = 1'b1;
        force dut.S_AXI_BVALID=4'b0000;
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
            configure_write(stage_m,0,1,16,2'b01,1);
        fire_all_writes();
        repeat(12) @(negedge clk);
        ck("interconnect sees slave-1 AWREADY low", dut.S_AXI_AWREADY[1] === 1'b0);
        ck("slave-1 sees AWVALID low", dut.slave_AWVALID_gated[1] === 1'b0);
        ck("no slave-1 AW handshake during stall", stall_aw_handshakes == 0);
        ck("no master W handshake during stalled AW", stall_w_handshakes == 0);
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1) begin
            if (widx[stage_m] !== 0)
                $display("DIAG: M%0d accepted %0d W beat(s) while slave-1 AW blocked",stage_m,widx[stage_m]);
            ck("no write beat while AW blocked",widx[stage_m]==0);
            ck("master busy under AW stall",write_busy[stage_m]===1'b1);
        end
        monitor_aw_stall = 1'b0;
        tb_stall_aw[1] = 1'b0;
        // Wait until a real write is midway through its 16-beat burst.
        // Stalling a completed burst would be a vacuous backpressure check.
        active_w_master = -1;
        w_progress_cycles = 0;
        while (active_w_master == -1 && w_progress_cycles < 200) begin
            @(negedge clk);
            for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
                if (widx[stage_m] >= 3 && widx[stage_m] < 16)
                    active_w_master = stage_m;
            w_progress_cycles = w_progress_cycles + 1;
        end
        ck("active mid-burst W traffic before stall",active_w_master >= 0);
        // Explicitly gate BOTH directions of the W handshake at slave 1.
        // No hierarchical force on an output port (unreliable in old Icarus).
        tb_stall_w[1] = 1'b1;
        gated_w_handshakes = 0;
        monitor_w_stall = 1'b1;
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
            saved_widx[stage_m]=widx[stage_m];
        repeat(10) @(negedge clk);
        ck("interconnect sees slave-1 WREADY low",dut.S_AXI_WREADY[1] === 1'b0);
        ck("slave-1 sees WVALID low",dut.slave_WVALID_gated[1] === 1'b0);
        ck("no master W handshake during W stall",gated_w_handshakes == 0);
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
            ck("W holds under gated backpressure",widx[stage_m]==saved_widx[stage_m]);
        monitor_w_stall = 1'b0;
        tb_stall_w[1] = 1'b0;
        // The real slave processes one write burst at a time and does not
        // accept the NEXT AW until its previous B response handshakes.
        // Therefore at least one (not ALL) bursts can finish W while BVALID
        // is blocked. Waiting for every W beat here would deadlock by design.
        timeout_count=0;
        begin : WAIT_ONE_WDATA
            reg one_complete;
            one_complete=0;
            while(!one_complete && timeout_count<6000) begin
                @(posedge clk); #1;
                for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
                    if(widx[stage_m] == 16) one_complete=1;
                timeout_count=timeout_count+1;
            end
            ck("one W burst completed while BVALID held low",one_complete);
        end
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
            ck("no write completes while BVALID held low",
               write_done_count[stage_m]<write_goal[stage_m]);
        release dut.S_AXI_BVALID;
        all_writes_done();

        $display("STRESS B: read same written 16-beat bursts, stall RVALID");
        @(negedge clk);
        force dut.S_AXI_RVALID=4'b0000;
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
            configure_read_prev(stage_m);
        fire_all_reads();
        repeat(12) @(negedge clk);
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
            ck("no received R beat while RVALID blocked",ridx[stage_m]==0);
        release dut.S_AXI_RVALID;
        all_reads_done();

        $display("STRESS C: randomized mixed slave contention, burst lengths and types");
        // A new write to each master overlaps a read of the preceding round.
        // This checks real two-channel concurrency (one R + one W per master).
        for(x=1;x<=RANDOM_ROUNDS;x=x+1) begin
            @(negedge clk);
            for(y=0;y<NM;y=y+1) begin
                configure_read_prev(y); // snapshot previous write before overwrite
                // Seeded random choices: reproduce the same traffic on rerun.
                begin : CONFIG_RANDOM
                    integer rnd,slave_num,beats;
                    reg [1:0] burst_type;
                    rnd=$random(seed) & 32'h7fffffff;
                    if(x%5==0) slave_num=1; // force deliberate contention
                    else slave_num=rnd%NS;
                    case(x%7)
                      0: begin beats=16; burst_type=2'b01; end
                      1: begin beats=8; burst_type=2'b01; end
                      2: begin beats=4; burst_type=2'b10; end // WRAP
                      3: begin beats=4; burst_type=2'b00; end // FIXED
                      4: begin beats=1; burst_type=2'b01; end
                      5: begin beats=4; burst_type=2'b01; end
                      default: begin beats=2; burst_type=2'b01; end
                    endcase
                    configure_write(y,x,slave_num,beats,burst_type,(x%3==0));
                end
            end
            read_start={NM{1'b1}};
            write_start={NM{1'b1}};
            @(negedge clk);
            read_start=0;
            write_start=0;
            all_writes_done();
            all_reads_done();
        end
        // Read back the final random round.
        @(negedge clk);
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
            configure_read_prev(stage_m);
        fire_all_reads();
        all_reads_done();

        $display("STRESS D: partial byte strobes through all real masters and slaves");
        // First write a known full-word value at a new, shared-slave address.
        @(negedge clk);
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
            configure_write(stage_m,47,2,1,2'b01,1);
        fire_all_writes();
        all_writes_done();
        @(negedge clk);
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1) begin
            // Same address, write only byte lanes 0 and 2.
            configure_write(stage_m,47,2,1,2'b01,1);
            wbuf[stage_m*BMAX] = 32'hAABBCCDD ^ stage_m;
            sbuf[stage_m*BMAX] = 4'b0101;
            expected_prev[stage_m*BMAX] =
                (pattern(47,stage_m,0) & 32'hFF00FF00) |
                (wbuf[stage_m*BMAX] & 32'h00FF00FF);
        end
        fire_all_writes();
        all_writes_done();
        @(negedge clk);
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
            configure_read_prev(stage_m);
        fire_all_reads();
        all_reads_done();

        $display("STRESS E: reset aborts queued/active R and W, then fresh transactions work");
        @(negedge clk);
        tb_stall_w = {NS{1'b1}};
        force dut.S_AXI_RVALID=4'b0000;
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1) begin
            configure_read_prev(stage_m);
            configure_write(stage_m,60,1,16,2'b01,1);
        end
        read_start={NM{1'b1}};
        write_start={NM{1'b1}};
        @(negedge clk);
        read_start=0; write_start=0;
        repeat(15) @(negedge clk);
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1) begin
            ck("write outstanding before reset",write_busy[stage_m]===1'b1);
            ck("read outstanding before reset",read_busy[stage_m]===1'b1);
        end
        rst_n=0;
        repeat(5) @(negedge clk);
        tb_stall_w = {NS{1'b0}};
        release dut.S_AXI_RVALID;
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1) begin
            ck("write master reset idle",write_busy[stage_m]===1'b0);
            ck("read master reset idle",read_busy[stage_m]===1'b0);
        end
        rst_n=1;
        repeat(5) @(negedge clk);
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1) begin
            ck("no stale write completion after reset",write_done[stage_m]===1'b0);
            ck("no stale read completion after reset",read_done[stage_m]===1'b0);
        end
        // Reissue complete writes to new locations, then verify memory readback.
        @(negedge clk);
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
            configure_write(stage_m,61,stage_m%NS,8,2'b01,1);
        fire_all_writes();
        all_writes_done();
        @(negedge clk);
        for(stage_m=0;stage_m<NM;stage_m=stage_m+1)
            configure_read_prev(stage_m);
        fire_all_reads();
        all_reads_done();

        $display("============================================================");
        $display("FULL SYSTEM STRESS TESTS (NM=%0d): %0d PASS, %0d FAIL", NM,pass_count,fail_count);
        if(fail_count==0) $display("ALL REAL MASTER-INTERCONNECT-SLAVE STRESS TESTS PASSED");
        else $display("*** FULL SYSTEM STRESS TEST FAILED ***");
        $finish;
    end

    initial begin
        #3000000;
        $display("FAIL: full-system stress global watchdog timeout");
        $finish;
    end
endmodule
