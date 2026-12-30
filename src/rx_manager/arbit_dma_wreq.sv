`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/29 17:24:41
// Design Name: 
// Module Name: arbit_dma_wreq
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

module arbit_dma_wreq#(
    parameter                           NUM                        = 5     
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,

    count_en_intf.soutput               count_en                   ,
    //清W0 W1
    output                              o_clrw0_ren                ,
    input              [DMA_AW-1: 0]    i_clrw0_addr               ,
    input                               i_clrw0_empty              ,
    //Q5 将之前未写满的buf 写上帧头
    output logic                        o5_dma_head_ren            ,
    input                               i5_dma_head_empty          ,
    input              dma_rx_dsc_head  i5_dma_head_data           ,
    input              [DMA_AW-1:0]     i5_dma_head_addr           ,
    
    input              [NUM-1:0]        i_last_frame               ,//buf最后一帧标致
    input              [DMA_AW-1:0]     i_fdma_waddr[NUM]          ,
    input                               i_fdma_wreq[NUM]           ,
    input              [  31: 0]        i_fdma_wsize[NUM]          ,//单位字节
    output logic                        o_fdma_wbusy[NUM]          ,
    input              [DMA_DW-1:0]     i_fdma_wdata[NUM]          ,
    output logic                        o_fdma_wvalid[NUM]         ,
    input                               i_fdma_wready[NUM]         ,         
    //FDMA接口
    output logic       [DMA_AW-1:0]     o_fdma_waddr               ,
    output logic                        o_fdma_wreq                ,
    output logic       [  31: 0]        o_fdma_wsize               ,//单位字节
    input                               i_fdma_wbusy               ,
    output logic       [DMA_DW-1:0]     o_fdma_wdata               ,
    input                               i_fdma_wvalid              ,
    output logic                        o_fdma_wready              
);

typedef enum bit [2:0] {
    S0_IDLE,
    S1_POLL,
    S2_CLR_W0W1,
    S3_WDMA,
    S4_WHEAD_REQ,
    S5_DONE,
    S6_Q5_HEAD
} state_st;

state_st                    st;
logic [2:0]                 ch=0,lock_ch=0;
logic                       dly_fdma_wbusy;
logic [DMA_DW-1:0]          lock_q5_head_data;
logic [2:0]                 side_quota_cnt=0; //每完成2个RX事务最多允许1个侧路(clrw0/Q5head)事务
logic                       side_prefer_q5=0; //clrw0与Q5 head同时pending时交替服务，避免clrw0持续非空饿死Q5 head
logic                       rx_req_any;
wire                        side_pending = !i_clrw0_empty || !i5_dma_head_empty;
wire                        side_take    = !i_fdma_wbusy && (st == S0_IDLE) &&
                                             side_pending && (side_quota_cnt >= 3'd2 || !rx_req_any);
wire                        side_take_clrw0 = side_take && !i_clrw0_empty &&
                                                 (i5_dma_head_empty || !side_prefer_q5);
wire                        side_take_q5head = side_take && !i5_dma_head_empty &&
                                                  (i_clrw0_empty || side_prefer_q5);
integer                     rq_i;
always @(*) begin
    rx_req_any = 1'b0;
    for (rq_i = 0; rq_i < NUM; rq_i = rq_i + 1)
        if (i_fdma_wreq[rq_i]) rx_req_any = 1'b1;
end
// 事务完成后，从当前通道的下一个开始寻找下一个有待发请求的通道，
// 避免某个通道在S0重新被连续选中而饿死其它通道
logic [2:0]                 rr_next;
logic                       rr_found;
integer                     rr_k;
integer                     rr_idx;
always @(*) begin
    rr_next  = ch;
    rr_found = 1'b0;
    for (rr_k = 1; rr_k <= NUM; rr_k = rr_k + 1) begin
        rr_idx = ch + rr_k;
        if (rr_idx >= NUM)
            rr_idx = rr_idx - NUM;
        if (!rr_found && i_fdma_wreq[rr_idx]) begin
            rr_next  = rr_idx;
            rr_found = 1'b1;
        end
    end
end

initial begin
    o_fdma_wreq   = 0;
    o_fdma_wsize  = 0;
    o_fdma_waddr  = 0;
    o_fdma_wready = 0;
end

assign o_clrw0_ren = side_take_clrw0;
// 只有真正进入Q5描述头写分支时才弹出FIFO，避免clrw0优先时误弹出丢描述头
assign o5_dma_head_ren = side_take_q5head;
generate
    for (genvar i = 0; i < NUM; i++) begin
        assign o_fdma_wvalid[i] = ch == i && i_fdma_wvalid && (st == S2_CLR_W0W1 || st == S3_WDMA || st == S5_DONE);
    end
endgenerate

always@(*) begin
    if (st == S2_CLR_W0W1) begin
        o_fdma_wdata                    <= 'd0;
    end else if(st == S3_WDMA) begin
        o_fdma_wdata                    <= i_fdma_wdata[ch];
    end else if(st == S5_DONE) begin 
        o_fdma_wdata                    <= i_fdma_wdata[ch];
    end else if(st == S6_Q5_HEAD) begin
        o_fdma_wdata                    <= lock_q5_head_data;
    end
end

always@(posedge i_sys_clk) begin
    dly_fdma_wbusy                      <= i_fdma_wbusy;
end 

always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        st                              <= S0_IDLE;
        o_fdma_wreq                     <= 'd0;
        o_fdma_wready                   <= 'd0;
        lock_q5_head_data               <= 'd0;
        side_quota_cnt                  <= 3'd0;
        side_prefer_q5                  <= 1'b0;
        for (integer i = 0; i < NUM; i++) begin
            o_fdma_wbusy[i]             <= 0;
        end
    end else begin
        case (st)
            S0_IDLE:begin
                if (side_take) begin
                    side_quota_cnt      <= 3'd0;
                    if (side_take_clrw0) begin//清零W0 W1
                        st                  <= S2_CLR_W0W1 ;
                        o_fdma_wreq         <= 'd1;
                        o_fdma_wsize        <= 'd16;
                        o_fdma_waddr        <= i_clrw0_addr;
                        o_fdma_wready       <= 'd1;
                        ch                  <= NUM;
                        lock_ch             <= ch;
                        side_prefer_q5      <= 1'b1;
                    end else begin//Q5描述头
                        st                  <= S6_Q5_HEAD;
                        o_fdma_wreq         <= 'd1;
                        o_fdma_wsize        <= 'd16;
                        o_fdma_waddr        <= i5_dma_head_addr;
                        o_fdma_wready       <= 'd1;
                        lock_q5_head_data   <= i5_dma_head_data;
                        side_prefer_q5      <= 1'b0;
                    end
                end else if(!i_fdma_wbusy) begin
                    if (i_fdma_wreq[ch] && ch != NUM && side_quota_cnt < 3'd2)
                        side_quota_cnt  <= side_quota_cnt + 3'd1;
                    st                  <= i_fdma_wreq[ch] && !i_fdma_wbusy && ch != NUM ? S3_WDMA : S1_POLL;
                    o_fdma_wreq         <= i_fdma_wreq[ch] && !i_fdma_wbusy && ch != NUM ? 'd1 : 'd0;
                    o_fdma_wsize        <= i_fdma_wsize[ch];
                    o_fdma_waddr        <= i_fdma_waddr[ch];
                    o_fdma_wready       <= i_fdma_wreq[ch] && !i_fdma_wbusy ? 'd1 : 'd0;
                    o_fdma_wbusy[ch]    <= i_fdma_wreq[ch] && !i_fdma_wbusy ? 'd1 : 'd0;
                end else begin
                    o_fdma_wreq         <= 'd0;
                    o_fdma_wready       <= 'd0;
                    for (integer i = 0; i < NUM; i++) begin
                        o_fdma_wbusy[i] <= 0;
                    end
                end
            end
            S1_POLL:begin
                st                      <= S0_IDLE;
                ch                      <= ch==NUM-1 ? 'd0 : ch + 'd1;//ch == 5 为清零w0w1 0-4为接收优先级
            end
            S2_CLR_W0W1: begin //清零 W0 W1
                st                      <= dly_fdma_wbusy && !i_fdma_wbusy && o_fdma_wreq==0 ? S0_IDLE : S2_CLR_W0W1;
                o_fdma_wreq             <= i_fdma_wbusy ? 'd0 : o_fdma_wreq;
                ch                      <= dly_fdma_wbusy && !i_fdma_wbusy && o_fdma_wreq==0 ? lock_ch : ch;
                for (integer i = 0; i < NUM; i++) begin
                    o_fdma_wbusy[i]     <= dly_fdma_wbusy && !i_fdma_wbusy && o_fdma_wreq==0 ? 'd0 : o_fdma_wbusy[i];
                end
            end
            S3_WDMA: begin //写数据
                if (i_last_frame[ch]) begin//当前buf 最后一帧，之后马上写帧头
                    st                  <= o_fdma_wbusy[ch]==0 ? S4_WHEAD_REQ : S3_WDMA;
                end else begin
                    st                  <= o_fdma_wbusy[ch]==0 ? S0_IDLE : S3_WDMA;
                    if (o_fdma_wbusy[ch]==0)
                        ch              <= rr_next;
                end
                o_fdma_wreq             <= i_fdma_wbusy ? 'd0 : o_fdma_wreq;
                o_fdma_wbusy[ch]        <= dly_fdma_wbusy && !i_fdma_wbusy && o_fdma_wreq==0 ? 'd0 : o_fdma_wbusy[ch];
            end
            S4_WHEAD_REQ: begin //дDMAͷ
                st                      <= i_fdma_wreq[ch] && !i_fdma_wbusy ? S5_DONE : S4_WHEAD_REQ;
                o_fdma_wreq             <= i_fdma_wreq[ch] && !i_fdma_wbusy;
                o_fdma_wsize            <= i_fdma_wsize[ch];
                o_fdma_waddr            <= i_fdma_waddr[ch];
                o_fdma_wbusy[ch]        <= i_fdma_wreq[ch] && !i_fdma_wbusy ? 'd1 : 'd0;
            end 
            S5_DONE: begin //дDMAͷ
                st                      <= o_fdma_wbusy[ch]==0 ? S0_IDLE : S5_DONE;
                if (o_fdma_wbusy[ch]==0)
                    ch                  <= rr_next;
                o_fdma_wreq             <= i_fdma_wbusy ? 'd0 : o_fdma_wreq;
                o_fdma_wbusy[ch]        <= dly_fdma_wbusy && !i_fdma_wbusy && o_fdma_wreq==0 ? 'd0 : o_fdma_wbusy[ch];
            end
            S6_Q5_HEAD: begin
                st                      <= dly_fdma_wbusy && !i_fdma_wbusy && o_fdma_wreq==0 ? S0_IDLE : S6_Q5_HEAD;
                o_fdma_wreq             <= i_fdma_wbusy ? 'd0 : o_fdma_wreq;
                for (integer i = 0; i < NUM; i++) begin
                    o_fdma_wbusy[i]     <= dly_fdma_wbusy && !i_fdma_wbusy && o_fdma_wreq==0 ? 'd0 : o_fdma_wbusy[i];
                end
            end
            default: begin
                st                      <= S0_IDLE;   
            end  
        endcase
    end
end

//---------------------------------------------------------------------------------------
// 统计计数
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        count_en.arbit_q0_reqhead_en             <= 'd0;
    end else if(o_fdma_wbusy[0]==0 && st == S3_WDMA && ch == 0) begin
        count_en.arbit_q0_reqhead_en             <= 'd1;
    end else begin
        count_en.arbit_q0_reqhead_en             <= 'd0;
    end
end
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        count_en.arbit_q3_reqhead_en             <= 'd0;
    end else if(o_fdma_wbusy[1]==0 && st == S3_WDMA && ch == 1) begin
        count_en.arbit_q3_reqhead_en             <= 'd1;
    end else begin
        count_en.arbit_q3_reqhead_en             <= 'd0;
    end
end
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        count_en.arbit_q6_reqhead_en             <= 'd0;
    end else if(o_fdma_wbusy[3]==0 && st == S3_WDMA && ch == 3) begin
        count_en.arbit_q6_reqhead_en             <= 'd1;
    end else begin
        count_en.arbit_q6_reqhead_en             <= 'd0;
    end
end
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        count_en.arbit_q7_reqhead_en             <= 'd0;
    end else if(o_fdma_wbusy[4]==0 && st == S3_WDMA && ch == 4) begin
        count_en.arbit_q7_reqhead_en             <= 'd1;
    end else begin
        count_en.arbit_q7_reqhead_en             <= 'd0;
    end
end

always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        count_en.arbit_q5_reqhead_en             <= 'd0;
    end else if(i_fdma_wbusy && o_fdma_wreq==0 && st == S6_Q5_HEAD && i_fdma_wvalid && o_fdma_wdata[127]) begin
        count_en.arbit_q5_reqhead_en             <= 'd1;
    end else begin
        count_en.arbit_q5_reqhead_en             <= 'd0;
    end
end

always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        count_en.arbit_q5_reqhead_seqerr             <= 'd0;
    end else if(i_fdma_wbusy && o_fdma_wreq==0 && st == S6_Q5_HEAD && i_fdma_wvalid && o_fdma_wdata[123]) begin
        count_en.arbit_q5_reqhead_seqerr             <= 'd1;
    end else begin
        count_en.arbit_q5_reqhead_seqerr             <= 'd0;
    end
end


endmodule
