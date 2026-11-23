`timescale 1ns / 1ps
// Combined five-channel AXI3 multi-master directed regression.
// Verilog-2005 (compatible with legacy Icarus: -g2005, -DMM_TEST_NM=N).
// Exercises the *same instance* of the integrated interconnect for AR/R and
// AW/W/B concurrently; slave responses are explicitly supplied by this TB.
module tb_mm_stress;
`ifdef MM_TEST_NM
    parameter NM = `MM_TEST_NM;
`else
    parameter NM = 2;
`endif
    localparam NS=4, AW=32, DW=32, IDW=4, SW=DW/8;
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
    wire [NM-1:0] m_rlast;
    wire [NM-1:0] m_rvalid;
    reg [NM-1:0] m_rready=0;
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
    reg [NS-1:0] s_rlast=0;
    reg [NS-1:0] s_rvalid=0;
    wire [NS-1:0] s_rready;
    reg [NM*IDW-1:0] m_awid=0;
    reg [NM*AW-1:0] m_awaddr=0;
    reg [NM*4-1:0] m_awlen=0;
    reg [NM*3-1:0] m_awsize=0;
    reg [NM*2-1:0] m_awburst=0;
    reg [NM-1:0] m_awlock=0;
    reg [NM*4-1:0] m_awcache=0;
    reg [NM*3-1:0] m_awprot=0;
    reg [NM-1:0] m_awvalid=0;
    wire [NM-1:0] m_awready;
    reg [NM*IDW-1:0] m_wid=0;
    reg [NM*DW-1:0] m_wdata=0;
    reg [NM*(DW/8)-1:0] m_wstrb=0;
    reg [NM-1:0] m_wlast=0;
    reg [NM-1:0] m_wvalid=0;
    wire [NM-1:0] m_wready;
    wire [NM*IDW-1:0] m_bid;
    wire [NM*2-1:0] m_bresp;
    wire [NM-1:0] m_bvalid;
    reg [NM-1:0] m_bready=0;
    wire [NS*XID-1:0] s_awid;
    wire [NS*AW-1:0] s_awaddr;
    wire [NS*4-1:0] s_awlen;
    wire [NS*3-1:0] s_awsize;
    wire [NS*2-1:0] s_awburst;
    wire [NS-1:0] s_awlock;
    wire [NS*4-1:0] s_awcache;
    wire [NS*3-1:0] s_awprot;
    wire [NS-1:0] s_awvalid;
    reg [NS-1:0] s_awready=0;
    wire [NS*XID-1:0] s_wid;
    wire [NS*DW-1:0] s_wdata;
    wire [NS*(DW/8)-1:0] s_wstrb;
    wire [NS-1:0] s_wlast;
    wire [NS-1:0] s_wvalid;
    reg [NS-1:0] s_wready=0;
    reg [NS*XID-1:0] s_bid=0;
    reg [NS*2-1:0] s_bresp=0;
    reg [NS-1:0] s_bvalid=0;
    wire [NS-1:0] s_bready;

    axi_mm_interconnect #(.NM(NM),.NS(NS),.AXI_ADDR_WIDTH(AW),
        .AXI_DATA_WIDTH(DW),.AXI_ID_WIDTH(IDW)) dut (
        .AXI_ACLK(clk),
        .AXI_ARESETn(rst_n),
        .M_AXI_ARID(m_arid),
        .M_AXI_ARADDR(m_araddr),
        .M_AXI_ARLEN(m_arlen),
        .M_AXI_ARSIZE(m_arsize),
        .M_AXI_ARBURST(m_arburst),
        .M_AXI_ARLOCK(m_arlock),
        .M_AXI_ARCACHE(m_arcache),
        .M_AXI_ARPROT(m_arprot),
        .M_AXI_ARVALID(m_arvalid),
        .M_AXI_ARREADY(m_arready),
        .M_AXI_RID(m_rid),
        .M_AXI_RDATA(m_rdata),
        .M_AXI_RRESP(m_rresp),
        .M_AXI_RLAST(m_rlast),
        .M_AXI_RVALID(m_rvalid),
        .M_AXI_RREADY(m_rready),
        .S_AXI_ARID(s_arid),
        .S_AXI_ARADDR(s_araddr),
        .S_AXI_ARLEN(s_arlen),
        .S_AXI_ARSIZE(s_arsize),
        .S_AXI_ARBURST(s_arburst),
        .S_AXI_ARLOCK(s_arlock),
        .S_AXI_ARCACHE(s_arcache),
        .S_AXI_ARPROT(s_arprot),
        .S_AXI_ARVALID(s_arvalid),
        .S_AXI_ARREADY(s_arready),
        .S_AXI_RID(s_rid),
        .S_AXI_RDATA(s_rdata),
        .S_AXI_RRESP(s_rresp),
        .S_AXI_RLAST(s_rlast),
        .S_AXI_RVALID(s_rvalid),
        .S_AXI_RREADY(s_rready),
        .M_AXI_AWID(m_awid),
        .M_AXI_AWADDR(m_awaddr),
        .M_AXI_AWLEN(m_awlen),
        .M_AXI_AWSIZE(m_awsize),
        .M_AXI_AWBURST(m_awburst),
        .M_AXI_AWLOCK(m_awlock),
        .M_AXI_AWCACHE(m_awcache),
        .M_AXI_AWPROT(m_awprot),
        .M_AXI_AWVALID(m_awvalid),
        .M_AXI_AWREADY(m_awready),
        .M_AXI_WID(m_wid),
        .M_AXI_WDATA(m_wdata),
        .M_AXI_WSTRB(m_wstrb),
        .M_AXI_WLAST(m_wlast),
        .M_AXI_WVALID(m_wvalid),
        .M_AXI_WREADY(m_wready),
        .M_AXI_BID(m_bid),
        .M_AXI_BRESP(m_bresp),
        .M_AXI_BVALID(m_bvalid),
        .M_AXI_BREADY(m_bready),
        .S_AXI_AWID(s_awid),
        .S_AXI_AWADDR(s_awaddr),
        .S_AXI_AWLEN(s_awlen),
        .S_AXI_AWSIZE(s_awsize),
        .S_AXI_AWBURST(s_awburst),
        .S_AXI_AWLOCK(s_awlock),
        .S_AXI_AWCACHE(s_awcache),
        .S_AXI_AWPROT(s_awprot),
        .S_AXI_AWVALID(s_awvalid),
        .S_AXI_AWREADY(s_awready),
        .S_AXI_WID(s_wid),
        .S_AXI_WDATA(s_wdata),
        .S_AXI_WSTRB(s_wstrb),
        .S_AXI_WLAST(s_wlast),
        .S_AXI_WVALID(s_wvalid),
        .S_AXI_WREADY(s_wready),
        .S_AXI_BID(s_bid),
        .S_AXI_BRESP(s_bresp),
        .S_AXI_BVALID(s_bvalid),
        .S_AXI_BREADY(s_bready)
    );

    // -----------------------------------------------------------------------
    // Stress verification: all signals driven at falling edge, transfers
    // observed at rising edge.  The slave models hold payloads while stalled.
    // No hierarchical references to implementation-internal state are needed.
    // -----------------------------------------------------------------------
    integer passes=0, fails=0;
    integer tick=0;
    integer i,j,k,t,guard,owner,orig_id,expected,old_count;
    integer wb0,wb1,rb0,rb1;
    integer ar_ct[0:NS-1], aw_ct[0:NS-1], w_ct[0:NS-1];
    integer mar_ct[0:NM-1], maw_ct[0:NM-1];
    integer r_ct[0:NM-1], b_ct[0:NM-1];
    reg [3:0] aw_len_seen[0:NS-1], ar_len_seen[0:NS-1];
    reg [XID-1:0] ar_id_log[0:127];
    reg [XID-1:0] aw_id_log[0:127];
    reg [XID-1:0] w_id_log[0:127];
    reg [DW-1:0] w_data_log[0:127];
    reg w_last_log[0:127];
    integer w_log_count;
    integer overlap_cycles;
    reg ar_fifth_phase=0,aw_fifth_phase=0;
    reg [NM-1:0] ar_fifth_accepted=0,aw_fifth_accepted=0;

    task check;
        input cond;
        input [511:0] descr;
        begin
            if (cond === 1'b1) passes=passes+1;
            else begin
                fails=fails+1;
                $display("FAIL: %0s [NM=%0d, t=%0t]",descr,NM,$time);
            end
        end
    endtask

    // Record fifth-request acceptance so the test driver drops VALID before
    // the next sampling edge.  Prevents inadvertent duplicate enqueueing.
    always @(posedge clk) begin
        if (!rst_n) begin
            ar_fifth_accepted=0;
            aw_fifth_accepted=0;
        end else begin
            if (ar_fifth_phase)
                for (i=0;i<NM;i=i+1)
                    if (m_arvalid[i] && m_arready[i]) ar_fifth_accepted[i]=1;
            if (aw_fifth_phase)
                for (i=0;i<NM;i=i+1)
                    if (m_awvalid[i] && m_awready[i]) aw_fifth_accepted[i]=1;
        end
    end
    // Another loop variable for this separate procedural block, to avoid
    // sharing loop-control storage across always blocks in older simulators.
    integer neg_idx;
    always @(negedge clk) begin
        for (neg_idx=0;neg_idx<NM;neg_idx=neg_idx+1) begin
            if (ar_fifth_phase && ar_fifth_accepted[neg_idx])
                m_arvalid[neg_idx]=0;
            if (aw_fifth_phase && aw_fifth_accepted[neg_idx])
                m_awvalid[neg_idx]=0;
        end
    end

    integer mon_m,mon_s;
    always @(posedge clk) begin
        if (!rst_n) begin
            tick=0;
            w_log_count=0;
            overlap_cycles=0;
            for (mon_s=0;mon_s<NS;mon_s=mon_s+1) begin
                ar_ct[mon_s]=0; aw_ct[mon_s]=0; w_ct[mon_s]=0;
                ar_len_seen[mon_s]=0; aw_len_seen[mon_s]=0;
            end
            for (mon_m=0;mon_m<NM;mon_m=mon_m+1) begin
                mar_ct[mon_m]=0; maw_ct[mon_m]=0;
                r_ct[mon_m]=0; b_ct[mon_m]=0;
            end
        end else begin
            tick=tick+1;
            for (mon_m=0;mon_m<NM;mon_m=mon_m+1) begin
                if (m_arvalid[mon_m] && m_arready[mon_m]) mar_ct[mon_m]=mar_ct[mon_m]+1;
                if (m_awvalid[mon_m] && m_awready[mon_m]) maw_ct[mon_m]=maw_ct[mon_m]+1;
                if (m_rvalid[mon_m] && m_rready[mon_m]) r_ct[mon_m]=r_ct[mon_m]+1;
                if (m_bvalid[mon_m] && m_bready[mon_m]) b_ct[mon_m]=b_ct[mon_m]+1;
            end
            for (mon_s=0;mon_s<NS;mon_s=mon_s+1) begin
                if (s_arvalid[mon_s] && s_arready[mon_s]) begin
                    if (ar_ct[mon_s]<128) ar_id_log[ar_ct[mon_s]]=s_arid[mon_s*XID +: XID];
                    ar_len_seen[mon_s]=s_arlen[mon_s*4 +: 4];
                    ar_ct[mon_s]=ar_ct[mon_s]+1;
                end
                if (s_awvalid[mon_s] && s_awready[mon_s]) begin
                    if (aw_ct[mon_s]<128) aw_id_log[aw_ct[mon_s]]=s_awid[mon_s*XID +: XID];
                    aw_len_seen[mon_s]=s_awlen[mon_s*4 +: 4];
                    aw_ct[mon_s]=aw_ct[mon_s]+1;
                end
                if (s_wvalid[mon_s] && s_wready[mon_s]) begin
                    if (w_log_count<128) begin
                        w_id_log[w_log_count]=s_wid[mon_s*XID +: XID];
                        w_data_log[w_log_count]=s_wdata[mon_s*DW +: DW];
                        w_last_log[w_log_count]=s_wlast[mon_s];
                    end
                    w_log_count=w_log_count+1;
                    w_ct[mon_s]=w_ct[mon_s]+1;
                end
            end
            if ((|(s_wvalid & s_wready)) && (|(m_rvalid & m_rready)))
                overlap_cycles=overlap_cycles+1;
        end
    end

    task reset_all;
        begin
            @(negedge clk);
            rst_n=0;
            ar_fifth_phase=0; aw_fifth_phase=0;
            m_arvalid=0; m_awvalid=0; m_wvalid=0; m_wlast=0;
            m_rready=0; m_bready=0;
            s_arready=0; s_awready=0; s_wready=0;
            s_rvalid=0; s_rlast=0; s_bvalid=0;
            repeat(3) @(posedge clk);
            @(negedge clk); rst_n=1;
        end
    endtask

    // Consistent stimulus fields for all master addresses.
    task ar_setup;
        input integer master;
        input integer id;
        input [31:0] addr;
        input [3:0] len;
        begin
            m_arid[master*IDW +: IDW]=id;
            m_araddr[master*AW +: AW]=addr;
            m_arlen[master*4 +: 4]=len;
            m_arsize[master*3 +: 3]=3'd2;
            m_arburst[master*2 +: 2]=2'b01;
            m_arlock[master]=0;
            m_arcache[master*4 +: 4]=0;
            m_arprot[master*3 +: 3]=0;
        end
    endtask
    task aw_setup;
        input integer master;
        input integer id;
        input [31:0] addr;
        input [3:0] len;
        begin
            m_awid[master*IDW +: IDW]=id;
            m_awaddr[master*AW +: AW]=addr;
            m_awlen[master*4 +: 4]=len;
            m_awsize[master*3 +: 3]=3'd2;
            m_awburst[master*2 +: 2]=2'b01;
            m_awlock[master]=0;
            m_awcache[master*4 +: 4]=0;
            m_awprot[master*3 +: 3]=0;
        end
    endtask

    initial begin
        $dumpfile("mm_stress.vcd");
        $dumpvars(0,tb_mm_stress);
        if (NM<2 || NM>4) begin
            $display("ERROR: stress test requires NM=2,3,4");
            $finish;
        end

        // ================================================================
        // CASE 1: fill all independent master AR FIFOs (four deep), hold a
        // fifth valid request, then release a shared slave.  Every master
        // must make progress fairly and all ARIDs must be preserved.
        // ================================================================
        $display("CASE 1: AR FIFO full, sustained round-robin, fifth request");
        reset_all();
        for (k=0;k<4;k=k+1) begin
            @(negedge clk);
            for (j=0;j<NM;j=j+1) begin
                m_arvalid[j]=1;
                ar_setup(j,k+1,32'h40010000+j*256+k*4,0);
                #1; check(m_arready[j]===1'b1,"AR FIFO accepts one of four requests");
            end
            @(posedge clk); #1;
            for (j=0;j<NM;j=j+1)
                check(mar_ct[j]==k+1,"each master AR FIFO accepted correct count");
        end
        @(negedge clk);
        for (j=0;j<NM;j=j+1) ar_setup(j,5,32'h40020000+j*256,0);
        #1;
        for (j=0;j<NM;j=j+1)
            check(m_arready[j]===1'b0,"full AR FIFO blocks fifth request");
        repeat(2) @(posedge clk);
        #1;
        check(ar_ct[1]==0,"no AR was forwarded while slave stalled");
        @(negedge clk);
        ar_fifth_phase=1;
        s_arready[1]=1;
        guard=0;
        while ((ar_ct[1]<5*NM || ar_fifth_accepted!={NM{1'b1}}) && guard<160) begin
            @(posedge clk); #1; guard=guard+1;
        end
        check(guard<160,"all fifth ARs accepted and forwarded before timeout");
        check(ar_ct[1]==5*NM,"exactly five AR requests forwarded per master");
        @(negedge clk); ar_fifth_phase=0; m_arvalid=0; s_arready=0;
        for (j=0;j<NM;j=j+1)
            check(mar_ct[j]==5,"master AR fifth request accepted exactly once");
        for (k=0;k<5*NM;k=k+1) begin
            expected=((k%NM)<<IDW)|(k/NM+1);
            check(ar_id_log[k]===expected,"strict AR round-robin fairness and ID extension");
        end
        // Complete the read transactions, with occasional RREADY stalls.
        for (k=0;k<5*NM;k=k+1) begin
            owner=ar_id_log[k]>>IDW;
            orig_id=ar_id_log[k] & 15;
            @(negedge clk);
            s_rvalid[1]=1; s_rlast[1]=1;
            s_rid[XID +: XID]=ar_id_log[k];
            s_rdata[DW +: DW]=32'hC1000000+k;
            s_rresp[2 +: 2]=0;
            m_rready={NM{1'b1}};
            if ((k%3)==0) m_rready[owner]=0;
            #1;
            check(m_rvalid[owner]===1'b1,"R response routed to correct master");
            check(m_rid[owner*IDW +: IDW]===orig_id,"original RID restored at master");
            check(m_rdata[owner*DW +: DW]===32'hC1000000+k,"read data preserved");
            if ((k%3)==0) begin
                old_count=r_ct[owner];
                check(s_rready[1]===1'b0,"backpressure propagates to read slave");
                @(posedge clk); #1;
                check(r_ct[owner]==old_count,"stalled R beat not consumed");
                @(negedge clk); m_rready[owner]=1;
            end
            @(posedge clk); #1;
        end
        @(negedge clk); s_rvalid=0; s_rlast=0; m_rready=0;
        for (j=0;j<NM;j=j+1)
            check(r_ct[j]==5,"all five read completions delivered per master");

        // ================================================================
        // CASE 2: same-slave AW FIFO full for all masters, fifth blocked,
        // then repeatedly arbitrate single-beat AW/W/B transactions.
        // No transaction can advance AW head before accepted WLAST.
        // ================================================================
        $display("CASE 2: AW FIFO full, round-robin, WLAST, B backpressure");
        reset_all();
        for (k=0;k<4;k=k+1) begin
            @(negedge clk);
            for (j=0;j<NM;j=j+1) begin
                m_awvalid[j]=1;
                aw_setup(j,k+1,32'h40030000+j*256+k*4,0);
                #1; check(m_awready[j]===1'b1,"AW FIFO accepts one of four requests");
            end
            @(posedge clk); #1;
            for (j=0;j<NM;j=j+1)
                check(maw_ct[j]==k+1,"each master AW FIFO accepted correct count");
        end
        @(negedge clk);
        for (j=0;j<NM;j=j+1) aw_setup(j,5,32'h40040000+j*256,0);
        #1;
        for (j=0;j<NM;j=j+1)
            check(m_awready[j]===1'b0,"full AW FIFO blocks fifth request");
        repeat(2) @(posedge clk);
        #1; check(aw_ct[1]==0,"no AW forwarded while slave stalled");
        @(negedge clk); aw_fifth_phase=1; s_awready[1]=1;
        for (k=0;k<5*NM;k=k+1) begin
            guard=0;
            while (aw_ct[1]<(k+1) && guard<60) begin
                @(posedge clk); #1; guard=guard+1;
            end
            check(guard<60,"next AW granted after previous WLAST");
            check(aw_ct[1]==k+1,"at most one new AW granted at this stage");
            owner=aw_id_log[k]>>IDW;
            orig_id=aw_id_log[k] & 15;
            expected=((k%NM)<<IDW)|(k/NM+1);
            check(aw_id_log[k]===expected,"strict AW round-robin fairness and ID extension");
            // Deliberately stall the first attempted W transfer.
            @(negedge clk);
            m_wvalid[owner]=1; m_wlast[owner]=1;
            m_wid[owner*IDW +: IDW]=orig_id;
            m_wstrb[owner*SW +: SW]=4'hF;
            m_wdata[owner*DW +: DW]=32'hA2000000+k;
            s_wready[1]=0;
            #1;
            check(s_wvalid[1]===1'b1,"correct slave receives WVALID under stall");
            check(m_wready[owner]===1'b0,"WREADY blocked by slave backpressure");
            @(posedge clk); #1;
            check(w_ct[1]==k,"stalled W does not transfer");
            check(aw_ct[1]==k+1,"AW does not advance ahead of stalled WLAST");
            @(negedge clk); s_wready[1]=1;
            @(posedge clk); #1;
            check(w_ct[1]==k+1,"final W beat transfers exactly once");
            check(w_id_log[k]===expected,"slave WID matches owning master and AWID");
            check(w_data_log[k]===32'hA2000000+k,"accepted WDATA preserved");
            check(w_last_log[k]===1'b1,"accepted final write beat asserts WLAST");
            @(negedge clk);
            m_wvalid[owner]=0; m_wlast[owner]=0; s_wready[1]=0;
            s_bvalid[1]=1; s_bid[XID +: XID]=expected;
            s_bresp[2 +: 2]=0; m_bready[owner]=0;
            #1;
            check(m_bvalid[owner]===1'b1,"B response routed by extended BID");
            check(m_bid[owner*IDW +: IDW]===orig_id,"BID restored at owning master");
            check(s_bready[1]===1'b0,"BREADY correctly stalls slave");
            old_count=b_ct[owner];
            @(posedge clk); #1;
            check(b_ct[owner]==old_count,"stalled B response not consumed");
            @(negedge clk); m_bready[owner]=1;
            @(posedge clk); #1;
            check(b_ct[owner]==old_count+1,"B response retired once");
            @(negedge clk); s_bvalid[1]=0; m_bready[owner]=0;
        end
        @(negedge clk); aw_fifth_phase=0; m_awvalid=0; s_awready=0;
        check(aw_ct[1]==5*NM,"all AW entries eventually forwarded");
        check(w_ct[1]==5*NM,"all matching final W beats accepted");
        for (j=0;j<NM;j=j+1) begin
            check(aw_fifth_accepted[j]===1'b1,"fifth AW request eventually accepted");
            check(maw_ct[j]==5,"each master enqueues exactly five AWs");
            check(b_ct[j]==5,"each master receives five B responses");
        end

        // ================================================================
        // CASE 3: two independent slaves accept 16- and 8-beat write bursts,
        // while another two send 16- and 8-beat read bursts. Variable stalls
        // on each path. Check every transferred WDATA/RDATA/ID/LAST.
        // ================================================================
        $display("CASE 3: simultaneous 16/8 beat AR-R and AW-W-B with stalls");
        reset_all();
        @(negedge clk);
        s_arready=4'b1111; s_awready=4'b1111;
        ar_setup(0,6,32'h40005000,15); // read from slave 1, 16 beats
        ar_setup(1,6,32'hC0005000,7);  // read from slave 3, 8 beats
        aw_setup(0,6,32'h00005000,15); // write to slave 0, 16 beats
        aw_setup(1,6,32'h80005000,7);  // write to slave 2, 8 beats
        m_arvalid[0]=1; m_arvalid[1]=1;
        m_awvalid[0]=1; m_awvalid[1]=1;
        @(posedge clk); #1;
        check(mar_ct[0]==1 && mar_ct[1]==1,"both masters accepted concurrent AR");
        check(maw_ct[0]==1 && maw_ct[1]==1,"both masters accepted concurrent AW");
        @(negedge clk); m_arvalid=0; m_awvalid=0;
        repeat(2) @(posedge clk);
        #1;
        check(ar_ct[1]==1 && ar_ct[3]==1,"parallel AR to two independent slaves");
        check(aw_ct[0]==1 && aw_ct[2]==1,"parallel AW to two independent slaves");
        check(aw_len_seen[0]===15 && aw_len_seen[2]===7,
              "AWLEN preserved at accepted slave handshakes");
        check(ar_len_seen[1]===15 && ar_len_seen[3]===7,
              "ARLEN preserved at accepted slave handshakes");
        wb0=0; wb1=0; rb0=0; rb1=0;
        for (t=0;t<160 && (wb0<16 || wb1<8 || rb0<16 || rb1<8);t=t+1) begin
            @(negedge clk);
            m_wvalid[0]=(wb0<16); m_wvalid[1]=(wb1<8);
            m_wid[0*IDW +: IDW]=6; m_wid[1*IDW +: IDW]=6;
            m_wstrb[0*SW +: SW]=4'hF; m_wstrb[1*SW +: SW]=4'hF;
            m_wdata[0*DW +: DW]=32'hA3000000+wb0;
            m_wdata[1*DW +: DW]=32'hB3000000+wb1;
            m_wlast[0]=(wb0==15); m_wlast[1]=(wb1==7);
            s_wready[0]=((t%3)!=0);
            s_wready[2]=((t%4)!=1);
            s_rvalid[1]=(rb0<16); s_rvalid[3]=(rb1<8);
            s_rid[1*XID +: XID]=6;
            s_rid[3*XID +: XID]=(1<<IDW)|6;
            s_rdata[1*DW +: DW]=32'hC3000000+rb0;
            s_rdata[3*DW +: DW]=32'hD3000000+rb1;
            s_rlast[1]=(rb0==15); s_rlast[3]=(rb1==7);
            m_rready[0]=((t%5)!=2);
            m_rready[1]=((t%4)!=0);
            #1;
            if (wb0<16) begin
                check(s_wvalid[0]===1'b1,"slave0 WVALID presented for active long burst");
                check(s_wid[0*XID +: XID]===6,"slave0 extended WID correct");
            end
            if (wb1<8) begin
                check(s_wvalid[2]===1'b1,"slave2 WVALID presented for active burst");
                check(s_wid[2*XID +: XID]===((1<<IDW)|6),"slave2 extended WID correct");
            end
            if (rb0<16) check(m_rvalid[0]===1'b1,"master0 sees pending long R burst");
            if (rb1<8) check(m_rvalid[1]===1'b1,"master1 sees pending R burst");
            @(posedge clk);
            if (s_wvalid[0] && s_wready[0]) begin
                check(s_wdata[0*DW +: DW]===32'hA3000000+wb0,"slave0 long WDATA exact beat");
                check(s_wlast[0]===(wb0==15),"slave0 WLAST occurs at beat16 only");
                wb0=wb0+1;
            end
            if (s_wvalid[2] && s_wready[2]) begin
                check(s_wdata[2*DW +: DW]===32'hB3000000+wb1,"slave2 WDATA exact beat");
                check(s_wlast[2]===(wb1==7),"slave2 WLAST occurs at beat8 only");
                wb1=wb1+1;
            end
            if (m_rvalid[0] && m_rready[0]) begin
                check(m_rid[0*IDW +: IDW]===6,"master0 original RID restored");
                check(m_rdata[0*DW +: DW]===32'hC3000000+rb0,"master0 RDATA exact beat");
                check(m_rlast[0]===(rb0==15),"master0 RLAST occurs at beat16 only");
                rb0=rb0+1;
            end
            if (m_rvalid[1] && m_rready[1]) begin
                check(m_rid[1*IDW +: IDW]===6,"master1 original RID restored");
                check(m_rdata[1*DW +: DW]===32'hD3000000+rb1,"master1 RDATA exact beat");
                check(m_rlast[1]===(rb1==7),"master1 RLAST occurs at beat8 only");
                rb1=rb1+1;
            end
        end
        check(t<160,"long concurrent R/W bursts complete before timeout");
        check(wb0==16 && wb1==8,"all 24 W beats accepted exactly once");
        check(rb0==16 && rb1==8,"all 24 R beats returned exactly once");
        check(w_ct[0]==16 && w_ct[2]==8,"slave-side W counters match burst lengths");
        check(r_ct[0]==16 && r_ct[1]==8,"master-side R counters match burst lengths");
        check(overlap_cycles>5,"W transfers overlap with R transfers in many cycles");
        @(negedge clk);
        m_wvalid=0; m_wlast=0; s_rvalid=0; s_rlast=0; m_rready=0;
        s_bvalid[0]=1; s_bvalid[2]=1;
        s_bid[0*XID +: XID]=6;
        s_bid[2*XID +: XID]=(1<<IDW)|6;
        m_bready[0]=1; m_bready[1]=1;
        #1;
        check(m_bvalid[0] && m_bvalid[1],"two simultaneous B responses route correctly");
        check(m_bid[0*IDW +: IDW]===6 && m_bid[1*IDW +: IDW]===6,
              "both masters receive original BID after long write");
        @(posedge clk); #1;
        check(b_ct[0]==1 && b_ct[1]==1,"both long writes receive B completion");
        @(negedge clk); s_bvalid=0; m_bready=0;

        // ================================================================
        // CASE 4: outstanding transactions on several masters: one stalled
        // B response, one stalled R response, a partially transferred W
        // burst, and additional queued AR/AW. Assert asynchronous reset,
        // then reissue IDs to different destinations to verify full recovery.
        // ================================================================
        $display("CASE 4: reset with multiple outstanding R/W transactions");
        reset_all();
        // Complete master1's write to slave2, but hold the B response.
        @(negedge clk);
        aw_setup(1,7,32'h80007000,0);
        m_awvalid[1]=1; s_awready[2]=1;
        @(posedge clk); #1;
        check(maw_ct[1]==1,"master1 write accepted before B stall");
        @(negedge clk); m_awvalid[1]=0;
        repeat(2) @(posedge clk);
        #1; check(aw_ct[2]==1,"slave2 accepted master1 AW");
        @(negedge clk);
        m_wvalid[1]=1; m_wid[1*IDW +: IDW]=7;
        m_wdata[1*DW +: DW]=32'hA4000001;
        m_wstrb[1*SW +: SW]=4'hF;
        m_wlast[1]=1; s_wready[2]=1;
        @(posedge clk); #1;
        check(w_ct[2]==1,"master1 completed write data before B stall");
        @(negedge clk);
        m_wvalid[1]=0; m_wlast[1]=0; s_wready[2]=0;
        s_bvalid[2]=1; s_bid[2*XID +: XID]=(1<<IDW)|7;
        s_bresp[2*2 +: 2]=0;
        // All masters queue AR/AW at slave1. Master0 will get AW grant
        // and send only first beat of a four-beat burst.
        for (j=0;j<NM;j=j+1) begin
            ar_setup(j,7,32'h40008000+j*256,0);
            aw_setup(j,8,32'h40009000+j*256,3);
            m_arvalid[j]=1; m_awvalid[j]=1;
        end
        s_arready[1]=1; s_awready[1]=1;
        @(posedge clk); #1;
        for (j=0;j<NM;j=j+1) begin
            check(mar_ct[j]==1,"every master has outstanding AR before reset");
            check(maw_ct[j]==(j==1?2:1),"every master has outstanding AW before reset");
        end
        @(negedge clk); m_arvalid=0; m_awvalid=0;
        @(posedge clk); #1;
        check(ar_ct[1]==1 && aw_ct[1]==1,"one AR and AW reach slave1 before reset");
        @(negedge clk); s_arready[1]=0; s_awready[1]=0;
        m_wvalid[0]=1; m_wid[0*IDW +: IDW]=8;
        m_wdata[0*DW +: DW]=32'hA4000000;
        m_wstrb[0*SW +: SW]=4'hF;
        m_wlast[0]=0; s_wready[1]=1;
        @(posedge clk); #1;
        check(w_ct[1]==1,"master0 active W burst partially transferred");
        @(negedge clk);
        m_wvalid[0]=0; s_wready[1]=0;
        s_rvalid[1]=1; s_rlast[1]=1;
        s_rid[1*XID +: XID]=7;
        s_rdata[1*DW +: DW]=32'hC4000000;
        m_rready=0; m_bready=0;
        #1;
        check(m_rvalid[0]===1'b1,"stalled outstanding R visible before reset");
        check(m_bvalid[1]===1'b1,"stalled outstanding B visible before reset");
        check(s_rready[1]===1'b0 && s_bready[2]===1'b0,
              "both response channels held by backpressure");
        @(posedge clk); #1;
        @(negedge clk);
        rst_n=0;
        s_rvalid=0; s_bvalid=0; s_rlast=0;
        m_wvalid=0; m_awvalid=0; m_arvalid=0;
        #1;
        check(s_arvalid==0 && s_awvalid==0 && s_wvalid==0,
              "reset clears outgoing AR/AW/W valid");
        check(m_rvalid==0 && m_bvalid==0,
              "reset clears outgoing R/B valid");
        repeat(3) @(posedge clk);
        @(negedge clk); rst_n=1;
        s_arready=0; s_awready=0; s_wready=0;
        @(posedge clk); #1;
        check(s_arvalid==0 && s_awvalid==0,"no stale queued addresses after reset");
        check(m_rvalid==0 && m_bvalid==0,"no stale responses after reset");
        // Reissue same IDs to destinations different from outstanding ones.
        @(negedge clk);
        ar_setup(0,7,32'h8000A000,0);
        aw_setup(0,8,32'h8000B000,0);
        ar_setup(1,7,32'h0000A000,0);
        aw_setup(1,7,32'h0000B000,0);
        m_arvalid[0]=1; m_arvalid[1]=1;
        m_awvalid[0]=1; m_awvalid[1]=1;
        s_arready=4'b1111; s_awready=4'b1111;
        #1;
        check(m_arready[0] && m_arready[1] && m_awready[0] && m_awready[1],
              "reset cleared trackers and allows ID reuse on other slaves");
        @(posedge clk); #1;
        check(mar_ct[0]==1 && mar_ct[1]==1,"both fresh AR accepted after reset");
        check(maw_ct[0]==1 && maw_ct[1]==1,"both fresh AW accepted after reset");
        @(negedge clk); m_arvalid=0; m_awvalid=0;
        repeat(2) @(posedge clk);
        #1;
        check(ar_ct[0]==1 && ar_ct[2]==1,"fresh ARs reach new slaves");
        check(aw_ct[0]==1 && aw_ct[2]==1,"fresh AWs reach new slaves");
        @(negedge clk);
        m_wvalid[0]=1; m_wvalid[1]=1;
        m_wid[0*IDW +: IDW]=8; m_wid[1*IDW +: IDW]=7;
        m_wdata[0*DW +: DW]=32'hA4000010;
        m_wdata[1*DW +: DW]=32'hA4000011;
        m_wstrb[0*SW +: SW]=4'hF; m_wstrb[1*SW +: SW]=4'hF;
        m_wlast[0]=1; m_wlast[1]=1;
        s_wready=4'b0101;
        s_rvalid[0]=1; s_rvalid[2]=1;
        s_rid[0*XID +: XID]=(1<<IDW)|7;
        s_rid[2*XID +: XID]=7;
        s_rlast[0]=1; s_rlast[2]=1;
        s_rdata[0*DW +: DW]=32'hC4000011;
        s_rdata[2*DW +: DW]=32'hC4000010;
        m_rready[0]=1; m_rready[1]=1;
        #1;
        check(m_rvalid[0] && m_rvalid[1],"recovered R routes to both masters");
        check(s_wvalid[0] && s_wvalid[2],"recovered W routes to both slaves");
        @(posedge clk); #1;
        check(w_ct[0]==1 && w_ct[2]==1,"both fresh W handshakes complete");
        check(r_ct[0]==1 && r_ct[1]==1,"both fresh read bursts complete");
        @(negedge clk);
        m_wvalid=0; m_wlast=0; s_rvalid=0; s_rlast=0;
        s_bvalid[0]=1; s_bvalid[2]=1;
        s_bid[0*XID +: XID]=(1<<IDW)|7;
        s_bid[2*XID +: XID]=8;
        m_bready[0]=1; m_bready[1]=1;
        @(posedge clk); #1;
        check(b_ct[0]==1 && b_ct[1]==1,"both fresh writes complete after reset");
        @(negedge clk); s_bvalid=0; m_bready=0;

        $display("===========================================================");
        $display("MULTI-MASTER STRESS TESTS (NM=%0d): %0d PASS, %0d FAIL",NM,passes,fails);
        if (fails==0) $display("ALL MULTI-MASTER STRESS TESTS PASSED");
        else $display("ERROR: MULTI-MASTER STRESS TESTS FAILED");
        $finish;
    end

    initial begin
        #500000;
        $display("TIMEOUT: multi-master stress test NM=%0d",NM);
        $finish;
    end
endmodule
