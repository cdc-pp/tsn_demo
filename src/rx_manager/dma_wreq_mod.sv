`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/29 11:18:48
// Design Name: 
// Module Name: dma_wreq_mod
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
module dma_wreq_mod#(
    parameter                           AW                         = 13    ,
    parameter                           DEBUG                      = 0
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    //接收buf索引号
    input              [AW-1: 0]        i_rbuf_num                 ,
    input                               i_rbuf_num_valid           ,
    //DMA地址
    output logic       [AW-1: 0]        o_buf_id                   ,
    input              [DMA_AW-1:0]     i_dma_addr                 ,       
    output logic                        o_buf_full                 ,   
    //FDMA写申请
    output logic                        o_last_frame               ,//buf最后一帧标致
    output logic       [DMA_AW-1:0]     o_fdma_waddr               ,
    output logic                        o_fdma_wreq                ,
    output logic       [  31: 0]        o_fdma_wsize               ,//单位字节
    input                               i_fdma_wbusy               ,
    output logic       [DMA_DW-1:0]     o_fdma_wdata               ,
    input                               i_fdma_wvalid              ,
    output logic                        o_fdma_wready              ,
    //fifo读数据接口
    output logic                        o_dfifo_ren                ,
    input              dma_rx_dsc_head  i_dfifo_rdata              ,
    input                               i_dfifo_empty              ,

    output logic                        o_sfifo_ren                ,
    input              [DMA_RHEAD_W-1:0]i_sfifo_rdata              ,
    input                               i_sfifo_empty              
);

localparam                          TIME_OUT                   = 32'd62500000;


typedef enum bit [2:0] { 
    S0_IDLE,
    S1_RADDR,
    S2_WREQ_WDATA,
    S3_HEAD_REQ,
    S4_HEAD_WDATA,
    S5_DONE
} rd_state;

rd_state st ;
dma_rxhead rx_head;
// dma_rxhead sfifo_data;

logic               fifo_wen;
logic [AW-1:0]      fifo_wdata;
logic               fifo_ren;
logic [DMA_AW-1:0]  lock_dma_saddr;

logic               buf_full;
logic               buf_empty;

logic               dly_fdma_busy;
dma_rx_dsc_head     dma_dsc_head;//描述符头

assign rx_head = i_sfifo_rdata;

assign o_sfifo_ren = fifo_ren;
assign o_dfifo_ren = i_fdma_wvalid && st == S2_WREQ_WDATA;
assign fifo_ren = st == S4_HEAD_WDATA && dly_fdma_busy && !i_fdma_wbusy;
//DMA帧头
assign o_fdma_wdata = o_dfifo_ren ? i_dfifo_rdata : dma_dsc_head;
assign dma_dsc_head = {
                        rx_head.sop,rx_head.eop,rx_head.frame_state,rx_head.dscp,4'd0,rx_head.buf_len,
                        rx_head.dip,rx_head.sip,
                        // (32-FLOW_AW){1'b0},rx_head.flow_id,
                        {(32-FLOW_AW){1'b0}},rx_head.flow_id,
                        32'd0
                        };
//---------------------------------------------------------------------------------------
// 写请求状态机                                                                                    
//---------------------------------------------------------------------------------------
initial begin
    o_fdma_waddr = 0;
    o_fdma_wsize = 0;
end
always@(posedge i_sys_clk) begin
    dly_fdma_busy                       <= i_fdma_wbusy;
end 
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        st                              <= S0_IDLE;
        o_fdma_wreq                     <= 'd0;
        o_fdma_wready                   <= 'd0;
    end else begin
        case (st)
            S0_IDLE:begin
                st                      <= i_sfifo_empty==0 && !buf_empty && i_fdma_wbusy==0 ? S1_RADDR : S0_IDLE;
                o_fdma_wreq             <= 'd0;
                o_fdma_wready           <= i_sfifo_empty==0 && !buf_empty  && i_fdma_wbusy==0 ? 'd1 : 'd0;
                o_last_frame            <= 'd0;
            end  
            S1_RADDR:begin 
                st                      <= S2_WREQ_WDATA;
                o_fdma_wreq             <= 'd1;
                o_fdma_waddr            <= i_dma_addr + 'd16;
                o_fdma_wsize            <= {rx_head.fdma_wsize,4'd0};//转换成字节
                lock_dma_saddr          <= i_dma_addr;
                o_last_frame            <= 'd1;
            end 
            S2_WREQ_WDATA: begin 
                st                      <= dly_fdma_busy && !i_fdma_wbusy ? S3_HEAD_REQ : S2_WREQ_WDATA; 
                o_fdma_wreq             <= i_fdma_wbusy && o_fdma_wreq ? 'd0 : o_fdma_wreq;
            end 
            S3_HEAD_REQ:begin//申请DMA头
                st                      <= S4_HEAD_WDATA;
                o_fdma_wreq             <= 'd1;
                o_fdma_waddr            <= lock_dma_saddr;
                o_fdma_wsize            <= 'd16;//转换成字节
            end
            S4_HEAD_WDATA: begin
                st                      <= dly_fdma_busy && !i_fdma_wbusy ? S5_DONE : S4_HEAD_WDATA;
                o_fdma_wreq             <= i_fdma_wbusy && o_fdma_wreq ? 'd0 : o_fdma_wreq;
            end
            S5_DONE: begin
                st                      <= S0_IDLE;
                o_fdma_wready           <= 'd0;
                o_last_frame            <= 'd0;
            end     
            default: begin 
                st                      <= S0_IDLE;
            end 
        endcase
    end
end

`ifndef SIM_MOD 
generate
    if(DEBUG == 1)begin
        ila_256b u_rx_dma_req
        (
            .clk            (i_sys_clk), // input wire clk 
            .probe0         ({st            , 
                              o_fdma_wreq   ,
                              o_fdma_waddr  ,
                              o_fdma_wready ,
                              o_last_frame  
                            }) // input wire [255:0] probe0
        );
    end
endgenerate    
`endif

//---------------------------------------------------------------------------------------
// 缓存索引号                                                                                    
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        fifo_wen                        <= 'd0 ;
        fifo_wdata                      <= 'd0 ;
    end else begin
        fifo_wen                        <= i_rbuf_num_valid ? 'd1 : 'd0 ;
        fifo_wdata                      <= i_rbuf_num ;
    end
end
`ifndef SIM_MOD
xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (AW                        ),//32 ,
    .R_WIDTH                            (AW                        ),//32 ,
    .DEPTH                              (RX_BUF_NUM                ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("block"                   ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (10                        ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_dma_head_info(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (fifo_wen                  ),
    .i_din                              (fifo_wdata                ),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (fifo_ren                  ),
    .o_dout                             (o_buf_id                  ),
    .o_full                             (buf_full                  ),
    .o_empty                            (buf_empty                 ),
    .o_prog_full                        (                          ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);

`else //仿真调试用

xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (AW                        ),//32 ,
    .R_WIDTH                            (AW                        ),//32 ,
    .DEPTH                              (RX_BUF_NUM                ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("block"                   ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (10                        ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_dma_head_info(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (fifo_wen                  ),
    .i_din                              (fifo_wdata                ),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (fifo_ren                  ),
    .o_dout                             (o_buf_id                  ),
    .o_full                             (buf_full                  ),
    .o_empty                            (                          ),
    .o_prog_full                        (                          ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);
assign buf_empty = 0;
`endif 
//---------------------------------------------------------------------------------------
// 超时判断                                                                                    
//---------------------------------------------------------------------------------------
logic [31:0]                time_cnt=0;
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin
        time_cnt                        <= 'd0;
        o_buf_full                      <= 'd0;
    end else if (buf_full) begin
        time_cnt                        <= time_cnt == TIME_OUT ? time_cnt : time_cnt + 'd1;
        o_buf_full                      <= time_cnt == TIME_OUT ? 'd1 : 'd0;
    end else begin
        time_cnt                        <= 'd0;
        o_buf_full                      <= 'd0;
    end
end 


endmodule
