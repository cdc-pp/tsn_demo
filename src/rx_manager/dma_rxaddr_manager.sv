`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/28 19:27:18
// Design Name: 
// Module Name: dma_rxaddr_manager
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

module dma_rxaddr_manager#(
    parameter                           AW                         = 13'd13,//BUF索引号位宽
    parameter                           DEBUG                      = 0,
    parameter                           PRI                        = 6'd0,
    parameter                           BUF_NUM                    = 1024,
    parameter                           BASE_ADDR_L                = 17'h0_0000,
    parameter                           BASE_ADDR_H                = 17'h0_0000
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    //接收buf索引号
    input              [AW-1: 0]        i_rbuf_num                 ,
    input                               i_rbuf_num_valid           ,
    //间接寄存器地址配置
    output ext_reg                      o_ext_reg                  ,
    input  ext_reg                      i_ext_reg                  ,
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


    //fifo读数据接口
    logic                               dfifo_ren                ;
    logic       [DMA_DW-1:0]            dfifo_rdata              ;
    logic                               dfifo_empty              ;

    logic                               sfifo_ren                ;
    logic       [DMA_RHEAD_W-1:0]       sfifo_rdata              ;
    logic                               sfifo_empty              ;

    logic       [AW-1:0]                buf_id                   ;
    logic       [DMA_AW-1:0]            dma_addr                 ;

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
rx_data_cache#(
    .PRI                                (PRI                       ) 
)  rx_data_cache_inst (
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
    .o_dfifo_empty                      (dfifo_empty               ),
    .i_sfifo_ren                        (sfifo_ren                 ),
    .o_sfifo_rdata                      (sfifo_rdata               ),
    .o_sfifo_empty                      (sfifo_empty               ) 
);
//---------------------------------------------------------------------------------------
// dma申请管理                                                                                    
//---------------------------------------------------------------------------------------
dma_wreq_mod # (
    .AW                                 (AW                        ),
    .DEBUG                              (DEBUG                     )
  )
  dma_wreq_mod_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_rbuf_num                         (i_rbuf_num                ),
    .i_rbuf_num_valid                   (i_rbuf_num_valid          ),
    .o_buf_id                           (buf_id                    ),
    .i_dma_addr                         (dma_addr                  ),
    .o_buf_full                         (o_buf_full                ),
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
    .i_dfifo_empty                      (dfifo_empty               ),
    .o_sfifo_ren                        (sfifo_ren                 ),
    .i_sfifo_rdata                      (sfifo_rdata               ),
    .i_sfifo_empty                      (sfifo_empty               ) 
  );


endmodule
