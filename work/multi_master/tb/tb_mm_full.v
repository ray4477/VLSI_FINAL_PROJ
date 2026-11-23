`timescale 1ns / 1ps
// Combined five-channel AXI3 multi-master directed regression.
// Verilog-2005 (compatible with legacy Icarus: -g2005, -DMM_TEST_NM=N).
// Exercises the *same instance* of the integrated interconnect for AR/R and
// AW/W/B concurrently; slave responses are explicitly supplied by this TB.
module tb_mm_full;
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

    integer passes=0, fails=0;
    task check;
        input condition;
        input [511:0] what;
        begin
            if (condition === 1'b1) passes=passes+1;
            else begin
                fails=fails+1;
                $display("FAIL: %0s (t=%0t, NM=%0d)",what,$time,NM);
            end
        end
    endtask

    integer ar_count[0:NS-1];
    integer aw_count[0:NS-1];
    integer w_count[0:NS-1];
    integer r_count[0:NM-1];
    integer b_count[0:NM-1];
    integer mar_count[0:NM-1];
    integer maw_count[0:NM-1];
    integer ar_cycle[0:NS-1];
    integer aw_cycle[0:NS-1];
    integer w_cycle[0:NS-1];
    integer r_cycle[0:NM-1];
    integer b_cycle[0:NM-1];
    reg [XID-1:0] ar_seen_id[0:NS*16-1];
    reg [XID-1:0] aw_seen_id[0:NS*16-1];
    reg [XID-1:0] w_seen_id[0:NS*32-1];
    reg [DW-1:0] w_seen_data[0:NS*32-1];
    reg w_seen_last[0:NS*32-1];
    reg [IDW-1:0] r_seen_id[0:NM*16-1];
    reg [DW-1:0] r_seen_data[0:NM*16-1];
    reg [IDW-1:0] b_seen_id[0:NM*16-1];
    integer overlap_wr=0, parallel_w=0, parallel_r=0;
    integer cycle=0;
    integer j;
    // Sample successful transfers at the rising clock edge only.
    always @(posedge clk) begin
        if (!rst_n) begin
            cycle=0;
            overlap_wr=0;
            parallel_w=0;
            parallel_r=0;
            for (j=0;j<NS;j=j+1) begin
                ar_count[j]=0; aw_count[j]=0; w_count[j]=0;
                ar_cycle[j]=0; aw_cycle[j]=0; w_cycle[j]=0;
            end
            for (j=0;j<NM;j=j+1) begin
                r_count[j]=0; b_count[j]=0;
                mar_count[j]=0; maw_count[j]=0;
                r_cycle[j]=0; b_cycle[j]=0;
            end
        end else begin
            cycle=cycle+1;
            for (j=0;j<NM;j=j+1) begin
                if (m_arvalid[j] && m_arready[j])
                    mar_count[j]=mar_count[j]+1;
                if (m_awvalid[j] && m_awready[j])
                    maw_count[j]=maw_count[j]+1;
                if (m_rvalid[j] && m_rready[j]) begin
                    r_seen_id[j*16+r_count[j]]=m_rid[j*IDW +: IDW];
                    r_seen_data[j*16+r_count[j]]=m_rdata[j*DW +: DW];
                    r_cycle[j]=cycle;
                    r_count[j]=r_count[j]+1;
                end
                if (m_bvalid[j] && m_bready[j]) begin
                    b_seen_id[j*16+b_count[j]]=m_bid[j*IDW +: IDW];
                    b_cycle[j]=cycle;
                    b_count[j]=b_count[j]+1;
                end
            end
            for (j=0;j<NS;j=j+1) begin
                if (s_arvalid[j] && s_arready[j]) begin
                    ar_seen_id[j*16+ar_count[j]]=s_arid[j*XID +: XID];
                    ar_cycle[j]=cycle;
                    ar_count[j]=ar_count[j]+1;
                end
                if (s_awvalid[j] && s_awready[j]) begin
                    aw_seen_id[j*16+aw_count[j]]=s_awid[j*XID +: XID];
                    aw_cycle[j]=cycle;
                    aw_count[j]=aw_count[j]+1;
                end
                if (s_wvalid[j] && s_wready[j]) begin
                    w_seen_id[j*32+w_count[j]]=s_wid[j*XID +: XID];
                    w_seen_data[j*32+w_count[j]]=s_wdata[j*DW +: DW];
                    w_seen_last[j*32+w_count[j]]=s_wlast[j];
                    w_cycle[j]=cycle;
                    w_count[j]=w_count[j]+1;
                end
            end
            if ((|(s_wvalid & s_wready)) && (|(m_rvalid & m_rready)))
                overlap_wr=overlap_wr+1;
            if (s_wvalid[0] && s_wready[0] &&
                s_wvalid[2] && s_wready[2]) parallel_w=parallel_w+1;
            if (m_rvalid[0] && m_rready[0] &&
                m_rvalid[1] && m_rready[1]) parallel_r=parallel_r+1;
        end
    end

    task reset_all;
        begin
            @(negedge clk);
            rst_n=0;
            m_arvalid=0; m_awvalid=0; m_wvalid=0;
            m_wlast=0; m_rready=0; m_bready=0;
            s_arready=0; s_awready=0; s_wready=0;
            s_rvalid=0; s_rlast=0; s_bvalid=0;
            repeat(3) @(posedge clk);
            @(negedge clk); rst_n=1;
        end
    endtask

    // One master's two-beat write and single-beat read execute concurrently.
    // The first W beat and R response must hold during a deliberate stall.
    task read_during_write;
        input integer master;
        reg [DW-1:0] base_data;
        reg [DW-1:0] response_data;
        integer before_w;
        integer before_r;
        begin
            before_w=w_count[1];
            before_r=r_count[master];
            base_data=32'hA0100000 + (master<<8);
            response_data=32'hC0200000 + (master<<8);
            @(negedge clk);
            m_wvalid[master]=1;
            m_wid[master*IDW +: IDW]=4'd3;
            m_wdata[master*DW +: DW]=base_data;
            m_wstrb[master*SW +: SW]=4'hF;
            m_wlast[master]=0;
            s_wready[1]=0;
            s_rvalid[1]=1;
            s_rlast[1]=1;
            s_rid[1*XID +: XID]=(master<<IDW)|4'd3;
            s_rdata[1*DW +: DW]=response_data;
            s_rresp[1*2 +: 2]=2'b00;
            m_rready[master]=0;
            #1;
            check(s_wvalid[1]===1'b1,"WVALID visible at selected slave under stall");
            check(m_wready[master]===1'b0,"WREADY stalled for selected master");
            check(m_rvalid[master]===1'b1,"RVALID visible at owning master under stall");
            check(s_rready[1]===1'b0,"RREADY stalled at responding slave");
            check(s_wid[1*XID +: XID]===((master<<IDW)|4'd3),
                  "extended WID preserves master port and original ID");
            check(m_rid[master*IDW +: IDW]===4'd3,"master receives original RID");
            check(m_rdata[master*DW +: DW]===response_data,
                  "R data remains correct while stalled");
            @(posedge clk); #1;
            check(w_count[1]==before_w && r_count[master]==before_r,
                  "stalled R and W do not transfer");
            @(negedge clk);
            s_wready[1]=1;
            m_rready[master]=1;
            @(posedge clk); #1;
            check(w_count[1]==before_w+1,"first write beat transferred once");
            check(r_count[master]==before_r+1,"read response transferred once");
            check(w_seen_id[1*32+before_w]===((master<<IDW)|4'd3),
                  "correct master ownership of accepted write beat");
            check(w_seen_data[1*32+before_w]===base_data,
                  "first accepted WDATA correct");
            check(w_seen_last[1*32+before_w]===1'b0,
                  "first accepted W beat is not last");
            check(r_seen_data[master*16+before_r]===response_data,
                  "accepted R data matches expected data");
            check(r_seen_id[master*16+before_r]===4'd3,
                  "accepted R ID is original master ID");
            @(negedge clk);
            s_rvalid[1]=0;
            m_rready[master]=0;
            m_wdata[master*DW +: DW]=base_data+1;
            m_wlast[master]=1;
            @(posedge clk); #1;
            check(w_count[1]==before_w+2,"second W beat accepted exactly once");
            check(w_seen_data[1*32+before_w+1]===base_data+1,
                  "final WDATA correct");
            check(w_seen_last[1*32+before_w+1]===1'b1,
                  "second W beat carries WLAST");
            @(negedge clk);
            m_wvalid[master]=0;
            m_wlast[master]=0;
            s_wready[1]=0;
        end
    endtask

    integer a, b, tries;
    reg [XID-1:0] expected_id;
    initial begin
        $dumpfile("mm_full.vcd");
        $dumpvars(0,tb_mm_full);
        if (NM<2 || NM>4) begin
            $display("TEST CONFIG ERROR: NM must be 2, 3, or 4");
            $finish;
        end

        // CASE 1: all masters use original ID 3 for BOTH read and write.
        // Master requests are accepted to private FIFOs while slave 1 stalls.
        // Read and write round-robin arbiters proceed independently.
        $display("CASE 1: concurrent same-slave AR/AW contention (NM=%0d)",NM);
        reset_all();
        @(negedge clk);
        for (a=0;a<NM;a=a+1) begin
            m_arvalid[a]=1; m_awvalid[a]=1;
            m_arid[a*IDW +: IDW]=4'd3;
            m_awid[a*IDW +: IDW]=4'd3;
            m_araddr[a*AW +: AW]=32'h40001000+a*256;
            m_awaddr[a*AW +: AW]=32'h40002000+a*256;
            m_arlen[a*4 +: 4]=0;
            m_awlen[a*4 +: 4]=1;  // two W beats
            m_arsize[a*3 +: 3]=2; m_awsize[a*3 +: 3]=2;
            m_arburst[a*2 +: 2]=1; m_awburst[a*2 +: 2]=1;
        end
        @(posedge clk); #1;
        for (a=0;a<NM;a=a+1) begin
            check(mar_count[a]==1,"master accepted AR while slave stalled");
            check(maw_count[a]==1,"master accepted AW while slave stalled");
        end
        @(negedge clk); m_arvalid=0; m_awvalid=0;
        repeat(2) @(posedge clk);
        #1;
        check(s_arvalid[1]===1'b1 && s_awvalid[1]===1'b1,
              "ARVALID and AWVALID independently asserted at stalled slave");
        check(ar_count[1]==0 && aw_count[1]==0,
              "stalled slave has accepted no addresses");
        check(s_arid[1*XID +: XID]===4'd3 &&
              s_awid[1*XID +: XID]===4'd3,
              "both address arbiters initially select master zero");
        @(negedge clk); s_arready[1]=1; s_awready[1]=1;
        @(posedge clk); #1;
        check(ar_count[1]==1 && aw_count[1]==1,
              "AR and AW are accepted on same rising edge");
        repeat(NM+1) @(posedge clk);
        #1;
        check(ar_count[1]==NM,"all read requests forwarded from same-slave queue");
        check(aw_count[1]==1,"next AW waits for first burst's WLAST");
        for (a=0;a<NM;a=a+1) begin
            expected_id=(a<<IDW)|4'd3;
            check(ar_seen_id[1*16+a]===expected_id,
                  "AR arbiter rotates through masters in round-robin order");
        end
        for (a=0;a<NM;a=a+1) begin
            tries=0;
            while (aw_count[1]<a+1 && tries<30) begin
                @(posedge clk); #1; tries=tries+1;
            end
            check(aw_count[1]==a+1,"next AW granted in expected order");
            expected_id=(a<<IDW)|4'd3;
            check(aw_seen_id[1*16+a]===expected_id,
                  "AW arbiter rotates through masters in round-robin order");
            read_during_write(a);
        end
        check(w_count[1]==2*NM,"all two-beat W bursts transferred");
        check(overlap_wr>=NM,"reads and writes overlapped on the same instance");
        for (a=0;a<NM;a=a+1)
            check(r_count[a]==1,"each master receives its own read response");

        // Return B in REVERSE master order; same original ID 3 throughout.
        $display("CASE 1B: reverse-order B responses with backpressure");
        for (a=NM-1;a>=0;a=a-1) begin
            @(negedge clk);
            s_bvalid[1]=1;
            s_bid[1*XID +: XID]=(a<<IDW)|4'd3;
            s_bresp[1*2 +: 2]=2'b00;
            m_bready[a]=0;
            #1;
            check(m_bvalid[a]===1'b1,"B routed to correct originating master");
            check(m_bid[a*IDW +: IDW]===4'd3,"BID strips extended master prefix");
            check(s_bready[1]===1'b0,"B response held under backpressure");
            @(posedge clk); #1;
            check(b_count[a]==0,"stalled B response not consumed");
            @(negedge clk); m_bready[a]=1;
            @(posedge clk); #1;
            check(b_count[a]==1,"B response accepted once at correct master");
            check(b_seen_id[a*16]===4'd3,"accepted BID matches original ID");
            @(negedge clk); s_bvalid[1]=0; m_bready[a]=0;
        end

        // CASE 2: independently address and transmit to two different slaves,
        // with simultaneous W and R transfers and simultaneous B completions.
        $display("CASE 2: simultaneous AR/AW and W/R/B across distinct slaves");
        reset_all();
        @(negedge clk); s_arready=4'b1111; s_awready=4'b1111;
        m_arvalid[0]=1; m_arvalid[1]=1;
        m_awvalid[0]=1; m_awvalid[1]=1;
        m_arid[0*IDW +: IDW]=4'd5; m_arid[1*IDW +: IDW]=4'd5;
        m_awid[0*IDW +: IDW]=4'd5; m_awid[1*IDW +: IDW]=4'd5;
        m_araddr[0*AW +: AW]=32'h00001000;
        m_araddr[1*AW +: AW]=32'h80002000;
        m_awaddr[0*AW +: AW]=32'h00003000;
        m_awaddr[1*AW +: AW]=32'h80004000;
        m_arlen[0*4 +: 4]=0; m_arlen[1*4 +: 4]=0;
        m_awlen[0*4 +: 4]=0; m_awlen[1*4 +: 4]=0;
        @(posedge clk); #1;
        check(mar_count[0]==1 && mar_count[1]==1,
              "two masters accepted AR simultaneously");
        check(maw_count[0]==1 && maw_count[1]==1,
              "two masters accepted AW simultaneously");
        @(negedge clk); m_arvalid=0; m_awvalid=0;
        @(posedge clk); #1;
        check(ar_count[0]==1 && ar_count[2]==1,
              "two distinct slaves accept AR simultaneously");
        check(aw_count[0]==1 && aw_count[2]==1,
              "two distinct slaves accept AW simultaneously");
        check(ar_cycle[0]==ar_cycle[2] && aw_cycle[0]==aw_cycle[2],
              "parallel address handshakes occur in same cycle");
        check(aw_seen_id[0*16]===4'd5 &&
              aw_seen_id[2*16]===((1<<IDW)|4'd5),
              "same original AWID extends differently for two masters");
        @(negedge clk);
        m_wvalid[0]=1; m_wvalid[1]=1;
        m_wid[0*IDW +: IDW]=4'd5; m_wid[1*IDW +: IDW]=4'd5;
        m_wdata[0*DW +: DW]=32'hA0A00000;
        m_wdata[1*DW +: DW]=32'hB0B00000;
        m_wstrb[0*SW +: SW]=4'hF; m_wstrb[1*SW +: SW]=4'hF;
        m_wlast[0]=1; m_wlast[1]=1;
        s_wready=4'b0101;
        s_rvalid[0]=1; s_rvalid[2]=1;
        s_rlast[0]=1; s_rlast[2]=1;
        s_rid[0*XID +: XID]=4'd5;
        s_rid[2*XID +: XID]=(1<<IDW)|4'd5;
        s_rdata[0*DW +: DW]=32'hA0C00000;
        s_rdata[2*DW +: DW]=32'hB0C00000;
        m_rready[0]=1; m_rready[1]=1;
        #1;
        check(s_wvalid[0]===1'b1 && s_wvalid[2]===1'b1,
              "different masters drive two independent W channels");
        check(m_rvalid[0]===1'b1 && m_rvalid[1]===1'b1,
              "different masters receive two independent R channels");
        @(posedge clk); #1;
        check(w_count[0]==1 && w_count[2]==1,
              "two W beats transfer simultaneously to different slaves");
        check(r_count[0]==1 && r_count[1]==1,
              "two R responses transfer simultaneously to different masters");
        check(parallel_w==1 && parallel_r==1,
              "same cycle parallel W and R handshakes confirmed");
        check(w_seen_data[0*32]===32'hA0A00000 &&
              w_seen_data[2*32]===32'hB0B00000,
              "no cross-master mixing of WDATA");
        check(r_seen_data[0*16]===32'hA0C00000 &&
              r_seen_data[1*16]===32'hB0C00000,
              "no cross-master mixing of RDATA");
        @(negedge clk);
        m_wvalid=0; m_wlast=0; s_rvalid=0; s_rlast=0;
        s_bvalid[0]=1; s_bvalid[2]=1;
        s_bid[0*XID +: XID]=4'd5;
        s_bid[2*XID +: XID]=(1<<IDW)|4'd5;
        m_bready[0]=1; m_bready[1]=1;
        @(posedge clk); #1;
        check(b_count[0]==1 && b_count[1]==1,
              "two independent B responses returned simultaneously");
        check(b_cycle[0]==b_cycle[1],"both B completions occur same cycle");
        check(b_seen_id[0*16]===4'd5 && b_seen_id[1*16]===4'd5,
              "both masters see their original BID");
        @(negedge clk); s_bvalid=0; m_bready=0;

        // CASE 3: reset an outstanding request in BOTH paths, verify queues
        // clear, then use same original IDs for a completely new transaction.
        $display("CASE 3: reset outstanding read + write, then recover");
        reset_all();
        @(negedge clk);
        m_arvalid[0]=1; m_awvalid[0]=1;
        m_arid[0*IDW +: IDW]=4'd7;
        m_awid[0*IDW +: IDW]=4'd7;
        m_araddr[0*AW +: AW]=32'h40005000;
        m_awaddr[0*AW +: AW]=32'h40006000;
        m_arlen[0*4 +: 4]=0; m_awlen[0*4 +: 4]=0;
        @(posedge clk); #1;
        check(mar_count[0]==1 && maw_count[0]==1,
              "outstanding AR and AW accepted before reset");
        @(negedge clk); m_arvalid=0; m_awvalid=0;
        @(posedge clk); #1;
        check(s_arvalid[1]===1'b1 && s_awvalid[1]===1'b1,
              "both queued requests pending at stalled slave before reset");
        @(negedge clk); rst_n=0;
        #1;
        check(s_arvalid==0 && s_awvalid==0 && s_wvalid==0,
              "reset suppresses slave-facing AR/AW/WVALID");
        check(m_rvalid==0 && m_bvalid==0,
              "reset suppresses master-facing R/BVALID");
        repeat(3) @(posedge clk);
        @(negedge clk); rst_n=1; s_arready[1]=1; s_awready[1]=1;
        @(posedge clk); #1;
        check(s_arvalid==0 && s_awvalid==0,
              "AR and AW FIFOs empty after reset release");
        @(negedge clk);
        m_arvalid[0]=1; m_awvalid[0]=1;
        @(posedge clk); #1;
        check(m_arready[0]===1'b1 && m_awready[0]===1'b1,
              "same IDs can be reissued after reset");
        @(negedge clk); m_arvalid=0; m_awvalid=0;
        @(posedge clk); #1;
        check(ar_count[1]==1 && aw_count[1]==1,
              "fresh AR and AW forwarded after reset");
        @(negedge clk);
        m_wid[0*IDW +: IDW]=4'd7;
        m_wdata[0*DW +: DW]=32'hEE00DD00;
        m_wstrb[0*SW +: SW]=4'hF;
        m_wlast[0]=1; m_wvalid[0]=1;
        s_wready[1]=1;
        s_rvalid[1]=1; s_rlast[1]=1;
        s_rid[1*XID +: XID]=4'd7;
        s_rdata[1*DW +: DW]=32'hDD00EE00;
        m_rready[0]=1;
        @(posedge clk); #1;
        check(w_count[1]==1 && r_count[0]==1,
              "fresh read and write both complete after reset");
        @(negedge clk);
        m_wvalid=0; m_wlast=0; s_rvalid=0; s_rlast=0;
        s_bvalid[1]=1; s_bid[1*XID +: XID]=4'd7;
        m_bready[0]=1;
        @(posedge clk); #1;
        check(b_count[0]==1,"fresh B response retires write after reset");
        @(negedge clk); s_bvalid=0; m_bready=0;

        $display("=======================================================");
        $display("MULTI-MASTER FULL TESTS (NM=%0d): %0d PASS, %0d FAIL",NM,passes,fails);
        if (fails==0) $display("ALL MULTI-MASTER FULL TESTS PASSED");
        else $display("ERROR: MULTI-MASTER FULL TESTS FAILED");
        $finish;
    end

    initial begin
        #300000;
        $display("TIMEOUT: multi-master full regression NM=%0d",NM);
        $finish;
    end
endmodule
