interface axi_lite_intf(input logic clk, input logic rst_n);

logic [31:0]    awaddr;
logic           awvalid;
wire            awready;

logic [31:0]    wdata;
logic [3:0]     wstrb;
logic           wvalid;
wire            wready;
wire            bvalid;
logic           bready;

logic           arvalid;
logic [31:0]    araddr;
wire            arready;
wire  [31:0]    rdata;
wire  [1:0]     rresp;
wire            rvalid;
logic           rready;

logic           tas_timeinterval_pulse;
logic [1023:0]  tx_chn;

initial
begin
    awaddr =0; 
    awvalid=0; 
    wdata  =0;
    wstrb  =0;
    wvalid =0;
    bready =0;
    arvalid=0; 
    araddr =0;
    rready =0;
    tas_timeinterval_pulse=0;
    tx_chn=1024'h0;
end

endinterface
