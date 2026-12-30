`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/17 14:59:07
// Design Name:
// Module Name: lg2412_design_top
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


// `define PCIE_VERSION 1

// import pcie_declares::*;
import oc_crc_func::*;
import utils_func::*;
import pci_pkg::*;

module lg2412_design_top#(
    parameter                       ETH_MODE_SEL = 0
)(
    input                           sys_clk_pad ,
    input                           eth_refclk_p,
    input                           eth_refclk_n,
    output          [1:0]           eth_txp     ,
    output          [1:0]           eth_txn     ,
    input           [1:0]           eth_rxp     ,
    input           [1:0]           eth_rxn     ,

    input                           pcie_clk_p  ,
    input                           pcie_clk_n  ,
    input                           pcie_rst_n  ,
    output          [3:0]           pcie_exp_txp,
    output          [3:0]           pcie_exp_txn,
    input           [3:0]           pcie_exp_rxp,
    input           [3:0]           pcie_exp_rxn,

    output          [1:0]           spi_dq      ,
    output                          spi_clk     ,
    output                          spi_cs      ,
    input                           spi_dpo     ,
    output                          spi_dpi     ,

    output          [1:0]           spi_dq_jtag ,
    output                          spi_cs_jtag ,
    input                           spi_dpo_jtag,
    output                          spi_dpi_jtag,

    output  logic                   o_pluse_sec ,

    output  logic   [2:0]           led_state    //0:端口0link 常量 1:端口1 link常量 2:pcie no link，灯熄灭，如果发数据 灯会闪烁，
);

parameter   ILA_ENA = 0;
logic                           clk100mhz           ;
logic                           clk10mhz            ;
logic                           locked              ;

logic                           pcie_user_clk       ;
logic                           pcie_user_rst       ;
logic                           sys_soft_rst        ;

logic                           sys_rst             ;
logic                           net_rst_d           ;
logic                           net_rst             ;
logic                           pcie_user_async_rst ;

logic                           net_clk             ;
logic           [1:0]           net_phy_link        ;
logic           [1:0]           eth_dis             ;
logic           [1:0]           gptp_lock           ;
logic           [1:0][79:0]     gptp_rtc            ;

logic                           llc_conf_wren       ;   //pcie寄存器
logic           [19:0]          llc_conf_waddr      ;
logic           [31:0]          llc_conf_wdata      ;
logic                           llc_conf_rden       ;
logic           [19:0]          llc_conf_raddr      ;
logic           [31:0]          llc_conf_rdata      ;
logic                           llc_conf_rvld       ;

logic                           lb_pro_wren         ;   //协议层寄存器
logic           [15:0]          lb_pro_waddr        ;
logic           [31:0]          lb_pro_wdata        ;
logic                           lb_pro_rden         ;
logic           [15:0]          lb_pro_raddr        ;
logic           [31:0]          lb_pro_rdata        ;
logic                           lb_pro_rvld         ;

logic                           lb_mac_wren         ;   //mac层寄存器
logic           [15:0]          lb_mac_waddr        ;
logic           [31:0]          lb_mac_wdata        ;
logic                           lb_mac_rden         ;
logic           [15:0]          lb_mac_raddr        ;
logic           [31:0]          lb_mac_rdata        ;
logic                           lb_mac_rvld         ;

logic                           lb_phy_wren         ;   //物理层寄存器
logic           [15:0]          lb_phy_waddr        ;
logic           [31:0]          lb_phy_wdata        ;
logic                           lb_phy_rden         ;
logic           [15:0]          lb_phy_raddr        ;
logic           [31:0]          lb_phy_rdata        ;
logic                           lb_phy_rvld         ;

logic           [1023:0]        sch_queue_tready    ;   //1024个队列反压
logic           [1023:0]        sch_txcnt_vld       ;   //1024个队列发送数据
logic           [1:0][1023:0]   sch_queue_txen      ;   //1024个队列反压,两个物理端口对应
logic           [1023:0]        sch_queue_unspeed   ;   //1024个队列不限速使能
logic           [7:0]           sch_pri_tready      ;   //7—0:8路优先级反压
// flash ctrl
flash_ctl                       o_flash_ctl         ;
flash_ctl                       i_flash_ctl         ;
logic                           flash_chip_sel_d    ;
logic                           spi_flash_dpo       ;
logic                           spi_flash_dpi       ;
logic                           spi_flash_clk       ;
logic                           spi_flash_cs        ;

logic           [4:0]           sel_pulse           ;
logic           [1:0][7:0]      switch              ;
logic           [1:0]           pluse_sec           ;
logic                           spi_clk_jtag        ;
//全局配置参数
logic [31:0]                    rflow_timeout        ;//接收流buf超时窗口
logic                           txlist_rst           ;//发送表复位
logic                           rxlist_rst           ;//接收表复位
logic [15:0]                    vlan_id              ;//vlan id默认值
logic                           q0_rxvlan_en         ;//Q0 接收带VLAN帧使能开关
logic [15:0]                    hsip_16bit           ;//ip 高16bit
logic [47:0]                    dmac                 ;//目的MAC
logic [47:0]                    smac                 ;//ԴMAC
logic [1:0]                     port_en              ;
logic [15:0]                    udp_dport            ;

//接收DMA 索引
logic [12:0]                 o0_rbuf_num             ;
logic                        o0_rbuf_num_valid       ;
logic [12:0]                 o3_rbuf_num             ;
logic                        o3_rbuf_num_valid       ;
logic [12:0]                 o5_rbuf_num             ;
logic                        o5_rbuf_num_valid       ;
logic [12:0]                 o6_rbuf_num             ;
logic                        o6_rbuf_num_valid       ;
logic [12:0]                 o7_rbuf_num             ;
logic                        o7_rbuf_num_valid       ;
//发送DMA 索引
logic [31:0]                 o0_tbuf_inf             ;
logic                        o0_tbuf_inf_valid       ;
logic [31:0]                 o3_tbuf_inf             ;
logic                        o3_tbuf_inf_valid       ;
logic [31:0]                 o5_tbuf_inf             ;
logic                        o5_tbuf_inf_valid       ;
logic [31:0]                 o6_tbuf_inf             ;
logic                        o6_tbuf_inf_valid       ;
logic [31:0]                 o7_tbuf_inf             ;
logic                        o7_tbuf_inf_valid       ;

logic                        clrw0_ren               ;
logic [DMA_AW-1: 0]          clrw0_addr              ;
logic                        clrw0_empty             ;
//间接寄存器
ext_reg                      cfg_ext_reg             ;
ext_reg                      rd_ext_reg              ;
ext_reg                      tx_ext_reg              ;
ext_reg                      rx_ext_reg              ;
//接收端DMA数据
logic [DMA_AW-1: 0]          fdma_waddr              ;
logic                        fdma_wreq               ;
logic [31:0]                 fdma_wsize              ;
logic                        fdma_wbusy              ;
logic [DMA_DW-1:0]           fdma_wdata              ;
logic                        fdma_wvalid             ;
logic                        fdma_wready             ;
//发送端
logic [DMA_AW-1: 0]          fdma_raddr              ;
logic                        fdma_rreq               ;
logic [31:0]                 fdma_rsize              ;
logic                        fdma_rbusy              ;
logic [DMA_DW-1:0]           fdma_rdata              ;
logic                        fdma_rvalid             ;
logic                        fdma_rready             ;



count_en_intf                count_en()              ;
count_en_intf                tx_count_en()           ;
count_en_intf                rx_count_en()           ;
     
mac_user_intf#(.UW(32))      pro_user_tx_intf()      ;   //tx_manager->mac的数据流接口
mac_user_intf#(.UW(13+1+6+1))mac_user_rx_intf()      ;   //mac->protocol的数据流接口
// mac_user_intf#(.UW(FLOW_AW+1+6))  mac_user_rx_intf()      ;   //mac->protocol的数据流接口
     
phy_user_intf                phy_user_tx0_intf()     ;   //mac->eth,通道1发送报文
phy_user_intf                phy_user_tx1_intf()     ;   //mac->eth,通道2发送报文
phy_user_intf                phy_user_rx0_intf()     ;   //eth->mac,通道1接收报文
phy_user_intf                phy_user_rx1_intf()     ;   //eth->mac,通道2接收报文


//---------------------------------------------------------------------------------------
//                                                                                     
//---------------------------------------------------------------------------------------
assign count_en.q0_tframe_cnt_en    = tx_count_en.q0_tframe_cnt_en   ;
assign count_en.q3_tframe_cnt_en    = tx_count_en.q3_tframe_cnt_en   ;
assign count_en.q5_tframe_cnt_en    = tx_count_en.q5_tframe_cnt_en   ;
assign count_en.q6_tframe_cnt_en    = tx_count_en.q6_tframe_cnt_en   ;
assign count_en.q7_tframe_cnt_en    = tx_count_en.q7_tframe_cnt_en   ;
assign count_en.tatol_tframe_cnt_en = tx_count_en.tatol_tframe_cnt_en;
assign count_en.q5_txiu_cnt_en      = tx_count_en.q5_txiu_cnt_en     ;

assign count_en.q0_rframe_cnt_en    = rx_count_en.q0_rframe_cnt_en   ;
assign count_en.q3_rframe_cnt_en    = rx_count_en.q3_rframe_cnt_en   ;
assign count_en.q5_rframe_cnt_en    = rx_count_en.q5_rframe_cnt_en   ;
assign count_en.q6_rframe_cnt_en    = rx_count_en.q6_rframe_cnt_en   ;
assign count_en.q7_rframe_cnt_en    = rx_count_en.q7_rframe_cnt_en   ;
assign count_en.tatol_rframe_cnt_en = rx_count_en.tatol_rframe_cnt_en;
assign count_en.q5_rxiu_cnt_en      = rx_count_en.q5_rxiu_cnt_en     ;

assign count_en.q0_bufful_dsip_en       = rx_count_en.q0_bufful_dsip_en;
assign count_en.q3_bufful_dsip_en       = rx_count_en.q3_bufful_dsip_en;
assign count_en.q5_bufful_dsip_en       = rx_count_en.q5_bufful_dsip_en;
assign count_en.q6_bufful_dsip_en       = rx_count_en.q6_bufful_dsip_en;
assign count_en.q7_bufful_dsip_en       = rx_count_en.q7_bufful_dsip_en;
assign count_en.q5_multi_dsip_en        = rx_count_en.q5_multi_dsip_en;

assign count_en.arbit_q0_reqhead_en     = rx_count_en.arbit_q0_reqhead_en    ;
assign count_en.arbit_q3_reqhead_en     = rx_count_en.arbit_q3_reqhead_en    ;
assign count_en.arbit_q6_reqhead_en     = rx_count_en.arbit_q6_reqhead_en    ;
assign count_en.arbit_q7_reqhead_en     = rx_count_en.arbit_q7_reqhead_en    ;
assign count_en.arbit_q5_reqhead_en     = rx_count_en.arbit_q5_reqhead_en    ;
assign count_en.arbit_q5_reqhead_seqerr = rx_count_en.arbit_q5_reqhead_seqerr;

assign sys_rst      = pcie_user_rst | sys_soft_rst;

//---------------------------------------------------------------------------------------
// led 状态灯                                                                                    
//---------------------------------------------------------------------------------------
    localparam                          TIME_1S                    = 32'd10000000;//单位100ns
    localparam                          TIME_5S                    = 32'd50000000;//单位100ns
    logic [1:0]                         eth_link;
    logic                               pcie_link;
    logic                               dpcie_link;
    logic                               work_en;
    logic                               req_en;//fpga写数据请求
    logic                               req_en_pluse;//脉冲
    logic [31:0]                        time_cnt;
    logic [31:0]                        time_cnt0;

    assign req_en = fdma_wreq && fdma_wbusy;
xpm_cdc_pulse #(
    .DEST_SYNC_FF(4),.INIT_SYNC_FF(0),.REG_OUTPUT(0),.RST_USED(0),.SIM_ASSERT_CHK(0)
)
xpm_cdc_pulse_inst (
    .dest_pulse(req_en_pluse),.dest_clk(clk10mhz),.dest_rst(0),.src_clk(pcie_user_clk),.src_pulse(req_en),.src_rst(0)
);
xpm_cdc_array_single #(
    .DEST_SYNC_FF(4),.INIT_SYNC_FF(0),.SIM_ASSERT_CHK(0),.SRC_INPUT_REG(1),.WIDTH(2)
)
u_eth_to_clk10m (
    .dest_out(eth_link),.dest_clk(clk10mhz),.src_clk(net_clk),.src_in(net_phy_link)
);
xpm_cdc_array_single #(
    .DEST_SYNC_FF(4),.INIT_SYNC_FF(0),.SIM_ASSERT_CHK(0),.SRC_INPUT_REG(1),.WIDTH(1)
)
u_eth_to_clk10m0 (
    .dest_out(dpcie_link),.dest_clk(clk10mhz),.src_clk(pcie_user_clk),.src_in(pcie_link)
);

always@(posedge clk10mhz) begin
    if (req_en_pluse) begin
        time_cnt0                       <= 'd0;
        work_en                         <= 'd1;
    end else begin
        time_cnt0                       <= time_cnt0 == TIME_5S ? time_cnt0 : time_cnt0 + 'd1;
        work_en                         <= time_cnt0 == TIME_5S ? 'd0 : work_en;
    end
end 

always@(posedge clk10mhz) begin
    if (work_en) begin
        time_cnt                        <= time_cnt == TIME_1S ? 'd0 : time_cnt + 1;
    end else begin
        time_cnt                        <= 'd0;
    end
end 
always@(posedge clk10mhz) begin
    if(!locked) begin 
        led_state[0]                    <= 'd0;
        led_state[1]                    <= 'd0;
    end else begin
        led_state[0]                    <= eth_link[0];
        led_state[1]                    <= eth_link[1];
    end
end
always@(posedge clk10mhz) begin
    if(!locked) begin 
        led_state[2]                    <= 'd0;
    end else if(!dpcie_link) begin
        led_state[2]                    <= 'd0;
    end else if(work_en) begin
        led_state[2]                    <= time_cnt == TIME_1S ? ~led_state[2] : led_state[2];
    end else begin
        led_state[2]                    <= 'd1;
    end
end




//125M到156.25M的sys_rst异步复位
xpm_cdc_async_rst #(
    .DEST_SYNC_FF                       (4                         ),// DECIMAL; range: 2-10
    .INIT_SYNC_FF                       (0                         ),// DECIMAL; 0=disable simulation init values, 1=enable simulation init values
    .RST_ACTIVE_HIGH                    (1                         ) // DECIMAL; 0=active low reset, 1=active high reset
)xpm_cdc_async_rst_inst_sys_rst(
    .dest_arst                          (net_rst_d                 ),// 1-bit output: src_arst asynchronous reset signal synchronized to destination
                                                                // clock domain. This output is registered. NOTE: Signal asserts asynchronously
                                                                // but deasserts synchronously to dest_clk. Width of the reset signal is at least
                                                                // (DEST_SYNC_FF*dest_clk) period.
    .dest_clk                           (net_clk                   ),// 1-bit input: Destination clock.
    .src_arst                           (sys_rst                   ) // 1-bit input: Source asynchronous reset signal.
);

BUFG BUFG_inst_pcie_rst (
    .O                                  (net_rst                   ),// 1-bit output: Clock output
    .I                                  (net_rst_d                 ) // 1-bit input: Clock input
);

//125M到156.25M的pcie_user_rst异步复位
xpm_cdc_async_rst #(
    .DEST_SYNC_FF                       (4                         ),// DECIMAL; range: 2-10
    .INIT_SYNC_FF                       (0                         ),// DECIMAL; 0=disable simulation init values, 1=enable simulation init values
    .RST_ACTIVE_HIGH                    (1                         ) // DECIMAL; 0=active low reset, 1=active high reset
)xpm_cdc_async_rst_inst_pcie_rst(
    .dest_arst                          (pcie_user_async_rst       ),// 1-bit output: src_arst asynchronous reset signal synchronized to destination
                                                                // clock domain. This output is registered. NOTE: Signal asserts asynchronously
                                                                // but deasserts synchronously to dest_clk. Width of the reset signal is at least
                                                                // (DEST_SYNC_FF*dest_clk) period.
    .dest_clk                           (net_clk                   ),// 1-bit input: Destination clock.
    .src_arst                           (pcie_user_rst             ) // 1-bit input: Source asynchronous reset signal.
);
//---------------------------------------------------------------------------------------
// 接收和发送寄存器仲裁                                                                                    
//---------------------------------------------------------------------------------------
always @(posedge pcie_user_clk)begin
    if(pcie_user_rst == 1'b1) begin
        rd_ext_reg.exte_rdata            <= 'd0;
        rd_ext_reg.exte_rdata_valid      <= 'd0;
    end else if(tx_ext_reg.exte_rdata_valid == 1'b1) begin //发送
        rd_ext_reg.exte_rdata            <= tx_ext_reg.exte_rdata;
        rd_ext_reg.exte_rdata_valid      <= 'd1;
    end else if(rx_ext_reg.exte_rdata_valid == 1'b1) begin 
        rd_ext_reg.exte_rdata            <= rx_ext_reg.exte_rdata;
        rd_ext_reg.exte_rdata_valid      <= 'd1;
    end else begin 
        rd_ext_reg.exte_rdata_valid      <= 'd0;
    end 
end 

//---------------------------------------------------------------------------------------
// PLL                                                                                     
//--------------------------------------------------------------------------------------- 
clk_rst_mod u_clk_rst_mod(
    .sys_clk_pad                        (sys_clk_pad               ),
    .locked                             (locked                    ),
    .clk100mhz                          (clk100mhz                 ),
    .clk10mhz                           (clk10mhz                  ),
    .sys_rst                            (                          ) 
);
//---------------------------------------------------------------------------------------
// PCIE 例化                                                                                    
//---------------------------------------------------------------------------------------
user_pcie_wrapper  pcie_top (
    .i_clk_100m                         (clk100mhz                 ),
    .o_pcie_clk                         (pcie_user_clk             ),
    .o_pcie_rst                         (pcie_user_rst             ),
    .o_soft_rst                         (sys_soft_rst              ),
    .o_pcie_link                        (pcie_link                 ),
    //PCIE phy port
    .pcie_exp_txp                       (pcie_exp_txp              ),
    .pcie_exp_txn                       (pcie_exp_txn              ),
    .pcie_exp_rxp                       (pcie_exp_rxp              ),
    .pcie_exp_rxn                       (pcie_exp_rxn              ),
    .pcie_clk_p                         (pcie_clk_p                ),
    .pcie_clk_n                         (pcie_clk_n                ),
    .pcie_rst_n                         (pcie_rst_n                ),
    //local bus
    .llc_conf_wren                      (llc_conf_wren             ),
    .llc_conf_waddr                     (llc_conf_waddr            ),
    .llc_conf_wdata                     (llc_conf_wdata            ),
    .llc_conf_rden                      (llc_conf_rden             ),
    .llc_conf_raddr                     (llc_conf_raddr            ),
    .llc_conf_rdata                     (llc_conf_rdata            ),
    .llc_conf_rvld                      (llc_conf_rvld             ),
    //flash ctrl
    .o_flash_ctl                        (o_flash_ctl               ),
    .i_flash_ctl                        (i_flash_ctl               ),
    //cfg
    .o_rflow_timeout                    (rflow_timeout             ),
    .o_txlist_rst                       (txlist_rst                ),
    .o_rxlist_rst                       (rxlist_rst                ),
    .o_vlan_id                          (vlan_id                   ),
    .o_q0_rxvlan_en                     (q0_rxvlan_en              ),
    .o_hsip_16bit                       (hsip_16bit                ),
    .o_dmac                             (dmac                      ),
    .o_smac                             (smac                      ),
    .o_port_en                          (port_en                   ),
    .o_udp_dport                        (udp_dport                 ),
    .i_count_en                         (count_en                  ),
    //DMA cfg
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
    //间接寄存器
    .o_ext_reg                          (cfg_ext_reg               ),
    .i_ext_reg                          (rd_ext_reg                ),
    //fpga write data
    .fdma_waddr                         (fdma_waddr                ),
    .fdma_wreq                          (fdma_wreq                 ),
    .fdma_wsize                         (fdma_wsize                ),
    .fdma_wbusy                         (fdma_wbusy                ),
    .fdma_wdata                         (fdma_wdata                ),
    .fdma_wvalid                        (fdma_wvalid               ),
    .fdma_wready                        (fdma_wready               ),
    //fpga read data
    .fdma_raddr                         (fdma_raddr                ),
    .fdma_rreq                          (fdma_rreq                 ),
    .fdma_rsize                         (fdma_rsize                ),
    .fdma_rbusy                         (fdma_rbusy                ),
    .fdma_rdata                         (fdma_rdata                ),
    .fdma_rvalid                        (fdma_rvalid               ),
    .fdma_rready                        (fdma_rready               ) 
  );

//---------------------------------------------------------------------------------------
// UDP组包                                                                                    
//---------------------------------------------------------------------------------------
tx_manager  tx_manager_inst (
    .i_sys_clk                          (pcie_user_clk             ),
    .i_sys_rst                          (sys_rst                   ),
    .count_en                           (tx_count_en               ),

    .i_smac                             (dmac                      ),
    .i_dmac                             (smac                      ),
    .i_h16_ip                           (hsip_16bit                ),
    .i_txlist_rst                       (txlist_rst                ),
    .i_txport_en                        (port_en                   ),
    .i_udp_dport                        (udp_dport                 ),

    .i_tready_cb                        (sch_pri_tready            ),

    .i0_tbuf_inf                        (o0_tbuf_inf               ),
    .i0_tbuf_inf_valid                  (o0_tbuf_inf_valid         ),
    .i3_tbuf_inf                        (o3_tbuf_inf               ),
    .i3_tbuf_inf_valid                  (o3_tbuf_inf_valid         ),
    .i5_tbuf_inf                        (o5_tbuf_inf               ),
    .i5_tbuf_inf_valid                  (o5_tbuf_inf_valid         ),
    .i6_tbuf_inf                        (o6_tbuf_inf               ),
    .i6_tbuf_inf_valid                  (o6_tbuf_inf_valid         ),
    .i7_tbuf_inf                        (o7_tbuf_inf               ),
    .i7_tbuf_inf_valid                  (o7_tbuf_inf_valid         ),

    .o_ext_reg                          (tx_ext_reg                ),
    .i_ext_reg                          (cfg_ext_reg               ),
    //清零w0w1
    .i_clrw0_ren                        (clrw0_ren                 ),
    .o_clrw0_addr                       (clrw0_addr                ),
    .o_clrw0_empty                      (clrw0_empty               ),

    .o_fdma_raddr                       (fdma_raddr                ),
    .o_fdma_rreq                        (fdma_rreq                 ),
    .o_fdma_rsize                       (fdma_rsize                ),
    .i_fdma_rbusy                       (fdma_rbusy                ),
    .i_fdma_rdata                       (fdma_rdata                ),
    .i_fdma_rvalid                      (fdma_rvalid               ),
    .o_fdma_rready                      (fdma_rready               ),
    .m_axis_tready                      (pro_user_tx_intf.tready   ),
    .m_axis_tvalid                      (pro_user_tx_intf.tvalid   ),
    .m_axis_tdata                       (pro_user_tx_intf.tdata    ),
    .m_axis_tkeep                       (pro_user_tx_intf.tkeep    ),
    .m_axis_tuser                       (pro_user_tx_intf.tuser    ),
    .m_axis_tlast                       (pro_user_tx_intf.tlast    ) 
  );

//---------------------------------------------------------------------------------------
// 接收组包逻辑                                                                                    
//---------------------------------------------------------------------------------------
  rx_manager  rx_manager_inst (
    .i_sys_clk                          (pcie_user_clk             ),
    .i_sys_rst                          (sys_rst                   ),
    .i_rxlist_rst                       (rxlist_rst                ),
    .count_en                           (rx_count_en               ),
    .i_timeout                          (rflow_timeout             ),
    //间接寄存器
    .o_ext_reg                          (rx_ext_reg                ),
    .i_ext_reg                          (cfg_ext_reg               ),
    //清w0w1
    .o_clrw0_ren                        (clrw0_ren                 ),
    .i_clrw0_addr                       (clrw0_addr                ),
    .i_clrw0_empty                      (clrw0_empty               ),

    .o_buf_full_timeout_dispen          (o_buf_full_timeout_dispen ),
    .i0_rbuf_num                        (o0_rbuf_num               ),
    .i0_rbuf_num_valid                  (o0_rbuf_num_valid         ),
    .i3_rbuf_num                        (o3_rbuf_num               ),
    .i3_rbuf_num_valid                  (o3_rbuf_num_valid         ),
    .i5_rbuf_num                        (o5_rbuf_num               ),
    .i5_rbuf_num_valid                  (o5_rbuf_num_valid         ),
    .i6_rbuf_num                        (o6_rbuf_num               ),
    .i6_rbuf_num_valid                  (o6_rbuf_num_valid         ),
    .i7_rbuf_num                        (o7_rbuf_num               ),
    .i7_rbuf_num_valid                  (o7_rbuf_num_valid         ),
    //接收端数据DMA
    .o_fdma_waddr                       (fdma_waddr                ),
    .o_fdma_wreq                        (fdma_wreq                 ),
    .o_fdma_wsize                       (fdma_wsize                ),
    .i_fdma_wbusy                       (fdma_wbusy                ),
    .o_fdma_wdata                       (fdma_wdata                ),
    .i_fdma_wvalid                      (fdma_wvalid               ),
    .o_fdma_wready                      (fdma_wready               ),
    .mac_user_tx_intf                   (mac_user_rx_intf          ) 
  );

mac_layer_wrapper #(
    .ILA_ENA                            (ILA_ENA                   ) 
)u_mac_layer_wrapper(
    .sys_clk                            (pcie_user_clk             ),
    .sys_rst                            (sys_rst                   ),
    .net_clk                            (net_clk                   ),
    .net_rst                            (net_rst                   ),
    .net_phy_link                       (net_phy_link              ),
    .eth_dis                            (eth_dis                   ),
    .i_h16_ip                           (hsip_16bit                ),
    .i_rxlist_rst                       (rxlist_rst                ),

    .lb_mac_wren                        (lb_mac_wren               ),
    .lb_mac_waddr                       (lb_mac_waddr              ),
    .lb_mac_wdata                       (lb_mac_wdata              ),
    .lb_mac_rden                        (lb_mac_rden               ),
    .lb_mac_raddr                       (lb_mac_raddr              ),
    .lb_mac_rdata                       (lb_mac_rdata              ),
    .lb_mac_rvld                        (lb_mac_rvld               ),

    .gptp_lock                          (gptp_lock                 ),
    .gptp_rtc                           (gptp_rtc                  ),
    .sel_pulse                          (sel_pulse                 ),
    .switch                             (switch                    ),
    .sch_pri_tready                     (sch_pri_tready            ),

    .mac_user_rx_intf                   (pro_user_tx_intf          ),
    .mac_user_tx_intf                   (mac_user_rx_intf          ),

    .phy_user_tx0_intf                  (phy_user_tx0_intf         ),
    .phy_user_tx1_intf                  (phy_user_tx1_intf         ),
    .phy_user_rx0_intf                  (phy_user_rx0_intf         ),
    .phy_user_rx1_intf                  (phy_user_rx1_intf         ) 
);

eth_phy_wrapper #(
    .ETH_MODE_SEL                       (ETH_MODE_SEL              ),
    .ILA_ENA                            (ILA_ENA                   ) 
)u_eth_phy_wrapper(
    .dclk                               (clk100mhz                 ),
    .coreclk                            (net_clk                   ),
    .sys_rst                            (net_rst                   ),
    .net_phy_link                       (net_phy_link              ),
    .o_pluse_sec                        (pluse_sec                 ),
    .gptp_lock                          (gptp_lock                 ),
    .gptp_rtc                           (gptp_rtc                  ),

    .lb_phy_wren                        (lb_phy_wren               ),
    .lb_phy_waddr                       (lb_phy_waddr              ),
    .lb_phy_wdata                       (lb_phy_wdata              ),
    .lb_phy_rden                        (lb_phy_rden               ),
    .lb_phy_raddr                       (lb_phy_raddr              ),
    .lb_phy_rdata                       (lb_phy_rdata              ),
    .lb_phy_rvld                        (lb_phy_rvld               ),

    .qplllock_out                       (                          ),
    .eth_refclk_p                       (eth_refclk_p              ),
    .eth_refclk_n                       (eth_refclk_n              ),
    .eth_txp                            (eth_txp                   ),
    .eth_txn                            (eth_txn                   ),
    .eth_rxp                            (eth_rxp                   ),
    .eth_rxn                            (eth_rxn                   ),

    .phy_user_tx0_intf                  (phy_user_tx0_intf         ),
    .phy_user_tx1_intf                  (phy_user_tx1_intf         ),
    .phy_user_rx0_intf                  (phy_user_rx0_intf         ),
    .phy_user_rx1_intf                  (phy_user_rx1_intf         ) 
);

register_ctrl_wrapper #(
    .ILA_ENA                    (ILA_ENA                    )
)u_register_ctrl_wrapper(
    .sys_clk                    (pcie_user_clk              ),
    .sys_rst                    (pcie_user_rst              ),
    .net_clk                    (net_clk                    ),
    .net_rst                    (pcie_user_async_rst        ),

    .llc_conf_wren              (llc_conf_wren              ),
    .llc_conf_waddr             (llc_conf_waddr             ),
    .llc_conf_wdata             (llc_conf_wdata             ),
    .llc_conf_rden              (llc_conf_rden              ),
    .llc_conf_raddr             (llc_conf_raddr             ),
    .llc_conf_rdata             (llc_conf_rdata             ),
    .llc_conf_rvld              (llc_conf_rvld              ),

    .lb_pro_wren                (lb_pro_wren                ),
    .lb_pro_waddr               (lb_pro_waddr               ),
    .lb_pro_wdata               (lb_pro_wdata               ),
    .lb_pro_rden                (lb_pro_rden                ),
    .lb_pro_raddr               (lb_pro_raddr               ),
    .lb_pro_rdata               (lb_pro_rdata               ),
    .lb_pro_rvld                (lb_pro_rvld                ),

    .lb_mac_wren                (lb_mac_wren                ),
    .lb_mac_waddr               (lb_mac_waddr               ),
    .lb_mac_wdata               (lb_mac_wdata               ),
    .lb_mac_rden                (lb_mac_rden                ),
    .lb_mac_raddr               (lb_mac_raddr               ),
    .lb_mac_rdata               (lb_mac_rdata               ),
    .lb_mac_rvld                (lb_mac_rvld                ),

    .lb_phy_wren                (lb_phy_wren                ),
    .lb_phy_waddr               (lb_phy_waddr               ),
    .lb_phy_wdata               (lb_phy_wdata               ),
    .lb_phy_rden                (lb_phy_rden                ),
    .lb_phy_raddr               (lb_phy_raddr               ),
    .lb_phy_rdata               (lb_phy_rdata               ),
    .lb_phy_rvld                (lb_phy_rvld                )
);

///////////////////////////////////flash////////////////////////////////////////////
//异步处理
xpm_cdc_array_single #(
    .DEST_SYNC_FF                       (4                          ),  // DECIMAL; range: 2-10
    .INIT_SYNC_FF                       (1                          ),  // DECIMAL; 0=disable simulation init values, 1=enable simulation init values
    .SIM_ASSERT_CHK                     (1                          ),  // DECIMAL; 0=disable simulation messages, 1=enable simulation messages
    .SRC_INPUT_REG                      (1                          ),  // DECIMAL; 0=do not register input, 1=register input
    .WIDTH                              (1                          )   // DECIMAL; range: 1-1024
) xpm_cdc_array_single_inst (
    .dest_out                           (flash_chip_sel_d           ),  // WIDTH-bit output: src_in synchronized to the destination clock domain. This
    .dest_clk                           (clk10mhz                   ),  // 1-bit input: Clock signal for the destination clock domain.
    .src_clk                            (pcie_user_clk              ),  // 1-bit input: optional; required when SRC_INPUT_REG = 1
    .src_in                             (o_flash_ctl.flash_chip_sel )   // WIDTH-bit input: Input single-bit array to be synchronized to destination clock
);

assign spi_dq       = 2'b11 ;
assign spi_dq_jtag  = 2'b11 ;

assign  spi_flash_dpo = flash_chip_sel_d ? spi_dpo_jtag : spi_dpo;
assign  spi_cs_jtag   = flash_chip_sel_d==1'b1 ? spi_flash_cs  : 1'b1;
assign  spi_clk_jtag  = flash_chip_sel_d==1'b1 ? spi_flash_clk : 1'b0;
assign  spi_dpi_jtag  = flash_chip_sel_d==1'b1 ? spi_flash_dpi : 1'b0;

assign  spi_cs        = flash_chip_sel_d==1'b0 ? spi_flash_cs  : 1'b1;
assign  spi_clk       = flash_chip_sel_d==1'b0 ? spi_flash_clk : 1'b0;
assign  spi_dpi       = flash_chip_sel_d==1'b0 ? spi_flash_dpi : 1'b0;

always @* begin
    case(sel_pulse[4])
        1'b0 : begin
            case(sel_pulse[3:0])
                0 : o_pluse_sec <= pluse_sec[0] ;
                1 : o_pluse_sec <= switch[0][0] ;
                2 : o_pluse_sec <= switch[0][1] ;
                3 : o_pluse_sec <= switch[0][2] ;
                4 : o_pluse_sec <= switch[0][3] ;
                5 : o_pluse_sec <= switch[0][4] ;
                6 : o_pluse_sec <= switch[0][5] ;
                7 : o_pluse_sec <= switch[0][6] ;
                8 : o_pluse_sec <= switch[0][7] ;
                default : o_pluse_sec <= pluse_sec[0] ;
            endcase
        end
        1'b1:begin
            case(sel_pulse[3:0])
                0 : o_pluse_sec <= pluse_sec[1] ;
                1 : o_pluse_sec <= switch[1][0] ;
                2 : o_pluse_sec <= switch[1][1] ;
                3 : o_pluse_sec <= switch[1][2] ;
                4 : o_pluse_sec <= switch[1][3] ;
                5 : o_pluse_sec <= switch[1][4] ;
                6 : o_pluse_sec <= switch[1][5] ;
                7 : o_pluse_sec <= switch[1][6] ;
                8 : o_pluse_sec <= switch[1][7] ;
                default : o_pluse_sec <= pluse_sec[1] ;
            endcase
        end
    endcase
end

`ifndef SIM_MOD
spi_flash_ctl u_spi_flash_ctl(
    .clk                                (clk10mhz                  ),
    .pcie_clk                           (pcie_user_clk             ),
    .rst_n                              (~sys_rst                  ),
    .spi_dpo                            (spi_flash_dpo             ),
    .spi_cs                             (spi_flash_cs              ),
    .flash_ctl_vld                      (o_flash_ctl.flash_ctl_vld ),
    .flash_ctl_datao                    (o_flash_ctl.flash_ctl_datao),
    .write_done                         (i_flash_ctl.flash_write_done),
    .read_done                          (i_flash_ctl.flash_read_done),
    .read_data                          (i_flash_ctl.flash_read_data),
    .spi_clk                            (spi_flash_clk             ),
    .spi_dpi                            (spi_flash_dpi             ) 
);


STARTUPE2 #(
    .PROG_USR                   ("FALSE"                    ),  // Activate program event security feature. Requires encrypted bitstreams.
    .SIM_CCLK_FREQ              (0.0                        )   // Set the Configuration Clock Frequency(ns) for simulation.
)
STARTUPE2_inst (
    .CFGCLK                     (                           ),  // 1-bit output: Configuration main clock output
    .CFGMCLK                    (                           ),  // 1-bit output: Configuration internal oscillator clock output
    .EOS                        (                           ),  // 1-bit output: Active high output signal indicating the End Of Startup.
    .PREQ                       (                           ),  // 1-bit output: PROGRAM request to fabric output
    .CLK                        (1'b0                       ),  // 1-bit input: User start-up clock input
    .GSR                        (1'b0                       ),  // 1-bit input: Global Set/Reset input (GSR cannot be used for the port name)
    .GTS                        (1'b0                       ),  // 1-bit input: Global 3-state input (GTS cannot be used for the port name)
    .KEYCLEARB                  (1'b1                       ),  // 1-bit input: Clear AES Decrypter Key input from Battery-Backed RAM (BBRAM)
    .PACK                       (1'b1                       ),  // 1-bit input: PROGRAM acknowledge input
    .USRCCLKO                   (spi_clk_jtag               ),  // 1-bit input: User CCLK input
    .USRCCLKTS                  (1'b0                       ),  // 1-bit input: User CCLK 3-state enable input
    .USRDONEO                   (1'b1                       ),  // 1-bit input: User DONE pin output control
    .USRDONETS                  (1'b1                       )   // 1-bit input: User DONE 3-state enable output
);
`endif

`ifndef SIM_MOD
logic p_link;
logic [1:0] e_link;
xpm_cdc_array_single #(
    .DEST_SYNC_FF(4),.INIT_SYNC_FF(0),.SIM_ASSERT_CHK(0),.SRC_INPUT_REG(1),.WIDTH(1)
)
ila_link (
    .dest_out(p_link),.dest_clk(clk100mhz),.src_clk(pcie_user_clk),.src_in(pcie_link)
);

xpm_cdc_array_single #(
    .DEST_SYNC_FF(4),.INIT_SYNC_FF(0),.SIM_ASSERT_CHK(0),.SRC_INPUT_REG(1),.WIDTH(2)
)
ila_link0 (
    .dest_out(e_link),.dest_clk(clk100mhz),.src_clk(net_clk),.src_in(net_phy_link)
);
ila_link u_ila_link (
	.clk(clk100mhz), // input wire clk
	.probe0({
        p_link,
        e_link
    }) // input wire [63:0] probe0
);

`endif

endmodule
