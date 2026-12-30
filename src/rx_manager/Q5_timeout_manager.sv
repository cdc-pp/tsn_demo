`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/02 11:39:33
// Design Name: 
// Module Name: Q5_timeout_manager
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


module Q5_timeout_manager#(
    parameter                           FID_AW                     = 10    ,//流ID号
    parameter                           RAM_AW                     = 10    ,
    parameter                           RAM_DW                     = 10    ,
    parameter                           DMA_AW                     = 10    ,
    parameter                           BUF_ID_AW                  = 10    
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    input        [9:0]                  i_timeout                  ,

    input                               i_lkup_en                  ,//查表使能
    output logic                        o_timeout_req              ,
    input                               i_timeout_ack              ,//写buf结束
    output logic [FID_AW-1:0]           o_timeout_flow_id          ,//查表流ID
    output logic [RAM_DW-1:0]           o_lock_timeout_info        ,//锁住超时信息
    
    output logic                        o_ram_twen                 ,
    output logic [RAM_AW-1:0]           o_ram_taddr                ,
    output logic [RAM_DW-1:0]           o_ram_twdata               ,
    input        [RAM_DW-1:0]           i_ram_trdata                 

    );

typedef enum bit [1:0] { 
    S0_IDLE,
    S1_LKUP,
    S2_UPDAT,
    S3_TIMEOUT
 } state_st;

 typedef struct packed {
    logic                               ac_flag;//激活标志
    logic                               sop;
    logic                               eop;
    logic [DMA_AW-1:0]                  dma_saddr;//buf首地址
    logic [15:0]                        addr_offset;//地址偏移量
    logic [FID_AW-1:0]                  flow_id;//流通道号
    logic [16:0]                        msg_len;//payload 长度
    logic [15:0]                        sip;
    logic [15:0]                        dip;
    logic [9:0]                         timeout;//超时时间
    logic [BUF_ID_AW-1:0]               buf_id;//buf 索引号
} ram_info; // 位宽 150


state_st st;
ram_info buf_head;
ram_info lock_buf_head;

logic [10-1:0]      lock_timeout_cnt;
logic [1:0]         wait_cnt;

assign buf_head = i_ram_trdata;

initial begin
    o_ram_twen = 0;
    o_ram_taddr = 0;
    o_ram_twdata = 0;
    lock_timeout_cnt = 0;
end


//---------------------------------------------------------------------------------------
// 超时查表                                                                                    
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        st                                          <= S0_IDLE;
    end else begin
        case (st)
            S0_IDLE:begin
                st                                  <= i_lkup_en ? S1_LKUP : S0_IDLE; 
                wait_cnt                            <= 'd0;
                o_ram_twen                          <= 'd0;
                o_ram_taddr                         <= o_ram_twen ? o_ram_taddr + 'd1 : o_ram_taddr;
                o_timeout_req                       <= 'd0;
            end 
            S1_LKUP: begin
                wait_cnt                            <= wait_cnt == 'd1 ? wait_cnt : wait_cnt + 'd1;
                if(i_lkup_en==0) begin
                    st                              <= S0_IDLE;
                    o_timeout_req                   <= 'd0;
                end else if (wait_cnt == 'd1 && buf_head.ac_flag) begin//buf处于激活状态
                    st                              <= buf_head.timeout >= i_timeout ? S3_TIMEOUT : S2_UPDAT;
                    o_timeout_req                   <= buf_head.timeout >= i_timeout ? 'd1 : 'd0;
                    lock_timeout_cnt                <= buf_head.timeout >= i_timeout ? buf_head.timeout : buf_head.timeout + 'd1;//10bit的超时计数
                end else if (wait_cnt == 'd1) begin
                    st                              <= S0_IDLE;
                    o_ram_taddr                     <= o_ram_taddr + 'd1;
                end
                o_timeout_flow_id                   <= buf_head.flow_id;
                lock_buf_head                       <= i_ram_trdata;
                o_lock_timeout_info                 <= i_ram_trdata;
            end
            S2_UPDAT: begin //未超时，更新时间计数
                wait_cnt                            <= 'd0;
                st                                  <= S0_IDLE;
                o_timeout_req                       <= 'd0;
                o_ram_twen                          <= i_lkup_en ? 'd1 : 'd0;
                o_ram_twdata                        <= {lock_buf_head.ac_flag,lock_buf_head.sop,lock_buf_head.eop,lock_buf_head.dma_saddr,lock_buf_head.addr_offset,
                                                        lock_buf_head.flow_id,lock_buf_head.msg_len,lock_buf_head.sip,lock_buf_head.dip,
                                                        lock_timeout_cnt,lock_buf_head.buf_id
                                                        };
            end
            S3_TIMEOUT: begin //结束了之后，外部会自动清零时间计数
                wait_cnt                            <= 'd0;
                st                                  <= i_timeout_ack ? S0_IDLE : S3_TIMEOUT;
                o_timeout_req                       <= i_timeout_ack && o_timeout_req ? 'd0 : 'd1;

                o_ram_taddr                         <= i_timeout_ack ? o_ram_taddr + 'd1 : o_ram_taddr;
            end
            default: begin
                st                                  <= S0_IDLE;   
            end
        endcase
    end 
end

endmodule
