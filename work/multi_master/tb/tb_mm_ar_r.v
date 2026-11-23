`timescale 1ns / 1ps
module tb_mm_ar_r;
    // Allow old Icarus Verilog versions (without -P overrides) to select NM.
`ifdef MM_TEST_NM
    parameter NM = `MM_TEST_NM;
`else
    parameter NM = 2;
`endif
    localparam NS=4, AW=32, DW=32, IDW=4;
    localparam MW=(NM<=1)?1:$clog2(NM);
    localparam XID=IDW+MW;

    reg clk=0;
    always #5 clk=~clk;
    reg rst_n=0;

    reg [NM*IDW-1:0] m_arid=0;
    reg [NM*AW-1:0] m_araddr=0;
    reg [NM*4-1:0] m_arlen=0;
    reg [NM*3-1:0] m_arsize=0;
    reg [NM*2-1:0] m_arburst=0;
    reg [NM-1:0] m_arlock=0;
    reg [NM*4-1:0] m_arcache=0;
    reg [NM*3-1:0] m_arprot=0;
    reg [NM-1:0] m_arvalid=0;
    wire [NM-1:0] m_arready;

    wire [NM*IDW-1:0] m_rid;
    wire [NM*DW-1:0] m_rdata;
    wire [NM*2-1:0] m_rresp;
    wire [NM-1:0] m_rlast,m_rvalid;
    reg  [NM-1:0] m_rready=0;

    wire [NS*XID-1:0] s_arid;
    wire [NS*AW-1:0] s_araddr;
    wire [NS*4-1:0] s_arlen;
    wire [NS*3-1:0] s_arsize;
    wire [NS*2-1:0] s_arburst;
    wire [NS-1:0] s_arlock;
    wire [NS*4-1:0] s_arcache;
    wire [NS*3-1:0] s_arprot;
    wire [NS-1:0] s_arvalid;
    reg [NS-1:0] s_arready=0;

    reg [NS*XID-1:0] s_rid=0;
    reg [NS*DW-1:0] s_rdata=0;
    reg [NS*2-1:0] s_rresp=0;
    reg [NS-1:0] s_rlast=0, s_rvalid=0;
    wire [NS-1:0] s_rready;

    axi_mm_read_path #(.NM(NM),.NS(NS),.AXI_ADDR_WIDTH(AW),
        .AXI_DATA_WIDTH(DW),.AXI_ID_WIDTH(IDW)) dut (
        .AXI_ACLK(clk), .AXI_ARESETn(rst_n),
        .M_AXI_ARID(m_arid), .M_AXI_ARADDR(m_araddr),
        .M_AXI_ARLEN(m_arlen), .M_AXI_ARSIZE(m_arsize),
        .M_AXI_ARBURST(m_arburst), .M_AXI_ARLOCK(m_arlock),
        .M_AXI_ARCACHE(m_arcache), .M_AXI_ARPROT(m_arprot),
        .M_AXI_ARVALID(m_arvalid), .M_AXI_ARREADY(m_arready),
        .M_AXI_RID(m_rid), .M_AXI_RDATA(m_rdata),
        .M_AXI_RRESP(m_rresp), .M_AXI_RLAST(m_rlast),
        .M_AXI_RVALID(m_rvalid), .M_AXI_RREADY(m_rready),
        .S_AXI_ARID(s_arid), .S_AXI_ARADDR(s_araddr),
        .S_AXI_ARLEN(s_arlen), .S_AXI_ARSIZE(s_arsize),
        .S_AXI_ARBURST(s_arburst), .S_AXI_ARLOCK(s_arlock),
        .S_AXI_ARCACHE(s_arcache), .S_AXI_ARPROT(s_arprot),
        .S_AXI_ARVALID(s_arvalid), .S_AXI_ARREADY(s_arready),
        .S_AXI_RID(s_rid), .S_AXI_RDATA(s_rdata),
        .S_AXI_RRESP(s_rresp), .S_AXI_RLAST(s_rlast),
        .S_AXI_RVALID(s_rvalid), .S_AXI_RREADY(s_rready)
    );

    integer passes=0, fails=0;
    task check;
        input condition;
        input [255:0] what;
        begin
            if (condition === 1'b1) passes=passes+1;
            else begin fails=fails+1; $display("FAIL: %0s (t=%0t)",what,$time); end
        end
    endtask

    integer s1_count=0, s0_count=0, s2_count=0, s3_count=0;
    integer s0_cycle=0, s2_cycle=0, cyc=0;
    reg [XID-1:0] s1_ids[0:31];
    reg [AW-1:0] s1_addrs[0:31];
    integer mar_count=0;
    integer mr0_count=0, mr1_count=0;
    reg [IDW-1:0] mr1_ids[0:7];
    reg [DW-1:0] mr1_data[0:7];

    // Record precisely those transfers that satisfy VALID && READY at an edge.
    integer j;
    always @(posedge clk) begin
        if (!rst_n) begin
            s1_count=0; s0_count=0; s2_count=0; s3_count=0;
            mar_count=0; mr0_count=0; mr1_count=0; cyc=0;
            s0_cycle=0; s2_cycle=0;
        end else begin
            cyc=cyc+1;
            for (j=0;j<NM;j=j+1)
                if (m_arvalid[j] && m_arready[j]) mar_count=mar_count+1;
            if (s_arvalid[1] && s_arready[1]) begin
                s1_ids[s1_count]=s_arid[1*XID +: XID];
                s1_addrs[s1_count]=s_araddr[1*AW +: AW];
                s1_count=s1_count+1;
            end
            if (s_arvalid[0] && s_arready[0]) begin
                s0_count=s0_count+1;
                s0_cycle=cyc;
            end
            if (s_arvalid[2] && s_arready[2]) begin
                s2_count=s2_count+1;
                s2_cycle=cyc;
            end
            if (s_arvalid[3] && s_arready[3]) s3_count=s3_count+1;
            if (m_rvalid[0] && m_rready[0]) mr0_count=mr0_count+1;
            if (m_rvalid[1] && m_rready[1]) begin
                mr1_ids[mr1_count]=m_rid[1*IDW +: IDW];
                mr1_data[mr1_count]=m_rdata[1*DW +: DW];
                mr1_count=mr1_count+1;
            end
        end
    end

    task reset_all;
        begin
            @(negedge clk);
            rst_n=0;
            m_arvalid=0; m_rready=0; s_arready=0;
            s_rvalid=0; s_rlast=0;
            repeat(3) @(posedge clk);
            @(negedge clk);
            rst_n=1;
        end
    endtask

    integer a, b;
    reg [XID-1:0] expected_id;
    reg [AW-1:0] expected_addr;

    initial begin
        $dumpfile("mm_ar_r.vcd"); $dumpvars(0,tb_mm_ar_r);
        if (NM < 2 || NM > 4) begin
            $display("TEST CONFIG ERROR: NM must be 2 to 4");
            $finish;
        end

        // CASE 1: every master queues two ARs for the SAME slave with the
        // SAME ORIGINAL ID. One slave stalls, then round-robin must be
        // 0,1,...,NM-1,0,1,...,NM-1 (two complete rotations).
        $display("CASE 1: same-slave contention, held address, round-robin NM=%0d",NM);
        reset_all();
        // s_arready[1] stays LOW to force an AR hold.
        @(negedge clk);
        for (a=0;a<NM;a=a+1) begin
            m_arvalid[a]=1;
            m_arid[a*IDW +: IDW]=4'd3;
            m_araddr[a*AW +: AW]=32'h40001000 + a*256;
            m_arlen[a*4 +: 4]=0;
            m_arsize[a*3 +: 3]=3'd2;
            m_arburst[a*2 +: 2]=2'b01;
        end
        @(posedge clk); #1;
        check(mar_count==NM,"all masters accept first request independently");
        @(negedge clk);
        for (a=0;a<NM;a=a+1)
            m_araddr[a*AW +: AW]=32'h40001004 + a*256;
        @(posedge clk); #1;
        check(mar_count==2*NM,"all masters queue a second request while slave stalled");
        @(negedge clk); m_arvalid=0;
        repeat(3) @(posedge clk);
        #1;
        check(s1_count==0,"stalled slave accepts no AR");
        check(s_arvalid[1]===1'b1,"stalled slave sees ARVALID");
        check(s_arid[1*XID +: XID]=={{(MW){1'b0}},4'd3},
              "stalled AR selection remains master zero");
        check(s_araddr[1*AW +: AW]==32'h40001000,"stalled AR address unchanged");

        @(negedge clk); s_arready[1]=1;
        repeat(2*NM+1) @(posedge clk);
        #1;
        check(s1_count==2*NM,"all contended ARs forwarded");
        for (b=0;b<2*NM;b=b+1) begin
            expected_id = ((b%NM) << IDW) | 4'd3;
            expected_addr = 32'h40001000 + (b%NM)*256 + (b/NM)*4;
            check(s1_ids[b]===expected_id,"round-robin selected correct master and extended ID");
            check(s1_addrs[b]===expected_addr,"round-robin kept per-master FIFO order");
        end
        check(s_arvalid[1]===1'b0,"slave ARVALID drops when all heads drained");

        // CASE 2: different slave ports proceed in parallel. Then independent
        // return paths use prefix master IDs, and a stalled beat stays stable
        // even if another slave later offers a response to that same master.
        $display("CASE 2: parallel destinations and master-aware R routing");
        reset_all();
        @(negedge clk); s_arready=4'b1111;
        m_arvalid[0]=1; m_arvalid[1]=1;
        m_arid[0*IDW +: IDW]=4'd3;
        m_arid[1*IDW +: IDW]=4'd3;
        m_araddr[0*AW +: AW]=32'h00001000; // slave 0
        m_araddr[1*AW +: AW]=32'h80002000; // slave 2
        @(posedge clk); #1;
        check(mar_count==2,"both masters accept different-slave requests");
        @(negedge clk);
        m_arvalid[0]=0;
        m_arvalid[1]=1;
        m_arid[1*IDW +: IDW]=4'd4;
        m_araddr[1*AW +: AW]=32'hC0003000; // slave 3; different ID
        @(posedge clk); #1;
        check(mar_count==3,"master 1 queues second destination");
        @(negedge clk); m_arvalid=0;
        repeat(3) @(posedge clk);
        #1;
        check(s0_count==1 && s2_count==1 && s3_count==1,
              "parallel slave addresses forwarded exactly once");
        check(s0_cycle==s2_cycle,"different-slave requests forwarded same cycle");

        // Slave 0 returns to master 0; slave 2 returns to master 1.
        // Both original IDs are 3 but their EXT_IDs differ.
        @(negedge clk);
        m_rready[0]=1; m_rready[1]=0;
        s_rvalid[0]=1; s_rlast[0]=1;
        s_rvalid[2]=1; s_rlast[2]=1;
        s_rid[0*XID +: XID] = 4'd3;                  // master 0 / ID 3
        s_rid[2*XID +: XID] = (1 << IDW) | 4'd3;     // master 1 / ID 3
        s_rdata[0*DW +: DW]=32'hA0000000;
        s_rdata[2*DW +: DW]=32'hB0000000;
        #1;
        check(m_rvalid[0]===1'b1 && m_rvalid[1]===1'b1,
              "simultaneous R beats routed to different masters");
        check(m_rdata[0*DW +: DW]===32'hA0000000,"master 0 receives slave 0 data");
        check(m_rdata[1*DW +: DW]===32'hB0000000,"master 1 receives slave 2 data");
        check(s_rready[0]===1'b1 && s_rready[2]===1'b0,
              "backpressure only affects stalled master's slave");
        @(posedge clk); #1;
        check(mr0_count==1 && mr1_count==0,"only ready master consumed R");

        @(negedge clk);
        s_rvalid[0]=0;
        // Another slave starts offering master 1 a response (ID 4), but
        // master 1's prior stalled slave 2 response MUST remain selected.
        s_rvalid[3]=1; s_rlast[3]=1;
        s_rid[3*XID +: XID]=(1 << IDW) | 4'd4;
        s_rdata[3*DW +: DW]=32'hC0000000;
        repeat(2) @(posedge clk);
        #1;
        check(m_rvalid[1]===1'b1,"stalled RVALID remains asserted");
        check(m_rid[1*IDW +: IDW]===4'd3,"stalled RID remains stable");
        check(m_rdata[1*DW +: DW]===32'hB0000000,"stalled RDATA remains stable");
        check(s_rready[3]===1'b0,"new competing slave response is blocked");

        @(negedge clk); m_rready[1]=1;
        @(posedge clk); #1;
        check(mr1_count==1,"master 1 accepts stalled beat after READY");
        @(negedge clk); s_rvalid[2]=0;
        @(posedge clk); #1;
        check(mr1_count==2,"master 1 then accepts competing slave's beat");
        check(mr1_ids[0]===4'd3 && mr1_data[0]===32'hB0000000,
              "first master 1 response was original ID 3");
        check(mr1_ids[1]===4'd4 && mr1_data[1]===32'hC0000000,
              "second master 1 response was original ID 4");
        @(negedge clk); s_rvalid[3]=0;
        @(posedge clk); #1;
        check(dut.MASTER[0].u_read_tracker.o_empty===1'b1,
              "master 0 tracker retired correct ID");
        check(dut.MASTER[1].u_read_tracker.o_empty===1'b1,
              "master 1 tracker retired both IDs");

        $display("MULTI-MASTER AR/R TESTS (NM=%0d): %0d PASS, %0d FAIL",NM,passes,fails);
        if (fails==0) $display("ALL MULTI-MASTER AR/R TESTS PASSED");
        else $display("MULTI-MASTER AR/R TESTS FAILED");
        $finish;
    end

    initial begin
        #20000;
        $display("TIMEOUT: multi-master test did not complete");
        $finish;
    end
endmodule
