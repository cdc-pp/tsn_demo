`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/30 15:13:21
// Design Name: 
// Module Name: Q5_packet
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

module Q5_packet#(
    parameter                           BUF_ID_AW                  = 10    ,//buf id 位宽
    parameter                           RAM_DP                     = 1024  ,//ram表信息 缓存结构体信息
    parameter                           DFIFO_DW                   = 128   ,//前级数据fifo宽度
    parameter                           SFIFO_DW                   = 78     //前级状态fifo宽度
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    input              [9:0]            i_timeout                  ,//寄存器接口配置
    output logic                        o_buf_full                 ,//给前级模块strip_frame_header 使用
    //帧头信息fifo                      
    //output logic       [DFIFO_DW+DMA_AW-1:0] o5_head_info          ,
    output             dma_rx_dsc_head  o5_head_info               ,
    output logic       [DMA_AW-1:0]     o5_dma_phy_addr            ,
    output logic                        o5_head_info_empty         ,
    input                               i5_head_info_ren           ,

    //buf dma地址申请
    output logic       [BUF_ID_AW-1: 0] o_buf_id                   ,
    input              [DMA_AW-1:0]     i_dma_addr                 ,
    //接收buf索引号
    input              [BUF_ID_AW-1: 0] i_rbuf_num                 ,
    input                               i_rbuf_num_valid           ,
    input              [5:0]            i_buf_size                 ,//buf 大小 默认32K
    //FDMA写申请
    output logic                        o_last_frame               ,//buf最后一帧标致
    output logic       [DMA_AW-1:0]     o_fdma_waddr               ,
    output logic                        o_fdma_wreq                ,
    output logic       [  31: 0]        o_fdma_wsize               ,//单位字节
    input                               i_fdma_wbusy               ,
    output logic       [DFIFO_DW-1:0]   o_fdma_wdata               ,
    input                               i_fdma_wvalid              ,
    output logic                        o_fdma_wready              ,
    //fifo读数据接口
    output                              o_dfifo_ren                ,
    input              [DFIFO_DW-1:0]   i_dfifo_rdata              ,
    input                               i_eof                      ,//last信号

    output logic                        o_sfifo_ren                ,
    input              [SFIFO_DW-1:0]   i_sfifo_rdata              ,
    input                               i_sfifo_empty              
);

typedef struct packed {
    logic                               ac_flag;//激活标志
    logic                               sop;
    logic                               eop;
    logic [DMA_AW-1:0]                  dma_saddr;//buf首地址
    logic [15:0]                        addr_offset;//地址偏移量
    logic [FLOW_AW-1:0]                 flow_id;//流通道号
    logic [16:0]                        msg_len;//payload 长度
    logic [15:0]                        sip;
    logic [15:0]                        dip;
    logic [9:0]                         timeout;//超时时间
    logic [BUF_ID_AW-1:0]               buf_id;//buf 索引号
} ram_info; // 位宽 151

typedef enum bit [3:0] { 
    S0_INIT,            //初始化
    S1_IDLE,            
    S2_LKUP,            //查表
    S3_JUDGE,           //判断buf活跃、eof 、sof 、buf剩余长度时候能装下一帧 、seq_err
    S4_REQ_ADDR,        //申请DMA地址
    S5_REQ_WDATA,       //写数据
    S6_REQ_WR0R1,       //写R0 R1
    S8_TIMEOUT_WR0R1,   //超时写R0R1
    S9_DISP             //出现seq_cnt_err，丢弃该数据
} state_st;
    logic                               dfifo_ren=0;
    logic                               buf_full=0;//标志 32Kbuf满了不足放下当前帧
    logic                               dly_fdma_wbusy;
    logic [DMA_AW-1:0]                  lock_dma_saddr;
    logic [1:0]                         wait_cnt;
    logic [16:0]                        buf_size;
    //超时模块
    logic                               timeout_lkup_en=0;//空闲状态，查询是否超时 
    logic                               timeout_req    ;//超时请求
    logic                               timeout_ack    ;//超时应答 
    logic [FLOW_AW-1:0]                 timeout_flow_id;//超时通道号 
    ram_info                            lock_timeout_info;//超时锁住buf 信息 
   //缓存DMA索引号
    logic                               fifo_wen;
    logic [BUF_ID_AW-1:0]               fifo_wdata;
    logic                               fifo_ren;
    logic [BUF_ID_AW-1:0]               fifo_buf_id;
    logic                               fifo_buf_full ;
    logic                               fifo_buf_empty;                             
    //缓存帧头信息fifo
    logic                               head_info_wen;
    //logic [DFIFO_DW+DMA_AW-1:0]         head_info_wdata;
    dma_rx_dsc_head                     head_info_wdata;
    logic                               head_info_full;
    //ram端口a 信息维护
    logic                               ram_wen=0; 
    logic [$clog2(RAM_DP)-1:0]          ram_addr=0; 
    logic [$bits(ram_info)-1:0]         ram_wdata; 
    logic [$bits(ram_info)-1:0]         ram_rdata; 
    //ram端口b 超时处理    
    logic                               ram_twen  ;
    logic [$clog2(RAM_DP)-1:0]          ram_taddr ;
    logic [$bits(ram_info)-1:0]         ram_twdata;
    logic [$bits(ram_info)-1:0]         ram_trdata;

    dma_rxhead                          sfifo;//前级FIFO 状态信息
    dma_rxhead                          lock_sfifo;//前级FIFO 状态信息

    ram_info                            head_winfo;//ram 写信息
    ram_info                            head_rinfo;//ram 读信息
    ram_info                            lock_head_rinfo;//每次查表锁住信息

state_st st;

assign sfifo = i_sfifo_rdata;
assign buf_size = {i_buf_size,11'd0} - 'd16;
assign ram_wdata = head_winfo;
assign head_rinfo = ram_rdata;
assign o_last_frame = 0;

initial begin
    o_fdma_waddr = 0;
    o_fdma_wsize = 0;
end

always@(posedge i_sys_clk) begin
    dly_fdma_wbusy                      <= i_fdma_wbusy;
end 

assign o_dfifo_ren = (st == S5_REQ_WDATA && i_fdma_wvalid && o_fdma_wready) || dfifo_ren;
assign o_fdma_wdata = i_dfifo_rdata;
assign o_sfifo_ren = o_dfifo_ren && i_eof;

always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        st                                          <= S0_INIT;
        o_fdma_wreq                                 <= 'd0;
        o_fdma_wready                               <= 'd0;
    end else begin
        fifo_ren                                    <= 'd0;
        case (st)
            S0_INIT:begin
                st                                  <= ram_addr == RAM_DP - 'd1 ? S1_IDLE : S0_INIT;
                ram_wen                             <= ram_addr == RAM_DP - 'd1 ? 'd0 : 'd1;
                ram_addr                            <= ram_addr == RAM_DP - 'd1 ? 'd0 : ram_addr + 'd1;
                head_winfo                          <= 'd0;
            end

            S1_IDLE: begin
                dfifo_ren                           <= 'd0;
                wait_cnt                            <= 'd0;
                ram_wen                             <= 'd0;
                timeout_ack                         <= 'd0;
                o_fdma_wready                       <= 'd0;
                o_fdma_wreq                         <= 'd0;
                o_fdma_waddr                        <= 'd0;
                o_fdma_wsize                        <= 'd0;
                o_buf_id                            <= fifo_buf_id;//读 dma地址
                buf_full                            <= 'd0;
                timeout_lkup_en                     <= 'd1;
                if (!fifo_buf_empty && !i_sfifo_empty) begin//检测到有缓存可用
                    st                              <= S2_LKUP; 
                    timeout_lkup_en                 <= 'd0;
                    lock_sfifo                      <= sfifo;
                    //查表 读ram            
                    ram_wen                         <= 'd0;
                    ram_addr                        <= sfifo.flow_id;
                end else if(timeout_req && timeout_lkup_en) begin //超时查表延时4个周期
                    st                              <= S8_TIMEOUT_WR0R1;
                    timeout_lkup_en                 <= 'd0;
                end         
            end             
            S2_LKUP : begin             
                wait_cnt                            <= wait_cnt == 'd1 ? 'd0 : wait_cnt + 'd1;
                lock_dma_saddr                      <= i_dma_addr;
                lock_head_rinfo                     <= head_rinfo;
                fifo_ren                            <= wait_cnt=='d1 && head_rinfo.ac_flag == 0 && !lock_sfifo.frame_state[0];
                if (wait_cnt=='d1 && !lock_sfifo.frame_state[0] && lock_sfifo.sop) begin
                    if (head_rinfo.ac_flag == 0) begin//首帧，且buf中的ac标志未激活，写数据
                        st                          <= S5_REQ_WDATA;
                        o_fdma_wready               <= 'd1;
                    end else begin
                        st                          <= S6_REQ_WR0R1;//首帧，buf 处于激活状态，且未结束上一帧buf，先结束上一buf
                        ram_wen                     <= 'd1;
                        ram_addr                    <= head_rinfo.flow_id;
                        head_winfo                  <= {1'b0,{($bits(ram_info)-1){1'b0}}};//将该buf结束
                        lock_sfifo.frame_state[0]   <= 'd1;
                        //提前一拍将R0R1赋值
                        lock_head_rinfo.sop         <= head_rinfo.sop;
                        lock_head_rinfo.dma_saddr   <= head_rinfo.dma_saddr;
                        lock_head_rinfo.addr_offset <= 'd0;//计算地址偏移
                        lock_head_rinfo.eop         <= 'd0;
                        lock_head_rinfo.msg_len     <= head_rinfo.msg_len;
                        lock_head_rinfo.flow_id     <= head_rinfo.flow_id;
                        lock_head_rinfo.sip         <= head_rinfo.sip;
                        lock_head_rinfo.dip         <= head_rinfo.dip;
                        lock_head_rinfo.timeout     <= 'd0;
                        lock_head_rinfo.buf_id      <= head_rinfo.buf_id;

                    end
                end else if(wait_cnt == 1 && lock_sfifo.frame_state[0]) begin//当前帧出现seq_err,且buf处于激活状态，结束当前的buf，帧头写上seq_err错误标志,该帧丢弃
                    st                              <= S9_DISP;
                    ram_wen                         <= 'd1;
                    ram_addr                        <= head_rinfo.flow_id;
                    // head_winfo                      <= {1'b0,{($bits(ram_info)-1){1'b0}}};//将该buf结束
                    head_winfo                      <= {1'b0,head_rinfo[($bits(ram_info)-2):0]};//将该buf结束
                    //提前一拍将R0R1赋值
                    lock_head_rinfo.sop             <= head_rinfo.sop;
                    lock_head_rinfo.dma_saddr       <= head_rinfo.dma_saddr;
                    lock_head_rinfo.addr_offset     <= 'd0;//计算地址偏移
                    lock_head_rinfo.eop             <= 'd0;
                    lock_head_rinfo.msg_len         <= head_rinfo.msg_len;
                    lock_head_rinfo.flow_id         <= head_rinfo.flow_id;
                    lock_head_rinfo.sip             <= head_rinfo.sip;
                    lock_head_rinfo.dip             <= head_rinfo.dip;
                    lock_head_rinfo.timeout         <= 'd0;
                    lock_head_rinfo.buf_id          <= head_rinfo.buf_id;
                end else if(wait_cnt == 1 && ({lock_sfifo.fdma_wsize,4'd0} > (buf_size - head_rinfo.msg_len)) && head_rinfo.ac_flag) begin//buf剩下的空间不足放下当前帧(含16B对齐padding),先结束当前buf
                    st                              <= S6_REQ_WR0R1;
                    buf_full                        <= 'd1;
                    ram_wen                         <= 'd1;
                    ram_addr                        <= head_rinfo.flow_id;
                    head_winfo                      <= {1'b0,{($bits(ram_info)-1){1'b0}}};//将该buf结束
                    // fifo_ren                        <= 'd1;//标志 32Kbuf满了,不足放下当前帧,申请下一buf
                    //提前一拍将R0R1赋值
                    lock_head_rinfo.sop             <= head_rinfo.sop;
                    lock_head_rinfo.dma_saddr       <= head_rinfo.dma_saddr;
                    lock_head_rinfo.addr_offset     <= 'd0;//计算地址偏移
                    lock_head_rinfo.eop             <= 'd0;
                    lock_head_rinfo.msg_len         <= head_rinfo.msg_len;
                    lock_head_rinfo.flow_id         <= head_rinfo.flow_id;
                    lock_head_rinfo.sip             <= head_rinfo.sip;
                    lock_head_rinfo.dip             <= head_rinfo.dip;
                    lock_head_rinfo.timeout         <= 'd0;
                    lock_head_rinfo.buf_id          <= head_rinfo.buf_id;
                end else if(wait_cnt == 1 && head_rinfo.ac_flag == 0) begin //中间buf 的首帧，没有sop eop
                    st                              <= S5_REQ_WDATA;
                    o_fdma_wready                   <= 'd1;
                    lock_head_rinfo.sop             <= 'd0;
                    lock_head_rinfo.eop             <= 'd0;
                    lock_head_rinfo.dma_saddr       <= i_dma_addr;
                    lock_head_rinfo.addr_offset     <= 'd0;//计算地址偏移
                    lock_head_rinfo.msg_len         <= 'd0;
                    lock_head_rinfo.flow_id         <= lock_sfifo.flow_id;
                    lock_head_rinfo.sip             <= lock_sfifo.sip;
                    lock_head_rinfo.dip             <= lock_sfifo.dip;
                    lock_head_rinfo.timeout         <= 'd0;
                    lock_head_rinfo.buf_id          <= o_buf_id;
                end else if(wait_cnt == 1) begin //正常帧
                    st                              <= S5_REQ_WDATA;
                    o_fdma_wready                   <= 'd1;
                end 
            end 
            S5_REQ_WDATA: begin 
                ram_wen                             <= 'd0;
                case (wait_cnt)
                    'd0: begin
                        wait_cnt                    <= i_fdma_wbusy && o_fdma_wreq ? 'd1 : wait_cnt;
                        o_fdma_wreq                 <= i_fdma_wbusy ? 'd0 : 'd1;
                        o_fdma_wsize                <= {lock_sfifo.fdma_wsize,4'd0};//单位转换成字节
                        //帧头信息
                        if (!lock_sfifo.sop && lock_head_rinfo.ac_flag==0 && !o_fdma_wreq) begin //中间buf第一帧
                            o_fdma_waddr                <= lock_dma_saddr + 'd16;
                            lock_head_rinfo.sop         <= 'd0;
                            lock_head_rinfo.dma_saddr   <= lock_dma_saddr;
                            lock_head_rinfo.addr_offset <= lock_sfifo.buf_len + 'd16;//计算地址偏移
                            lock_head_rinfo.eop         <= lock_sfifo.eop;
                            lock_head_rinfo.msg_len     <= lock_sfifo.buf_len;
                            lock_head_rinfo.flow_id     <= lock_sfifo.flow_id;
                            lock_head_rinfo.sip         <= lock_sfifo.sip;
                            lock_head_rinfo.dip         <= lock_sfifo.dip;
                            lock_head_rinfo.timeout     <= 'd0;
                            lock_head_rinfo.buf_id      <= o_buf_id;
                        end else if(!o_fdma_wreq ) begin
                            o_fdma_waddr                <= lock_sfifo.sop ? lock_dma_saddr + 'd16 : lock_head_rinfo.dma_saddr + lock_head_rinfo.addr_offset;
                            lock_head_rinfo.sop         <= lock_sfifo.sop ? lock_sfifo.sop : lock_head_rinfo.sop;
                            lock_head_rinfo.dma_saddr   <= lock_sfifo.sop ? lock_dma_saddr : lock_head_rinfo.dma_saddr;
                            lock_head_rinfo.addr_offset <= lock_sfifo.sop ? lock_sfifo.buf_len + 'd16 : lock_head_rinfo.addr_offset + lock_sfifo.buf_len;//计算地址偏移
                            lock_head_rinfo.eop         <= lock_sfifo.eop ;
                            //lock_head_rinfo.msg_len     <= lock_sfifo.sop && lock_sfifo.eop ? lock_head_rinfo.msg_len : lock_head_rinfo.msg_len + lock_sfifo.buf_len;
                            lock_head_rinfo.msg_len     <= lock_sfifo.sop && lock_sfifo.eop ? lock_sfifo.buf_len : lock_head_rinfo.msg_len + lock_sfifo.buf_len; //无长度修改
                            lock_head_rinfo.flow_id     <= lock_sfifo.sop ? lock_sfifo.flow_id : lock_head_rinfo.flow_id;
                            lock_head_rinfo.sip         <= lock_sfifo.sop ? lock_sfifo.sip : lock_head_rinfo.sip;
                            lock_head_rinfo.dip         <= lock_sfifo.sop ? lock_sfifo.dip : lock_head_rinfo.dip;
                            lock_head_rinfo.timeout     <= lock_sfifo.sop ? 'd0 : lock_head_rinfo.timeout;
                            lock_head_rinfo.buf_id      <= lock_sfifo.sop ? o_buf_id : lock_head_rinfo.buf_id;
                        end
                    end 
                    'd1: begin 
                        wait_cnt                    <= dly_fdma_wbusy && !i_fdma_wbusy ? 'd0 : 'd1;
                        o_fdma_wreq                 <= i_fdma_wbusy == 'd1 ? 'd0 : o_fdma_wreq;

                        // fifo_ren                    <= lock_sfifo.sop && dly_fdma_wbusy && !i_fdma_wbusy;//结束当前的buf id
                        o_fdma_wready               <= dly_fdma_wbusy && !i_fdma_wbusy ? 'd0 : o_fdma_wready;
                        if (lock_sfifo.sop && lock_sfifo.eop && dly_fdma_wbusy && !i_fdma_wbusy) begin //如果当前帧为短帧
                            st                      <= S6_REQ_WR0R1;
                            
                            ram_wen                 <= 'd1;
                            ram_addr                <= lock_sfifo.flow_id;
                            head_winfo              <= {1'b0,{($bits(ram_info)-1){1'b0}}};//将该buf结束
                            //提前一拍将R0R1赋值
                            lock_head_rinfo.sop     <= lock_sfifo.sop;
                            lock_head_rinfo.dma_saddr <= lock_dma_saddr;
                            lock_head_rinfo.flow_id <= lock_sfifo.flow_id;
                            lock_head_rinfo.sip     <= lock_sfifo.sip;
                            lock_head_rinfo.dip     <= lock_sfifo.dip;
                        end else if (lock_head_rinfo.msg_len >= buf_size && dly_fdma_wbusy && !i_fdma_wbusy) begin //如果当前帧为最后一帧，恰好将buf写满 结束当前的buf，清零
                            st                      <= S6_REQ_WR0R1;
                            ram_wen                 <= 'd1;
                            ram_addr                <= lock_sfifo.flow_id;
                            head_winfo              <= {1'b0,{($bits(ram_info)-1){1'b0}}};//将该buf结束
                        end else if (!lock_sfifo.sop && lock_sfifo.eop && dly_fdma_wbusy && !i_fdma_wbusy) begin //如果当前帧为最后一帧，需要结束当前bufer
                            st                      <= S6_REQ_WR0R1;
                            ram_wen                 <= 'd1;
                            ram_addr                <= lock_sfifo.flow_id;
                            head_winfo              <= {1'b0,{($bits(ram_info)-1){1'b0}}};//将该buf结束
                        end else if(dly_fdma_wbusy && !i_fdma_wbusy) begin //sop 和 eop 的中间帧,包含sop 
                            st                      <= S1_IDLE;
                            ram_wen                 <= 'd1;
                            ram_addr                <= lock_sfifo.flow_id;
                            head_winfo              <= {1'b1,lock_head_rinfo.sop,lock_head_rinfo.eop,lock_head_rinfo.dma_saddr,lock_head_rinfo.addr_offset,
                                                        lock_head_rinfo.flow_id,lock_head_rinfo.msg_len,lock_head_rinfo.sip,lock_head_rinfo.dip,
                                                        lock_head_rinfo.timeout,lock_head_rinfo.buf_id
                                                        };//将该buf结束
                        end
                    end 
                    default: begin 
                        wait_cnt                    <= 'd0;
                    end 
                endcase
            end 
            S6_REQ_WR0R1: begin //写当前结束buf的帧头；多流交叉时各流独立结束，不能按全局FIFO顺序提前结束其它活动流
                ram_wen                             <= 'd0;
                wait_cnt                            <= 'd0;
                lock_sfifo.frame_state              <= 'd0;
                timeout_ack                         <= 'd0;
                if(head_info_full==0) begin
                    st                              <= S1_IDLE;
                end 
            end
            S8_TIMEOUT_WR0R1:begin
                wait_cnt                            <= 'd0;
                st                                  <= S6_REQ_WR0R1;
                timeout_ack                         <= 'd1;

                ram_wen                             <= 'd1;
                ram_addr                            <= lock_timeout_info.flow_id;
                head_winfo                          <= {1'b0,{($bits(ram_info)-1){1'b0}}};//将该buf结束
                //提前一拍将R0R1赋值    
                lock_head_rinfo.sop                 <= lock_timeout_info.sop;
                lock_head_rinfo.dma_saddr           <= lock_timeout_info.dma_saddr;
                lock_head_rinfo.addr_offset         <= 'd0;//计算地址偏移
                lock_head_rinfo.eop                 <= 'd0;
                lock_head_rinfo.msg_len             <= lock_timeout_info.msg_len;
                lock_head_rinfo.flow_id             <= lock_timeout_info.flow_id;
                lock_head_rinfo.sip                 <= lock_timeout_info.sip;
                lock_head_rinfo.dip                 <= lock_timeout_info.dip;
                lock_head_rinfo.timeout             <= 'd0;
                lock_head_rinfo.buf_id              <= lock_timeout_info.buf_id;
                lock_sfifo.frame_state[2]           <= 'd1;
            end
            S9_DISP: begin//当前帧出现seq_err,且buf处于激活状态，结束当前的buf，帧头写上seq_err错误标志,该帧丢弃
                ram_wen                             <= 'd0;
                if(lock_head_rinfo.ac_flag && o_dfifo_ren && i_eof) begin
                    st                              <= S6_REQ_WR0R1;  
                end else begin 
                    st                              <= o_dfifo_ren && i_eof ? S1_IDLE : S9_DISP;
                end 
                dfifo_ren                           <= dfifo_ren && i_eof ? 'd0 : 'd1;
            end
            default:begin
                st                                  <= S1_IDLE;
            end
        endcase
    end
end
//---------------------------------------------------------------------------------------
// 超时机制 空闲状态主动取轮训buf 没轮训一次，超时计数加1
//---------------------------------------------------------------------------------------
Q5_timeout_manager # (
    .FID_AW                             (FLOW_AW                   ),
    .RAM_AW                             (FLOW_AW                   ),
    .RAM_DW                             ($bits(ram_info)           ),
    .DMA_AW                             (DMA_AW                    ),
    .BUF_ID_AW                          (BUF_ID_AW                 ) 
  )
Q5_timeout_manager_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_timeout                          (i_timeout                 ),
    .i_lkup_en                          (timeout_lkup_en           ),
    .o_timeout_req                      (timeout_req               ),
    .i_timeout_ack                      (timeout_ack               ),
    .o_timeout_flow_id                  (timeout_flow_id           ),
    .o_lock_timeout_info                (lock_timeout_info         ),
    .o_ram_twen                         (ram_twen                  ),
    .o_ram_taddr                        (ram_taddr                 ),
    .o_ram_twdata                       (ram_twdata                ),
    .i_ram_trdata                       (ram_trdata                ) 
);


//---------------------------------------------------------------------------------------
// ram表信息                                                                                    
//---------------------------------------------------------------------------------------
tdpram_ctrl_mod # (
    .CLOCKING_MODE                      ("common_clock"            ),//"common_clock", "independent_clock"
    .RAM_STYLE                          ("block"                   ),//"auto", "block", "distributed",
    .WWIDTH                             ($bits(ram_info)           ),
    .RWIDTH                             ($bits(ram_info)           ),
    .DEPTH                              (RAM_DP                    ),
    .READ_LATENCY_A                     (1                         ),
    .READ_LATENCY_B                     (1                         ),
    .ADDR_WIDTH_A                       ($clog2(RAM_DP)            ),
    .ADDR_WIDTH_B                       ($clog2(RAM_DP)            ) 
  )Q5_ram_info (
    .clka                               (i_sys_clk                 ),
    .rsta                               (0                         ),
    .wea                                (ram_wen                   ),
    .addra                              (ram_addr                  ),
    .dina                               (ram_wdata                 ),
    .douta                              (ram_rdata                 ),
    .clkb                               (i_sys_clk                 ),
    .rstb                               (0                         ),
    .web                                (ram_twen                  ),
    .addrb                              (ram_taddr                 ),
    .dinb                               (ram_twdata                ),
    .doutb                              (ram_trdata                ) 
  );

//---------------------------------------------------------------------------------------
// 缓存帧头信息                                                                                    
//---------------------------------------------------------------------------------------
assign head_info_wen = (st == S6_REQ_WR0R1 && head_info_full==0);

assign head_info_wdata.sop         = lock_head_rinfo.sop        ;
assign head_info_wdata.eop         = lock_head_rinfo.eop        ;
assign head_info_wdata.frame_state = lock_sfifo.frame_state     ;
assign head_info_wdata.dscp        = 6'd5                       ;
assign head_info_wdata.rev0        = 4'd0                       ;
assign head_info_wdata.msg_len     = lock_head_rinfo.msg_len    ;
assign head_info_wdata.dip         = lock_head_rinfo.sip        ;
assign head_info_wdata.sip         = lock_head_rinfo.dip        ;
assign head_info_wdata.rev1        = 19'd0                      ;
assign head_info_wdata.flow_id     = lock_head_rinfo.flow_id    ;
assign head_info_wdata.rev2        = 32'd0                      ;

//assign head_info_wdata = {
//                        lock_head_rinfo.sop,lock_head_rinfo.eop,lock_sfifo.frame_state,6'd5,4'd0,lock_head_rinfo.msg_len,
//                        lock_head_rinfo.sip,lock_head_rinfo.dip,
//                        11'd0,{(21-FLOW_AW){1'b0}},lock_head_rinfo.flow_id,
//                        32'd0 
//                     };

`ifndef SIM_MOD
ila_512b u_q5_packet (
    .clk        (i_sys_clk), // input wire clk
    
    .probe0     ({head_info_wdata, head_info_wen, lock_head_rinfo }) // input wire [255:0] probe0
);
`endif

xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (DFIFO_DW+DMA_AW           ),//32 ,
    .R_WIDTH                            (DFIFO_DW+DMA_AW           ),//32 ,
    .DEPTH                              (256                       ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("block"                   ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (10                        ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_Q5_head_info(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (head_info_wen             ),
    .i_din                              ({head_info_wdata, lock_head_rinfo.dma_saddr} ),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (i5_head_info_ren          ),
    .o_dout                             ({o5_head_info, o5_dma_phy_addr} ),
    .o_full                             (head_info_full            ),
    .o_empty                            (o5_head_info_empty        ),
    .o_prog_full                        (                          ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);

//---------------------------------------------------------------------------------------
// 缓存DMA地址索引号                                                                                    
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


xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (BUF_ID_AW                 ),//32 ,
    .R_WIDTH                            (BUF_ID_AW                 ),//32 ,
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
    .o_dout                             (fifo_buf_id               ),
    .o_full                             (fifo_buf_full             ),
    .o_empty                            (fifo_buf_empty            ),
    .o_prog_full                        (                          ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);
//---------------------------------------------------------------------------------------
// 超时判断                                                                                    
//---------------------------------------------------------------------------------------
localparam                          TIME_OUT                   = 32'd62500000;
logic [31:0]                        time_cnt=0;
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin
        time_cnt                        <= 'd0;
        o_buf_full                      <= 'd0;
    end else if (fifo_buf_full) begin
        time_cnt                        <= time_cnt == TIME_OUT ? time_cnt : time_cnt + 'd1;
        o_buf_full                      <= time_cnt == TIME_OUT ? 'd1 : 'd0;
    end else begin
        time_cnt                        <= 'd0;
        o_buf_full                      <= 'd0;
    end
end 



endmodule
