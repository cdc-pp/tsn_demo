`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/20 14:08:36
// Design Name: 
// Module Name: cfg_buf_index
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

module cfg_buf_index#(
    parameter                           AW                         = 13'd13 ,
    parameter                           ILA_EN                     = 0
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,

    input       [31:0]                  i_tbuf_inf                 ,
    input                               i_tbuf_inf_valid           ,

    input                               i_tbuf_fifo_rden           ,
    output logic                        o_tbuf_empty               ,
    output logic [AW-1:0]               o_tbuf_index               ,
    output logic [10:0]                 o_tbuf_rlen                 //单位128字节
);

logic [31:0] fifo_rdata;

assign o_tbuf_rlen  = fifo_rdata[10:0];
assign o_tbuf_index = fifo_rdata[AW+11:11];
//---------------------------------------------------------------------------------------
// 写buf 索引号                                                                                    
//---------------------------------------------------------------------------------------
logic fifo_full;
xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (32                        ),//32 ,
    .R_WIDTH                            (32                        ),//32 ,
    .DEPTH                              (TX_BUF_NUM                ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("block"                   ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (TX_BUF_NUM/4*3            ),//DEPTH/4*3,
    .PROG_EMPTY                         (TX_BUF_NUM/4              ) //DEPTH/4,
)u_xpm_fifo_gen(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (i_tbuf_inf_valid          ),
    .i_din                              (i_tbuf_inf                ),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (i_tbuf_fifo_rden          ),
    .o_dout                             (fifo_rdata                ),
    .o_full                             (fifo_full                 ),
    .o_empty                            (o_tbuf_empty              ),
    .o_prog_full                        (                          ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);

`ifndef SIM_MOD
generate
    if(ILA_EN == 1)begin
        ila_256b u_ila_dma_buf_index
        (
            .clk            (i_sys_clk), // input wire clk 
            .probe0         ({i_tbuf_inf_valid      ,
                              i_tbuf_inf            ,
                              i_tbuf_fifo_rden      ,
                              o_tbuf_empty          ,
                              fifo_rdata            ,
                              fifo_full
                            }) // input wire [255:0] probe0
        );        
    end
endgenerate
`endif

endmodule
