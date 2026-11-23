`timescale 1ns / 1ps
// Directed AXI3 multi-master AW/W/B regression for Icarus Verilog -g2005.
// Run with -DMM_TEST_NM=2 / 3 / 4 (not -P, for older Icarus versions).
module tb_mm_aw_w_b;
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
    reg [NM*SW-1:0] m_wstrb=0;
    reg [NM-1:0] m_wlast=0, m_wvalid=0;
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
    wire [NS*SW-1:0] s_wstrb;
    wire [NS-1:0] s_wlast, s_wvalid;
    reg [NS-1:0] s_wready=0;

    reg [NS*XID-1:0] s_bid=0;
    reg [NS*2-1:0] s_bresp=0;
    reg [NS-1:0] s_bvalid=0;
    wire [NS-1:0] s_bready;

    axi_mm_write_path #(.NM(NM),.NS(NS),.AXI_ADDR_WIDTH(AW),
         .AXI_DATA_WIDTH(DW),.AXI_ID_WIDTH(IDW)) dut (
        .AXI_ACLK(clk), .AXI_ARESETn(rst_n),
        .M_AXI_AWID(m_awid), .M_AXI_AWADDR(m_awaddr),
        .M_AXI_AWLEN(m_awlen), .M_AXI_AWSIZE(m_awsize),
        .M_AXI_AWBURST(m_awburst), .M_AXI_AWLOCK(m_awlock),
        .M_AXI_AWCACHE(m_awcache), .M_AXI_AWPROT(m_awprot),
        .M_AXI_AWVALID(m_awvalid), .M_AXI_AWREADY(m_awready),
        .M_AXI_WID(m_wid), .M_AXI_WDATA(m_wdata),
        .M_AXI_WSTRB(m_wstrb), .M_AXI_WLAST(m_wlast),
        .M_AXI_WVALID(m_wvalid), .M_AXI_WREADY(m_wready),
        .M_AXI_BID(m_bid), .M_AXI_BRESP(m_bresp),
        .M_AXI_BVALID(m_bvalid), .M_AXI_BREADY(m_bready),
        .S_AXI_AWID(s_awid), .S_AXI_AWADDR(s_awaddr),
        .S_AXI_AWLEN(s_awlen), .S_AXI_AWSIZE(s_awsize),
        .S_AXI_AWBURST(s_awburst), .S_AXI_AWLOCK(s_awlock),
        .S_AXI_AWCACHE(s_awcache), .S_AXI_AWPROT(s_awprot),
        .S_AXI_AWVALID(s_awvalid), .S_AXI_AWREADY(s_awready),
        .S_AXI_WID(s_wid), .S_AXI_WDATA(s_wdata),
        .S_AXI_WSTRB(s_wstrb), .S_AXI_WLAST(s_wlast),
        .S_AXI_WVALID(s_wvalid), .S_AXI_WREADY(s_wready),
        .S_AXI_BID(s_bid), .S_AXI_BRESP(s_bresp),
        .S_AXI_BVALID(s_bvalid), .S_AXI_BREADY(s_bready)
    );

    integer passes=0, fails=0;
    task check;
        input condition;
        input [511:0] what;
        begin
            if (condition === 1'b1) passes=passes+1;
            else begin
                fails=fails+1;
                $display("FAIL: %0s (t=%0t)",what,$time);
            end
        end
    endtask

    integer aw_count[0:NS-1];
    integer w_count[0:NS-1];
    integer b_count[0:NM-1];
    integer maw_count[0:NM-1];
    integer aw_cycle[0:NS-1];
    reg [XID-1:0] aw_seen_id[0:63];
    reg [AW-1:0] aw_seen_addr[0:63];
    reg [XID-1:0] w_seen_id[0:127];
    reg [DW-1:0] w_seen_data[0:127];
    reg w_seen_last[0:127];
    reg [IDW-1:0] b_seen_id[0:63];
    integer cycle=0;
    integer j;

    // Monitor actual handshakes at rising clock edges, not combinational VALID.
    always @(posedge clk) begin
        if (!rst_n) begin
            cycle=0;
            for (j=0;j<NS;j=j+1) begin
                aw_count[j]=0;
                w_count[j]=0;
                aw_cycle[j]=0;
            end
            for (j=0;j<NM;j=j+1) begin
                b_count[j]=0;
                maw_count[j]=0;
            end
        end else begin
            cycle=cycle+1;
            for (j=0;j<NM;j=j+1) begin
                if (m_awvalid[j] && m_awready[j])
                    maw_count[j]=maw_count[j]+1;
                if (m_bvalid[j] && m_bready[j]) begin
                    b_seen_id[j*16+b_count[j]]=m_bid[j*IDW +: IDW];
                    b_count[j]=b_count[j]+1;
                end
            end
            for (j=0;j<NS;j=j+1) begin
                if (s_awvalid[j] && s_awready[j]) begin
                    aw_seen_id[j*16+aw_count[j]]=s_awid[j*XID +: XID];
                    aw_seen_addr[j*16+aw_count[j]]=s_awaddr[j*AW +: AW];
                    aw_cycle[j]=cycle;
                    aw_count[j]=aw_count[j]+1;
                end
                if (s_wvalid[j] && s_wready[j]) begin
                    w_seen_id[j*32+w_count[j]]=s_wid[j*XID +: XID];
                    w_seen_data[j*32+w_count[j]]=s_wdata[j*DW +: DW];
                    w_seen_last[j*32+w_count[j]]=s_wlast[j];
                    w_count[j]=w_count[j]+1;
                end
            end
        end
    end

    task reset_all;
        begin
            @(negedge clk);
            rst_n=0;
            m_awvalid=0; m_wvalid=0; m_wlast=0; m_bready=0;
            s_awready=0; s_wready=0; s_bvalid=0;
            repeat (3) @(posedge clk);
            @(negedge clk);
            rst_n=1;
        end
    endtask

    // Issue a two-beat W burst only after the corresponding AW is granted.
    // The first beat is stalled; AW for the next master must not pass yet.
    task send_two_beats;
        input integer master;
        input integer slave;
        input integer original_id;
        input integer original_aw_count;
        input [DW-1:0] base_data;
        integer old_w_count;
        begin
            old_w_count=w_count[slave];
            @(negedge clk);
            m_wid[master*IDW +: IDW]=original_id;
            m_wdata[master*DW +: DW]=base_data;
            m_wstrb[master*SW +: SW]={SW{1'b1}};
            m_wlast[master]=0;
            m_wvalid[master]=1;
            s_wready[slave]=0;
            #1;
            check(s_wvalid[slave]===1'b1,"selected slave sees WVALID while stalled");
            check(m_wready[master]===1'b0,"stalled destination lowers master WREADY");
            check(s_wid[slave*XID +: XID]===((master << IDW)|original_id),
                  "WID includes originating master prefix");
            check(s_wdata[slave*DW +: DW]===base_data,"first WDATA matches master");
            @(posedge clk); #1;
            check(w_count[slave]==old_w_count,"stalled first beat not consumed");
            check(aw_count[slave]==original_aw_count,"AW does not advance while W stalled");
            @(negedge clk); s_wready[slave]=1;
            @(posedge clk); #1;
            check(w_count[slave]==old_w_count+1,"first beat accepted exactly once");
            check(w_seen_last[slave*32+old_w_count]===1'b0,"first beat is not WLAST");
            check(aw_count[slave]==original_aw_count,"AW remains locked after non-final W");
            @(negedge clk);
            m_wdata[master*DW +: DW]=base_data+1;
            m_wlast[master]=1;
            @(posedge clk); #1;
            check(w_count[slave]==old_w_count+2,"final beat accepted exactly once");
            check(w_seen_last[slave*32+old_w_count+1]===1'b1,"final beat carries WLAST");
            check(w_seen_data[slave*32+old_w_count+1]===base_data+1,
                  "second WDATA matches master");
            @(negedge clk);
            m_wvalid[master]=0;
            m_wlast[master]=0;
            s_wready[slave]=0;
        end
    endtask

    integer a,b;
    reg [XID-1:0] expected_id;

    initial begin
        $dumpfile("mm_aw_w_b.vcd"); $dumpvars(0,tb_mm_aw_w_b);
        if (NM < 2 || NM > 4) begin
            $display("TEST CONFIG ERROR: expected NM=2,3,4");
            $finish;
        end

        // ------------------------------------------------------------------
        // CASE 1: Same-slave AW contention, held AW, round-robin ownership,
        // two-beat bursts, W stalls, and B responses in reverse grant order.
        // ------------------------------------------------------------------
        $display("CASE 1: round-robin AW contention, W ownership, B routing (NM=%0d)",NM);
        reset_all();
        @(negedge clk);
        for (a=0;a<NM;a=a+1) begin
            m_awvalid[a]=1;
            m_awid[a*IDW +: IDW]=4'd3;
            m_awaddr[a*AW +: AW]=32'h40001000+a*256; // slave 1
            m_awlen[a*4 +: 4]=4'd1; // two beats
            m_awsize[a*3 +: 3]=3'd2;
            m_awburst[a*2 +: 2]=2'b01;
        end
        @(posedge clk); #1;
        for (a=0;a<NM;a=a+1)
            check(maw_count[a]==1,"every master independently queued first AW");
        @(negedge clk); m_awvalid=0;
        repeat(2) @(posedge clk); #1;
        check(aw_count[1]==0,"stalled slave has accepted no AW");
        check(s_awvalid[1]===1'b1,"slave sees pending AWVALID");
        check(s_awid[1*XID +: XID]===5'd3,"first contender is master zero, ID 3");
        check(s_awaddr[1*AW +: AW]===32'h40001000,"AW address stable under stall");
        @(negedge clk); s_awready[1]=1;
        @(posedge clk); #1;
        check(aw_count[1]==1,"first slave AW accepted");
        check(s_awvalid[1]===1'b0,"slave AWVALID blocked during active W burst");

        for (a=0;a<NM;a=a+1) begin
            if (a>0) begin
                @(posedge clk); #1;
            end
            check(aw_count[1]==a+1,"exactly one AW granted before each W burst");
            expected_id=(a << IDW)|4'd3;
            check(aw_seen_id[1*16+a]===expected_id,
                  "same-slave round-robin AW master and extended ID correct");
            check(aw_seen_addr[1*16+a]===32'h40001000+a*256,
                  "AW carried correct address for selected master");
            send_two_beats(a,1,3,a+1,32'hA0000000+a*256);
        end
        check(aw_count[1]==NM,"all contended AWs eventually accepted");
        check(w_count[1]==2*NM,"all noninterleaved W beats received");
        @(posedge clk); #1;
        check(s_awvalid[1]===1'b0,"no AW repeated after final W burst");

        // Return B in reverse master order: the tracker must remain busy until
        // each B handshake, even though the AW FIFO already drained.
        for (a=NM-1;a>=0;a=a-1) begin
            @(negedge clk);
            s_bvalid[1]=1;
            s_bid[1*XID +: XID]=(a << IDW)|4'd3;
            s_bresp[1*2 +: 2]=2'b00;
            m_bready[a]=0;
            #1;
            check(m_bvalid[a]===1'b1,"BVALID routed to master from extended BID");
            check(m_bid[a*IDW +: IDW]===4'd3,"master sees original BID only");
            check(s_bready[1]===1'b0,"B stalls when destination master not ready");
            repeat(2) @(posedge clk);
            #1;
            check(m_bvalid[a]===1'b1,"stalled BVALID held");
            @(negedge clk); m_bready[a]=1;
            @(posedge clk); #1;
            check(b_count[a]==1,"B accepted exactly once by owning master");
            check(b_seen_id[a*16]===4'd3,"accepted BID stripped of master prefix");
            @(negedge clk); m_bready[a]=0; s_bvalid[1]=0;
        end
        check(b_count[0]==1 && b_count[1]==1,"both master response trackers serviced");

        // ------------------------------------------------------------------
        // CASE 2: Different slave ports can accept AW and W concurrently;
        // same original ID is disambiguated by prefix. B arbitration is held
        // while master 1 stalls even when another slave offers B later.
        // ------------------------------------------------------------------
        $display("CASE 2: parallel writes, independent stalls, held B selection");
        reset_all();
        @(negedge clk);
        s_awready=4'b1101; // slave 0,2,3 ready; 1 not relevant
        m_awvalid[0]=1; m_awvalid[1]=1;
        m_awid[0*IDW +: IDW]=4'd3;
        m_awid[1*IDW +: IDW]=4'd3;
        m_awaddr[0*AW +: AW]=32'h00001000; // slave 0
        m_awaddr[1*AW +: AW]=32'h80002000; // slave 2
        m_awlen[0*4 +: 4]=0; m_awlen[1*4 +: 4]=0;
        @(posedge clk); #1;
        check(maw_count[0]==1 && maw_count[1]==1,"parallel master AW enqueue");
        @(negedge clk);
        m_awvalid[0]=0;
        m_awvalid[1]=1;
        m_awid[1*IDW +: IDW]=4'd4;
        m_awaddr[1*AW +: AW]=32'hC0003000; // master 1 second request, slave 3
        @(posedge clk); #1;
        check(aw_count[0]==1 && aw_count[2]==1,
              "different slaves accept AW simultaneously");
        check(aw_cycle[0]==aw_cycle[2],"independent slaves issue AW same cycle");
        check(maw_count[1]==2,"master 1 queued second AW with different ID");
        check(aw_seen_id[0*16]===5'd3,"slave 0 AWID belongs to master 0");
        check(aw_seen_id[2*16]===((1 << IDW)|3),"slave 2 AWID belongs to master 1");
        @(negedge clk); m_awvalid=0;

        // Both masters offer one-beat W concurrently, but slave 2 stalls.
        m_wvalid[0]=1; m_wvalid[1]=1;
        m_wid[0*IDW +: IDW]=4'd3;
        m_wid[1*IDW +: IDW]=4'd3;
        m_wdata[0*DW +: DW]=32'h12340000;
        m_wdata[1*DW +: DW]=32'h56780000;
        m_wstrb[0*SW +: SW]={SW{1'b1}};
        m_wstrb[1*SW +: SW]={SW{1'b1}};
        m_wlast[0]=1; m_wlast[1]=1;
        s_wready[0]=1; s_wready[2]=0;
        #1;
        check(s_wvalid[0]===1'b1 && s_wvalid[2]===1'b1,
              "both slave WVALID outputs active in parallel");
        check(m_wready[0]===1'b1 && m_wready[1]===1'b0,
              "per-slave WREADY backpressure is independent");
        @(posedge clk); #1;
        check(w_count[0]==1 && w_count[2]==0,"one slave accepts W while other stalls");
        check(w_seen_data[0*32]===32'h12340000,"slave 0 received master 0 data");
        @(negedge clk); m_wvalid[0]=0; s_wready[0]=0;
        #1;
        check(s_wvalid[2]===1'b1,"stalled master 1 W remains presented");
        check(s_wdata[2*DW +: DW]===32'h56780000,"stalled WDATA remains stable");
        s_wready[2]=1;
        @(posedge clk); #1;
        check(w_count[2]==1,"second slave W accepted after stall released");
        check(w_seen_id[2*32]===((1 << IDW)|3),"slave 2 received correct WID prefix");
        @(negedge clk); m_wvalid[1]=0; s_wready[2]=0;
        @(posedge clk); #1;
        check(aw_count[3]==1,"next queued AW for master 1 advances only after WLAST");
        check(aw_seen_id[3*16]===((1 << IDW)|4),"second AW original ID 4 correctly extended");

        // Slave 3 stalls the next, correctly formed one-beat W transfer.
        @(negedge clk);
        m_wid[1*IDW +: IDW]=4'd4;
        m_wdata[1*DW +: DW]=32'hABCDEF12;
        m_wvalid[1]=1;
        m_wlast[1]=1;
        s_wready[3]=0;
        #1;
        check(s_wvalid[3]===1'b1 && m_wready[1]===1'b0,
              "slave 3 backpressures next queued write burst");
        @(posedge clk); #1;
        check(w_count[3]==0,"stalled final W beat not accepted early");
        @(negedge clk); s_wready[3]=1;
        @(posedge clk); #1;
        check(w_count[3]==1,"final WLAST accepted on handshake");
        check(w_seen_data[3*32]===32'hABCDEF12,"slave 3 received second transaction data");
        @(negedge clk); m_wvalid[1]=0; s_wready[3]=0;

        // Return slave 0 B to master 0. Hold slave 2 B for master 1;
        // slave 3 starts presenting its B later, but may not steal the mux.
        @(negedge clk);
        s_bvalid[0]=1; s_bvalid[2]=1;
        s_bid[0*XID +: XID]=5'd3;
        s_bid[2*XID +: XID]=(1 << IDW)|4'd3;
        m_bready[0]=1; m_bready[1]=0;
        #1;
        check(m_bvalid[0]===1'b1 && m_bvalid[1]===1'b1,
              "simultaneous B responses routed to different masters");
        check(s_bready[0]===1'b1 && s_bready[2]===1'b0,
              "BREADY individually routed to response owners");
        @(posedge clk); #1;
        check(b_count[0]==1 && b_count[1]==0,"only ready master's B consumed");
        @(negedge clk);
        s_bvalid[0]=0;
        s_bvalid[3]=1;
        s_bid[3*XID +: XID]=(1 << IDW)|4'd4;
        s_bresp[3*2 +: 2]=2'b10;
        repeat(2) @(posedge clk); #1;
        check(m_bid[1*IDW +: IDW]===4'd3,"stalled BID does not switch slaves");
        check(s_bready[3]===1'b0,"later B not consumed while earlier B stalled");
        @(negedge clk); m_bready[1]=1;
        @(posedge clk); #1;
        check(b_count[1]==1,"master 1 accepted earlier stalled B");
        @(negedge clk); s_bvalid[2]=0;
        @(posedge clk); #1;
        check(b_count[1]==2,"master 1 accepted second slave response");
        check(b_seen_id[1*16]===4'd3 && b_seen_id[1*16+1]===4'd4,
              "both master 1 response IDs preserved in order of acceptance");
        @(negedge clk); s_bvalid[3]=0; m_bready=0;

        // ------------------------------------------------------------------
        // CASE 3: Reset while an AW has been granted and a W burst is active.
        // The interconnect must recover and accept a fresh same-ID request.
        // ------------------------------------------------------------------
        $display("CASE 3: mid-burst reset and fresh write recovery");
        reset_all();
        @(negedge clk);
        s_awready[1]=1;
        m_awvalid[0]=1;
        m_awid[0*IDW +: IDW]=4'd5;
        m_awaddr[0*AW +: AW]=32'h40004000;
        m_awlen[0*4 +: 4]=4'd3; // four beats, then reset midstream
        @(posedge clk); #1;
        @(negedge clk); m_awvalid[0]=0;
        @(posedge clk); #1;
        check(aw_count[1]==1,"pre-reset AW reached slave 1");
        @(negedge clk);
        m_wid[0*IDW +: IDW]=4'd5;
        m_wdata[0*DW +: DW]=32'hDEAD0001;
        m_wstrb[0*SW +: SW]={SW{1'b1}};
        m_wlast[0]=0; m_wvalid[0]=1; s_wready[1]=1;
        @(posedge clk); #1;
        check(w_count[1]==1,"pre-reset first W beat accepted");
        @(negedge clk); rst_n=0; m_wvalid=0; s_wready=0;
        #1;
        check(s_awvalid===4'b0000 && s_wvalid===4'b0000,
              "reset suppresses slave AWVALID and WVALID");
        check(m_bvalid==={NM{1'b0}},"reset suppresses master BVALID");
        repeat(3) @(posedge clk);
        @(negedge clk); rst_n=1;
        @(negedge clk);
        m_awvalid[0]=1;
        m_awid[0*IDW +: IDW]=4'd5;
        m_awaddr[0*AW +: AW]=32'h40005000;
        m_awlen[0*4 +: 4]=4'd0;
        @(posedge clk); #1;
        check(maw_count[0]==1,"fresh same-ID AW accepted after reset");
        @(negedge clk); m_awvalid[0]=0;
        @(posedge clk); #1;
        check(aw_count[1]==1,"fresh post-reset AW reached slave");
        @(negedge clk);
        m_wid[0*IDW +: IDW]=4'd5;
        m_wlast[0]=1; m_wvalid[0]=1;
        s_wready[1]=1;
        @(posedge clk); #1;
        check(w_count[1]==1,"fresh post-reset WLAST accepted");
        @(negedge clk); m_wvalid[0]=0; s_wready[1]=0;
        s_bvalid[1]=1; s_bid[1*XID +: XID]=5'd5;
        m_bready[0]=1;
        @(posedge clk); #1;
        check(b_count[0]==1,"fresh post-reset B accepted");
        @(negedge clk); s_bvalid[1]=0; m_bready=0;

        $display("MULTI-MASTER AW/W/B TESTS (NM=%0d): %0d PASS, %0d FAIL",NM,passes,fails);
        if (fails==0) $display("ALL MULTI-MASTER AW/W/B TESTS PASSED");
        else $display("MULTI-MASTER AW/W/B TESTS FAILED");
        $finish;
    end

    initial begin
        #50000;
        $display("TIMEOUT: multi-master write-path test did not complete");
        $finish;
    end
endmodule
