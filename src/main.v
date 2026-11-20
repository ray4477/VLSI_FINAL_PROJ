module main(
    input i_clk, i_reset
);

    localparam AXI_ADDR_WIDTH = 32;
    localparam AXI_DATA_WIDTH = 32;
    localparam AXI_ID_WIDTH = 4;

    localparam NM = 1; // Number of masters
    localparam NS = 4; // Number of slaves

    wire [NM*AXI_ID_WIDTH    -1:0]    M_AWID;
    wire [NM*AXI_ADDR_WIDTH  -1:0]    M_AWADDR;
    wire [4*NM -1:0]                  M_AWLEN;      // 4b: 0=>1 .. 15=>16 transfers
    wire [3*NM -1:0]                  M_AWSIZE;     // 3b: log2(bytes)
    wire [2*NM -1:0]                  M_AWBURST;    // 2b: FIXED/INCR/WRAP
    wire [NM -1:0]                    M_AWLOCK;     // 1b: 0 normal / 1 exclusive
    wire [4*NM -1:0]                  M_AWCACHE;
    wire [3*NM -1:0]                  M_AWPROT;
    wire [NM -1:0]                    M_AWVALID;
    wire [NM -1:0]                    M_AWREADY;

    // Write Data (W) : master -> xbar
    wire [NM*AXI_ID_WIDTH     -1:0]   M_WID;
    wire [NM*AXI_DATA_WIDTH   -1:0]   M_WDATA;
    wire [NM*(AXI_DATA_WIDTH/8) -1:0] M_WSTRB;      // 1 bit / data byte
    wire [NM -1:0]                    M_WLAST;
    wire [NM -1:0]                    M_WVALID;
    wire [NM -1:0]                    M_WREADY;

    // Write Response (B) : xbar -> master
    wire [NM*AXI_ID_WIDTH   -1:0]     M_BID;
    wire [2*NM -1:0]                  M_BRESP;      // 2b: OKAY/EXOKAY/SLVERR/DECERR
    wire [NM -1:0]                    M_BVALID;
    wire [NM -1:0]                    M_BREADY;

    // Read Address (AR) : master -> xbar
    wire [NM*AXI_ID_WIDTH    -1:0]    M_ARID;
    wire [NM*AXI_ADDR_WIDTH  -1:0]    M_ARADDR;
    wire [4*NM -1:0]                  M_ARLEN;
    wire [3*NM -1:0]                  M_ARSIZE;
    wire [2*NM -1:0]                  M_ARBURST;
    wire [NM -1:0]                    M_ARLOCK;
    wire [4*NM -1:0]                  M_ARCACHE;
    wire [3*NM -1:0]                  M_ARPROT;
    wire [NM -1:0]                    M_ARVALID;
    wire [NM -1:0]                    M_ARREADY;

    // Read Data (R) : xbar -> master
    wire [NM*AXI_DATA_WIDTH -1:0]     M_RDATA;
    wire [2*NM -1:0]                  M_RRESP;
    wire [NM -1:0]                    M_RLAST;
    wire [NM*AXI_ID_WIDTH   -1:0]     M_RID;
    wire [NM -1:0]                    M_RVALID;
    wire [NM -1:0]                    M_RREADY;


    //
    // Slave connections
    //

    // Write Address (AW) : xbar -> slave
    wire [NS*AXI_ID_WIDTH    -1:0]    S_AWID;
    wire [NS*AXI_ADDR_WIDTH  -1:0]    S_AWADDR;
    wire [4*NS -1:0]                  S_AWLEN;
    wire [3*NS -1:0]                  S_AWSIZE;
    wire [2*NS -1:0]                  S_AWBURST;
    wire [NS -1:0]                    S_AWLOCK;
    wire [4*NS -1:0]                  S_AWCACHE;
    wire [3*NS -1:0]                  S_AWPROT;
    wire [NS -1:0]                    S_AWVALID;
    wire [NS -1:0]                    S_AWREADY;

    // Write Data (W) : xbar -> slave
    wire [NS*AXI_ID_WIDTH     -1:0]   S_WID;
    wire [NS*AXI_DATA_WIDTH   -1:0]   S_WDATA;
    wire [NS*(AXI_DATA_WIDTH/8) -1:0] S_WSTRB;
    wire [NS -1:0]                    S_WLAST;
    wire [NS -1:0]                    S_WVALID;
    wire [NS -1:0]                    S_WREADY;

    // Write Response (B) : slave -> xbar
    wire [NS*AXI_ID_WIDTH   -1:0]     S_BID;
    wire [2*NS -1:0]                  S_BRESP;
    wire [NS -1:0]                    S_BVALID;
    wire [NS -1:0]                    S_BREADY;

    // Read Address (AR) : xbar -> slave
    wire [NS*AXI_ID_WIDTH    -1:0]    S_ARID;
    wire [NS*AXI_ADDR_WIDTH  -1:0]    S_ARADDR;
    wire [4*NS -1:0]                  S_ARLEN;
    wire [3*NS -1:0]                  S_ARSIZE;
    wire [2*NS -1:0]                  S_ARBURST;
    wire [NS -1:0]                    S_ARLOCK;
    wire [4*NS -1:0]                  S_ARCACHE;
    wire [3*NS -1:0]                  S_ARPROT;
    wire [NS -1:0]                    S_ARVALID;
    wire [NS -1:0]                    S_ARREADY;

    // Read Data (R) : slave -> xbar
    wire [NS*AXI_DATA_WIDTH -1:0]     S_RDATA;
    wire [2*NS -1:0]                  S_RRESP;
    wire [NS -1:0]                    S_RLAST;
    wire [NS*AXI_ID_WIDTH   -1:0]     S_RID;
    wire [NS -1:0]                    S_RVALID;
    wire [NS -1:0]                    S_RREADY;




    axi3_master #( .AXI_ADDR_WIDTH(32), .AXI_DATA_WIDTH(32), .AXI_ID_WIDTH(4) ) master(
        .AXI_ACLK(i_clk),
        .AXI_ARESETn(i_reset)
    );

    axi_interconnect #( .AXI_ADDR_WIDTH(32), .AXI_DATA_WIDTH(32), .AXI_ID_WIDTH(4), .NM(1), .NS(4) ) interconnect(
        .AXI_ACLK(i_clk), .AXI_ARESETn(i_reset),
        .M_AXI_AWID(M_AWID),
        .M_AXI_AWADDR(M_AWADDR),
        .M_AXI_AWLEN(M_AWLEN),
        .M_AXI_AWSIZE(M_AWSIZE),
        .M_AXI_AWBURST(M_AWBURST),
        .M_AXI_AWLOCK(M_AWLOCK),
        .M_AXI_AWCACHE(M_AWCACHE),
        .M_AXI_AWPROT(M_AWPROT),
        .M_AXI_AWVALID(M_AWVALID),
        .M_AXI_AWREADY(M_AWREADY),
        .M_AXI_WID(M_WID),
        .M_AXI_WDATA(M_WDATA),
        .M_AXI_WSTRB(M_WSTRB),
        .M_AXI_WLAST(M_WLAST),
        .M_AXI_WVALID(M_WVALID),
        .M_AXI_WREADY(M_WREADY),
        .M_AXI_BID(M_BID),
        .M_AXI_BRESP(M_BRESP),
        .M_AXI_BVALID(M_BVALID),
        .M_AXI_BREADY(M_BREADY),
        .M_AXI_ARID(M_ARID),
        .M_AXI_ARADDR(M_ARADDR),
        .M_AXI_ARLEN(M_ARLEN),
        .M_AXI_ARSIZE(M_ARSIZE),
        .M_AXI_ARBURST(M_ARBURST),
        .M_AXI_ARLOCK(M_ARLOCK),
        .M_AXI_ARCACHE(M_ARCACHE),
        .M_AXI_ARPROT(M_ARPROT),
        .M_AXI_ARVALID(M_ARVALID),
        .M_AXI_ARREADY(M_ARREADY),
        .M_AXI_RDATA(M_RDATA),
        .M_AXI_RRESP(M_RRESP),
        .M_AXI_RLAST(M_RLAST),
        .M_AXI_RID(M_RID),
        .M_AXI_RVALID(M_RVALID),
        .M_AXI_RREADY(M_RREADY),
        .S_AXI_AWID(S_AWID),
        .S_AXI_AWADDR(S_AWADDR),
        .S_AXI_AWLEN(S_AWLEN),
        .S_AXI_AWSIZE(S_AWSIZE),
        .S_AXI_AWBURST(S_AWBURST),
        .S_AXI_AWLOCK(S_AWLOCK),
        .S_AXI_AWCACHE(S_AWCACHE),
        .S_AXI_AWPROT(S_AWPROT),
        .S_AXI_AWVALID(S_AWVALID),
        .S_AXI_AWREADY(S_AWREADY),
        .S_AXI_WID(S_WID),
        .S_AXI_WDATA(S_WDATA),
        .S_AXI_WSTRB(S_WSTRB),
        .S_AXI_WLAST(S_WLAST),
        .S_AXI_WVALID(S_WVALID),
        .S_AXI_WREADY(S_WREADY),
        .S_AXI_BID(S_BID),
        .S_AXI_BRESP(S_BRESP),
        .S_AXI_BVALID(S_BVALID),
        .S_AXI_BREADY(S_BREADY),
        .S_AXI_ARID(S_ARID),
        .S_AXI_ARADDR(S_ARADDR),
        .S_AXI_ARLEN(S_ARLEN),
        .S_AXI_ARSIZE(S_ARSIZE),
        .S_AXI_ARBURST(S_ARBURST),
        .S_AXI_ARLOCK(S_ARLOCK),
        .S_AXI_ARCACHE(S_ARCACHE),
        .S_AXI_ARPROT(S_ARPROT),
        .S_AXI_ARVALID(S_ARVALID),
        .S_AXI_ARREADY(S_ARREADY),
        .S_AXI_RDATA(S_RDATA),
        .S_AXI_RRESP(S_RRESP),
        .S_AXI_RLAST(S_RLAST),
        .S_AXI_RID(S_RID),
        .S_AXI_RVALID(S_RVALID),
        .S_AXI_RREADY(S_RREADY)
    );


    // One simple memory slave per interconnect slave port
    genvar gs;
    generate
        for (gs = 0; gs < NS; gs = gs + 1) begin : gen_slave
            axi3_slave #( .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH), .AXI_DATA_WIDTH(AXI_DATA_WIDTH),
                          .AXI_ID_WIDTH(AXI_ID_WIDTH), .MEM_ADDR_W(10) ) slave (
                .AXI_ACLK(i_clk), .AXI_ARESETn(i_reset),
                .S_AXI_AWID   (S_AWID   [gs*AXI_ID_WIDTH   +: AXI_ID_WIDTH]),
                .S_AXI_AWADDR (S_AWADDR [gs*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
                .S_AXI_AWLEN  (S_AWLEN  [gs*4 +: 4]),
                .S_AXI_AWSIZE (S_AWSIZE [gs*3 +: 3]),
                .S_AXI_AWBURST(S_AWBURST[gs*2 +: 2]),
                .S_AXI_AWLOCK (S_AWLOCK [gs]),
                .S_AXI_AWCACHE(S_AWCACHE[gs*4 +: 4]),
                .S_AXI_AWPROT (S_AWPROT [gs*3 +: 3]),
                .S_AXI_AWVALID(S_AWVALID[gs]),
                .S_AXI_AWREADY(S_AWREADY[gs]),
                .S_AXI_WID    (S_WID    [gs*AXI_ID_WIDTH   +: AXI_ID_WIDTH]),
                .S_AXI_WDATA  (S_WDATA  [gs*AXI_DATA_WIDTH +: AXI_DATA_WIDTH]),
                .S_AXI_WSTRB  (S_WSTRB  [gs*(AXI_DATA_WIDTH/8) +: (AXI_DATA_WIDTH/8)]),
                .S_AXI_WLAST  (S_WLAST  [gs]),
                .S_AXI_WVALID (S_WVALID [gs]),
                .S_AXI_WREADY (S_WREADY [gs]),
                .S_AXI_BID    (S_BID    [gs*AXI_ID_WIDTH   +: AXI_ID_WIDTH]),
                .S_AXI_BRESP  (S_BRESP  [gs*2 +: 2]),
                .S_AXI_BVALID (S_BVALID [gs]),
                .S_AXI_BREADY (S_BREADY [gs]),
                .S_AXI_ARID   (S_ARID   [gs*AXI_ID_WIDTH   +: AXI_ID_WIDTH]),
                .S_AXI_ARADDR (S_ARADDR [gs*AXI_ADDR_WIDTH +: AXI_ADDR_WIDTH]),
                .S_AXI_ARLEN  (S_ARLEN  [gs*4 +: 4]),
                .S_AXI_ARSIZE (S_ARSIZE [gs*3 +: 3]),
                .S_AXI_ARBURST(S_ARBURST[gs*2 +: 2]),
                .S_AXI_ARLOCK (S_ARLOCK [gs]),
                .S_AXI_ARCACHE(S_ARCACHE[gs*4 +: 4]),
                .S_AXI_ARPROT (S_ARPROT [gs*3 +: 3]),
                .S_AXI_ARVALID(S_ARVALID[gs]),
                .S_AXI_ARREADY(S_ARREADY[gs]),
                .S_AXI_RID    (S_RID    [gs*AXI_ID_WIDTH   +: AXI_ID_WIDTH]),
                .S_AXI_RDATA  (S_RDATA  [gs*AXI_DATA_WIDTH +: AXI_DATA_WIDTH]),
                .S_AXI_RRESP  (S_RRESP  [gs*2 +: 2]),
                .S_AXI_RLAST  (S_RLAST  [gs]),
                .S_AXI_RVALID (S_RVALID [gs]),
                .S_AXI_RREADY (S_RREADY [gs])
            );
        end
    endgenerate

endmodule
