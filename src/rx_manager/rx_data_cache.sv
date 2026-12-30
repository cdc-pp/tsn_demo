`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/28 20:50:36
// Design Name: 
// Module Name: rx_data_cache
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

module rx_data_cache#(
    parameter                           PRI                        = 6'd0  
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    //数据接口
    input              [DMA_DW-1:0]     s_axis_tdata               ,
    input              [DMA_DW/8-1:0]   s_axis_tkeep               ,
    input                               s_axis_tvalid              ,
    output logic                        s_axis_tready              ,
    input                               s_axis_tlast               ,
    input              [DMA_RHEAD_W-1:0]s_axis_tuser               ,

    //fifo读数据接口
    input                               i_dfifo_ren                ,
    output logic       [DMA_DW-1:0]     o_dfifo_rdata              ,
    output logic                        o_dfifo_empty              ,

    input                               i_sfifo_ren                ,
    output logic       [DMA_RHEAD_W-1:0]o_sfifo_rdata              ,
    output logic                        o_sfifo_empty              

);
    localparam                          DFIFO_DP                   = (PRI == 6'd6) ? 2048 : 1024;
    localparam                          SFIFO_DP                   = 128   ;
    localparam                          DFIFO_PFULL                = (PRI == 6'd6) ? 1920 : 896;//Q6用32KB缓存，其余16KB

    logic [7:0]                         rxcnt;
    logic                               dfifo_wen;
    dma_rxhead                          rx_head;
    logic                               fifo_pfull;
    logic                               sfifo_full;
assign rx_head = s_axis_tuser;

generate
    if (PRI == 'd0) begin
        assign s_axis_tready = !fifo_pfull && !sfifo_full && rx_head.frame_state[2]==1;
        assign dfifo_wen     = s_axis_tvalid && s_axis_tready;
        // assign s_axis_tready = !fifo_pfull &&  (rx_head.dscp == PRI || rx_head.dscp == 1 || rx_head.dscp == 2 || rx_head.dscp == 4 || rx_head.frame_state[2]==1);
    end else begin
        assign s_axis_tready = !fifo_pfull && !sfifo_full && rx_head.dscp == PRI && rx_head.frame_state[2]==0;
        assign dfifo_wen     = s_axis_tvalid && s_axis_tready;
    end
endgenerate


//---------------------------------------------------------------------------------------
// 缓存数据
//---------------------------------------------------------------------------------------
xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (DMA_DW                    ),//32 ,
    .R_WIDTH                            (DMA_DW                    ),//32 ,
    .DEPTH                              (DFIFO_DP                  ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("block"                   ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (DFIFO_PFULL               ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_dfifo_dma_rxdata(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (dfifo_wen                 ),
    .i_din                              (s_axis_tdata              ),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (i_dfifo_ren               ),
    .o_dout                             (o_dfifo_rdata             ),
    .o_full                             (                          ),
    .o_empty                            (o_dfifo_empty             ),
    .o_prog_full                        (fifo_pfull                ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);

always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        rxcnt                           <= 'd1;
    end else begin
        rxcnt                           <= dfifo_wen && s_axis_tlast ? 'd1 : (dfifo_wen ? rxcnt + 'd1 : rxcnt);
    end
end

xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (DMA_RHEAD_W               ),//32 ,
    .R_WIDTH                            (DMA_RHEAD_W               ),//32 ,
    .DEPTH                              (SFIFO_DP                  ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("distributed"             ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (10                        ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_sfifo_dma_rxhead(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (dfifo_wen && s_axis_tlast ),
    .i_din                              ({s_axis_tuser[DMA_RHEAD_W-1:8],rxcnt}),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (i_sfifo_ren               ),
    .o_dout                             (o_sfifo_rdata             ),
    .o_full                             (sfifo_full                ),
    .o_empty                            (o_sfifo_empty             ),
    .o_prog_full                        (                          ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          )
);



endmodule
