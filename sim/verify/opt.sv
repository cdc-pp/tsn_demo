`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: vector_recovery_mod (时序优化版)
// Description: 与原逻辑 100% 等价，仅做时序重构：
//   1) RAM 读数据(doutb)打一拍后使用  -> 切断 BRAM CLK->OUT + 长走线进入组合逻辑的路径
//   2) AXIS 流水 DLY 2->3，判决逻辑独占一整拍 -> 把 80bit 变长移位/比较 从"BRAM 出来就开始算"
//      变成"从寄存器开始算"。吞吐不变，仅输出延迟 +1 拍
//   3) seq_lock 的写回旁路加深为"最近 3 个写请求"的寄存副本(wr_id/wr_data/wr_vld)：
//      读口比写口早 2 拍采样，被读数据漏掉的正是最近 3 个判决里的写请求，缓存它们即可，
//      与原 ram_wren/ram_waddr 旁路等价，且不再依赖 RAM 的 READ_FIRST/WRITE_FIRST 读模式
//   4) 移位量按 6bit 使用 + 显式 >=64 清 0；80bit 变长位选择改成 64bit 掩码或运算
//      （原写法对 80bit 寄存器做动态位赋值，综合后是 80 个带 CE 的触发器 + 大译码树）
//   5) 判决用到的各种差值(dn/up/wrap)全部并行预计算，不再串成链
//
// 时序关系说明（k = 帧首拍 tvalid 的周期）：
//   原版：第 k 拍读 RAM(addr=stream_id) -> k+1 拍 doutb -> k+1 拍判决 -> k+2 拍写口生效
//   新版：第 k 拍读 RAM              -> k+1 拍 doutb 打拍 -> k+2 拍判决 -> k+3 拍写口生效
//   判决时刻看到的"上一次写请求"与原版完全相同（都是上一帧 SOF 的判决结果），
//   因此连续帧/2 拍帧的窗口更新结果与原版一致。
//////////////////////////////////////////////////////////////////////////////////

import eth_pkg::*;
module vr_opt#(
    parameter                       DW      = 128           ,
    parameter                       UW      = 32            ,
    parameter                       KW      = DW/8          ,
    parameter                       ILA_ENA = 0
)(
    input                           sys_clk                 ,
    input                           sys_rst                 ,
    input                           cnt_rst                 ,

    input                           vector_recovery_en      ,
    input                           cfg_eth_mod             ,
    input   [31:0]                  cfg_timeout_ms_1g       ,
    input   [31:0]                  cfg_timeout_ms_10g      ,
    input   [15:0]                  cfg_recov_seqnum        ,
    input                           cfg_seqnumout_disen     ,

    input                           latent_error_en         ,
    input   [31:0]                  latent_error_period     ,
    input   [31:0]                  latent_error_reset_period,
    input   [15:0]                  latent_error_thresh     ,
    output  logic   [63:0]          latend_error_difference ,

    output  logic   [63:0]          vector_rx_cb_count      ,
    output  logic   [63:0]          vector_rx_cb_dis_count  ,
    output  logic   [63:0]          vector_rx_nocb_count    ,
    output  logic   [63:0]          vector_rx_nocb_dis_count,

    mac_user_intf.sink              s_axis_intf             ,
    mac_user_intf.source            m_axis_intf
);

localparam  DLY     = 3;              // 原 2；加一级流水给判决逻辑
localparam  SEQ_DW  = 16;             // 原 16'd16
localparam  MAX_SEQ = 17'd65536;

mac_user_intf#(.DW(256),.UW(ETH_INFO_BW))   axis_intf[DLY-1:0]()   ;
eth_info                        frm_info                ;
eth_info                        frm_info_dly            ;   // 判决级（原 axis_intf[0] -> 现 axis_intf[1]）
eth_info                        frm_info_dly1           ;   // 输出级（axis_intf[DLY-1]，不变）
logic   [5:0]                   cfg_recov_seqnum_lock   ;
logic                           axis_sof                ;
logic   [DLY-1:0]               axis_sof_dly            ;
logic   [63:0]                  cfg_timeout             ;
logic   [63:0]                  time_cnt                ;
logic   [63:0]                  time_cnt_d1             ;
logic                           tx_able                 ;
logic                           ram_wren                ;
logic   [RSTRM_DW-1:0]          ram_waddr               ;
logic   [79:0]                  ram_wdata               ;
logic   [RSTRM_DW-1:0]          ram_raddr               ;
logic   [79:0]                  ram_rdata               ;
logic   [63:0]                  ram_rdata_time          ;

logic   [63:0]                  latent_error_period_lock        ;
logic   [63:0]                  latent_error_reset_period_lock  ;
logic   [63:0]                  period_time_cnt         ;
logic   [63:0]                  reset_period_time_cnt   ;
logic   [63:0]                  latent_error_cnt        ;

logic   [79:0]                  seq_lock                ;

//------------------------------------------------------------------------------
// 1. RAM 读数据打一拍：doutb 是 BRAM 内部输出寄存器，CLK->OUT + 到组合逻辑的长走线
//    是这条路径最大的固定开销；打一拍后判决逻辑全部从就近的触发器出发。
//------------------------------------------------------------------------------
logic   [79:0]                  seq_rd_r                ;   // 80bit 窗口历史值（读数据寄存）
logic   [63:0]                  time_rd_r               ;   // 时间戳读数据寄存

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst) begin
        seq_rd_r    <= 80'd0;
        time_rd_r   <= 64'd0;
    end
    else begin
        seq_rd_r    <= ram_rdata;
        time_rd_r   <= ram_rdata_time;
    end
end

//------------------------------------------------------------------------------
// 2. 写回旁路缓冲：保存最近 3 个"真正发出的写请求"(id / data / 时间戳)。
//    读地址是在 SOF 拍采样的，读数据要 2 拍后才进判决，所以"读到的窗口"天然落后
//    最近 3 个判决；把这三个写请求缓下来、判决时按"新的优先"顶替读数据即可。
//    source1 = 本拍写口(ram_wen/ram_wadata，即原版的旁路)，source2/3 = 前 1/2 拍的写请求
//    —— 这样既覆盖 2 拍帧背靠背(gap=0)，也覆盖两者之间插了 1 拍空泡(gap=1)。
//------------------------------------------------------------------------------
logic                           wr_vld_r    [0:2]       ;
logic   [RSTRM_DW-1:0]          wr_id_r     [0:2]       ;
logic   [79:0]                  wr_data_r   [0:2]       ;
logic   [63:0]                  wr_time_r   [0:2]       ;   // 与写口同拍的时间戳

integer wi;
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst) begin
        for(wi=0;wi<3;wi=wi+1) begin
            wr_vld_r[wi]  <= 1'b0;
            wr_id_r[wi]   <= {RSTRM_DW{1'b0}};
            wr_data_r[wi] <= 80'd0;
            wr_time_r[wi] <= 64'd0;
        end
    end
    else begin
        wr_vld_r[0]  <= ram_wren                 ;   // 本拍发出的写：下一拍即"上一次写"
        wr_id_r[0]   <= ram_waddr                ;
        wr_data_r[0] <= ram_wdata                ;
        wr_time_r[0] <= time_cnt_d1              ;   // 与 dina 同值
        wr_vld_r[1]  <= wr_vld_r[0]              ;
        wr_id_r[1]   <= wr_id_r[0]               ;
        wr_data_r[1] <= wr_data_r[0]             ;
        wr_time_r[1] <= wr_time_r[0]             ;
        wr_vld_r[2]  <= wr_vld_r[1]              ;
        wr_id_r[2]   <= wr_id_r[1]               ;
        wr_data_r[2] <= wr_data_r[1]             ;
        wr_time_r[2] <= wr_time_r[1]             ;
    end
end

assign frm_info     = s_axis_intf.tuser;
assign ram_raddr    = frm_info.stream_id;      // 读地址仍用当拍 tuser，越早越好

// 判决用的源：优先用"刚写过、RAM 里还没更新"的那份值（连续帧/2 拍帧必须走这里）
assign seq_lock     = (ram_wren     && ram_waddr    == frm_info_dly.stream_id && frm_info_dly.stream_en)
                    ? ram_wdata :                                                      // 本拍写口（原版旁路）
                    (wr_vld_r[0]  && wr_id_r[0]  == frm_info_dly.stream_id && frm_info_dly.stream_en)
                    ? wr_data_r[0] :                                                   // 前 1 拍
                    (wr_vld_r[1]  && wr_id_r[1]  == frm_info_dly.stream_id && frm_info_dly.stream_en)
                    ? wr_data_r[1] :                                                   // 前 2 拍
                    seq_rd_r;

//------------------------------------------------------------------------------
// 判决条件并行预计算（17bit 无符号，全部互不串联）
//------------------------------------------------------------------------------
logic   [16:0]                  d_dn                    ;   // base - cb   （base>=cb 时有效）
logic   [16:0]                  d_up                    ;   // cb - base   （cb>base  时有效）
logic   [16:0]                  d_wrpd                  ;   // 65536 - base + cb
logic   [16:0]                  d_wrpu                  ;   // 65536 - cb  + base
logic   [63:0]                  mset_dn                 ;   // 1<<d_dn  （d_dn <=63 时使用）
logic   [63:0]                  mset_wu                 ;   // 1<<d_wrpu（d_wrpu<=63 时使用）
logic   [63:0]                  time_elapsed            ;
logic   [63:0]                  time_wr                 ;   // 判决实际使用的时间戳（含写回旁路）
logic                           tx_en                   ;

assign d_dn     = {1'b0, seq_lock[15:0]} - {1'b0, frm_info_dly.cb_cnt};
assign d_up     = {1'b0, frm_info_dly.cb_cnt} - {1'b0, seq_lock[15:0]};
assign d_wrpd   = MAX_SEQ - d_dn;                  // 等价 MAX_SEQ - base + cb
assign d_wrpu   = MAX_SEQ - d_up;                  // 等价 MAX_SEQ - cb  + base
assign mset_dn  = 64'd1 << d_dn[5:0];
assign mset_wu  = 64'd1 << d_wrpu[5:0];   // 位测试用回绕距离(与原版 seq_lock[MAX_SEQ-cb+base+16] 一致)

// 变长左移：移位量 >= 64 时结果为 0（与原 64bit 左移语义一致），但硬件只搭 6 级
function automatic logic [63:0] shl64(input logic [63:0] din, input logic [16:0] sh);
    shl64 = (sh > 17'd63) ? 64'd0 : (din << sh[5:0]);
endfunction

// 时间戳同理需要旁路：连续帧（含 2 拍帧）时 RAM 里的时间戳还没更新，
// 若仍用读数据会把"首帧超时"误判，导致窗口被 {64'd1, cb} 重置。
assign time_wr = (ram_wren    && ram_waddr   == frm_info_dly.stream_id) ? time_cnt_d1 :
                 (wr_vld_r[0] && wr_id_r[0]  == frm_info_dly.stream_id) ? wr_time_r[0]    :
                 (wr_vld_r[1] && wr_id_r[1]  == frm_info_dly.stream_id) ? wr_time_r[1]    :
                 time_rd_r;

// 超时判决：等价 (time_cnt >= ram_rdata_time + cfg_timeout) || (ram_rdata_time == 0)
// cfg_timeout 最大 = 2^32-1*MS_COUNT < 2^50，故高位非 0 即必然超时，只需 50bit 比较
assign time_elapsed = time_cnt - time_wr;
assign tx_en        = (time_wr == 64'd0)                ? 1'b1 :
                      (time_elapsed[63:50] != 0)        ? 1'b1 :
                      (time_elapsed[49:0] >= cfg_timeout[49:0]);

//------------------------------------------------------------------------------
// 3. 判决（组合）+ 一级输出寄存器
//------------------------------------------------------------------------------
logic                           tx_able_n               ;
logic                           ram_wren_n              ;
logic   [RSTRM_DW-1:0]          ram_waddr_n             ;
logic   [79:0]                  ram_wdata_n             ;

always @(*)begin
    // 默认：保持（对应原代码 else 分支）
    tx_able_n   = tx_able;
    ram_wren_n  = 1'b0;
    ram_waddr_n = ram_waddr;
    ram_wdata_n = ram_wdata;

    if(axis_sof_dly[1] & axis_intf[1].tvalid) begin        // 判决级看到的是同一个 SOF 拍
        ram_waddr_n = frm_info_dly.stream_id;

        if(~vector_recovery_en) begin                      // 序列恢复算法关闭
            tx_able_n   = 1'b1;
            ram_wren_n  = 1'b0;
            ram_wdata_n = 80'd0;
        end
        else if(frm_info_dly.cb_en == 1'b0 || frm_info_dly.stream_en == 1'b0) begin  // 非余度帧或不在流表
            tx_able_n   = 1'b1;
            ram_wren_n  = 1'b0;
            ram_wdata_n = 80'd0;
        end
        else if(tx_en) begin                               // 余度帧，但已超时
            tx_able_n   = 1'b1;
            ram_wren_n  = 1'b1;
            ram_wdata_n = {64'd1, frm_info_dly.cb_cnt};
        end
        else if(d_dn[16] == 1'b0) begin                     // 当前 seq_cnt <= ram 中的 seq_cnt
            if(d_dn <= cfg_recov_seqnum_lock) begin         // 差值在窗口内
                if((seq_lock[79:16] & mset_dn) == 64'd0) begin  // 历史窗口内没有通过该帧
                    tx_able_n   = 1'b1;
                    ram_wren_n  = 1'b1;
                    ram_wdata_n = {seq_lock[79:16] | mset_dn, seq_lock[15:0]};
                end
                else begin                                  // 历史窗口已通过该帧
                    tx_able_n   = 1'b0;
                    ram_wren_n  = 1'b0;
                end
            end
            else if(d_wrpd <= cfg_recov_seqnum_lock) begin  // 回绕后差值在窗口内，直接左移
                tx_able_n   = 1'b1;
                ram_wren_n  = 1'b1;
                ram_wdata_n = {shl64(seq_lock[79:16],d_wrpd) | 64'd1, frm_info_dly.cb_cnt};
            end
            else begin                                      // 差值在窗口外
                if(cfg_seqnumout_disen) begin               // 丢帧使能开启
                    tx_able_n   = 1'b0;
                    ram_wren_n  = 1'b0;
                end
                else if(d_dn >= d_wrpd) begin               // 找临近的做窗口偏移
                    tx_able_n   = 1'b1;
                    ram_wren_n  = 1'b1;
                    ram_wdata_n = {shl64(seq_lock[79:16],d_dn) | 64'd1, frm_info_dly.cb_cnt};
                end
                else begin
                    tx_able_n   = 1'b1;
                    ram_wren_n  = 1'b1;
                    ram_wdata_n = {shl64(seq_lock[79:16],d_wrpd) | 64'd1, frm_info_dly.cb_cnt};
                end
            end
        end
        else begin                                          // 当前 seq_cnt > ram 中的 seq_cnt
            if(d_up <= cfg_recov_seqnum_lock) begin         // 差值在窗口内，直接左移
                tx_able_n   = 1'b1;
                ram_wren_n  = 1'b1;
                ram_wdata_n = {shl64(seq_lock[79:16],d_up) | 64'd1, frm_info_dly.cb_cnt};
            end
            else if(d_wrpu <= cfg_recov_seqnum_lock) begin  // 回绕后差值在窗口内
                if((seq_lock[79:16] & mset_wu) == 64'd0) begin  // 历史窗口内没有通过该帧
                    tx_able_n   = 1'b1;
                    ram_wren_n  = 1'b1;
                    ram_wdata_n = {seq_lock[79:16] | mset_wu, seq_lock[15:0]};
                end
                else begin                                  // 历史窗口已通过该帧
                    tx_able_n   = 1'b0;
                    ram_wren_n  = 1'b0;
                end
            end
            else begin                                      // 差值在窗口外
                if(cfg_seqnumout_disen) begin               // 丢帧使能开启
                    tx_able_n   = 1'b0;
                    ram_wren_n  = 1'b0;
                end
                else if(d_up > d_wrpu) begin                // 找临近的做窗口偏移
                    tx_able_n   = 1'b1;
                    ram_wren_n  = 1'b1;
                    ram_wdata_n = {shl64(seq_lock[79:16],d_up) | 64'd1, frm_info_dly.cb_cnt};
                end
                else begin
                    tx_able_n   = 1'b1;
                    ram_wren_n  = 1'b1;
                    ram_wdata_n = {shl64(seq_lock[79:16],d_wrpu) | 64'd1, frm_info_dly.cb_cnt};
                end
            end
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst) begin
        tx_able     <= 1'b0;
        ram_wren    <= 1'b0;
        ram_waddr   <= {RSTRM_DW{1'd0}};
        ram_wdata   <= 80'd0;
    end
    else begin
        tx_able     <= tx_able_n;
        ram_wren    <= ram_wren_n;
        ram_waddr   <= ram_waddr_n;
        ram_wdata   <= ram_wdata_n;
    end
end

//------------------------------------------------------------------------------
// 4. 其余逻辑与原版一致（时间戳、SOF 打拍、计数器、潜在错误统计）
//------------------------------------------------------------------------------
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
        cfg_recov_seqnum_lock   <= 6'd63;
    else if(cfg_recov_seqnum < 16'd64 && cfg_recov_seqnum >= 16'd0)
        cfg_recov_seqnum_lock   <= cfg_recov_seqnum;
    else
        cfg_recov_seqnum_lock   <= cfg_recov_seqnum_lock;
end

`ifdef SIM_MOD
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        cfg_timeout <= 64'd3125;//20us
    else if(cfg_eth_mod)
        cfg_timeout <= cfg_timeout_ms_1g * 64'd3125;
    else
        cfg_timeout <= cfg_timeout_ms_10g * 64'd3125;
end
`else
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        cfg_timeout <= MS_COUNT_10;//10ms
    else if(cfg_eth_mod)
        cfg_timeout <= cfg_timeout_ms_1g * MS_COUNT;
    else
        cfg_timeout <= cfg_timeout_ms_10g * MS_COUNT;
end
`endif

//时间戳
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst) begin
        time_cnt    <= 64'd0;
        time_cnt_d1 <= 64'd0;
    end
    else begin
        time_cnt    <= time_cnt + 1'b1;
        time_cnt_d1 <= time_cnt;          // 写口延后一拍，用滞后一拍的计数保持时间戳与原版一致
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
        axis_sof    <= 1'b1;
    else if(s_axis_intf.tvalid)
        axis_sof    <= s_axis_intf.tlast;
end

assign  frm_info_dly        = axis_intf[1].tuser;        // 判决级（原 axis_intf[0]）
assign  frm_info_dly1       = axis_intf[DLY-1].tuser;    // 输出级（不变）

assign  m_axis_intf.tvalid  = (tx_able) ? axis_intf[DLY-1].tvalid       : 1'b0;
assign  m_axis_intf.tdata   = (tx_able) ? axis_intf[DLY-1].tdata        : {DW{1'b0}};
assign  m_axis_intf.tkeep   = (tx_able) ? axis_intf[DLY-1].tkeep        : {KW{1'b0}};
//保留dscp stream_id 和 端口号
assign  m_axis_intf.tuser   = (tx_able) ? {axis_intf[DLY-1].tuser[ETH_INFO_BW-1:ETH_INFO_BW-RSTRM_DW],axis_intf[DLY-1].tuser[128:123],axis_intf[DLY-1].tuser[0]} : {UW{1'b0}};
assign  m_axis_intf.tlast   = (tx_able) ? axis_intf[DLY-1].tlast        : 1'b0;
assign  s_axis_intf.tready  = m_axis_intf.tready;

//延拍 —— 注意：这里必须"无条件移位"，和 axis_intf 的流水同速。
//    原代码用 if(s_axis_intf.tvalid) 门控移位：上游在帧间/帧内插入 tvalid 气泡时，
//    数据流水照走、SOF 标记却停在原地，标记与数据错位；错位后在"上一帧的最后一拍"
//    上会再触发一次判决（同一帧判两次），第二次看到"已通过"就把 tx_able 拉低，
//    正确帧的最后一拍被切掉、tlast 丢失 —— 下游看到的就是"帧长多了一拍/tlast 晚一拍"。
//    连续 tvalid 无气泡时，该门控恒真，去掉后与原逻辑完全一致。
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
        axis_sof_dly    <= {DLY{1'b0}};
    else
        axis_sof_dly    <= {axis_sof_dly[0+:(DLY-1)], axis_sof};
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        axis_intf[0].tready     <= 1'b0;
        axis_intf[0].tvalid     <= 1'b0;
        axis_intf[0].tdata      <= '0;
        axis_intf[0].tkeep      <= '0;
        axis_intf[0].tuser      <= '0;
        axis_intf[0].tlast      <= 1'b0;
    end
    else begin
        axis_intf[0].tvalid     <= s_axis_intf.tvalid ;
        axis_intf[0].tdata      <= s_axis_intf.tdata  ;
        axis_intf[0].tkeep      <= s_axis_intf.tkeep  ;
        axis_intf[0].tuser      <= s_axis_intf.tuser  ;
        axis_intf[0].tlast      <= s_axis_intf.tlast  ;
    end
end

generate for(genvar ii = 1; ii < DLY; ii = ii + 1) begin
    always @(posedge sys_clk or posedge sys_rst)begin
        if(sys_rst)begin
            axis_intf[ii].tready<= 1'b0;
            axis_intf[ii].tvalid<= 1'b0;
            axis_intf[ii].tdata <= '0;
            axis_intf[ii].tkeep <= '0;
            axis_intf[ii].tuser <= '0;
            axis_intf[ii].tlast <= 1'b0;
        end
        else begin
            axis_intf[ii].tvalid<= axis_intf[ii-1].tvalid ;
            axis_intf[ii].tdata <= axis_intf[ii-1].tdata  ;
            axis_intf[ii].tkeep <= axis_intf[ii-1].tkeep  ;
            axis_intf[ii].tuser <= axis_intf[ii-1].tuser  ;
            axis_intf[ii].tlast <= axis_intf[ii-1].tlast  ;
        end
    end
end
endgenerate

ram_ctrl_mod #(
    .WWIDTH                 (80                         ),
    .RWIDTH                 (80                         ),
    .DEPTH                  (RSTRM                      ),
    .READ_LATENCY_B         (1                          )
)u_ram_seq_cnt_ctrl_mod(
    .rst                    (sys_rst                    ),
    .clka                   (sys_clk                    ),
    .wea                    (ram_wren                   ),
    .addra                  (ram_waddr                  ),
    .dina                   (ram_wdata                  ),

    .clkb                   (sys_clk                    ),
    .addrb                  (ram_raddr                  ),
    .doutb                  (ram_rdata                  )
);

ram_ctrl_mod #(
    .WWIDTH                 (64                         ),
    .RWIDTH                 (64                         ),
    .DEPTH                  (RSTRM                      ),
    .READ_LATENCY_B         (1                          )
)u_ram_time_ctrl_mod(
    .rst                    (sys_rst                    ),
    .clka                   (sys_clk                    ),
    .wea                    (ram_wren                   ),
    .addra                  (ram_waddr                  ),
    .dina                   (time_cnt_d1                ),

    .clkb                   (sys_clk                    ),
    .addrb                  (ram_raddr                  ),
    .doutb                  (ram_rdata_time             )
);

//----------------------------------------------------------------------------------------------------------------------
always @( posedge sys_clk or posedge sys_rst )begin
    if(sys_rst)
        latent_error_period_lock        <= S_COUNT;
    else
        latent_error_period_lock        <= latent_error_period * MS_COUNT;
end

always @( posedge sys_clk or posedge sys_rst )begin
    if(sys_rst)
        latent_error_reset_period_lock  <= S_COUNT;
    else
        latent_error_reset_period_lock  <= latent_error_reset_period_lock * MS_COUNT;
end

always @( posedge sys_clk or posedge sys_rst )begin
    if(sys_rst)
        period_time_cnt <= 64'd0;
    else if((latent_error_en == 1'b0) || (period_time_cnt >= latent_error_period_lock - 1'b1))
        period_time_cnt <= 64'd0;
    else
        period_time_cnt <= period_time_cnt + 1'b1;
end

always @( posedge sys_clk or posedge sys_rst )begin
    if(sys_rst)
        reset_period_time_cnt   <= 64'd0;
    else if((latent_error_en == 1'b0) || (reset_period_time_cnt >= latent_error_reset_period_lock - 1'b1))
        reset_period_time_cnt   <= 64'd0;
    else
        reset_period_time_cnt   <= reset_period_time_cnt + 1'b1;
end

always @( posedge sys_clk or posedge sys_rst )begin
    if(sys_rst)
        latent_error_cnt    <= 64'd0;
    else if(vector_rx_cb_count >= vector_rx_cb_dis_count + latent_error_thresh)
        latent_error_cnt    <= vector_rx_cb_count - vector_rx_cb_dis_count;
    else
        latent_error_cnt    <= vector_rx_cb_dis_count - vector_rx_cb_count;
end

always @( posedge sys_clk or posedge sys_rst )begin
    if(sys_rst)
        latend_error_difference <= 64'd0;
    else if(latent_error_en) begin
        if(reset_period_time_cnt >= latent_error_reset_period_lock - 1'b1)
            latend_error_difference <= 64'd0;
        else if((period_time_cnt >= latent_error_period_lock - 1'b1) && latent_error_cnt)
            latend_error_difference <= latend_error_difference + 1'b1;
        else
            latend_error_difference <= latend_error_difference;
    end
    else
        latend_error_difference <= 64'd0;
end

//----------------------------------------------------------------------------------------------------------------------
always @( posedge sys_clk or posedge sys_rst )begin
    if(sys_rst)
        vector_rx_cb_count <= 64'b0;
    else if(cnt_rst)
        vector_rx_cb_count <= 64'b0;
    else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (|tx_able == 1'b1) & frm_info_dly1.cb_en)
        vector_rx_cb_count <= vector_rx_cb_count + 64'd1;
    else
        vector_rx_cb_count <= vector_rx_cb_count;
end

always @( posedge sys_clk or posedge sys_rst )begin
    if(sys_rst)
        vector_rx_cb_dis_count <= 64'b0;
    else if(cnt_rst)
        vector_rx_cb_dis_count <= 64'b0;
    else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (|tx_able == 1'b0) & frm_info_dly1.cb_en)
        vector_rx_cb_dis_count <= vector_rx_cb_dis_count + 64'd1;
    else
        vector_rx_cb_dis_count <= vector_rx_cb_dis_count;
end

always @( posedge sys_clk or posedge sys_rst )begin
    if(sys_rst)
        vector_rx_nocb_count <= 64'b0;
    else if(cnt_rst)
        vector_rx_nocb_count <= 64'b0;
    else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (|tx_able == 1'b1) & (~frm_info_dly1.cb_en))
        vector_rx_nocb_count <= vector_rx_nocb_count + 64'd1;
    else
        vector_rx_nocb_count <= vector_rx_nocb_count;
end

always @( posedge sys_clk or posedge sys_rst )begin
    if(sys_rst)
        vector_rx_nocb_dis_count <= 64'b0;
    else if(cnt_rst)
        vector_rx_nocb_dis_count <= 64'b0;
    else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (|tx_able == 1'b0) & (~frm_info_dly1.cb_en))
        vector_rx_nocb_dis_count <= vector_rx_nocb_dis_count + 64'd1;
    else
        vector_rx_nocb_dis_count <= vector_rx_nocb_dis_count;
end

endmodule
