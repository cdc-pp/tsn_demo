`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/20 15:32:47
// Design Name: 
// Module Name: tx_manager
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

module tx_manager(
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

    //发送DMA 索引
    input [31:0]                        i0_tbuf_inf                ,
    input                               i0_tbuf_inf_valid          ,
    input [31:0]                        i3_tbuf_inf                ,
    input                               i3_tbuf_inf_valid          ,
    input [31:0]                        i5_tbuf_inf                ,
    input                               i5_tbuf_inf_valid          ,
    input [31:0]                        i6_tbuf_inf                ,
    input                               i6_tbuf_inf_valid          ,
    input [31:0]                        i7_tbuf_inf                ,
    input                               i7_tbuf_inf_valid          ,
    //间接寄存器
    output ext_reg                      o_ext_reg                  ,
    input  ext_reg                      i_ext_reg                  ,
    //清W0 W1
    input                               i_clrw0_ren                ,
    output logic        [DMA_AW-1: 0]   o_clrw0_addr               ,
    output logic                        o_clrw0_empty              ,

    //dma to fpga
    output             [DMA_AW-1: 0]    o_fdma_raddr               ,
    output                              o_fdma_rreq                ,
    output             [  31: 0]        o_fdma_rsize               ,//单位字节
    input                               i_fdma_rbusy               ,
    input              [DMA_DW-1: 0]    i_fdma_rdata               ,
    input                               i_fdma_rvalid              ,
    output                              o_fdma_rready              ,

    //发送数据
    input                               m_axis_tready              ,
    output logic                        m_axis_tvalid              ,
    output logic        [DMA_DW-1:0]    m_axis_tdata               ,
    output logic        [DMA_DW/8-1:0]  m_axis_tkeep               ,
    output logic        [VLAN_INFO_BW-1:0]m_axis_tuser             ,
    output logic                        m_axis_tlast              

    );

    localparam                          AW                         = $clog2(TX_BUF_NUM);// bram 地址宽度
    parameter                           CH_NUM                     = 5     ;
    parameter                           RAM_DEPTH                  = 4096  ;//dma cache 双buffer总深度(2x2048)
    parameter                           RAM_AW                     = $clog2(RAM_DEPTH);//ram 位宽

    //Q0 优先级队列
    logic                               q0_tbuf_fifo_rden          ;
    logic                               q0_tbuf_empty              ;
    logic        [AW-1:0]               q0_tbuf_index              ;
    logic        [10:0]                 q0_tbuf_rlen               ;//单位128字节
    logic        [AW-1: 0]              q0_dma_raddr               ;
    logic        [DMA_AW-1:0]           q0_dma_addr                ;
    //Q3 优先级队列
    logic                               q3_tbuf_fifo_rden          ;
    logic                               q3_tbuf_empty              ;
    logic        [AW-1:0]               q3_tbuf_index              ;
    logic        [10:0]                 q3_tbuf_rlen               ;//单位128字节
    logic        [AW-1: 0]              q3_dma_raddr               ;
    logic        [DMA_AW-1:0]           q3_dma_addr                ;
    //Q5 优先级队列
    logic                               q5_tbuf_fifo_rden          ;
    logic                               q5_tbuf_empty              ;
    logic        [AW-1:0]               q5_tbuf_index              ;
    logic        [10:0]                 q5_tbuf_rlen               ;//单位128字节
    logic        [AW-1: 0]              q5_dma_raddr               ;
    logic        [DMA_AW-1:0]           q5_dma_addr                ;
    //Q6 优先级队列
    logic                               q6_tbuf_fifo_rden          ;
    logic                               q6_tbuf_empty              ;
    logic        [AW-1:0]               q6_tbuf_index              ;
    logic        [10:0]                 q6_tbuf_rlen               ;//单位128字节
    logic        [AW-1: 0]              q6_dma_raddr               ;
    logic        [DMA_AW-1:0]           q6_dma_addr                ;
    //Q7 优先级队列
    logic                               q7_tbuf_fifo_rden          ;
    logic                               q7_tbuf_empty              ;
    logic        [AW-1:0]               q7_tbuf_index              ;
    logic        [10:0]                 q7_tbuf_rlen               ;//单位128字节
    logic        [AW-1: 0]              q7_dma_raddr               ;
    logic        [DMA_AW-1:0]           q7_dma_addr                ;

    logic                               q5_last_req                ;
    logic                               q5_first_req               ;
    logic        [2:0]                  ch                         ;

    logic        [CH_NUM-1:0]           sfifo_empty                ;
    logic        [CH_NUM-1:0]           sfifo_ren                  ;
    logic      [DMA_CACHE_BW-1:0]       sfifo_rdata[CH_NUM]        ;
    logic        [DMA_DW-1:0]           ram_rdata[CH_NUM]          ;
    logic        [RAM_AW-1:0]           ram_raddr[CH_NUM]          ;

    logic        [4:0]                  tready                     ;
    logic                               q_txdone                   ;
    logic        [2:0]                  q_txdone_ch                ;

//---------------------------------------------------------------------------------------
// BUF 管理 / 索引号 / 地址 / 读取长度
//---------------------------------------------------------------------------------------
cfg_buf_manager # (
    .AW                                 (AW                        ) 
) cfg_buf_manager_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    //дbuf fifo
    .i0_tbuf_inf                        (i0_tbuf_inf               ),
    .i0_tbuf_inf_valid                  (i0_tbuf_inf_valid         ),
    .i3_tbuf_inf                        (i3_tbuf_inf               ),
    .i3_tbuf_inf_valid                  (i3_tbuf_inf_valid         ),
    .i5_tbuf_inf                        (i5_tbuf_inf               ),
    .i5_tbuf_inf_valid                  (i5_tbuf_inf_valid         ),
    .i6_tbuf_inf                        (i6_tbuf_inf               ),
    .i6_tbuf_inf_valid                  (i6_tbuf_inf_valid         ),
    .i7_tbuf_inf                        (i7_tbuf_inf               ),
    .i7_tbuf_inf_valid                  (i7_tbuf_inf_valid         ),
    //间接寄存器
    .o_ext_reg                          (o_ext_reg                 ),
    .i_ext_reg                          (i_ext_reg                 ),
    //Q0
    .i0_tbuf_fifo_rden                  (q0_tbuf_fifo_rden         ),
    .o0_tbuf_empty                      (q0_tbuf_empty             ),
    .o0_tbuf_index                      (q0_tbuf_index             ),
    .o0_tbuf_rlen                       (q0_tbuf_rlen              ),
    .i0_dma_raddr                       (q0_dma_raddr              ),
    .o0_dma_addr                        (q0_dma_addr               ),
    //Q3
    .i3_tbuf_fifo_rden                  (q3_tbuf_fifo_rden         ),
    .o3_tbuf_empty                      (q3_tbuf_empty             ),
    .o3_tbuf_index                      (q3_tbuf_index             ),
    .o3_tbuf_rlen                       (q3_tbuf_rlen              ),
    .i3_dma_raddr                       (q3_dma_raddr              ),
    .o3_dma_addr                        (q3_dma_addr               ),
    //Q5
    .i5_tbuf_fifo_rden                  (q5_tbuf_fifo_rden         ),
    .o5_tbuf_empty                      (q5_tbuf_empty             ),
    .o5_tbuf_index                      (q5_tbuf_index             ),
    .o5_tbuf_rlen                       (q5_tbuf_rlen              ),
    .i5_dma_raddr                       (q5_dma_raddr              ),
    .o5_dma_addr                        (q5_dma_addr               ),
    //Q6
    .i6_tbuf_fifo_rden                  (q6_tbuf_fifo_rden         ),
    .o6_tbuf_empty                      (q6_tbuf_empty             ),
    .o6_tbuf_index                      (q6_tbuf_index             ),
    .o6_tbuf_rlen                       (q6_tbuf_rlen              ),
    .i6_dma_raddr                       (q6_dma_raddr              ),
    .o6_dma_addr                        (q6_dma_addr               ),
    //Q7
    .i7_tbuf_fifo_rden                  (q7_tbuf_fifo_rden         ),
    .o7_tbuf_empty                      (q7_tbuf_empty             ),
    .o7_tbuf_index                      (q7_tbuf_index             ),
    .o7_tbuf_rlen                       (q7_tbuf_rlen              ),
    .i7_dma_raddr                       (q7_dma_raddr              ),
    .o7_dma_addr                        (q7_dma_addr               ) 
);
//---------------------------------------------------------------------------------------
// DMA申请 / 拆4k                                                                                     
//---------------------------------------------------------------------------------------
dma_rreq_manager # (
    .AW                                 (AW                        ) 
) dma_rreq_manager_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_tready                           (tready                    ),
    .i_txdone                           (q_txdone                  ),
    .i_tx_ch                            (q_txdone_ch               ),
    .o_ch                               (ch                        ),
    .o5_last_req                        (q5_last_req               ),
    .o5_first_req                       (q5_first_req              ),

    .o0_tbuf_fifo_rden                  (q0_tbuf_fifo_rden         ),
    .i0_tbuf_empty                      (q0_tbuf_empty             ),
    .i0_tbuf_index                      (q0_tbuf_index             ),
    .i0_tbuf_rlen                       (q0_tbuf_rlen              ),
    .o0_dma_raddr                       (q0_dma_raddr              ),
    .i0_dma_addr                        (q0_dma_addr               ),
    .o3_tbuf_fifo_rden                  (q3_tbuf_fifo_rden         ),
    .i3_tbuf_empty                      (q3_tbuf_empty             ),
    .i3_tbuf_index                      (q3_tbuf_index             ),
    .i3_tbuf_rlen                       (q3_tbuf_rlen              ),
    .o3_dma_raddr                       (q3_dma_raddr              ),
    .i3_dma_addr                        (q3_dma_addr               ),
    .o5_tbuf_fifo_rden                  (q5_tbuf_fifo_rden         ),
    .i5_tbuf_empty                      (q5_tbuf_empty             ),
    .i5_tbuf_index                      (q5_tbuf_index             ),
    .i5_tbuf_rlen                       (q5_tbuf_rlen              ),
    .o5_dma_raddr                       (q5_dma_raddr              ),
    .i5_dma_addr                        (q5_dma_addr               ),
    .o6_tbuf_fifo_rden                  (q6_tbuf_fifo_rden         ),
    .i6_tbuf_empty                      (q6_tbuf_empty             ),
    .i6_tbuf_index                      (q6_tbuf_index             ),
    .i6_tbuf_rlen                       (q6_tbuf_rlen              ),
    .o6_dma_raddr                       (q6_dma_raddr              ),
    .i6_dma_addr                        (q6_dma_addr               ),
    .o7_tbuf_fifo_rden                  (q7_tbuf_fifo_rden         ),
    .i7_tbuf_empty                      (q7_tbuf_empty             ),
    .i7_tbuf_index                      (q7_tbuf_index             ),
    .i7_tbuf_rlen                       (q7_tbuf_rlen              ),
    .o7_dma_raddr                       (q7_dma_raddr              ),
    .i7_dma_addr                        (q7_dma_addr               ),
    //fdma
    .o_fdma_raddr                       (o_fdma_raddr              ),
    .o_fdma_rreq                        (o_fdma_rreq               ),
    .o_fdma_rsize                       (o_fdma_rsize              ),
    .i_fdma_rbusy                       (i_fdma_rbusy              ),
    .i_fdma_rdata                       (i_fdma_rdata              ),
    .i_fdma_rvalid                      (i_fdma_rvalid             ),
    .o_fdma_rready                      (o_fdma_rready             ) 
  );

//---------------------------------------------------------------------------------------
// DMA 申请数据 缓存模块                                                                                    
//---------------------------------------------------------------------------------------
dma_cache_manager # (
    .CH_NUM                             (CH_NUM                    ),//5个优先级
    .RAM_DEPTH                          (RAM_DEPTH                 ),
    .RAM_AW                             (RAM_AW                    )
)
dma_cache_manager_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .o_tready                           (tready                    ),
    .i_ch                               (ch                        ),
    .i5_last_req                        (q5_last_req               ),
    .i5_first_req                       (q5_first_req              ),

    .i_fdma_raddr                       (o_fdma_raddr              ),
    .i_fdma_rreq                        (o_fdma_rreq               ),
    .i_fdma_rsize                       (o_fdma_rsize              ),
    .i_fdma_rbusy                       (i_fdma_rbusy              ),
    .i_fdma_rdata                       (i_fdma_rdata              ),
    .i_fdma_rvalid                      (i_fdma_rvalid             ),
    .i_fdma_rready                      (o_fdma_rready             ),
    
    .i_clrw0_ren                        (i_clrw0_ren               ),
    .o_clrw0_addr                       (o_clrw0_addr              ),
    .o_clrw0_empty                      (o_clrw0_empty             ),

    .o_sfifo_empty                      (sfifo_empty               ),
    .i_sfifo_ren                        (sfifo_ren                 ),
    .o_sfifo_rdata                      (sfifo_rdata               ),
    .o_ram_rdata                        (ram_rdata                 ),
    .i_ram_raddr                        (ram_raddr                 ) 
  );
//---------------------------------------------------------------------------------------
// udp tx manager                                                                                    
//---------------------------------------------------------------------------------------
  udp_tx_manager # (
    .CH_NUM                             (CH_NUM                    ),
    .RAM_DEPTH                          (RAM_DEPTH                 ),
    .RAM_AW                             (RAM_AW                    ) 
  )
  udp_tx_manager_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .count_en                           (count_en                  ),
    .i_smac                             (i_smac                    ),
    .i_dmac                             (i_dmac                    ),
    .i_h16_ip                           (i_h16_ip                  ),
    .i_txlist_rst                       (i_txlist_rst              ),
    .i_txport_en                        (i_txport_en               ),
    .i_udp_dport                        (i_udp_dport               ),
    .i_tready_cb                        (i_tready_cb               ),

    .i_sfifo_empty                      (sfifo_empty               ),
    .o_sfifo_ren                        (sfifo_ren                 ),
    .i_sfifo_rdata                      (sfifo_rdata               ),
    .i_ram_rdata                        (ram_rdata                 ),
    .o_ram_raddr                        (ram_raddr                 ),
    .o_txdone                           (q_txdone                  ),
    .o_txdone_ch                        (q_txdone_ch               ),

    .m_axis_tready                      (m_axis_tready             ),
    .m_axis_tvalid                      (m_axis_tvalid             ),
    .m_axis_tdata                       (m_axis_tdata              ),
    .m_axis_tkeep                       (m_axis_tkeep              ),
    .m_axis_tuser                       (m_axis_tuser              ),
    .m_axis_tlast                       (m_axis_tlast              ) 
  );

endmodule
