interface xdma_axi_intf #(
    parameter BURST_SIZE=512,
    parameter AXI_ADR_WIDTH=64,
    parameter ID_WIDTH=3,
    parameter DATA_WIDTH=128
    )(input logic aclk,
      input logic arstn
    );



    logic [AXI_ADR_WIDTH-1:0]   m_axi_awaddr;
    logic [ID_WIDTH-1:0]        m_axi_awid;
    logic [7:0]                 m_axi_awlen;
    logic [2:0]                 m_axi_awsize;
    logic [1:0]                 m_axi_awburst;
    logic [2:0]                 m_axi_awprot;//3'h0
    logic                       m_axi_awvalid;
    logic                       m_axi_awready;
    logic                       m_axi_awlock;//1'b0
    logic [3:0]                 m_axi_awcache;//4'h0

    logic [DATA_WIDTH-1:0]      m_axi_wdata;
    logic                       m_axi_wlast;
    logic [DATA_WIDTH/8-1:0]    m_axi_wstrb;
    logic                       m_axi_wvalid;
    logic                       m_axi_wready;
    logic [DATA_WIDTH/8-1:0]    m_axi_wuser;

    logic                       m_axi_bvalid;
    logic [1:0]                 m_axi_bresp;
    logic [ID_WIDTH-1:0]        m_axi_bid;
    logic                       m_axi_bready;

    logic [AXI_ADR_WIDTH-1:0]   m_axi_araddr;
    logic [ID_WIDTH-1:0]        m_axi_arid;
    logic [7:0]                 m_axi_arlen;
    logic [2:0]                 m_axi_arsize;
    logic [2:0]                 m_axi_arprot;
    logic                       m_axi_arvalid;
    logic                       m_axi_arready;
    logic                       m_axi_arlock;
    logic [3:0]                 m_axi_arcache;
    logic [1:0]                 m_axi_arburst;

    logic [DATA_WIDTH-1:0]      m_axi_rdata;
    logic [ID_WIDTH-1:0]        m_axi_rid;
    logic [1:0]                 m_axi_rresp;
    logic                       m_axi_rlast;
    logic                       m_axi_rvalid;
    logic                       m_axi_rready;



    initial begin
  
      m_axi_awaddr=0;
      m_axi_awid=0;
      m_axi_awlen=0;
      m_axi_awsize=0;
      m_axi_awburst=0;
      m_axi_awvalid=0;
      m_axi_awlock=0;//1'b0
      m_axi_awcache=0;//4'h0
    
      m_axi_wdata=0;
      m_axi_wlast=0;
      m_axi_wstrb=0;
      m_axi_wvalid=0;
      m_axi_wuser=0;
    
      m_axi_bready=1;
    
      m_axi_araddr=0;
      m_axi_arid=0;
      m_axi_arlen=0;
      m_axi_arsize=0;
      m_axi_arprot=0;
      m_axi_arvalid=0;
      m_axi_arlock=0;
      m_axi_arcache=0;
      m_axi_arburst=0;

      m_axi_rready=1;
    
    end

endinterface
