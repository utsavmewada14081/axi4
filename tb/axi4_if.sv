interface axi4_if #(
    parameter int ADDR_WIDTH = 32,
    parameter int DATA_WIDTH = 64,
    parameter int ID_WIDTH = 4
) (
    input logic clk,
    input logic rst_n
);

    localparam int STRB_WIDTH = DATA_WIDTH/8;

    logic [ID_WIDTH-1:0]    awid;
    logic [ADDR_WIDTH-1:0]  awaddr;
    logic [7:0]             awlen;
    logic [2:0]             awsize;
    logic [1:0]             awburst;
    logic                   awlock;
    logic [3:0]             awcache;
    logic [2:0]             awprot;
    logic [3:0]             awqos;
    logic [3:0]             awregion;
    logic                   awvalid;
    logic                   awready;

    logic [DATA_WIDTH-1:0]  wdata;
    logic [STRB_WIDTH-1:0]  wstrb;
    logic                   wlast;
    logic                   wvalid;
    logic                   wready;

    logic [ID_WIDTH-1:0]    bid;
    logic [1:0]             bresp;
    logic                   bvalid;
    logic                   bready;

    logic [ID_WIDTH-1:0]    arid;
    logic [ADDR_WIDTH-1:0]  araddr;
    logic [7:0]             arlen;
    logic [2:0]             arsize;
    logic [1:0]             arburst;
    logic                   arlock;
    logic [3:0]             arcache;
    logic [2:0]             arprot;
    logic [3:0]             arqos;
    logic [3:0]             arregion;
    logic                   arvalid;
    logic                   arready;

    logic [ID_WIDTH-1:0]    rid;
    logic [DATA_WIDTH-1:0]  rdata;
    logic [1:0]             rresp;
    logic                   rlast;
    logic                   rvalid;
    logic                   rready;

    clocking drv_cb @(posedge clk);
        output awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awqos, awregion, awvalid;
        input  awready;

        output wdata, wstrb, wlast, wvalid;
        input  wready;

        output bready;
        input  bid, bresp, bvalid;

        output arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arqos, arregion, arvalid;
        input  arready;

        output rready;
        input  rid, rdata, rresp, rlast, rvalid;
    endclocking

    clocking mon_cb @(posedge clk);
        input awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awqos, awregion, awvalid, awready;
        input wdata, wstrb, wlast, wvalid, wready;
        input bid, bresp, bvalid, bready;
        input arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arqos, arregion, arvalid, arready;
        input rid, rdata, rresp, rlast, rvalid, rready;
    endclocking

    modport DRIVER  (clocking drv_cb, input clk, rst_n);
    modport MONITOR (clocking mon_cb, input clk, rst_n);

    // Slave-role clocking block: symmetric to drv_cb with directions
    // reversed -- samples request channels (AW/W/AR + BREADY/RREADY),
    // drives the response/ready side (*READY, B*, R*). Used by
    // axi4_slave_driver when standing in for a real DUT.
    clocking slv_cb @(posedge clk);
        input  awid, awaddr, awlen, awsize, awburst, awlock, awcache, awprot, awqos, awregion, awvalid;
        output awready;

        input  wdata, wstrb, wlast, wvalid;
        output wready;

        input  bready;
        output bid, bresp, bvalid;

        input  arid, araddr, arlen, arsize, arburst, arlock, arcache, arprot, arqos, arregion, arvalid;
        output arready;

        input  rready;
        output rid, rdata, rresp, rlast, rvalid;
    endclocking

    modport SLAVE (clocking slv_cb, input clk, rst_n);

    modport CHECKER (input clk, rst_n,
        awid, awaddr, awlen, awsize, awburst, awlock, awvalid, awready,
        wdata, wstrb, wlast, wvalid, wready,
        bid, bresp, bvalid, bready,
        arid, araddr, arlen, arsize, arburst, arlock, arvalid, arready,
        rid, rdata, rresp, rlast, rvalid, rready);

endinterface
