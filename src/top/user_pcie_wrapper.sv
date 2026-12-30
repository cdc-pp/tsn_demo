`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/17 15:00:29
// Design Name:
// Module Name: user_pcie_wrapper
// Project Name:
// Target Devices:
// Tool Versions:
// Description:
//
// Dependencies:
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////

// import pcie_declares::*;
// import oc_crc_func::*;
// import utils_func::*;
import pci_pkg::*;

module user_pcie_wrapper(
    input                               i_clk_100m                 ,
    output logic                        o_pcie_clk                 ,
    output logic                        o_pcie_rst                 ,
    output logic                        o_soft_rst                 ,
    output logic                        o_pcie_link                ,

    output             [   3: 0]        pcie_exp_txp               ,
    output             [   3: 0]        pcie_exp_txn               ,
    input              [   3: 0]        pcie_exp_rxp               ,
    input              [   3: 0]        pcie_exp_rxn               ,
    input                               pcie_clk_p                 ,
    input                               pcie_clk_n                 ,
    input                               pcie_rst_n                 ,

    output logic                        llc_conf_wren              ,
    output logic        [19:0]          llc_conf_waddr             ,
    output logic        [31:0]          llc_conf_wdata             ,
    output logic                        llc_conf_rden              ,
    output logic        [19:0]          llc_conf_raddr             ,
    input  logic        [31:0]          llc_conf_rdata             ,
    input  logic                        llc_conf_rvld              ,
    //全局配置参数
    output flash_ctl                    o_flash_ctl                ,
    output flash_ctl                    i_flash_ctl                ,
    output logic [31:0]                 o_rflow_timeout            ,//接收流buf超时窗口
    output logic                        o_txlist_rst               ,//发送表复位
    output logic                        o_rxlist_rst               ,//接收表复位
    output logic [15:0]                 o_vlan_id                  ,//vlan id默认值
    output logic                        o_q0_rxvlan_en             ,//Q0 接收带VLAN帧使能开关
    output logic [15:0]                 o_hsip_16bit               ,//ip 高16bit
    output logic [47:0]                 o_dmac                     ,//目的MAC
    output logic [47:0]                 o_smac                     ,//ԴMAC
    output logic [1:0]                  o_port_en                  ,
    output logic [1:0]                  o_udp_dport                ,
    count_en_intf.sinput                i_count_en                 ,
    //接收DMA 索引
    output logic [12:0]                 o0_rbuf_num                ,
    output logic                        o0_rbuf_num_valid          ,
    output logic [12:0]                 o3_rbuf_num                ,
    output logic                        o3_rbuf_num_valid          ,
    output logic [12:0]                 o5_rbuf_num                ,
    output logic                        o5_rbuf_num_valid          ,
    output logic [12:0]                 o6_rbuf_num                ,
    output logic                        o6_rbuf_num_valid          ,
    output logic [12:0]                 o7_rbuf_num                ,
    output logic                        o7_rbuf_num_valid          ,
    //发送DMA 索引
    output logic [31:0]                 o0_tbuf_inf                ,
    output logic                        o0_tbuf_inf_valid          ,
    output logic [31:0]                 o3_tbuf_inf                ,
    output logic                        o3_tbuf_inf_valid          ,
    output logic [31:0]                 o5_tbuf_inf                ,
    output logic                        o5_tbuf_inf_valid          ,
    output logic [31:0]                 o6_tbuf_inf                ,
    output logic                        o6_tbuf_inf_valid          ,
    output logic [31:0]                 o7_tbuf_inf                ,
    output logic                        o7_tbuf_inf_valid          ,
    //间接寄存器
    output ext_reg                      o_ext_reg                  ,
    input  ext_reg                      i_ext_reg                  ,
    //дDMA
    input              [DMA_AW-1: 0]    fdma_waddr                 ,
    input                               fdma_wreq                  ,
    input              [  31: 0]        fdma_wsize                 ,//单位字节
    output logic                        fdma_wbusy                 ,
    input              [DMA_DW-1: 0]    fdma_wdata                 ,
    output logic                        fdma_wvalid                ,
    input                               fdma_wready                ,
    //读DMA
    input              [DMA_AW-1: 0]    fdma_raddr                 ,
    input                               fdma_rreq                  ,
    input              [  31: 0]        fdma_rsize                 ,//单位字节
    output logic                        fdma_rbusy                 ,
    output logic       [DMA_DW-1: 0]    fdma_rdata                 ,
    output logic                        fdma_rvalid                ,
    input                               fdma_rready                
);
//---------------------------------------------------------------------------------------
// parameter axiL                                                                                    
//---------------------------------------------------------------------------------------
    localparam                          ADDR_WAITH                 = 32    ;
    localparam                          DATA_WAITH                 = 32    ;
    localparam                          RD_DLY                     = 5     ;
    localparam                          RD_MODL                    = 1     ;

    //用户接口
    logic                               m_w_en        ;
    logic [ADDR_WAITH-1:0]              m_w_addr      ;
    logic [DATA_WAITH-1:0]              m_w_data      ;
    logic                               m_r_en        ;
    logic [ADDR_WAITH-1:0]              m_r_addr      ;
    logic [DATA_WAITH-1:0]              m_r_data      ;
    logic                               m_r_data_valid;

    logic                               pcie_clk;
    logic                               sys_rst_n_c;
    logic                               user_lnk_up;
    logic                               pcie_user_clk;
    logic                               pcie_user_rstn;
    logic                               usr_irq_req=0;
    logic                               usr_irq_ack;
    logic                               msi_enable;
    logic [2 : 0]                       msi_vector_width;

    //AXI MM
    logic                               m_axi_awready;
    logic                               m_axi_wready;
    logic [3 : 0]                       m_axi_bid;
    logic [1 : 0]                       m_axi_bresp;
    logic                               m_axi_bvalid;
    logic                               m_axi_arready;
    logic [3 : 0]                       m_axi_rid;
    logic [DMA_DW-1 : 0]                m_axi_rdata;
    logic [1 : 0]                       m_axi_rresp;
    logic                               m_axi_rlast;
    logic                               m_axi_rvalid;
    logic [3 : 0]                       m_axi_awid;
    logic [DMA_AW-1 : 0]                m_axi_awaddr;
    logic [7 : 0]                       m_axi_awlen;
    logic [2 : 0]                       m_axi_awsize;
    logic [1 : 0]                       m_axi_awburst;
    logic [2 : 0]                       m_axi_awprot;
    logic                               m_axi_awvalid;
    logic                               m_axi_awlock;
    logic [3 : 0]                       m_axi_awcache;
    logic [DMA_DW-1 : 0]                m_axi_wdata;
    logic [15 : 0]                      m_axi_wstrb;
    logic                               m_axi_wlast;
    logic                               m_axi_wvalid;
    logic                               m_axi_bready;
    logic [3 : 0]                       m_axi_arid;
    logic [DMA_AW-1 : 0]                m_axi_araddr;
    logic [7 : 0]                       m_axi_arlen;
    logic [2 : 0]                       m_axi_arsize;
    logic [1 : 0]                       m_axi_arburst;
    logic [2 : 0]                       m_axi_arprot;
    logic                               m_axi_arvalid;
    logic                               m_axi_arlock;
    logic [3 : 0]                       m_axi_arcache;
    logic                               m_axi_rready;
    //AXI LITE
    logic [31 : 0]                      m_axil_awaddr;
    logic [2 : 0]                       m_axil_awprot;
    logic                               m_axil_awvalid;
    logic                               m_axil_awready;
    logic [31 : 0]                      m_axil_wdata;
    logic [3 : 0]                       m_axil_wstrb;
    logic                               m_axil_wvalid;
    logic                               m_axil_wready;
    logic                               m_axil_bvalid;

    logic [1 : 0]                       m_axil_bresp;
    logic                               m_axil_bready;
    logic [31 : 0]                      m_axil_araddr;
    logic [2 : 0]                       m_axil_arprot;
    logic                               m_axil_arvalid;
    logic                               m_axil_arready;
    logic [31 : 0]                      m_axil_rdata;
    logic [1 : 0]                       m_axil_rresp;
    logic                               m_axil_rvalid;
    logic                               m_axil_rready;
    //CFG
    logic [18 : 0]                      cfg_mgmt_addr=0;
    logic                               cfg_mgmt_write=0;
    logic [31 : 0]                      cfg_mgmt_write_data=0;
    logic [3 : 0]                       cfg_mgmt_byte_enable=0;
    logic                               cfg_mgmt_read=0;
    logic [31 : 0]                      cfg_mgmt_read_data;
    logic                               cfg_mgmt_read_write_done;
    logic                               cfg_mgmt_type1_cfg_reg_access=0;
    logic                               c2h_dsc_byp_ready_0;
    logic [63 : 0]                      c2h_dsc_byp_src_addr_0=0;
    logic [63 : 0]                      c2h_dsc_byp_dst_addr_0;
    logic [27 : 0]                      c2h_dsc_byp_len_0;
    logic [15 : 0]                      c2h_dsc_byp_ctl_0=0;
    logic                               c2h_dsc_byp_load_0;
    logic                               h2c_dsc_byp_ready_0;
    logic [63 : 0]                      h2c_dsc_byp_src_addr_0;
    logic [63 : 0]                      h2c_dsc_byp_dst_addr_0=0;
    logic [27 : 0]                      h2c_dsc_byp_len_0;
    logic [15 : 0]                      h2c_dsc_byp_ctl_0=0;
    logic                               h2c_dsc_byp_load_0;
    logic [7 : 0]                       c2h_sts_0;
    logic [7 : 0]                       h2c_sts_0;

    logic                               total_wr_en        ;
    logic [ADDR_WAITH-1: 0]             total_wr_addr      ;
    logic [DATA_WAITH-1: 0]             total_wr_data      ;
    logic                               total_rd_en        ;
    logic [ADDR_WAITH-1: 0]             total_rd_addr      ;
    logic [DATA_WAITH-1: 0]             total_rd_data      ;
    logic                               total_rd_data_valid;
    logic                               soft_rst,soft_rst_d;


//---------------------------------------------------------------------------------------
// assign                                                                                     
//---------------------------------------------------------------------------------------
assign o_pcie_link = user_lnk_up;
assign o_pcie_clk = pcie_user_clk;
assign o_pcie_rst = !pcie_user_rstn;
always@(posedge pcie_user_clk) begin
    if(o_pcie_rst) begin
        soft_rst_d                      <= 'd1;
    end else if(soft_rst) begin
        soft_rst_d                      <= 'd1;
    end else begin 
        soft_rst_d                      <= 'd0;
    end 
end
//---------------------------------------------------------------------------------------
// pcie ref clk / rst   
//---------------------------------------------------------------------------------------
    IBUFDS_GTE2 refclk_ibuf (.O(pcie_clk), .ODIV2(), .I(pcie_clk_p), .CEB(1'b0), .IB(pcie_clk_n));

    IBUF   sys_reset_n_ibuf (.O(sys_rst_n_c), .I(pcie_rst_n));  

    BUFG   u_pcie_rst (.O(o_soft_rst), .I(soft_rst_d));  

//---------------------------------------------------------------------------------------
//寄存器选择    
//---------------------------------------------------------------------------------------
//д
always@(posedge pcie_user_clk) begin
    if(!pcie_user_rstn) begin 
        total_wr_en                     <= 'd0;
        total_wr_addr                   <= 'd0;
        total_wr_data                   <= 'd0;
    end else if(m_w_addr[19:16] == 'd0 && m_w_en) begin
        total_wr_en                     <= m_w_en;
        total_wr_addr                   <= m_w_addr;
        total_wr_data                   <= m_w_data;
    end else begin
        total_wr_en                     <= 'd0;
    end
end
always@(posedge pcie_user_clk) begin
    if(!pcie_user_rstn) begin 
        llc_conf_wren                   <= 'd0;
        llc_conf_waddr                  <= 'd0;
        llc_conf_wdata                  <= 'd0;
    end else if(m_w_addr[19:16] != 'd0 && m_w_en) begin
        llc_conf_wren                   <= m_w_en;
        llc_conf_waddr                  <= m_w_addr;
        llc_conf_wdata                  <= m_w_data;
    end else begin 
        llc_conf_wren                   <= 'd0;
    end 
end
//读地址
always@(posedge pcie_user_clk) begin
    if(!pcie_user_rstn) begin 
        total_rd_en                     <= 'd0;
        total_rd_addr                   <= 'd0;
    end else if(m_r_addr[19:16] == 'd0 && m_r_en) begin
        total_rd_en                     <= m_r_en;
        total_rd_addr                   <= m_r_addr;
    end else begin 
        total_rd_en                     <= 'd0;
    end 
end
always@(posedge pcie_user_clk) begin
    if(!pcie_user_rstn) begin 
        llc_conf_rden                   <= 'd0;
        llc_conf_raddr                  <= 'd0;
    end else if(m_r_addr[19:16] != 'd0 && m_r_en) begin
        llc_conf_rden                   <= m_r_en;
        llc_conf_raddr                  <= m_r_addr;
    end else begin 
        llc_conf_rden                   <= 'd0;
    end 
end

//读数据
always@(posedge pcie_user_clk) begin
    if(!pcie_user_rstn) begin 
        m_r_data                        <= 'd0;
        m_r_data_valid                  <= 'd0;
    end else if(m_r_addr[19:16] == 'd0) begin
        m_r_data                        <= total_rd_data;
        m_r_data_valid                  <= total_rd_data_valid;
    end else begin 
        m_r_data                        <= llc_conf_rvld ? llc_conf_rdata : m_r_data;
        m_r_data_valid                  <= llc_conf_rvld;
    end 
end
//---------------------------------------------------------------------------------------
// 全局寄存器 DMA控制                                                                                    
//---------------------------------------------------------------------------------------
glb_manager # (
    .ADDR_WAITH                         (32                        ),
    .DATA_WAITH                         (32                        ) 
  )
glb_manager_inst (
    .i_clk_100m                         (i_clk_100m                ),
    .i_sys_clk                          (pcie_user_clk             ),
    .i_sys_rstn                         (pcie_user_rstn            ),
    //寄存器
    .i_wr_en                            (total_wr_en               ),
    .i_wr_addr                          (total_wr_addr             ),
    .i_wr_data                          (total_wr_data             ),
    .i_rd_en                            (total_rd_en               ),
    .i_rd_addr                          (total_rd_addr             ),
    .o_rd_data                          (total_rd_data             ),
    .o_rd_data_valid                    (total_rd_data_valid       ),

    .o_soft_rst                         (soft_rst                  ),
    .o_flash_ctl                        (o_flash_ctl               ),
    .i_flash_ctl                        (i_flash_ctl               ),
    .o_rflow_timeout                    (o_rflow_timeout           ),
    .o_txlist_rst                       (o_txlist_rst              ),
    .o_rxlist_rst                       (o_rxlist_rst              ),
    .o_vlan_id                          (o_vlan_id                 ),
    .o_q0_rxvlan_en                     (o_q0_rxvlan_en            ),
    .o_hsip_16bit                       (o_hsip_16bit              ),
    .o_dmac                             (o_dmac                    ),
    .o_smac                             (o_smac                    ),
    .o_port_en                          (o_port_en                 ),
    .o_udp_dport                        (o_udp_dport               ),
    .i_count_en                         (i_count_en                ),

    .o0_rbuf_num                        (o0_rbuf_num               ),
    .o0_rbuf_num_valid                  (o0_rbuf_num_valid         ),
    .o3_rbuf_num                        (o3_rbuf_num               ),
    .o3_rbuf_num_valid                  (o3_rbuf_num_valid         ),
    .o5_rbuf_num                        (o5_rbuf_num               ),
    .o5_rbuf_num_valid                  (o5_rbuf_num_valid         ),
    .o6_rbuf_num                        (o6_rbuf_num               ),
    .o6_rbuf_num_valid                  (o6_rbuf_num_valid         ),
    .o7_rbuf_num                        (o7_rbuf_num               ),
    .o7_rbuf_num_valid                  (o7_rbuf_num_valid         ),
    .o0_tbuf_inf                        (o0_tbuf_inf               ),
    .o0_tbuf_inf_valid                  (o0_tbuf_inf_valid         ),
    .o3_tbuf_inf                        (o3_tbuf_inf               ),
    .o3_tbuf_inf_valid                  (o3_tbuf_inf_valid         ),
    .o5_tbuf_inf                        (o5_tbuf_inf               ),
    .o5_tbuf_inf_valid                  (o5_tbuf_inf_valid         ),
    .o6_tbuf_inf                        (o6_tbuf_inf               ),
    .o6_tbuf_inf_valid                  (o6_tbuf_inf_valid         ),
    .o7_tbuf_inf                        (o7_tbuf_inf               ),
    .o7_tbuf_inf_valid                  (o7_tbuf_inf_valid         ),
    .o_ext_reg                          (o_ext_reg                 ),
    .i_ext_reg                          (i_ext_reg                 ) 
  );
//---------------------------------------------------------------------------------------
// FPGA to DMA                                                                                    
//---------------------------------------------------------------------------------------
axi_write_master #(
    .DATA_WAITH                         (DMA_DW                    ),
    .ADDR_WAITH                         (DMA_AW                    ) 
) u_c2h_dma(
    // Reset, Clock
    .ACLK                               (pcie_user_clk             ),
    .ARESETN                            (!soft_rst_d               ),
    // Master Write Address
    .M_AXI_AWID                         (m_axi_arid                ),
    .M_AXI_AWADDR                       (m_axi_araddr              ),
    .M_AXI_AWLEN                        (m_axi_arlen               ),// Burst Length: 0-255
    .M_AXI_AWSIZE                       (m_axi_arsize              ),// Burst Size: Fixed 2'b011
    .M_AXI_AWBURST                      (m_axi_arburst             ),// Burst Type: Fixed 2'b01(Incremental Burst)
    .M_AXI_AWLOCK                       (m_axi_arlock              ),// Lock: Fixed 2'b00
    .M_AXI_AWCACHE                      (m_axi_arcache             ),// Cache: Fiex 2'b0011
    .M_AXI_AWPROT                       (m_axi_arprot              ),// Protect: Fixed 2'b000
    .M_AXI_AWQOS                        (                          ),// QoS: Fixed 2'b0000
    .M_AXI_AWVALID                      (m_axi_arvalid             ),
    .M_AXI_AWREADY                      (m_axi_arready             ),
    // Master Write Data
    .M_AXI_RID                          (m_axi_rid                 ),
    .M_AXI_WDATA                        (m_axi_rdata               ),
    .M_AXI_WRESP                        (m_axi_rresp               ),
    .M_AXI_WLAST                        (m_axi_rlast               ),
    //    .M_AXI_WUSER,
    .M_AXI_WVALID                       (m_axi_rvalid              ),
    .M_AXI_WREADY                       (m_axi_rready              ),

    //DMA 写申请
    .fdma_waddr                         (fdma_waddr                ),
    .fdma_wreq                          (fdma_wreq                 ),
    .fdma_wsize                         (fdma_wsize                ),
    .fdma_wbusy                         (fdma_wbusy                ),
    .fdma_wdata                         (fdma_wdata                ),
    .fdma_wvalid                        (fdma_wvalid               ),
    .fdma_wready                        (fdma_wready               ),
	
    .c2h_dsc_byp_ready                  (c2h_dsc_byp_ready_0       ),
    .c2h_dsc_byp_dst_addr               (c2h_dsc_byp_dst_addr_0    ),
    .c2h_dsc_byp_len                    (c2h_dsc_byp_len_0         ),
    .c2h_dsc_byp_load                   (c2h_dsc_byp_load_0        ) 
);
//---------------------------------------------------------------------------------------
// DMA to FPGA                                                                                     
//---------------------------------------------------------------------------------------
axi_read_master#(
    .DATA_WAITH                         (DMA_DW                    ),
    .ADDR_WAITH                         (DMA_AW                    ) 
)u_h2c_dma(
    // Reset, Clock
    .ACLK                               (pcie_user_clk             ),
    .ARESETN                            (!soft_rst_d               ),
    // Master Read Address
    .M_AXI_ARID                         (m_axi_awid                ),
    .M_AXI_ARADDR                       (m_axi_awaddr              ),
    .M_AXI_ARLEN                        (m_axi_awlen               ),
    .M_AXI_ARSIZE                       (m_axi_awsize              ),
    .M_AXI_ARBURST                      (m_axi_awburst             ),
    .M_AXI_ARLOCK                       (m_axi_awlock              ),
    .M_AXI_ARCACHE                      (m_axi_awcache             ),
    .M_AXI_ARPROT                       (m_axi_awprot              ),
    .M_AXI_ARQOS                        (                          ),
    // .M_AXI_ARUSER                  (),
    .M_AXI_ARVALID                      (m_axi_awvalid             ),
    .M_AXI_ARREADY                      (m_axi_awready             ),
    // Master Read Data                                         
    .M_AXI_RDATA                        (m_axi_wdata               ),
    .M_AXI_RSTRB                        (m_axi_wstrb               ),
    .M_AXI_RLAST                        (m_axi_wlast               ),
    .M_AXI_RVALID                       (m_axi_wvalid              ),
    .M_AXI_RREADY                       (m_axi_wready              ),
    .M_AXI_BID                          (m_axi_bid                 ),
    .M_AXI_BRESP                        (m_axi_bresp               ),
    .M_AXI_BVALID                       (m_axi_bvalid              ),
    .M_AXI_BREADY                       (m_axi_bready              ),
    // DMA         	
    .fdma_raddr                         (fdma_raddr                ),
    .fdma_rreq                          (fdma_rreq                 ),
    .fdma_rsize                         (fdma_rsize                ),
    .fdma_rbusy                         (fdma_rbusy                ),
    .fdma_rdata                         (fdma_rdata                ),
    .fdma_rvalid                        (fdma_rvalid               ),
    .fdma_rready                        (fdma_rready               ),
	
    .h2c_dsc_byp_ready                  (h2c_dsc_byp_ready_0       ),
    .h2c_dsc_byp_src_addr               (h2c_dsc_byp_src_addr_0    ),
    .h2c_dsc_byp_len                    (h2c_dsc_byp_len_0         ),
    .h2c_dsc_byp_load                   (h2c_dsc_byp_load_0        ) 
);

//---------------------------------------------------------------------------------------
// axil turn local bus                                                                                    
//---------------------------------------------------------------------------------------
axiLite_conv_native # (
    .ADDR_WAITH                         (ADDR_WAITH                ),
    .DATA_WAITH                         (DATA_WAITH                ),
    .RD_DLY                             (RD_DLY                    ),
    .RD_MODL                            (RD_MODL                   ) 
  )
axiLite_conv_native_inst (
    .sys_clk                            (pcie_user_clk             ),
    .reset_n                            (pcie_user_rstn            ),
    .s_axi_araddr                       (m_axil_araddr             ),
    .s_axi_arready                      (m_axil_arready            ),
    .s_axi_arvalid                      (m_axil_arvalid            ),
    .s_axi_awaddr                       (m_axil_awaddr             ),
    .s_axi_awready                      (m_axil_awready            ),
    .s_axi_awvalid                      (m_axil_awvalid            ),
    .s_axi_rdata                        (m_axil_rdata              ),
    .s_axi_rready                       (m_axil_rready             ),
    .s_axi_rvalid                       (m_axil_rvalid             ),
    .s_axi_rresp                        (m_axil_rresp              ),
    .s_axi_wdata                        (m_axil_wdata              ),
    .s_axi_wready                       (m_axil_wready             ),
    .s_axi_wvalid                       (m_axil_wvalid             ),
    .s_axi_wstrb                        (m_axil_wstrb              ),
    .s_axi_bresp                        (m_axil_bresp              ),
    .s_axi_bready                       (m_axil_bready             ),
    .s_axi_bvalid                       (m_axil_bvalid             ),
    .m_w_en                             (m_w_en                    ),
    .m_w_addr                           (m_w_addr                  ),
    .m_w_data                           (m_w_data                  ),
    .m_r_en                             (m_r_en                    ),
    .m_r_addr                           (m_r_addr                  ),
    .m_r_data                           (m_r_data                  ),
    .m_r_data_valid                     (m_r_data_valid            ) 
);
//----------- Begin Cut here for INSTANTIATION Template ---// INST_TAG
xdma_0 u_pcie_5g_x4 (
    .sys_clk                            (pcie_clk                  ),// input wire sys_clk
    .sys_rst_n                          (sys_rst_n_c               ),// input wire sys_rst_n
    .user_lnk_up                        (user_lnk_up               ),// output wire user_lnk_up
    .pci_exp_txp                        (pcie_exp_txp              ),// output wire [3 : 0] pci_exp_txp
    .pci_exp_txn                        (pcie_exp_txn              ),// output wire [3 : 0] pci_exp_txn
    .pci_exp_rxp                        (pcie_exp_rxp              ),// input wire [3 : 0] pci_exp_rxp
    .pci_exp_rxn                        (pcie_exp_rxn              ),// input wire [3 : 0] pci_exp_rxn

    .axi_aclk                           (pcie_user_clk             ),// output wire axi_aclk
    .axi_aresetn                        (pcie_user_rstn            ),// output wire axi_aresetn
    .usr_irq_req                        (usr_irq_req               ),// input wire [0 : 0] usr_irq_req
    .usr_irq_ack                        (usr_irq_ack               ),// output wire [0 : 0] usr_irq_ack
    .msi_enable                         (msi_enable                ),// output wire msi_enable
    .msi_vector_width                   (msi_vector_width          ),// output wire [2 : 0] msi_vector_width
    //AXI MM
    .m_axi_awready                      (m_axi_awready             ),// input wire m_axi_awready
    .m_axi_wready                       (m_axi_wready              ),// input wire m_axi_wready
    .m_axi_bid                          (m_axi_bid                 ),// input wire [3 : 0] m_axi_bid
    .m_axi_bresp                        (m_axi_bresp               ),// input wire [1 : 0] m_axi_bresp
    .m_axi_bvalid                       (m_axi_bvalid              ),// input wire m_axi_bvalid
    .m_axi_arready                      (m_axi_arready             ),// input wire m_axi_arready
    .m_axi_rid                          (m_axi_rid                 ),// input wire [3 : 0] m_axi_rid
    .m_axi_rdata                        (m_axi_rdata               ),// input wire [127 : 0] m_axi_rdata
    .m_axi_rresp                        (m_axi_rresp               ),// input wire [1 : 0] m_axi_rresp
    .m_axi_rlast                        (m_axi_rlast               ),// input wire m_axi_rlast
    .m_axi_rvalid                       (m_axi_rvalid              ),// input wire m_axi_rvalid
    .m_axi_awid                         (m_axi_awid                ),// output wire [3 : 0] m_axi_awid
    .m_axi_awaddr                       (m_axi_awaddr              ),// output wire [63 : 0] m_axi_awaddr
    .m_axi_awlen                        (m_axi_awlen               ),// output wire [7 : 0] m_axi_awlen
    .m_axi_awsize                       (m_axi_awsize              ),// output wire [2 : 0] m_axi_awsize
    .m_axi_awburst                      (m_axi_awburst             ),// output wire [1 : 0] m_axi_awburst
    .m_axi_awprot                       (m_axi_awprot              ),// output wire [2 : 0] m_axi_awprot
    .m_axi_awvalid                      (m_axi_awvalid             ),// output wire m_axi_awvalid
    .m_axi_awlock                       (m_axi_awlock              ),// output wire m_axi_awlock
    .m_axi_awcache                      (m_axi_awcache             ),// output wire [3 : 0] m_axi_awcache
    .m_axi_wdata                        (m_axi_wdata               ),// output wire [127 : 0] m_axi_wdata
    .m_axi_wstrb                        (m_axi_wstrb               ),// output wire [15 : 0] m_axi_wstrb
    .m_axi_wlast                        (m_axi_wlast               ),// output wire m_axi_wlast
    .m_axi_wvalid                       (m_axi_wvalid              ),// output wire m_axi_wvalid
    .m_axi_bready                       (m_axi_bready              ),// output wire m_axi_bready
    .m_axi_arid                         (m_axi_arid                ),// output wire [3 : 0] m_axi_arid
    .m_axi_araddr                       (m_axi_araddr              ),// output wire [63 : 0] m_axi_araddr
    .m_axi_arlen                        (m_axi_arlen               ),// output wire [7 : 0] m_axi_arlen
    .m_axi_arsize                       (m_axi_arsize              ),// output wire [2 : 0] m_axi_arsize
    .m_axi_arburst                      (m_axi_arburst             ),// output wire [1 : 0] m_axi_arburst
    .m_axi_arprot                       (m_axi_arprot              ),// output wire [2 : 0] m_axi_arprot
    .m_axi_arvalid                      (m_axi_arvalid             ),// output wire m_axi_arvalid
    .m_axi_arlock                       (m_axi_arlock              ),// output wire m_axi_arlock
    .m_axi_arcache                      (m_axi_arcache             ),// output wire [3 : 0] m_axi_arcache
    .m_axi_rready                       (m_axi_rready              ),// output wire m_axi_rready
    //AXI LITE
    .m_axil_awaddr                      (m_axil_awaddr             ),// output wire [31 : 0] m_axil_awaddr
    .m_axil_awprot                      (m_axil_awprot             ),// output wire [2 : 0] m_axil_awprot
    .m_axil_awvalid                     (m_axil_awvalid            ),// output wire m_axil_awvalid
    .m_axil_awready                     (m_axil_awready            ),// input wire m_axil_awready
    .m_axil_wdata                       (m_axil_wdata              ),// output wire [31 : 0] m_axil_wdata
    .m_axil_wstrb                       (m_axil_wstrb              ),// output wire [3 : 0] m_axil_wstrb
    .m_axil_wvalid                      (m_axil_wvalid             ),// output wire m_axil_wvalid
    .m_axil_wready                      (m_axil_wready             ),// input wire m_axil_wready
    .m_axil_bvalid                      (m_axil_bvalid             ),// input wire m_axil_bvalid
    .m_axil_bresp                       (m_axil_bresp              ),// input wire [1 : 0] m_axil_bresp
    .m_axil_bready                      (m_axil_bready             ),// output wire m_axil_bready
    .m_axil_araddr                      (m_axil_araddr             ),// output wire [31 : 0] m_axil_araddr
    .m_axil_arprot                      (m_axil_arprot             ),// output wire [2 : 0] m_axil_arprot
    .m_axil_arvalid                     (m_axil_arvalid            ),// output wire m_axil_arvalid
    .m_axil_arready                     (m_axil_arready            ),// input wire m_axil_arready
    .m_axil_rdata                       (m_axil_rdata              ),// input wire [31 : 0] m_axil_rdata
    .m_axil_rresp                       (m_axil_rresp              ),// input wire [1 : 0] m_axil_rresp
    .m_axil_rvalid                      (m_axil_rvalid             ),// input wire m_axil_rvalid
    .m_axil_rready                      (m_axil_rready             ),// output wire m_axil_rready

    .cfg_mgmt_addr                      (cfg_mgmt_addr             ),// input wire [18 : 0] cfg_mgmt_addr
    .cfg_mgmt_write                     (cfg_mgmt_write            ),// input wire cfg_mgmt_write
    .cfg_mgmt_write_data                (cfg_mgmt_write_data       ),// input wire [31 : 0] cfg_mgmt_write_data
    .cfg_mgmt_byte_enable               (cfg_mgmt_byte_enable      ),// input wire [3 : 0] cfg_mgmt_byte_enable
    .cfg_mgmt_read                      (cfg_mgmt_read             ),// input wire cfg_mgmt_read
    .cfg_mgmt_read_data                 (cfg_mgmt_read_data        ),// output wire [31 : 0] cfg_mgmt_read_data
    .cfg_mgmt_read_write_done           (cfg_mgmt_read_write_done  ),// output wire cfg_mgmt_read_write_done
    .cfg_mgmt_type1_cfg_reg_access      (cfg_mgmt_type1_cfg_reg_access),// input wire cfg_mgmt_type1_cfg_reg_access
    //DMA
    .c2h_dsc_byp_ready_0                (c2h_dsc_byp_ready_0       ),// output wire c2h_dsc_byp_ready_0
    .c2h_dsc_byp_src_addr_0             (c2h_dsc_byp_src_addr_0    ),// input wire [63 : 0] c2h_dsc_byp_src_addr_0
    .c2h_dsc_byp_dst_addr_0             (c2h_dsc_byp_dst_addr_0    ),// input wire [63 : 0] c2h_dsc_byp_dst_addr_0
    .c2h_dsc_byp_len_0                  (c2h_dsc_byp_len_0         ),// input wire [27 : 0] c2h_dsc_byp_len_0
    .c2h_dsc_byp_ctl_0                  (c2h_dsc_byp_ctl_0         ),// input wire [15 : 0] c2h_dsc_byp_ctl_0
    .c2h_dsc_byp_load_0                 (c2h_dsc_byp_load_0        ),// input wire c2h_dsc_byp_load_0
    .h2c_dsc_byp_ready_0                (h2c_dsc_byp_ready_0       ),// output wire h2c_dsc_byp_ready_0
    .h2c_dsc_byp_src_addr_0             (h2c_dsc_byp_src_addr_0    ),// input wire [63 : 0] h2c_dsc_byp_src_addr_0
    .h2c_dsc_byp_dst_addr_0             (h2c_dsc_byp_dst_addr_0    ),// input wire [63 : 0] h2c_dsc_byp_dst_addr_0
    .h2c_dsc_byp_len_0                  (h2c_dsc_byp_len_0         ),// input wire [27 : 0] h2c_dsc_byp_len_0
    .h2c_dsc_byp_ctl_0                  (h2c_dsc_byp_ctl_0         ),// input wire [15 : 0] h2c_dsc_byp_ctl_0
    .h2c_dsc_byp_load_0                 (h2c_dsc_byp_load_0        ),// input wire h2c_dsc_byp_load_0
    .c2h_sts_0                          (c2h_sts_0                 ),// output wire [7 : 0] c2h_sts_0
    .h2c_sts_0                          (h2c_sts_0                 ) // output wire [7 : 0] h2c_sts_0
);

endmodule

