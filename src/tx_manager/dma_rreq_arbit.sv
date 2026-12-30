`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/20 15:47:30
// Design Name: 
// Module Name: dma_rreq_arbit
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

module dma_rreq_arbit#(
    parameter                           AW                         = 13,
    parameter                           TYPE_4K_TURN               = 1     //1 - 流按照32K获取结束之后，在读下一个buf  0 - 流按照4K 轮训5个优先级buf

)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    input              [   4: 0]        i_tready                   ,//优先级反压队列
    input                               i_txdone                   ,//发送端buffer完成脉冲
    input              [   2: 0]        i_tx_ch                    ,//完成脉冲对应通道
    //Q0 优先级队列
    output                              o0_tbuf_fifo_rden          ,
    input                               i0_tbuf_empty              ,
    input        [AW-1:0]               i0_tbuf_index              ,
    input        [10:0]                 i0_tbuf_rlen               ,//单位128字节
    output logic [AW-1: 0]              o0_dma_raddr               ,
    input        [DMA_AW-1:0]           i0_dma_addr                ,
    //Q3 优先级队列
    output                              o3_tbuf_fifo_rden          ,
    input                               i3_tbuf_empty              ,
    input        [AW-1:0]               i3_tbuf_index              ,
    input        [10:0]                 i3_tbuf_rlen               ,//单位128字节
    output logic [AW-1: 0]              o3_dma_raddr               ,
    input        [DMA_AW-1:0]           i3_dma_addr                ,
    //Q5 优先级队列
    output                              o5_tbuf_fifo_rden          ,
    input                               i5_tbuf_empty              ,
    input        [AW-1:0]               i5_tbuf_index              ,
    input        [10:0]                 i5_tbuf_rlen               ,//单位128字节
    output logic [AW-1: 0]              o5_dma_raddr               ,
    input        [DMA_AW-1:0]           i5_dma_addr                ,
    //Q6 优先级队列
    output                              o6_tbuf_fifo_rden          ,
    input                               i6_tbuf_empty              ,
    input        [AW-1:0]               i6_tbuf_index              ,
    input        [10:0]                 i6_tbuf_rlen               ,//单位128字节
    output logic [AW-1: 0]              o6_dma_raddr               ,
    input        [DMA_AW-1:0]           i6_dma_addr                ,
    //Q7 优先级队列
    output                              o7_tbuf_fifo_rden          ,
    input                               i7_tbuf_empty              ,
    input        [AW-1:0]               i7_tbuf_index              ,
    input        [10:0]                 i7_tbuf_rlen               ,//单位128字节
    output logic [AW-1: 0]              o7_dma_raddr               ,
    input        [DMA_AW-1:0]           i7_dma_addr                ,
    //DMA 读申请
    output logic [2:0]                  o_ch                       ,
    output logic                        o_last_req                 ,//Q5最后一个请求4K
    output logic                        o_first_req                ,//Q5第一个请求4K
    output logic                        o_dma_req                  ,
    output logic [31:0]                 o_dma_rlen                 ,
    output logic [DMA_AW-1:0]           o_dma_raddr                ,
    input                               i_dma_rbusy                ,
    input                               i_dma_rack                  
);

////////////////////////////////////////////////////////////////////////////////////////////
typedef enum bit [2:0] { 
    S0_IDLE,
    S1_POLL,
    S2_RADDR,
    S3_REQ,
    S4_Q5_RADDR,
    S5_Q5_REQ,
    S6_Q5_WAIT,
    S7_DONE
} arbit_st;

arbit_st            st;
logic [4:0]         fifo_empty;
logic [2:0]         ch=4;
logic [15:0]        total_4k_num; //总共读取4K个数
logic [15:0]        txcnt_4k=0;//发送了多少个4K
logic [15:0]        remain_4k_num=0;//剩余4k个数
logic [31:0]        remain_len_byte;//单位字节
logic [31:0]        total_len_byte;//单位字节

logic [DMA_AW-1:0]  lock_q5_addr;//锁住q5 buf的首地址
logic [1:0]         buf_cnt [0:4];//通道在途(已启动DMA未txdone)buffer计数，双buffer上限2

initial begin 
    o_dma_req   = 0;
    o_dma_rlen  = 0;
    o_dma_raddr = 0;
end 

assign fifo_empty = {i7_tbuf_empty,i6_tbuf_empty,i5_tbuf_empty,i3_tbuf_empty,i0_tbuf_empty};
assign total_4k_num = i5_tbuf_rlen[10:5] + |i5_tbuf_rlen[4:0];
// 双buffer：同通道最多2个在途buffer；收到txdone释放一个缓冲后再允许下一buffer
wire ch_accept = i_tready[ch] && (i_dma_rbusy==0) && !fifo_empty[ch] &&
                 (buf_cnt[ch] < 2'd2) && !(i_txdone && i_tx_ch == ch);

always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        st                              <= S0_IDLE;
        ch                              <= 4;
        o_ch                            <= 'd0;
        o_dma_req                       <= 'd0;
        remain_4k_num                   <= 'd0;
        o_first_req                     <= 'd0;
        o_last_req                      <= 'd0;
        o_dma_rlen                      <= 'd0;
        o_dma_raddr                     <= 'd0;
        txcnt_4k                        <= 'd0;
        for (integer i = 0; i < 5; i = i + 1)
            buf_cnt[i]                  <= 2'd0;
    end else begin
        if (i_txdone && i_tx_ch < 3'd5 && buf_cnt[i_tx_ch] != 2'd0)
            buf_cnt[i_tx_ch]            <= buf_cnt[i_tx_ch] - 2'd1;
        case (st)
            S0_IDLE: begin
                if (ch == 'd2 && ch_accept) begin
                    st                  <= S4_Q5_RADDR;
                    total_len_byte      <= {14'd0,i5_tbuf_rlen,7'b0};
                    remain_len_byte     <= {14'd0,i5_tbuf_rlen,7'b0};
                    buf_cnt[ch]         <= buf_cnt[ch] + 2'd1;
                end else begin
                    st                  <= ch_accept ? S2_RADDR : S1_POLL;
                    if (ch_accept)
                        buf_cnt[ch]     <= buf_cnt[ch] + 2'd1;
                end
                o_ch                    <= ch_accept ? ch : o_ch;
                o_dma_req               <= 'd0;
                remain_4k_num           <= ch == 'd2 && ch_accept && txcnt_4k==0 ? total_4k_num : remain_4k_num;
                o_first_req             <= 'd1;
                o_last_req              <= 'd0;
            end
            S1_POLL: begin //轮训
                st                      <= S0_IDLE;
                ch                      <= ch==0 ? 'd4 : ch - 'd1;
            end 
            S2_RADDR: begin 
                st                      <= S3_REQ;
            end
            S3_REQ: begin 
                st                      <= i_dma_rack && o_dma_req ? S7_DONE : S3_REQ;
                o_dma_req               <= i_dma_rack && o_dma_req ? 'd0 : 'd1;
                case (ch)
                    0: begin o_dma_rlen <= {i0_tbuf_rlen,7'd0}; o_dma_raddr <= i0_dma_addr; end 
                    1: begin o_dma_rlen <= {i3_tbuf_rlen,7'd0}; o_dma_raddr <= i3_dma_addr; end 
                    3: begin o_dma_rlen <= {i6_tbuf_rlen,7'd0}; o_dma_raddr <= i6_dma_addr; end 
                    4: begin o_dma_rlen <= {i7_tbuf_rlen,7'd0}; o_dma_raddr <= i7_dma_addr; end 
                    default: begin o_dma_rlen <= {i7_tbuf_rlen,7'd0}; o_dma_raddr <= i7_dma_addr; end 
                endcase
            end 
            //Q5 拆4k
            S4_Q5_RADDR: begin 
                st                      <= S5_Q5_REQ;
            end 
            S5_Q5_REQ: begin 
                // if (remain_4k_num==1 && i_dma_rack && o_dma_req) begin
                //     st                  <= S7_DONE;
                // end else begin
                //     st                  <= i_dma_rack && o_dma_req ? S6_Q5_WAIT : S5_Q5_REQ;
                // end
                st                      <= i_dma_rack && o_dma_req ? S6_Q5_WAIT : S5_Q5_REQ;
                remain_len_byte         <= i_dma_rack && o_dma_req ? ((remain_len_byte < 'd4096) ? 'd0 : (remain_len_byte - 'd4096)) : remain_len_byte;
                o_dma_req               <= i_dma_rack && o_dma_req ? 'd0 : 'd1;
                o_dma_rlen              <= remain_4k_num=='d1 ? remain_len_byte : 32'd4096;
                o_dma_raddr             <= txcnt_4k == 'd0 ? i5_dma_addr + {txcnt_4k,12'd0} : lock_q5_addr + {txcnt_4k,12'd0};

                if (remain_4k_num=='d1 && i_dma_rack && o_dma_req) begin
                    txcnt_4k            <= 'd0;
                end else begin
                    txcnt_4k            <= i_dma_rack && o_dma_req ? txcnt_4k + 'd1 : txcnt_4k;
                end
                o_last_req              <= remain_4k_num=='d1 ? 'd1 : (i_dma_rack && o_dma_req ? 'd0 : o_last_req);
                remain_4k_num           <= i_dma_rack && o_dma_req ? remain_4k_num - 'd1 : remain_4k_num;
            end 
            S6_Q5_WAIT: begin
                if (remain_4k_num==0) begin
                    st                  <= i_tready[2] && i_dma_rbusy==0 && !fifo_empty[2] ? S7_DONE : S6_Q5_WAIT;
                end else begin
                    st                  <= i_tready[2] && i_dma_rbusy==0 && !fifo_empty[2] ? S4_Q5_RADDR : S6_Q5_WAIT;
                end
                o_first_req             <= 'd0;
            end
            S7_DONE: begin 
                st                      <= S0_IDLE;
                o_first_req             <= 'd0;
                ch                      <= ch==0 ? 'd4 : ch - 'd1;
            end 
            default:st                  <= S0_IDLE; 
        endcase
    end
end

//---------------------------------------------------------------------------------------
// 4k拆包                                                                                    
//---------------------------------------------------------------------------------------
//锁住q5 buf首地址
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        lock_q5_addr                    <= 'd0;
    end else if(st == S5_Q5_REQ && txcnt_4k == 0) begin
        lock_q5_addr                    <= i5_dma_addr;
    end
end
//Q5 优先级队列
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        o5_dma_raddr                    <= 'd0;
    end else if(i_tready[ch] && i_dma_rbusy==0 && !fifo_empty[ch] && ch == 2 && st == S0_IDLE) begin
        o5_dma_raddr                    <= i5_tbuf_index;
    end
end
assign o5_tbuf_fifo_rden = st == S7_DONE && ch == 2 && txcnt_4k==0;

//---------------------------------------------------------------------------------------
// DMA 读申请                                                                                    
//---------------------------------------------------------------------------------------
assign o0_tbuf_fifo_rden = st == S7_DONE && ch == 0;
assign o3_tbuf_fifo_rden = st == S7_DONE && ch == 1;
assign o6_tbuf_fifo_rden = st == S7_DONE && ch == 3;
assign o7_tbuf_fifo_rden = st == S7_DONE && ch == 4;

//Q0 优先级队列
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        o0_dma_raddr                    <= 'd0;
    end else if(i_tready[ch] && i_dma_rbusy==0 && !fifo_empty[ch] && ch == 0 && st == S0_IDLE) begin
        o0_dma_raddr                    <= i0_tbuf_index;
    end
end
//Q3 优先级队列
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        o3_dma_raddr                    <= 'd0;
    end else if(i_tready[ch] && i_dma_rbusy==0 && !fifo_empty[ch] && ch == 1 && st == S0_IDLE) begin
        o3_dma_raddr                    <= i3_tbuf_index;
    end
end

//Q6 优先级队列
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        o6_dma_raddr                    <= 'd0;
    end else if(i_tready[ch] && i_dma_rbusy==0 && !fifo_empty[ch] && ch == 3 && st == S0_IDLE) begin
        o6_dma_raddr                    <= i6_tbuf_index;
    end
end
//Q7 优先级队列
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        o7_dma_raddr                    <= 'd0;
    end else if(i_tready[ch] && i_dma_rbusy==0 && !fifo_empty[ch] && ch == 4 && st == S0_IDLE) begin
        o7_dma_raddr                    <= i7_tbuf_index;
    end
end


endmodule
