`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/20 14:07:17
// Design Name: 
// Module Name: cfg_buf_manager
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

module cfg_buf_manager#(
    parameter                           AW                         = 13    
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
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
    //Q0 优先级队列
    input                               i0_tbuf_fifo_rden          ,
    output logic                        o0_tbuf_empty              ,
    output logic [AW-1:0]               o0_tbuf_index              ,
    output logic [10:0]                 o0_tbuf_rlen               ,//单位128字节
    input        [AW-1: 0]              i0_dma_raddr               ,
    output logic [DMA_AW-1:0]           o0_dma_addr                ,
    //Q3 优先级队列
    input                               i3_tbuf_fifo_rden          ,
    output logic                        o3_tbuf_empty              ,
    output logic [AW-1:0]               o3_tbuf_index              ,
    output logic [10:0]                 o3_tbuf_rlen               ,//单位128字节
    input        [AW-1: 0]              i3_dma_raddr               ,
    output logic [DMA_AW-1:0]           o3_dma_addr                ,
    //Q5 优先级队列
    input                               i5_tbuf_fifo_rden          ,
    output logic                        o5_tbuf_empty              ,
    output logic [AW-1:0]               o5_tbuf_index              ,
    output logic [10:0]                 o5_tbuf_rlen               ,//单位128字节
    input        [AW-1: 0]              i5_dma_raddr               ,
    output logic [DMA_AW-1:0]           o5_dma_addr                ,
    //Q6 优先级队列
    input                               i6_tbuf_fifo_rden          ,
    output logic                        o6_tbuf_empty              ,
    output logic [AW-1:0]               o6_tbuf_index              ,
    output logic [10:0]                 o6_tbuf_rlen               ,//单位128字节
    input        [AW-1: 0]              i6_dma_raddr               ,
    output logic [DMA_AW-1:0]           o6_dma_addr                ,
    //Q7 优先级队列
    input                               i7_tbuf_fifo_rden          ,
    output logic                        o7_tbuf_empty              ,
    output logic [AW-1:0]               o7_tbuf_index              ,
    output logic [10:0]                 o7_tbuf_rlen               ,//单位128字节
    input        [AW-1: 0]              i7_dma_raddr               ,
    output logic [DMA_AW-1:0]           o7_dma_addr                

    );

ext_reg o0_ext_reg;
ext_reg o3_ext_reg;
ext_reg o5_ext_reg;
ext_reg o6_ext_reg;
ext_reg o7_ext_reg;

//---------------------------------------------------------------------------------------
// 间接寄存器选择                                                                                    
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if(o0_ext_reg.exte_rdata_valid) begin 
        o_ext_reg.exte_rdata            <= o0_ext_reg.exte_rdata;
        o_ext_reg.exte_lock_raddr       <= o0_ext_reg.exte_lock_raddr;            
        o_ext_reg.exte_rdata_valid      <= o0_ext_reg.exte_rdata_valid;            
    end else if(o3_ext_reg.exte_rdata_valid) begin
        o_ext_reg.exte_rdata            <= o3_ext_reg.exte_rdata;
        o_ext_reg.exte_lock_raddr       <= o3_ext_reg.exte_lock_raddr;            
        o_ext_reg.exte_rdata_valid      <= o3_ext_reg.exte_rdata_valid;   
    end else if(o5_ext_reg.exte_rdata_valid) begin
        o_ext_reg.exte_rdata            <= o5_ext_reg.exte_rdata;
        o_ext_reg.exte_lock_raddr       <= o5_ext_reg.exte_lock_raddr;            
        o_ext_reg.exte_rdata_valid      <= o5_ext_reg.exte_rdata_valid;   
    end else if(o6_ext_reg.exte_rdata_valid) begin
        o_ext_reg.exte_rdata            <= o6_ext_reg.exte_rdata;
        o_ext_reg.exte_lock_raddr       <= o6_ext_reg.exte_lock_raddr;            
        o_ext_reg.exte_rdata_valid      <= o6_ext_reg.exte_rdata_valid;   
    end else if(o7_ext_reg.exte_rdata_valid) begin
        o_ext_reg.exte_rdata            <= o7_ext_reg.exte_rdata;
        o_ext_reg.exte_lock_raddr       <= o7_ext_reg.exte_lock_raddr;            
        o_ext_reg.exte_rdata_valid      <= o7_ext_reg.exte_rdata_valid;   
    end else begin 
        o_ext_reg.exte_rdata_valid      <= 'd0;  
    end 
end
//---------------------------------------------------------------------------------------
// Q0 配置BUF 索引号 / DMA 地址
//---------------------------------------------------------------------------------------
cfg_buf_index # (
    .AW                                 (AW                        ),
    .ILA_EN                             (1                         )
) Q0_txbuf (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_tbuf_inf                         (i0_tbuf_inf               ),
    .i_tbuf_inf_valid                   (i0_tbuf_inf_valid         ),
    //fifo read
    .i_tbuf_fifo_rden                   (i0_tbuf_fifo_rden         ),
    .o_tbuf_empty                       (o0_tbuf_empty             ),
    .o_tbuf_index                       (o0_tbuf_index             ),
    .o_tbuf_rlen                        (o0_tbuf_rlen              ) 
);

dma_addr_cfg # (
    .AW                                 (AW                        ),
    .BUF_NUM                            (TX_BUF_NUM                ),
    .BASE_ADDR_L                        (TXBUF_BASE_L0             ),
    .BASE_ADDR_H                        (TXBUF_BASE_H0             ),
    .ILA_EN                             (1                         )
) Q0_txdma_addr (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_buf_id                           (i0_dma_raddr              ),
    .o_dma_addr                         (o0_dma_addr               ),
    .i_ext_reg                          (i_ext_reg                 ),
    .o_ext_reg                          (o0_ext_reg                ) 
);
//---------------------------------------------------------------------------------------
// Q3 配置BUF 索引号 / DMA 地址
//---------------------------------------------------------------------------------------
cfg_buf_index # (
    .AW                                 (AW                        ) 
) Q3_txbuf (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_tbuf_inf                         (i3_tbuf_inf               ),
    .i_tbuf_inf_valid                   (i3_tbuf_inf_valid         ),
    .i_tbuf_fifo_rden                   (i3_tbuf_fifo_rden         ),
    .o_tbuf_empty                       (o3_tbuf_empty             ),
    .o_tbuf_index                       (o3_tbuf_index             ),
    .o_tbuf_rlen                        (o3_tbuf_rlen              ) 
);

dma_addr_cfg # (
    .AW                                 (AW                        ),
    .BUF_NUM                            (TX_BUF_NUM                ),
    .BASE_ADDR_L                        (TXBUF_BASE_L3             ),
    .BASE_ADDR_H                        (TXBUF_BASE_H3             ) 
) Q3_txdma_addr (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_buf_id                           (i3_dma_raddr              ),
    .o_dma_addr                         (o3_dma_addr               ),
    .i_ext_reg                          (i_ext_reg                 ),
    .o_ext_reg                          (o3_ext_reg                ) 
);

//---------------------------------------------------------------------------------------
// Q5 配置BUF 索引号 / DMA 地址
//---------------------------------------------------------------------------------------
cfg_buf_index # (
    .AW                                 (AW                        ) 
) Q5_txbuf (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_tbuf_inf                         (i5_tbuf_inf               ),
    .i_tbuf_inf_valid                   (i5_tbuf_inf_valid         ),
    .i_tbuf_fifo_rden                   (i5_tbuf_fifo_rden         ),
    .o_tbuf_empty                       (o5_tbuf_empty             ),
    .o_tbuf_index                       (o5_tbuf_index             ),
    .o_tbuf_rlen                        (o5_tbuf_rlen              ) 
);

dma_addr_cfg # (
    .AW                                 (AW                        ),
    .BUF_NUM                            (TX_BUF_NUM                ),
    .BASE_ADDR_L                        (TXBUF_BASE_L5             ),
    .BASE_ADDR_H                        (TXBUF_BASE_H5             ) 
) Q5_txdma_addr (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_buf_id                           (i5_dma_raddr              ),
    .o_dma_addr                         (o5_dma_addr               ),
    .i_ext_reg                          (i_ext_reg                 ),
    .o_ext_reg                          (o5_ext_reg                ) 
);
//---------------------------------------------------------------------------------------
// Q6 配置BUF 索引号 / DMA 地址
//---------------------------------------------------------------------------------------
cfg_buf_index # (
    .AW                                 (AW                        ) 
) Q6_txbuf (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_tbuf_inf                         (i6_tbuf_inf               ),
    .i_tbuf_inf_valid                   (i6_tbuf_inf_valid         ),
    .i_tbuf_fifo_rden                   (i6_tbuf_fifo_rden         ),
    .o_tbuf_empty                       (o6_tbuf_empty             ),
    .o_tbuf_index                       (o6_tbuf_index             ),
    .o_tbuf_rlen                        (o6_tbuf_rlen              ) 
);

dma_addr_cfg # (
    .AW                                 (AW                        ),
    .BUF_NUM                            (TX_BUF_NUM                ),
    .BASE_ADDR_L                        (TXBUF_BASE_L6             ),
    .BASE_ADDR_H                        (TXBUF_BASE_H6             ) 
) Q6_txdma_addr (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_buf_id                           (i6_dma_raddr              ),
    .o_dma_addr                         (o6_dma_addr               ),
    .i_ext_reg                          (i_ext_reg                 ),
    .o_ext_reg                          (o6_ext_reg                ) 
);
//---------------------------------------------------------------------------------------
// Q7 配置BUF 索引号 / DMA 地址
//---------------------------------------------------------------------------------------
cfg_buf_index # (
    .AW                                 (AW                        ) 
) Q7_txbuf (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_tbuf_inf                         (i7_tbuf_inf               ),
    .i_tbuf_inf_valid                   (i7_tbuf_inf_valid         ),
    .i_tbuf_fifo_rden                   (i7_tbuf_fifo_rden         ),
    .o_tbuf_empty                       (o7_tbuf_empty             ),
    .o_tbuf_index                       (o7_tbuf_index             ),
    .o_tbuf_rlen                        (o7_tbuf_rlen              ) 
);

dma_addr_cfg # (
    .AW                                 (AW                        ),
    .BUF_NUM                            (TX_BUF_NUM                ),
    .BASE_ADDR_L                        (TXBUF_BASE_L7             ),
    .BASE_ADDR_H                        (TXBUF_BASE_H7             ) 
) Q7_txdma_addr (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_buf_id                           (i7_dma_raddr              ),
    .o_dma_addr                         (o7_dma_addr               ),
    .i_ext_reg                          (i_ext_reg                 ),
    .o_ext_reg                          (o7_ext_reg                ) 
);



endmodule
