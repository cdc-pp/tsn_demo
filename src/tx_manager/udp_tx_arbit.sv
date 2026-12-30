`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/21 17:12:49
// Design Name: 
// Module Name: udp_tx_arbit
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
module udp_tx_arbit#(
    parameter                           CH_NUM                     = 5      ,//5个优先级
    parameter                           RAM_DEPTH                  = 2048   ,//dma cache 模块ram的深度
    parameter                           RAM_AW                     = 10      //ram 位宽
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    
    input [7:0]                         i_tready_cb                ,//CB优先级反压
    input                               i_txdone                   ,//buf读完成信号，一个脉冲
    //RAM ctrl
    input               [CH_NUM-1:0]    i_sfifo_empty              ,
    output logic        [CH_NUM-1:0]    o_sfifo_ren                ,
    input             [DMA_CACHE_BW-1:0]i_sfifo_rdata[CH_NUM]      ,
    input               [DMA_DW-1:0]    i_ram_rdata[CH_NUM]        ,
    output logic        [RAM_AW-1:0]    o_ram_raddr[CH_NUM]        ,
    //sel
    output logic        [2:0]           o_ch                       ,
    output logic                        o_sfifo_empty              ,
    input                               i_sfifo_ren                ,
    output logic      [DMA_CACHE_BW-1:0]o_sfifo_rdata              ,
    output logic        [DMA_DW-1:0]    o_ram_rdata                ,
    input               [RAM_AW-1:0]    i_ram_raddr                 
);

typedef enum bit[1:0] { 
    S0_IDLE,
    S1_POLL,
    S2_WAIT
} sel_st;

dma_cache_info              info;

sel_st st;
logic [2:0] cb_ch;
logic [CH_NUM-1:0] tready_cb;

assign tready_cb = {i_tready_cb[7],i_tready_cb[6],i_tready_cb[5],i_tready_cb[3],i_tready_cb[0]};

assign info = i_sfifo_rdata[2];
//---------------------------------------------------------------------------------------
// 仲裁选择
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        st                              <= S0_IDLE;
        cb_ch                           <= CH_NUM - 1;
    end else begin
        case (st)
            S0_IDLE: begin 
                st                      <= tready_cb[cb_ch] && !i_sfifo_empty[cb_ch] ? S2_WAIT : S1_POLL;
            end 
            S1_POLL: begin 
                st                      <= S0_IDLE;
                cb_ch                   <= cb_ch==0 ? CH_NUM-1 : cb_ch - 1;
            end 
            S2_WAIT:begin 
                // if (cb_ch == 2) begin
                //     st                  <= i_txdone && info.eop ? S0_IDLE : S2_WAIT;
                // end else begin
                //     st                  <= i_txdone ? S0_IDLE : S2_WAIT;
                // end
                st                      <= i_txdone ? S0_IDLE : S2_WAIT;
                cb_ch                   <= i_txdone && cb_ch==0 ? CH_NUM-1 : (i_txdone ? cb_ch - 1 : cb_ch);
            end
            // S3_DONE:begin
            //     st                      <= S0_IDLE; 
            //     cb_ch                   <= cb_ch==0 ? CH_NUM-1 : cb_ch - 1;
            // end 
            default: st                 <= S0_IDLE;
        endcase
    end
end

assign o_ch = cb_ch;
assign o_sfifo_empty = st == S2_WAIT ? i_sfifo_empty[cb_ch] : 'd1;
assign o_sfifo_rdata = st == S2_WAIT ? i_sfifo_rdata[cb_ch] : 'd0;
assign o_ram_rdata   = st == S2_WAIT ? i_ram_rdata[cb_ch] : 'd0;

generate
    for (genvar i = 0; i < CH_NUM; i++) begin
        assign o_sfifo_ren[i] = st == S2_WAIT && cb_ch == i ? i_sfifo_ren : 'd0;
        assign o_ram_raddr[i] = st == S2_WAIT && cb_ch == i ? i_ram_raddr : 'd0;
    end
endgenerate

endmodule
