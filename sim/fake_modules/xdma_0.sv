`timescale 1ns/1ps
module xdma_0 (
input           sys_clk,
input           sys_rst_n,
output          user_lnk_up,
output  [3 : 0] pci_exp_txp,
output  [3 : 0] pci_exp_txn,
input  [3 : 0]  pci_exp_rxp,
input  [3 : 0]  pci_exp_rxn,
output          axi_aclk,
output          axi_aresetn,
input  [0 : 0]  usr_irq_req,
output  [0 : 0] usr_irq_ack,
output          msi_enable,
output  [2 : 0] msi_vector_width,

input           m_axi_awready,
input           m_axi_wready,
input  [3 : 0]  m_axi_bid,
input  [1 : 0]  m_axi_bresp,
input           m_axi_bvalid,
input           m_axi_arready,
input  [3 : 0]  m_axi_rid,
input  [127: 0] m_axi_rdata,
input  [1 : 0]  m_axi_rresp,
input           m_axi_rlast,
input           m_axi_rvalid,
output  [3 : 0] m_axi_awid,
output  [63: 0] m_axi_awaddr,
output  [7 : 0] m_axi_awlen,
output  [2 : 0] m_axi_awsize,
output  [1 : 0] m_axi_awburst,
output  [2 : 0] m_axi_awprot,
output          m_axi_awvalid,
output          m_axi_awlock,
output  [3 : 0] m_axi_awcache,
output  [127:0] m_axi_wdata,
output  [15: 0] m_axi_wstrb,
output          m_axi_wlast,
output          m_axi_wvalid,
output          m_axi_bready,
output  [3 : 0] m_axi_arid,
output  [63: 0] m_axi_araddr,
output  [7 : 0] m_axi_arlen,
output  [2 : 0] m_axi_arsize,
output  [1 : 0] m_axi_arburst,
output  [2 : 0] m_axi_arprot,
output          m_axi_arvalid,
output          m_axi_arlock,
output  [3 : 0] m_axi_arcache,
output          m_axi_rready,

output  [31: 0] m_axil_awaddr,
output  [2 : 0] m_axil_awprot,
output          m_axil_awvalid,
input           m_axil_awready,
output  [31: 0] m_axil_wdata,
output  [3 : 0] m_axil_wstrb,
output          m_axil_wvalid,
input           m_axil_wready,
input           m_axil_bvalid,
input  [1 : 0]  m_axil_bresp,
output          m_axil_bready,
output  [31: 0] m_axil_araddr,
output  [2 : 0] m_axil_arprot,
output          m_axil_arvalid,
input           m_axil_arready,
input  [31 : 0] m_axil_rdata,
input  [1 : 0]  m_axil_rresp,
input           m_axil_rvalid,
output          m_axil_rready,

input [18:0]        cfg_mgmt_addr,
input               cfg_mgmt_write,
input [31:0]        cfg_mgmt_write_data,
input [3:0]         cfg_mgmt_byte_enable,
input               cfg_mgmt_read,
output [31:0]       cfg_mgmt_read_data,
output              cfg_mgmt_read_write_done,
input               cfg_mgmt_type1_cfg_reg_access,

output [7 : 0]      c2h_sts_0,
output [7 : 0]      h2c_sts_0,
output              c2h_dsc_byp_ready_0,
input  [63 : 0]     c2h_dsc_byp_src_addr_0,
input  [63 : 0]     c2h_dsc_byp_dst_addr_0,
input  [27 : 0]     c2h_dsc_byp_len_0,
input  [15 : 0]     c2h_dsc_byp_ctl_0,
input               c2h_dsc_byp_load_0,
output              h2c_dsc_byp_ready_0,
input  [63 : 0]     h2c_dsc_byp_src_addr_0,
input  [63 : 0]     h2c_dsc_byp_dst_addr_0,
input  [27 : 0]     h2c_dsc_byp_len_0,
input  [15 : 0]     h2c_dsc_byp_ctl_0,
input               h2c_dsc_byp_load_0
);
reg clk_125m;
reg rst_n;
// xdma_axi_intf xdma_axi_mst_if(.aclk(axi_aclk),.arstn(axi_aresetn));
// axi_lite_intf axil_if(.clk(axi_aclk),.rst_n(axi_aresetn));
// xdma_dsc_intf xdma_dsc_if(.clk(axi_aclk));

// assign c2h_sts_0=xdma_dsc_if.c2h_sts;
// assign h2c_sts_0=xdma_dsc_if.h2c_sts;

// assign xdma_dsc_if.c2h_dst_addr =c2h_dsc_byp_dst_addr_0;
// assign xdma_dsc_if.c2h_src_addr =c2h_dsc_byp_src_addr_0;
// assign xdma_dsc_if.c2h_len      =c2h_dsc_byp_len_0;
// assign xdma_dsc_if.c2h_load     =c2h_dsc_byp_load_0;
// assign c2h_dsc_byp_ready_0      =xdma_dsc_if.c2h_ready;

// assign xdma_dsc_if.h2c_dst_addr =h2c_dsc_byp_dst_addr_0;
// assign xdma_dsc_if.h2c_src_addr =h2c_dsc_byp_src_addr_0;
// assign xdma_dsc_if.h2c_len      =h2c_dsc_byp_len_0;
// assign xdma_dsc_if.h2c_load     =h2c_dsc_byp_load_0;
// assign h2c_dsc_byp_ready_0      =xdma_dsc_if.h2c_ready;

assign  cfg_mgmt_read_data      = 32'b0;
assign cfg_mgmt_type1_cfg_reg_access = 1'b0;

assign axi_aclk=clk_125m;
assign axi_aresetn=rst_n;
assign user_lnk_up=1'b1;

initial
begin
    forever
    begin
        clk_125m=0;
        #4ns;
        clk_125m=1;
        #4ns;
    end
end

initial
begin
    rst_n=1'b0;
    //repeat(16) @(posedge clk_125m);
    #700ns;
    rst_n=1'b1;
end

// assign xdma_axi_mst_if.m_axi_awready    = m_axi_awready;
// assign m_axi_awaddr     = xdma_axi_mst_if.m_axi_awaddr;
// assign m_axi_awprot     = xdma_axi_mst_if.m_axi_awprot;
// assign m_axi_awvalid    = xdma_axi_mst_if.m_axi_awvalid;
// assign m_axi_awsize     = xdma_axi_mst_if.m_axi_awsize;
// assign m_axi_awburst    = xdma_axi_mst_if.m_axi_awburst;
// assign m_axi_awcache    = xdma_axi_mst_if.m_axi_awcache;
// assign m_axi_awlen      = xdma_axi_mst_if.m_axi_awlen;
// assign m_axi_awlock     = xdma_axi_mst_if.m_axi_awlock;
// assign m_axi_awid       = xdma_axi_mst_if.m_axi_awid;

// assign xdma_axi_mst_if.m_axi_wready     = m_axi_wready;
// assign m_axi_wdata      = xdma_axi_mst_if.m_axi_wdata;
// assign m_axi_wstrb      = xdma_axi_mst_if.m_axi_wstrb;
// assign m_axi_wvalid     = xdma_axi_mst_if.m_axi_wvalid;
// assign m_axi_wlast      = xdma_axi_mst_if.m_axi_wlast;

// assign m_axi_bready     = xdma_axi_mst_if.m_axi_bready;
// assign xdma_axi_mst_if.m_axi_bresp      = m_axi_bresp;
// assign xdma_axi_mst_if.m_axi_bvalid     = m_axi_bvalid;
// assign xdma_axi_mst_if.m_axi_bid        = m_axi_bid;

// assign xdma_axi_mst_if.m_axi_arready    = m_axi_arready;
// assign m_axi_araddr     = xdma_axi_mst_if.m_axi_araddr;
// assign m_axi_arprot     = xdma_axi_mst_if.m_axi_arprot;
// assign m_axi_arvalid    = xdma_axi_mst_if.m_axi_arvalid;
// assign m_axi_arsize     = xdma_axi_mst_if.m_axi_arsize;
// assign m_axi_arburst    = xdma_axi_mst_if.m_axi_arburst;
// assign m_axi_arcache    = xdma_axi_mst_if.m_axi_arcache;
// assign m_axi_arlen      = xdma_axi_mst_if.m_axi_arlen;
// assign m_axi_arlock     = xdma_axi_mst_if.m_axi_arlock;
// assign m_axi_arid       = xdma_axi_mst_if.m_axi_arid;

// assign xdma_axi_mst_if.m_axi_rdata      = m_axi_rdata;
// assign xdma_axi_mst_if.m_axi_rvalid     = m_axi_rvalid;
// assign xdma_axi_mst_if.m_axi_rresp      = m_axi_rresp;
// assign xdma_axi_mst_if.m_axi_rlast      = m_axi_rlast;
// assign xdma_axi_mst_if.m_axi_rid        = m_axi_rid;
// assign m_axi_rready     = xdma_axi_mst_if.m_axi_rready;

//AXI Lite to DUT
// assign m_axil_awprot=3'h0;
// assign m_axil_arprot=3'h0;
// assign m_axil_awaddr    = axil_if.awaddr ;
// assign m_axil_awvalid   = axil_if.awvalid;
// assign m_axil_wdata     = axil_if.wdata  ;
// assign m_axil_wstrb     = axil_if.wstrb  ;
// assign m_axil_wvalid    = axil_if.wvalid ;
// assign m_axil_bready    = axil_if.bready ;
// assign m_axil_arvalid   = axil_if.arvalid;
// assign m_axil_araddr    = axil_if.araddr ;
// assign m_axil_rready    = axil_if.rready ;

// assign axil_if.arready   = m_axil_arready;
// assign axil_if.rdata     = m_axil_rdata  ;
// assign axil_if.rresp     = m_axil_rresp  ;
// assign axil_if.rvalid    = m_axil_rvalid ;
// assign axil_if.wready    = m_axil_wready ;
// assign axil_if.bvalid    = m_axil_bvalid ;
// assign axil_if.awready   = m_axil_awready;

endmodule
