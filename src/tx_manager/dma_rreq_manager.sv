`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/20 15:30:57
// Design Name: 
// Module Name: dma_rreq_manager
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

module dma_rreq_manager#(
    parameter                           AW                         = 13    
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    input        [4:0]                  i_tready                   ,//优先级反压队列
    input                               i_txdone                   ,//发送端buffer完成脉冲
    input        [2:0]                  i_tx_ch                    ,//完成脉冲对应通道
    output       [2:0]                  o_ch                       ,
    output                              o5_last_req                ,
    output                              o5_first_req               ,
    //Q0 优先级队列
    output                              o0_tbuf_fifo_rden          ,
    input                               i0_tbuf_empty              ,
    input        [AW-1:0]               i0_tbuf_index              ,
    input        [10:0]                 i0_tbuf_rlen               ,//单位128字节
    output       [AW-1: 0]              o0_dma_raddr               ,
    input        [DMA_AW-1:0]           i0_dma_addr                ,
    //Q3 优先级队列
    output                              o3_tbuf_fifo_rden          ,
    input                               i3_tbuf_empty              ,
    input        [AW-1:0]               i3_tbuf_index              ,
    input        [10:0]                 i3_tbuf_rlen               ,//单位128字节
    output       [AW-1: 0]              o3_dma_raddr               ,
    input        [DMA_AW-1:0]           i3_dma_addr                ,
    //Q5 优先级队列
    output                              o5_tbuf_fifo_rden          ,
    input                               i5_tbuf_empty              ,
    input        [AW-1:0]               i5_tbuf_index              ,
    input        [10:0]                 i5_tbuf_rlen               ,//单位128字节
    output       [AW-1: 0]              o5_dma_raddr               ,
    input        [DMA_AW-1:0]           i5_dma_addr                ,
    //Q6 优先级队列
    output                              o6_tbuf_fifo_rden          ,
    input                               i6_tbuf_empty              ,
    input        [AW-1:0]               i6_tbuf_index              ,
    input        [10:0]                 i6_tbuf_rlen               ,//单位128字节
    output       [AW-1: 0]              o6_dma_raddr               ,
    input        [DMA_AW-1:0]           i6_dma_addr                ,
    //Q7 优先级队列
    output                              o7_tbuf_fifo_rden          ,
    input                               i7_tbuf_empty              ,
    input        [AW-1:0]               i7_tbuf_index              ,
    input        [10:0]                 i7_tbuf_rlen               ,//单位128字节
    output       [AW-1: 0]              o7_dma_raddr               ,
    input        [DMA_AW-1:0]           i7_dma_addr                ,
    //dma to fpga
    output logic [DMA_AW-1: 0]          o_fdma_raddr               ,
    output logic                        o_fdma_rreq                ,
    output logic [  31: 0]              o_fdma_rsize               ,//单位字节
    input                               i_fdma_rbusy               ,
    input        [DMA_DW-1: 0]          i_fdma_rdata               ,
    input                               i_fdma_rvalid              ,
    output logic                        o_fdma_rready              
);
logic fdma_rbusy=0;
logic dma_ack;

always@(posedge i_sys_clk) begin
    fdma_rbusy <= i_fdma_rbusy;
end
assign dma_ack = !fdma_rbusy && i_fdma_rbusy;
assign o_fdma_rready = 'd1;
//---------------------------------------------------------------------------------------
// 仲裁管理：轮询 + 反压                                                                                    
//---------------------------------------------------------------------------------------
dma_rreq_arbit # (
    .AW                                 (AW                        ),
    .TYPE_4K_TURN                       (1                         )
) dma_rreq_arbit_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_tready                           (i_tready                  ),
    .i_txdone                           (i_txdone                  ),
    .i_tx_ch                            (i_tx_ch                   ),
    .o0_tbuf_fifo_rden                  (o0_tbuf_fifo_rden         ),
    .i0_tbuf_empty                      (i0_tbuf_empty             ),
    .i0_tbuf_index                      (i0_tbuf_index             ),
    .i0_tbuf_rlen                       (i0_tbuf_rlen              ),
    .o0_dma_raddr                       (o0_dma_raddr              ),
    .i0_dma_addr                        (i0_dma_addr               ),
    .o3_tbuf_fifo_rden                  (o3_tbuf_fifo_rden         ),
    .i3_tbuf_empty                      (i3_tbuf_empty             ),
    .i3_tbuf_index                      (i3_tbuf_index             ),
    .i3_tbuf_rlen                       (i3_tbuf_rlen              ),
    .o3_dma_raddr                       (o3_dma_raddr              ),
    .i3_dma_addr                        (i3_dma_addr               ),
    .o5_tbuf_fifo_rden                  (o5_tbuf_fifo_rden         ),
    .i5_tbuf_empty                      (i5_tbuf_empty             ),
    .i5_tbuf_index                      (i5_tbuf_index             ),
    .i5_tbuf_rlen                       (i5_tbuf_rlen              ),
    .o5_dma_raddr                       (o5_dma_raddr              ),
    .i5_dma_addr                        (i5_dma_addr               ),
    .o6_tbuf_fifo_rden                  (o6_tbuf_fifo_rden         ),
    .i6_tbuf_empty                      (i6_tbuf_empty             ),
    .i6_tbuf_index                      (i6_tbuf_index             ),
    .i6_tbuf_rlen                       (i6_tbuf_rlen              ),
    .o6_dma_raddr                       (o6_dma_raddr              ),
    .i6_dma_addr                        (i6_dma_addr               ),
    .o7_tbuf_fifo_rden                  (o7_tbuf_fifo_rden         ),
    .i7_tbuf_empty                      (i7_tbuf_empty             ),
    .i7_tbuf_index                      (i7_tbuf_index             ),
    .i7_tbuf_rlen                       (i7_tbuf_rlen              ),
    .o7_dma_raddr                       (o7_dma_raddr              ),
    .i7_dma_addr                        (i7_dma_addr               ),
    //DMA申请
    .o_ch                               (o_ch                      ),
    .o_last_req                         (o5_last_req               ),
    .o_first_req                        (o5_first_req              ),
    .o_dma_req                          (o_fdma_rreq               ),
    .o_dma_rlen                         (o_fdma_rsize              ),
    .o_dma_raddr                        (o_fdma_raddr              ),
    .i_dma_rbusy                        (i_fdma_rbusy              ),
    .i_dma_rack                         (dma_ack                   ) 
  );

endmodule
