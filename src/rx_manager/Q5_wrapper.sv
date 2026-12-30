`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/30 11:04:31
// Design Name: 
// Module Name: Q5_wrapper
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

module Q5_wrapper#(
    parameter                           AW                         = 13'd13,//BUF索引号位宽
    parameter                           PRI                        = 6'd0,
    parameter                           Q5_NUM                     = 1024,
    parameter                           BUF_NUM                    = 1024,
    parameter                           BASE_ADDR_L                = 17'h0_0000,
    parameter                           BASE_ADDR_H                = 17'h0_0000
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    input              [9:0]            i_timeout                  ,//寄存器接口配置
    //帧头信息fifo                      
    output             dma_rx_dsc_head  o5_head_info               ,
    output logic       [DMA_AW-1:0]     o5_dma_phy_addr            ,
    output logic                        o5_head_info_empty         ,
    input                               i5_head_info_ren           ,
    //接收buf索引号
    input              [AW-1: 0]        i_rbuf_num                 ,
    input                               i_rbuf_num_valid           ,
    //间接寄存器地址配置
    output ext_reg                      o_ext_reg                  ,
    input  ext_reg                      i_ext_reg                  ,
    input              [5:0]            i_buf_size                 ,
    output logic                        o_buf_full                 ,
    //FDMA接口
    output                              o_last_frame               ,
    output             [DMA_AW-1:0]     o_fdma_waddr               ,
    output                              o_fdma_wreq                ,
    output             [  31: 0]        o_fdma_wsize               ,//单位字节
    input                               i_fdma_wbusy               ,
    output logic       [DMA_DW-1:0]     o_fdma_wdata               ,
    input                               i_fdma_wvalid              ,
    output logic                        o_fdma_wready              ,
    //数据接口
    input              [DMA_DW-1:0]     s_axis_tdata               ,
    input              [DMA_DW/8-1:0]   s_axis_tkeep               ,
    input                               s_axis_tvalid              ,
    output                              s_axis_tready              ,
    input                               s_axis_tlast               ,
    input              [DMA_RHEAD_W-1:0]s_axis_tuser                
);

    logic [AW-1:0]          buf_id;
    logic [DMA_AW-1:0]      dma_addr;

    //fifo读数据接口
    logic                               dfifo_ren                  ;
    logic             [DMA_DW-1:0]      dfifo_rdata                ;
    logic                               eof                        ;//last信号

    logic                               sfifo_ren                  ;
    logic             [DMA_RHEAD_W-1:0] sfifo_rdata                ;
    logic                               sfifo_empty                ;

//---------------------------------------------------------------------------------------
// dma 地址
//---------------------------------------------------------------------------------------
dma_addr_cfg # (
    .AW                                 (AW                        ),
    .BUF_NUM                            (BUF_NUM                   ),
    .BASE_ADDR_L                        (BASE_ADDR_L               ),
    .BASE_ADDR_H                        (BASE_ADDR_H               ) 
) addr_r_w (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_buf_id                           (buf_id                    ),
    .o_dma_addr                         (dma_addr                  ),
    .i_ext_reg                          (i_ext_reg                 ),
    .o_ext_reg                          (o_ext_reg                 ) 
);

//---------------------------------------------------------------------------------------
// 缓存管理
//---------------------------------------------------------------------------------------
Q5_rxdata_cache # (
    .UW                                 (DMA_RHEAD_W               ),
    .PRI                                (6'd5                      ),
    .DFIFO_DW                           (128                       ),
    .DFIFO_DP                           (2048                      ),
    .DFIFO_PFULL                        (1920                      ),
    .SFIFO_DW                           (DMA_RHEAD_W               ),
    .SFIFO_DP                           (64                        )
  )
Q5_rxdata_cache_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .s_axis_tdata                       (s_axis_tdata              ),
    .s_axis_tkeep                       (s_axis_tkeep              ),
    .s_axis_tvalid                      (s_axis_tvalid             ),
    .s_axis_tready                      (s_axis_tready             ),
    .s_axis_tlast                       (s_axis_tlast              ),
    .s_axis_tuser                       (s_axis_tuser              ),
    
    .i_dfifo_ren                        (dfifo_ren                 ),
    .o_dfifo_rdata                      (dfifo_rdata               ),
    .o_eof                              (eof                       ),
    .i_sfifo_ren                        (sfifo_ren                 ),
    .o_sfifo_rdata                      (sfifo_rdata               ),
    .o_sfifo_empty                      (sfifo_empty               ) 
  );
//---------------------------------------------------------------------------------------
// 接收组包维护                                                                                    
//---------------------------------------------------------------------------------------
  Q5_packet # (
    .BUF_ID_AW                          (AW                        ),//buf id 位宽
    .RAM_DP                             (Q5_NUM                    ),//ram表信息 缓存结构体信息
    .DFIFO_DW                           (128                       ),//前级数据fifo宽度
    .SFIFO_DW                           (DMA_RHEAD_W               ) //前级状态fifo宽度
) Q5_packet_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_timeout                          (i_timeout                 ),
    .o_buf_full                         (o_buf_full                ),
    .o5_head_info                       (o5_head_info              ),
    .o5_dma_phy_addr                    (o5_dma_phy_addr           ),
    .o5_head_info_empty                 (o5_head_info_empty        ),
    .i5_head_info_ren                   (i5_head_info_ren          ),
    .o_buf_id                           (buf_id                    ),
    .i_dma_addr                         (dma_addr                  ),
    .i_rbuf_num                         (i_rbuf_num                ),
    .i_rbuf_num_valid                   (i_rbuf_num_valid          ),
    .i_buf_size                         (i_buf_size                ),

    .o_last_frame                       (o_last_frame              ),
    .o_fdma_waddr                       (o_fdma_waddr              ),
    .o_fdma_wreq                        (o_fdma_wreq               ),
    .o_fdma_wsize                       (o_fdma_wsize              ),
    .i_fdma_wbusy                       (i_fdma_wbusy              ),
    .o_fdma_wdata                       (o_fdma_wdata              ),
    .i_fdma_wvalid                      (i_fdma_wvalid             ),
    .o_fdma_wready                      (o_fdma_wready             ),

    .o_dfifo_ren                        (dfifo_ren                 ),
    .i_dfifo_rdata                      (dfifo_rdata               ),
    .i_eof                              (eof                       ),
    .o_sfifo_ren                        (sfifo_ren                 ),
    .i_sfifo_rdata                      (sfifo_rdata               ),
    .i_sfifo_empty                      (sfifo_empty               ) 
  );

endmodule
