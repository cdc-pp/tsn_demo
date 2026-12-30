`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/21 16:32:41
// Design Name: 
// Module Name: udp_tx_manager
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
import pci_pkg::*;
import eth_pkg::*;

module udp_tx_manager#(
    parameter                           CH_NUM                     = 5      ,//5个优先级
    parameter                           RAM_DEPTH                  = 2048   ,//dma cache 模块ram的深度
    parameter                           RAM_AW                     = 10      //ram 位宽
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    count_en_intf.soutput               count_en                   ,
    
    input               [47:0]          i_smac                     ,
    input               [47:0]          i_dmac                     ,
    input               [15:0]          i_h16_ip                   ,//高16bit 默认 192.168
    input                               i_txlist_rst               ,
    input               [1:0]           i_txport_en                ,//0--0端口使能 1--1端口使能
    input               [15:0]          i_udp_dport                ,

    input [7:0]                         i_tready_cb                ,//CB优先级反压
    //RAM ctrl
    input               [CH_NUM-1:0]    i_sfifo_empty              ,
    output logic        [CH_NUM-1:0]    o_sfifo_ren                ,
    input             [DMA_CACHE_BW-1:0]i_sfifo_rdata[CH_NUM]      ,
    input               [DMA_DW-1:0]    i_ram_rdata[CH_NUM]        ,
    output logic        [RAM_AW-1:0]    o_ram_raddr[CH_NUM]        ,
    //当前buffer发送完成回传，用于DMA侧等待该buffer缓存读完再覆盖RAM
    output logic                        o_txdone                   ,
    output logic        [2:0]           o_txdone_ch                ,
    //发送数据
    input                               m_axis_tready              ,
    output logic                        m_axis_tvalid              ,
    output logic        [DMA_DW-1:0]    m_axis_tdata               ,
    output logic        [DMA_DW/8-1:0]  m_axis_tkeep               ,
    output logic        [VLAN_INFO_BW-1:0]m_axis_tuser             ,
    output logic                        m_axis_tlast              
);

dma_cache_info info[CH_NUM];
logic                       txdone;
logic    [2:0]              ch         ;
logic                       sfifo_empty;
logic                       sfifo_ren  ;
logic  [DMA_CACHE_BW-1:0]   sfifo_rdata;
logic    [DMA_DW-1:0]       ram_rdata  ;
logic    [RAM_AW-1:0]       ram_raddr  ;

logic                       udp_tx_axis_tready;
logic                       udp_tx_axis_tvalid;
logic   [DMA_DW-1:0]        udp_tx_axis_tdata ;
logic   [DMA_DW/8-1:0]      udp_tx_axis_tkeep ;
logic   [VLAN_INFO_BW-1:0]  udp_tx_axis_tuser ;
logic                       udp_tx_axis_tlast ;

assign o_txdone    = txdone;
assign o_txdone_ch = ch;



//---------------------------------------------------------------------------------------
// 仲裁 反压                                                                                    
//---------------------------------------------------------------------------------------
udp_tx_arbit # (
    .CH_NUM                             (CH_NUM                    ),
    .RAM_DEPTH                          (RAM_DEPTH                 ),
    .RAM_AW                             (RAM_AW                    ) 
  )
  udp_tx_arbit_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_tready_cb                        (i_tready_cb               ),
    .i_txdone                           (txdone                    ),
    .i_sfifo_empty                      (i_sfifo_empty             ),
    .o_sfifo_ren                        (o_sfifo_ren               ),
    .i_sfifo_rdata                      (i_sfifo_rdata             ),
    .i_ram_rdata                        (i_ram_rdata               ),
    .o_ram_raddr                        (o_ram_raddr               ),

    .o_ch                               (ch                        ),
    .o_sfifo_empty                      (sfifo_empty               ),
    .i_sfifo_ren                        (sfifo_ren                 ),
    .o_sfifo_rdata                      (sfifo_rdata               ),
    .o_ram_rdata                        (ram_rdata                 ),
    .i_ram_raddr                        (ram_raddr                 ) 
  );

//---------------------------------------------------------------------------------------
// udp 发送组包                                                                                    
//---------------------------------------------------------------------------------------
  udp_tx_ctrl # (
    .RAM_DEPTH                          (RAM_DEPTH                 ),
    .RAM_AW                             (RAM_AW                    ) 
  )
  udp_tx_ctrl_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .count_en                           (count_en                  ),
    .i_smac                             (i_smac                    ),
    .i_dmac                             (i_dmac                    ),
    .i_h16_ip                           (i_h16_ip                  ),
    .i_txlist_rst                       (i_txlist_rst              ),
    .i_txport_en                        (i_txport_en               ),
    .i_udp_dport                        (i_udp_dport               ),

    .i_sfifo_empty                      (sfifo_empty               ),
    .o_sfifo_ren                        (sfifo_ren                 ),
    .i_sfifo_rdata                      (sfifo_rdata               ),
    .i_ram_rdata                        (ram_rdata                 ),
    .o_ram_raddr                        (ram_raddr                 ),
    .o_txbuf_done                       (txdone                    ),
    .i5_tready                          (i_tready_cb[5]            ),
    
    .m_axis_tready                      (udp_tx_axis_tready        ),
    .m_axis_tvalid                      (udp_tx_axis_tvalid        ),
    .m_axis_tdata                       (udp_tx_axis_tdata         ),
    .m_axis_tkeep                       (udp_tx_axis_tkeep         ),
    .m_axis_tuser                       (udp_tx_axis_tuser         ),
    .m_axis_tlast                       (udp_tx_axis_tlast         ) 
  );

//---------------------------------------------------------------------------------------
// 计算udp checksum                                                                                    
//---------------------------------------------------------------------------------------
  udp_checksum # (
    .DMA_DW                             (128                       ),
    .DMA_DBW                            (16                        ),
    .USER_W                             (VLAN_INFO_BW              ),
    .BUF_DEPTH                          (256                       ) 
  )
  udp_checksum_inst (
    .clk                                (i_sys_clk                 ),
    .rst_n                              (!i_sys_rst                ),
    .s_axis_tready                      (udp_tx_axis_tready        ),
    .s_axis_tvalid                      (udp_tx_axis_tvalid        ),
    .s_axis_tdata                       (udp_tx_axis_tdata         ),
    .s_axis_tkeep                       (udp_tx_axis_tkeep         ),
    .s_axis_tuser                       (udp_tx_axis_tuser         ),
    .s_axis_tlast                       (udp_tx_axis_tlast         ),

    .m_axis_tready                      (m_axis_tready             ),
    .m_axis_tvalid                      (m_axis_tvalid             ),
    .m_axis_tdata                       (m_axis_tdata              ),
    .m_axis_tkeep                       (m_axis_tkeep              ),
    .m_axis_tuser                       (m_axis_tuser              ),
    .m_axis_tlast                       (m_axis_tlast              ) 
  );


endmodule
