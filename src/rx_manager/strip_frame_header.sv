`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/28 14:47:46
// Design Name: 
// Module Name: strip_frame_header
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
/*
m_axis_tuser - 18bit
[11:0]:frame_len
[14:12]:lock_dscp
[15]:lock_port
[16]:lock_eop
[17]:lock_sop
*/
import pci_pkg::*;
module strip_frame_header#(
    parameter                           UW                         = 10    ,
    parameter                           F_AW                       = 10    ,
    parameter                           Q5_NUM                     = 1024  ,
    parameter                           DATA_WIDTH                 = 128   ,
    parameter                           KEEP_WIDTH                 = DATA_WIDTH/8
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    count_en_intf.soutput               count_en                   ,
    input                               i_rxlist_rst               ,

    input  [4:0]                        i_buf_full                 ,
    output logic [4:0]                  o_buf_full_timeout_dispen  ,

    // Slave AXIS input: full ethernet frame
    input  [DATA_WIDTH-1:0]             s_axis_tdata               ,
    input  [KEEP_WIDTH-1:0]             s_axis_tkeep               ,
    input                               s_axis_tvalid              ,
    output logic                        s_axis_tready              ,
    input                               s_axis_tlast               ,
    input  [UW-1:0]                     s_axis_tuser               ,//flow_id + port端口信息

    // Master AXIS output: UDP payload only
    output logic [DATA_WIDTH-1:0]       m_axis_tdata               ,
    output logic [KEEP_WIDTH-1:0]       m_axis_tkeep               ,
    output logic                        m_axis_tvalid              ,
    input                               m_axis_tready              ,
    output logic                        m_axis_tlast               ,
    output logic [DMA_RHEAD_W-1:0]      m_axis_tuser                
);

    localparam                          MAX_LEN                    = 16'd1600;
    localparam                          OFFSET_BYTE                = 6     ;

typedef enum logic [3:0] {
    S0_IDLE,
    S1_PASS,//透传
    //去帧头 6+6+2+20+8（dmac + smac + ip_header + udp_header) 
    S2_STRIP_HEADER0, //去帧头 6+6+2+ip_header[159:144]
    S3_STRIP_HEADER1, // ip_header[143:16]
    S4_STRIP_HEADER2, // ip_header[15:0] + udp_header + payload-6byte
    S5_PAYLOAD,       //取payload
    S6_EXCES_FRAME,   //超长帧
    S7_BUF_FULL_DISP, //超时丢弃
    S8_DONE
} state_t;

state_t st;
dma_rxhead rx_head;


logic [5:0]                 dscp;
logic [5:0]                 lock_dscp;
logic [11:0]                frame_len;
logic [2:0]                 ch;
logic                       lock_port;
logic                       lock_sop;
logic                       lock_eop;
logic [2:0]                 lock_frame_state=0;
logic [15:0]                lock_sip=0;
logic [15:0]                lock_dip=0;
logic [F_AW-1:0]            lock_flow_id;
logic [9:0]                 lock_seqcnt;
logic [3:0]                 src_msg_seq;
logic [9:0]                 src_frag_seq;
logic                       src_sop;
logic                       src_eop;
logic                       lock_seqcnt_valid;
logic                       seq_cnt_err;
logic [4:0]                 beat_bytes;//字节数
logic [11:0]                rxcnt;
logic [16:0]                lock_udp_len;           

logic                       buf_vld;
logic [OFFSET_BYTE*8-1:0]   buf_axis_tdata ;
logic [OFFSET_BYTE*1-1:0]   buf_axis_tkeep ;

logic [DATA_WIDTH-1:0]      axis_tdata ;
logic [KEEP_WIDTH-1:0]      axis_tkeep ;
logic                       axis_tvalid;
logic                       axis_tlast;
logic [(DATA_WIDTH + (OFFSET_BYTE*8))*8 -1 :0] concat_data;
logic [(KEEP_WIDTH + OFFSET_BYTE - 1):0]       concat_keep;
logic                       trans_en;//透传使能

logic                       flow_lkup_en;
logic [$clog2(TXLIST_DP)-1:0] flow_lkup_id;
logic [$clog2(Q5_NUM)-1:0]  q5_flow_id,lock_q5_flow_id=0;
logic                       q5_flow_id_valid;
logic                       q5_flow_lkup_ready;

initial begin
    axis_tvalid = 0;
    axis_tlast = 0;
    axis_tdata = 0;
    axis_tkeep = 0;
end


// tuser layout: [UW-1]=trans_en, [UW-2:UW-F_AW-1]=flow_id, [6:1]=dscp[5:0], [0]=port
// DSCP应从MAC tuser取，避免数据beat中VLAN标签/对齐差异导致dscp错误
assign dscp = s_axis_tuser[6:1];

// 输出寄存器可装入新拍：当前无有效输出，或下游本拍接收当前输出
wire out_free = !axis_tvalid || m_axis_tready;
// S8_DONE是刷出尾拍状态，不消费输入；必须反压，否则连续帧的下一帧首拍会在
// S8_DONE周期被误握手吞掉，导致下一帧S4/EOP与lock_seqcnt_valid整体错一拍。
// 同时受out_free反压：下游不接收时暂停接收输入，保持输出数据/tuser稳定。
assign s_axis_tready = (st != S0_IDLE) && (st != S8_DONE) && out_free;

assign beat_bytes = $countones(s_axis_tkeep);//计算keep 中有多少个字节

assign frame_len = rxcnt;


assign m_axis_tdata  = axis_tdata ;
assign m_axis_tkeep  = axis_tkeep ;
assign m_axis_tvalid = axis_tvalid;
assign m_axis_tlast  = axis_tlast ;

assign m_axis_tuser = rx_head;
assign rx_head.port       = lock_port;
assign rx_head.sop        = lock_sop;

// `ifndef SIM_MOD
assign rx_head.eop        = lock_eop;
// `else //去掉eop 构造 超时帧
// assign rx_head.eop        = 0;
// `endif 

assign rx_head.dscp       = lock_dscp;
// assign rx_head.buf_len    = (lock_dscp == PRI_Q5 || lock_dscp == PRI_Q6 || lock_dscp == PRI_Q7) ? lock_udp_len : {5'd0,frame_len};
assign rx_head.buf_len    = trans_en ? {5'd0,frame_len} : lock_udp_len;
assign rx_head.dip        = lock_dip;
assign rx_head.sip        = lock_sip;
localparam PAD_W = $clog2(TXLIST_DP)-$clog2(Q5_NUM);
assign rx_head.flow_id    = lock_dscp == 'd5 ? {{PAD_W{1'b0}},lock_q5_flow_id} : lock_flow_id ;
assign rx_head.frame_state= {trans_en,lock_frame_state[1], (!trans_en) ? seq_cnt_err : 1'b0};
assign rx_head.fdma_wsize = 'd0;

assign concat_data = {buf_axis_tdata, s_axis_tdata};
assign concat_keep = {buf_axis_tkeep, s_axis_tkeep};

//---------------------------------------------------------------------------------------
// 丢弃帧头 dmac + smac + type + ip_head + upd_head                                                                                  
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        st                              <= S0_IDLE;
    end else begin
        o_buf_full_timeout_dispen       <= 'd0;
        case (st)
            S0_IDLE: begin
                if (out_free) begin
                    if (m_axis_tready && s_axis_tvalid && i_buf_full[dscp[2:0]]) begin
                        st                  <= S7_BUF_FULL_DISP;
                    end else if (m_axis_tready && s_axis_tvalid && (s_axis_tuser[UW-1])) begin
                        st                  <= S1_PASS;
                    end else if (m_axis_tready && s_axis_tvalid &&
                                 (dscp != PRI_Q5 || q5_flow_lkup_ready)) begin
                        // Q5流表查询忙时暂停接收新Q5帧，避免短帧连续到来时漏查/串flow_id
                        st                  <= S2_STRIP_HEADER0;
                    end else begin
                        st                  <= S0_IDLE;
                    end
                    if(dscp == 3) begin
                        ch                  <= 'd1;
                    end else if(dscp == 5) begin
                        ch                  <= 'd2;
                    end else if(dscp == 6) begin
                        ch                  <= 'd3;
                    end else if(dscp == 7) begin
                        ch                  <= 'd4;
                    end else begin
                        ch                  <= 'd0;
                    end
                    lock_udp_len            <= 'd0;
                    trans_en                <= s_axis_tuser[UW-1];
                    lock_dscp               <= dscp;
                    lock_port               <= s_axis_tuser[0];
                    lock_flow_id            <= s_axis_tuser[UW-2:UW-F_AW-1];
                    lock_frame_state        <= 'd0;
                    // rxcnt                   <= m_axis_tready && s_axis_tvalid && (dscp < 'd5) ? 'd0 : KEEP_WIDTH;
                    rxcnt                   <= 'd0;
                    axis_tdata              <= 'd0;
                    axis_tkeep              <= 'd0;
                    axis_tlast              <= 'd0;
                    axis_tvalid             <= 'd0;

                    lock_sop                <= 'd0;
                    lock_eop                <= 'd0;

                    buf_axis_tdata          <= 'd0;
                    buf_axis_tkeep          <= 'd0;
                end
            end
            S1_PASS: begin //透传
                if (s_axis_tvalid && s_axis_tready) begin
                    lock_sop                <= 'd1;
                    lock_eop                <= 'd1;
                    lock_port               <= s_axis_tuser[0];
                    lock_flow_id            <= s_axis_tuser[UW-2:UW-F_AW-1];
                    lock_sip                <= rxcnt=='d16 ? s_axis_tdata[31:16] : lock_sip;
                    lock_dip                <= rxcnt=='d32 ? s_axis_tdata[127:112] : lock_dip;

                    if (rxcnt > MAX_LEN && s_axis_tlast==0) begin//超长帧
                        st                  <= S6_EXCES_FRAME;
                        axis_tdata          <= s_axis_tdata;
                        axis_tkeep          <= s_axis_tkeep;
                        axis_tlast          <= rxcnt > MAX_LEN ? 'd1 : 'd0;
                        axis_tvalid         <= 'd1;
                        lock_frame_state[1] <= 'd1;
                    end else begin
                        st                  <= s_axis_tlast ? S0_IDLE : S1_PASS;
                        axis_tdata          <= s_axis_tdata;
                        axis_tkeep          <= s_axis_tkeep;
                        axis_tlast          <= s_axis_tlast;
                        axis_tvalid         <= 'd1;
                    end
                    rxcnt                   <= rxcnt + beat_bytes;
                end else if (out_free) begin
                    axis_tvalid             <= 'd0;
                end
            end
            S2_STRIP_HEADER0: begin//去帧头 6+6+2+ip_header[159:144]
                if (s_axis_tvalid && s_axis_tready) begin
                    st                  <= S3_STRIP_HEADER1;
                    lock_dscp           <= dscp;
                end
            end
            S3_STRIP_HEADER1: begin // ip_header[143:16]
                if (s_axis_tvalid && s_axis_tready) begin
                    st                  <= S4_STRIP_HEADER2;
                    lock_sip            <= s_axis_tdata[31:16];
                end
            end
            S4_STRIP_HEADER2: begin// ip_header[15:0] + udp_header + payload-6byte
                if (s_axis_tvalid && s_axis_tready) begin
                    lock_dip            <= s_axis_tdata[127:112];
                    lock_sop            <= src_sop;
                    lock_eop            <= src_eop;
                    lock_udp_len        <= s_axis_tdata[79:64] - 'd8;
                    // if (s_axis_tdata[127:120] == Multi_dip_3byte && lock_dscp == PRI_Q5) begin//组播消息优先级为Q5
                        // st                  <= S7_BUF_FULL_DISP;
                        // axis_tvalid         <= 'd0;
                    // end else begin
                        // st                  <= s_axis_tlast && s_axis_tvalid && s_axis_tready ? S0_IDLE : S5_PAYLOAD;
                    // end
                    st                  <= s_axis_tlast ? S0_IDLE : S5_PAYLOAD;
                    axis_tdata          <= s_axis_tlast ? {s_axis_tdata[OFFSET_BYTE*8-1:0],{(DATA_WIDTH-OFFSET_BYTE*8){1'b0}}} : s_axis_tdata;
                    axis_tkeep          <= s_axis_tlast ? {s_axis_tkeep[OFFSET_BYTE-1:0],{(KEEP_WIDTH-OFFSET_BYTE){1'b0}}}  : s_axis_tkeep;
                    axis_tlast          <= s_axis_tlast;
                    axis_tvalid         <= s_axis_tlast ? 'd1 : 'd0;

                    buf_axis_tdata      <= s_axis_tdata[OFFSET_BYTE*8-1:0];
                    buf_axis_tkeep      <= s_axis_tkeep[OFFSET_BYTE-1:0];
                    // rxcnt                   <= s_axis_tlast && s_axis_tvalid && s_axis_tready ? $countones(s_axis_tkeep[OFFSET_BYTE-1:0]) : KEEP_WIDTH;
                    rxcnt               <= $countones(s_axis_tkeep[OFFSET_BYTE-1:0]);
                end
            end
            S5_PAYLOAD: begin
                if (s_axis_tvalid && s_axis_tready) begin
                    if(rxcnt > MAX_LEN && s_axis_tlast==0) begin
                        st                  <= S6_EXCES_FRAME;
                        axis_tlast          <= 'd1;
                        lock_frame_state[1] <= 'd1;
                    end else if(|concat_keep[OFFSET_BYTE-1:0]) begin
                        st                  <= s_axis_tlast ? S8_DONE : S5_PAYLOAD;
                        axis_tlast          <= 'd0;
                    end else begin
                        st                  <= s_axis_tlast ? S0_IDLE : S5_PAYLOAD;
                        axis_tlast          <= s_axis_tlast;
                    end
                    buf_axis_tdata          <= s_axis_tdata[OFFSET_BYTE*8-1:0];
                    buf_axis_tkeep          <= s_axis_tkeep[OFFSET_BYTE-1:0];

                    axis_tdata              <= concat_data[(DATA_WIDTH + OFFSET_BYTE*8 - 1):OFFSET_BYTE*8];
                    axis_tkeep              <= concat_keep[(KEEP_WIDTH + OFFSET_BYTE - 1):OFFSET_BYTE];
                    if (rxcnt == OFFSET_BYTE && s_axis_tlast) begin
                        rxcnt               <= $countones(concat_keep);
                    end else begin
                        // rxcnt               <= rxcnt + $countones(concat_keep[(KEEP_WIDTH + OFFSET_BYTE - 1):OFFSET_BYTE]);//旧数据6字节 + 新数据10字节
                        rxcnt               <= rxcnt + $countones(s_axis_tkeep);//旧数据6字节 + 新数据10字节
                    end
                    axis_tvalid             <= 1'b1;
                end else if (out_free) begin
                    axis_tvalid             <= 1'b0;
                end
            end
            S6_EXCES_FRAME: begin
                if (out_free) begin
                    axis_tlast              <= 'd0;
                    axis_tvalid             <= 'd0;
                    if (s_axis_tvalid)
                        st                  <= s_axis_tlast ? S0_IDLE : S6_EXCES_FRAME;
                end
            end
            S7_BUF_FULL_DISP: begin
                if (out_free) begin
                    if (s_axis_tvalid) begin
                        st                      <= s_axis_tlast ? S0_IDLE : S6_EXCES_FRAME;
                        o_buf_full_timeout_dispen[ch] <= s_axis_tlast;
                    end else begin
                        o_buf_full_timeout_dispen[ch] <= 'd0;
                    end
                end
            end
            S8_DONE:begin
                if (out_free) begin
                    st                      <= S0_IDLE;
                    axis_tlast              <= 'd1;
                    axis_tvalid             <= 'd1;
                    axis_tkeep              <= {buf_axis_tkeep,{(KEEP_WIDTH-OFFSET_BYTE){1'b0}}};
                    axis_tdata              <= {buf_axis_tdata,{(DATA_WIDTH-OFFSET_BYTE*8){1'b0}}};
                    // rxcnt                   <= rxcnt + $countones(buf_axis_tkeep);
                    rxcnt                   <= rxcnt;
                end
            end
            default: st                 <= S0_IDLE;
        endcase
    end
end
//---------------------------------------------------------------------------------------
// 查表seq cnt                                                                                    
//---------------------------------------------------------------------------------------
assign src_msg_seq  = s_axis_tdata[109:106];
assign src_frag_seq = s_axis_tdata[105:96];
assign src_sop      = s_axis_tdata[111];
assign src_eop      = s_axis_tdata[110];
assign lock_seqcnt  = src_frag_seq;
// 只在S4有效数据拍（beat2）到来时触发查表，避免长流/上游气泡时
// 状态机空转导致EOP与lock_seqcnt_valid错拍
assign lock_seqcnt_valid = (st == S4_STRIP_HEADER2) && s_axis_tvalid && s_axis_tready;

lkup_seqcnt # (
    .RAM_DW                             (16                        ),//{discard,active,msg_seq[3:0],frag_seq[9:0]}
    .RAM_DP                             (8192                      ) //这是流id 深度
  )
  lkup_seqcnt_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),

    .i_lkup_addr                        (lock_flow_id              ),
    .i_lkup_msgseq                      (src_msg_seq               ),
    .i_lkup_fragseq                     (src_frag_seq              ),
    .i_lkup_sop                         (src_sop                   ),
    .i_lkup_eop                         (src_eop                   ),
    .i_lkup_seqcnt_valid                (lock_seqcnt_valid         ),

    .o_seq_cnt_err                      (seq_cnt_err               )
  );

//---------------------------------------------------------------------------------------
// 单独查表流消息 id号                                                                                    
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        flow_lkup_en                <= 'd0;
        flow_lkup_id                <= 'd0;
    end else  begin
        flow_lkup_en                <= st == S2_STRIP_HEADER0 && s_axis_tvalid && s_axis_tready && lock_dscp == 'd5;
        flow_lkup_id                <= lock_flow_id;
    end
end

always@(posedge i_sys_clk) begin
    lock_q5_flow_id = q5_flow_id_valid ? q5_flow_id : lock_q5_flow_id;
end

rx_lkup_id # (
    .AW                                 ($clog2(TXLIST_DP)         ),//查表地址位宽
    .FLOW_NUM                           (Q5_NUM                    ) //输出结果地址位宽
) rxlist (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_txlist_rst                       (i_rxlist_rst              ),
    .i_lkup_en                          (flow_lkup_en              ),
    .i_lkup_id                          (flow_lkup_id              ),
    .o_lkup_ready                       (q5_flow_lkup_ready        ),
    .o_flow_id_valid                    (q5_flow_id_valid          ),
    .o_flow_id                          (q5_flow_id                ) 
  );

//---------------------------------------------------------------------------------------
// 统计                                                                                    
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    count_en.q0_rframe_cnt_en           <= st == S1_PASS && trans_en && s_axis_tvalid && s_axis_tready && s_axis_tlast;
    count_en.q3_rframe_cnt_en           <= st == S5_PAYLOAD && dscp == PRI_Q3 && s_axis_tvalid && s_axis_tready && s_axis_tlast;
    count_en.q5_rframe_cnt_en           <= st == S5_PAYLOAD && dscp == PRI_Q5 && s_axis_tvalid && s_axis_tready && s_axis_tlast;
    count_en.q6_rframe_cnt_en           <= st == S5_PAYLOAD && dscp == PRI_Q6 && s_axis_tlast && s_axis_tvalid && s_axis_tready;
    count_en.q7_rframe_cnt_en           <= st == S5_PAYLOAD && dscp == PRI_Q7 && s_axis_tlast && s_axis_tvalid && s_axis_tready;
    count_en.q5_rxiu_cnt_en             <= st == S5_PAYLOAD && dscp == PRI_Q5 && s_axis_tlast && s_axis_tvalid && s_axis_tready && lock_sop;
    count_en.tatol_rframe_cnt_en        <= st == S0_IDLE && m_axis_tready && s_axis_tvalid;

    count_en.q0_bufful_dsip_en          <= st == S0_IDLE && m_axis_tready && s_axis_tvalid && i_buf_full[0];
    count_en.q3_bufful_dsip_en          <= st == S0_IDLE && m_axis_tready && s_axis_tvalid && i_buf_full[1];
    count_en.q5_bufful_dsip_en          <= st == S0_IDLE && m_axis_tready && s_axis_tvalid && i_buf_full[2];
    count_en.q6_bufful_dsip_en          <= st == S0_IDLE && m_axis_tready && s_axis_tvalid && i_buf_full[3];
    count_en.q7_bufful_dsip_en          <= st == S0_IDLE && m_axis_tready && s_axis_tvalid && i_buf_full[4];

    // count_en.q5_multi_dsip_en           <= st == S4_STRIP_HEADER2 && s_axis_tdata[127:120] == Multi_dip_3byte && lock_dscp == PRI_Q5;

end


endmodule
