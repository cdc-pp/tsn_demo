`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/22 11:42:23
// Design Name: 
// Module Name: udp_tx_ctrl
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
    0                   1                   2                   3
    0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
   +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
   |Version|  IHL  |Type of Service|          Total Length         |
   +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
   |         Identification        |Flags|      Fragment Offset    |
   +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
   |  Time to Live |    Protocol   |         Header Checksum       |
   +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
   |                       Source Address                          |
   +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
   |                    Destination Address                        |
   +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
   |                    Options                    |    Padding    |
   +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+

1、Version（版本）	4	IPv4 固定为 4
2、IHL（首部长度）	4	以 4 字节为单位；范围 5~15
3、DSCP + ECN（服务类型，原 TOS）	8	DSCP (6bit) 差分服务；ECN (2bit) 显式拥塞通知
4、Total Length（总长度）	16	IP 首部 + IP 数据，最大 65535 字节
5、Identification（标识）	16	分片重组标记
同一个源 IP + 目的 IP + 协议的报文，属于同一个流；不分片报文、分片报文组，ID 相同；不同报文（新报文）ID 一般递增
同一个报文产生的多个分片 → **ID 不变**
6、Flags（标志位）	3	bit0 保留；bit1 DF 不分片；bit2 MF 还有分片
DF: 1 -- 不分片  0 -- 分片报文
MF: 1 -- 表示后面“还有分片”  0 -- 表示最后一个分片

7、Fragment Offset（分片偏移）	13	以 8 字节为单位
举例
TU=1500，IP 头 20 字节 → 每个分片最大数据载荷 = 1480 字节（必须是 8 字节对齐！）
- 分片 0：数据 0~1479 字节，Offset = 0，MF=1
- 分片 1：数据 1480~2959 字节，Offset = 1480/8 = 185，MF=1
- 分片 2：数据 2960~3500 字节，Offset = 2960/8 = 370，MF=0

8、TTL（生存时间）	8	每经过一台路由器 - 1，到 0 丢弃
9、Protocol（上层协议号）	8	1=ICMP，6=TCP，17=UDP
10、Header Checksum（首部校验和）	16	仅校验 IP 头部
11、Source IP Address（源地址）	32	源 IPv4
12、Destination IP Address（目的地址）	32	目的 IPv4
13、Options + Padding（选项 + 填充）	可变	0~40 字节，4 字节对齐

*/

import eth_pkg::*;
import pci_pkg::*;

module udp_tx_ctrl#(
    parameter                           RAM_DEPTH                  = 2048   ,//dma cache 模块ram的深度
    parameter                           RAM_AW                     = 10      //ram 位宽
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,

    input               [47:0]          i_smac                     ,
    input               [47:0]          i_dmac                     ,
    input               [15:0]          i_h16_ip                   ,//高16bit 默认 192.168
    input                               i_txlist_rst               ,
    input               [1:0]           i_txport_en                ,//0--0端口使能 1--1端口使能
    input               [15:0]          i_udp_dport                ,
    count_en_intf.soutput               count_en                   ,
    //dma数据
    input                               i_sfifo_empty              ,
    output logic                        o_sfifo_ren                ,
    input             [DMA_CACHE_BW-1:0]i_sfifo_rdata              ,
    input               [DMA_DW-1:0]    i_ram_rdata                ,
    output logic        [RAM_AW-1:0]    o_ram_raddr               ,
    output logic                        o_txbuf_done               ,//一个buf发送完成信号，一个脉冲
    //发送数据
    input                               i5_tready                  ,//Q5反压信号
    input                               m_axis_tready              ,
    output logic                        m_axis_tvalid              ,
    output logic        [DMA_DW-1:0]    m_axis_tdata               ,
    output logic        [DMA_DW/8-1:0]  m_axis_tkeep               ,
    output logic        [VLAN_INFO_BW-1:0]m_axis_tuser             ,
    output logic                        m_axis_tlast                

);

//---------------------------------------------------------------------------------------
// UDP 查表结构体                                                                                    
//---------------------------------------------------------------------------------------
typedef struct packed {
    logic [ 3:0]                msg_seq ;
    logic [ 9:0]                frag_seq;//UDP SEQ
    logic                       msg_open;
    logic [20:0]                msg_remain;//整条消息剩余字节数(跨32K缓存)
} udp_lkup_info;

localparam SEQ_OFFSET_AW = $bits(udp_lkup_info);

udp_lkup_info udp_ram_winfo;
udp_lkup_info udp_ram_rinfo;

typedef enum bit [3:0] { 
    S0_IDLE                ,
    S1_RHEAD               ,
    S2_TRANS               ,//透传通道
    S3_SHORT_HEAD          ,//组包短消息帧头
    S4_SHORT_PAYLOAD       ,//读取payload
    S5_LONG_HEAD           ,//组长包消息帧头
    S6_LONG_FLOW           ,//读取长包payload
    S7_JUDGE_DONE          ,//判断长包是否结束
    S8_OTHER_LEN           ,//异常处理
    S9_DONE                ,
    S10_LKUP_ID            ,//查流ID
    S11_DRAIN_DESC         ,//消息结束时情况该buffer剩余chunk描述符
    S12_DROP_WAIT           //非法优先级/空长度消息丢弃：等待FIFO完成一次描述符弹出
} tx_state;

    localparam                          KEEP_W                     = DMA_DW/8;
    localparam                          ERR_LEN                    = 18;//只有 6+6+2+4
    localparam                          FLOW_BUF_MAX               = 32*1024;


    localparam                          FRAME_TYPE                 = 16'h0800;//协议类型
    localparam                          IPV4_VERSION               = 4'h4  ;//IPv4
    localparam                          IHL                        = 4'h5  ;//IPv4 头部总长度
    localparam                          ENC                        = 2'h0  ;//显式拥塞通知
    localparam                          TTL                        = 8'hFF ;//生存时间
    localparam                          IP_PROTOCOL                = 8'd17 ;//UDP

    logic                               flow_lkup_en;   
    logic [$clog2(TXLIST_DP)-1:0]       flow_lkup_id;// RAM 地址
    logic                               flow_id_valid;   
    logic [FLOW_AW-1:0]                 flow_id      ;//RAM 查表出来的数据
    //结构体
    tx_state                            st;
    dma_cache_info                      ram_info;//前级RAM缓存信息
    dma_cache_info                      lock_ram_info;//前级RAM缓存信息
    dma_head                            head0_info;//DMA帧头信息
    dma_head                            lock_head;//DMA帧头信息
    vlan_info						    vlan_info;//后级VLAN 模块的结构体
    txlist_id                           msg_id;//消息ID号
    IPv4_head                           short_ip_head;//ip 头部
    udp_head                            short_udp_head;//udp 头部
    IPv4_head                           long_ip_head;//ip 头部
    udp_head                            long_udp_head;//udp 头部


    logic [1:0]                         dly_cnt=0;
    logic [1:0]                         wait_cnt=0;
    logic [7:0]                         lock_num_16B=0;//多少个16字节
    logic [15:0]                        rcnt=0;//读计数
    logic [15:0]                        hdr_word[10];//20字节的校验和
    logic [15:0]                        hdr_checksum;
    logic [DMA_DW-1:0]                  lock_up_tdata;
    logic [11:0]                        lock_short_len;
    //udp 帧头查表
    logic                               udp_wen  ;
    logic [FLOW_AW-1:0]                 udp_waddr;
    logic [SEQ_OFFSET_AW-1:0]           udp_wdata;
    logic [FLOW_AW-1:0]                 udp_raddr;
    logic [SEQ_OFFSET_AW-1:0]           udp_rdata;

    logic [20:0]                        buf_remain;//buf剩余计数
    logic [20:0]                        lock_buf_remain;
    logic [20:0]                        msg_remain_next;//当前片发送后整条消息剩余字节数
    logic [11:0]                        txlen=0;//读计数
    logic [3:0]                         lock_last_keep;
    logic [12:0]                        lock_ip_offset;//ip报文中的偏移字段
    logic                               chunk_popped ;
    logic                               drop_last    ;//丢弃当前buf时最后一个chunk描述符标志
    logic [RAM_AW-1:0]                  ram_addr_r;
    logic [RAM_AW-1:0]                  last_sampled_addr;
    // 输出反压时冻结状态机，并让RAM端口地址保持在上一拍实际采样过的地址，
    // 这样RAM预取输出在反压期间保持不变；不能简单用ram_addr_r-1，因为有些
    // 状态(如buffer末尾/eop)本来就不推进地址。
    wire                                out_hold;
    assign out_hold = m_axis_tvalid && !m_axis_tready;
    assign o_ram_raddr = out_hold ? last_sampled_addr : ram_addr_r;
    always@(posedge i_sys_clk) begin
        if(i_sys_rst)
            last_sampled_addr <= 'd0;
        else
            last_sampled_addr <= o_ram_raddr;
    end

    initial begin
        ram_addr_r = 0;
        flow_lkup_en = 0;
        flow_lkup_id = 0;
        msg_id = 0;
        vlan_info = 0;
        lock_head = 0;
        o_sfifo_ren = 0;
        o_txbuf_done = 0;
        lock_up_tdata = 0;
        lock_short_len = 0;
        long_ip_head = 0;
        long_udp_head = 0;
        short_ip_head = 0;
        udp_wen       = 0;
        udp_waddr     = 0;
        udp_ram_winfo = 0;
        msg_remain_next = 0;
        lock_ip_offset = 0;
        drop_last = 0;
    end

    assign ram_info = i_sfifo_rdata;
    
    wire s5_wait2_wrap_load = (st == S5_LONG_HEAD) && (wait_cnt == 'd2) &&
                              (rcnt == lock_ram_info.dlen - 'd1) &&
                              !lock_ram_info.eop && (i_sfifo_empty == 1'b0);
    // 长消息可跨多个32K缓存：EOP必须由整条消息剩余长度决定，不能只看当前buf的eop/剩余长度。
    // 若描述头SOP在续缓存上仍为1，则用流表msg_open屏蔽，避免重新产生SOP/重置FragSeq。
    wire [20:0] long_frag_len    = (buf_remain > MAX_LEN) ? MAX_LEN : buf_remain;
    wire        long_eff_sop     = long_udp_head.sop && !udp_ram_rinfo.msg_open;
    wire [20:0] long_rem_before  = long_eff_sop ? lock_head.msg_len : udp_ram_rinfo.msg_remain;
    
//---------------------------------------------------------------------------------------
// 发送查表 流id sip - 3bit / dip - 8bit / pri - 2bit
//---------------------------------------------------------------------------------------
// lkup_id # (
//     .AW                                 ($clog2(TXLIST_DP)         ),//ram 地址宽度 {head0_info.sip[2:0],head0_info.dip[12:8],head0_info.dip[2:0],head0_info.dscp[1:0]};
//     .FLOW_NUM                           (FLOW_NUM                  ) //ram 数据位宽
// ) lkup_id_inst (
//     .i_sys_clk                          (i_sys_clk                 ),
//     .i_sys_rst                          (i_sys_rst                 ),
//     .i_txlist_rst                       (i_txlist_rst              ),
//     .i_lkup_en                          (flow_lkup_en              ),
//     .i_lkup_id                          (flow_lkup_id              ),// RAM 地址
//     .o_flow_id_valid                    (flow_id_valid             ),
//     .o_flow_id                          (flow_id                   ) //
//   );
always@(posedge i_sys_clk) begin
    flow_id       <= flow_lkup_id;
    flow_id_valid <= flow_lkup_en;
end


//---------------------------------------------------------------------------------------
// 计算IP 头部20 字节校验和                                                                                    
//---------------------------------------------------------------------------------------
  ipv4_hdr_checksum_parallel # (
    .HDR_WORD_CNT                       (10                        ) 
  )
  ipv4_hdr_checksum_parallel_inst (
    .hdr_word                           (hdr_word                  ),
    .hdr_checksum                       (hdr_checksum              ) 
  );

//---------------------------------------------------------------------------------------
// 发送组包流程
// 127:sop
// 126:eop
// 122-117:dscp
// 112-96:BUF 长度
// 95-80:dip
// 79-64:sip
// 52-32:消息 总长
//---------------------------------------------------------------------------------------
assign head0_info.sop     = i_ram_rdata[127];
assign head0_info.eop     = i_ram_rdata[126];
assign head0_info.dscp    = i_ram_rdata[122:117];
assign head0_info.buf_len = i_ram_rdata[112:96];
assign head0_info.dip     = i_ram_rdata[95:80];
assign head0_info.sip     = i_ram_rdata[79:64];
assign head0_info.msg_len = i_ram_rdata[52:32];

// 仅允许协议定义的五个优先级；dscp=1/2/4等未定义优先级不能落入pri_sel/dma_chnl
// 的default分支，否则会被误当Q3流ID和(Q0)透传通道，长帧还会生成无VLAN却带R-TAG的畸形帧
wire head_dscp_valid = (head0_info.dscp == PRI_Q0) ||
                       (head0_info.dscp == PRI_Q3) ||
                       (head0_info.dscp == PRI_Q5) ||
                       (head0_info.dscp == PRI_Q6) ||
                       (head0_info.dscp == PRI_Q7);


assign m_axis_tuser = vlan_info;
//---------------------------------------------------------------------------------------
// 短帧的ip头                                                                                    
//---------------------------------------------------------------------------------------
generate
    for (genvar i = 0; i < 10; i++) begin
        assign hdr_word[i] = st == S3_SHORT_HEAD ? 
                             short_ip_head[159-16*i-:16] : long_ip_head[159-16*i-:16];
    end
endgenerate
// always@(posedge i_sys_clk) begin
//     if(st == S1_RHEAD) begin 
//         short_ip_head <= {
//             IPV4_VERSION,IHL,head0_info.dscp,ENC,head0_info.msg_len[15:0],
//             {3'd0,head0_info.sip[2:0],head0_info.dip[12:8],head0_info.dip[2:0],pri_sel(head0_info.dscp[2:0])},{1'b0,1'b1,1'b0},13'd0,
//             TTL,IP_PROTOCOL,16'd0,
//             i_h16_ip,head0_info.sip,
//             i_h16_ip,head0_info.dip
//         };
//     end
// end 

always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin
        st                                  <= S0_IDLE;
        m_axis_tvalid                       <= 1'b0;
        m_axis_tdata                        <= 'd0;
        m_axis_tkeep                        <= 'd0;
        m_axis_tlast                        <= 1'b0;
        vlan_info                           <= '0;
        o_sfifo_ren                         <= 1'b0;
        o_txbuf_done                        <= 1'b0;
        udp_wen                             <= 1'b0;
        flow_lkup_en                        <= 1'b0;
        wait_cnt                            <= 'd0;
        rcnt                                <= 'd0;
        txlen                               <= 'd0;
        chunk_popped                        <= 1'b0;
        drop_last                           <= 1'b0;
        ram_addr_r                          <= 'd0;
    end else if (out_hold) begin
        // 输出未被下游接收：冻结状态机/输出寄存器，只清掉单拍脉冲
        o_sfifo_ren                         <= 1'b0;
        o_txbuf_done                        <= 1'b0;
        udp_wen                             <= 1'b0;
    end else begin
        case (st)
            S0_IDLE:begin   
                wait_cnt                    <= 'd0;
                case (wait_cnt) 
                    'd0:begin   
                        wait_cnt            <= !i_sfifo_empty && m_axis_tready ? 'd1 : 'd0;//读DMA帧头
                        ram_addr_r         <= ram_info.saddr;
                        lock_ram_info       <= ram_info;
                        st                  <= S0_IDLE;
                    end     
                    'd1: begin  
                        wait_cnt            <='d0;
                        st                  <= S1_RHEAD;
                        ram_addr_r         <= ram_addr_r + 'd1;//取数据
                    end 
                    default: wait_cnt       <='d0;
                endcase

                buf_remain                  <= 'd0;
                udp_wen                     <= 'd0;
                dly_cnt                     <= 'd0;
                rcnt                        <= 'd0;
                txlen                       <= 'd0;
                o_txbuf_done                <= 'd0;
                m_axis_tkeep                <= 'd0;
                m_axis_tlast                <= 'd0;
                m_axis_tvalid               <= 'd0;
                //m_axis_tuser
                vlan_info.port_inf.rtag_en  <= 'd0;
                vlan_info.port_inf.port0_en <= i_txport_en[0];
                vlan_info.port_inf.port1_en <= i_txport_en[1];
                vlan_info.port_inf.vlan_en  <= 'd0;
                vlan_info.stream_id         <= 'd0;
                vlan_info.dma_chnl          <= 'd0;
                //前级fifo 读使能
                o_sfifo_ren                 <= 'd0;
                short_udp_head.sop          <= 'd0;
                short_udp_head.eop          <= 'd0;
                short_udp_head.msg_seq      <= 'd0;
                short_udp_head.frag_seq     <= 'd0;
                long_udp_head.sop           <= 'd0;
                long_udp_head.eop           <= 'd0;
                long_udp_head.frag_seq      <= 'd0;
                long_udp_head.msg_seq       <= 'd0;
                udp_ram_winfo               <= 'd0;
                long_ip_head.offset_8byte   <= 'd0;
                chunk_popped                <= 'd0;
            end 
            S1_RHEAD:begin //读帧头
                flow_lkup_en                <= 'd0;
                if(head0_info.msg_len == 0 || !head_dscp_valid) begin
                    st                      <= S8_OTHER_LEN;
                    ram_addr_r             <= ram_addr_r;
                end
                else if(head0_info.dscp == PRI_Q0) begin 
                    st                      <= S2_TRANS;//透传
                    ram_addr_r             <= ram_addr_r + 'd1;
                end 
                else if(head0_info.dscp == PRI_Q0 && head0_info.sop && head0_info.eop && head0_info.msg_len <= ERR_LEN) begin 
                    st                      <= S8_OTHER_LEN;//透传错误
                    ram_addr_r             <= ram_addr_r;
                end 
                else if(head0_info.msg_len <= MAX_LEN && head0_info.dscp != PRI_Q5) begin //短帧
                    st                      <= S3_SHORT_HEAD;
                    ram_addr_r             <= ram_addr_r;
 
                    short_ip_head.version       <= IPV4_VERSION              ;
                    short_ip_head.IHL           <= IHL                       ;
                    short_ip_head.DSCP          <= head0_info.dscp           ;
                    short_ip_head.ECN           <= ENC                       ;
                    short_ip_head.total_len     <= head0_info.msg_len[15:0]  ;
                    short_ip_head.ident         <= {3'd0,head0_info.sip[2:0],head0_info.dip[12:8],head0_info.dip[2:0],pri_sel(head0_info.dscp[2:0])};
                    short_ip_head.flag_0        <= 1'b0                      ;
                    short_ip_head.flag_df       <= 1'b1                      ;
                    short_ip_head.flag_mf       <= 1'b0                      ;
                    short_ip_head.offset_8byte  <= 13'd0                     ;
                    short_ip_head.TTL           <= TTL                       ;
                    short_ip_head.protocol      <= IP_PROTOCOL               ;
                    short_ip_head.head_checksum <= 16'd0                     ;
                    short_ip_head.sip           <= {i_h16_ip,head0_info.sip} ;
                    short_ip_head.dip           <= {i_h16_ip,head0_info.dip} ;
                                               
                end 
                else if(head0_info.msg_len > MAX_LEN || head0_info.dscp == PRI_Q5) begin //长帧
                    st                      <= S10_LKUP_ID;
                    ram_addr_r             <= ram_addr_r;
                    rcnt                    <= rcnt + 'd1;
                    
                    flow_lkup_en            <= 'd1;
                    flow_lkup_id            <= {head0_info.sip[2:0],head0_info.dip[12:8],head0_info.dip[2:0],pri_sel(head0_info.dscp[2:0])};

                    long_udp_head.sop       <= head0_info.sop;
                    long_udp_head.eop       <= 'd0;

                    long_ip_head.version       <= IPV4_VERSION              ;
                    long_ip_head.IHL           <= IHL                       ;
                    long_ip_head.DSCP          <= head0_info.dscp           ;
                    long_ip_head.ECN           <= ENC                       ;
                    long_ip_head.total_len     <= head0_info.msg_len[15:0]  ;
                    long_ip_head.ident         <= {3'd0,head0_info.sip[2:0],head0_info.dip[12:8],head0_info.dip[2:0],pri_sel(head0_info.dscp[2:0])};
                    long_ip_head.flag_0        <= 1'b0                      ;
                    long_ip_head.flag_df       <= 1'b1                      ;
                    long_ip_head.flag_mf       <= 1'b0                      ;
                    long_ip_head.offset_8byte  <= 13'd0                     ;
                    long_ip_head.TTL           <= TTL                       ;
                    long_ip_head.protocol      <= IP_PROTOCOL               ;
                    long_ip_head.head_checksum <= 16'd0                     ;
                    long_ip_head.sip           <= {i_h16_ip,head0_info.sip} ;
                    long_ip_head.dip           <= {i_h16_ip,head0_info.dip} ;

                    // head0_info.msg_len[15:0]<= head0_info.msg_len;
                end 
                else begin 
                    st                      <= S8_OTHER_LEN;
                    ram_addr_r             <= ram_addr_r;
                end 
                //DMA帧头锁
                lock_head.sop               <= head0_info.sop    ;
                lock_head.eop               <= head0_info.eop    ;
                lock_head.dscp              <= head0_info.dscp   ;
                lock_head.buf_len           <= head0_info.buf_len;
                lock_head.dip               <= head0_info.dip    ;
                lock_head.sip               <= head0_info.sip    ;
                lock_head.msg_len           <= head0_info.msg_len;
                //msg id锁 查表
                msg_id.sip                  <= head0_info.sip[2:0];//取第一字节低3bit
                msg_id.sdip                 <= head0_info.dip[12:8];//取第二节接的低5bit
                msg_id.fdip                 <= head0_info.dip[2:0];//取第一字节的低3bit
                msg_id.pri                  <= pri_sel(head0_info.dscp[2:0]);//Q7 Q6 Q5 Q3优先级 左到右 3 2 1 0

                //buf_remain                  <= head0_info.buf_len - 'd16;
                buf_remain                  <= head0_info.buf_len; //暂时修改为数据载荷长度
                lock_num_16B                <= head0_info.msg_len[20:4] + |head0_info.msg_len[3:0];//锁住多少个16字节
                //用于m_axis_tuser
                vlan_info.stream_id         <= {3'd0,head0_info.sip[2:0],head0_info.dip[12:8],head0_info.dip[2:0],pri_sel(head0_info.dscp[2:0])};
                case (head0_info.dscp[2:0])
                    'd0: vlan_info.dma_chnl <= 'd0;
                    'd3: vlan_info.dma_chnl <= 'd1;
                    'd5: vlan_info.dma_chnl <= 'd2;
                    'd6: vlan_info.dma_chnl <= 'd3;
                    'd7: vlan_info.dma_chnl <= 'd4;
                    default: vlan_info.dma_chnl <= 'd0;
                endcase
            end         
            S2_TRANS: begin //透传发送
                st                          <= rcnt == lock_num_16B ? S9_DONE : S2_TRANS; // 计数的初值从1开始算
                rcnt                        <= rcnt + 'd1;
                ram_addr_r                 <= ram_addr_r + 'd1;
                //发送数据
                m_axis_tdata                <= i_ram_rdata;
                m_axis_tkeep                <= (rcnt == lock_num_16B - 1 && (|lock_head.msg_len[3:0] == 1'b1)) ? gen_last_tkeep(lock_head.msg_len[3:0]) : {KEEP_W{1'b1}};
                m_axis_tlast                <= rcnt == lock_num_16B - 1 ? 'd1 : 'd0;
                m_axis_tvalid               <= rcnt == lock_num_16B ? 'd0 : 'd1;
                //前级fifo 读使能
                o_txbuf_done                <= rcnt == lock_num_16B ? 'd1 : 'd0;
                o_sfifo_ren                 <= rcnt == lock_num_16B ? 'd1 : 'd0;
            end 
            S3_SHORT_HEAD: begin
                vlan_info.port_inf.rtag_en  <= 'd0;
                vlan_info.port_inf.port0_en <= i_txport_en[0];
                vlan_info.port_inf.port1_en <= i_txport_en[1];
                vlan_info.port_inf.vlan_en  <= 'd1;
                short_ip_head.total_len     <= lock_head.msg_len + 'd28;
                //udp帧头
                short_udp_head.sop          <= 'd1;
                short_udp_head.eop          <= 'd1;
                short_udp_head.frag_seq     <= 'd0;
                short_udp_head.udp_dport    <= i_udp_dport;
                short_udp_head.udp_len      <= lock_head.msg_len + 'd8;
                short_udp_head.udp_checksum <= 'd0;
                
                case (wait_cnt)
                    'd0:begin //dmac 6 / smac 6 / type 2 / ip_head[159:144] 2
                        wait_cnt            <= 'd1;
                        //发送数据
                        m_axis_tdata        <= {i_dmac[47:16],lock_head.dip,i_smac[47:16],lock_head.sip,FRAME_TYPE,IPV4_VERSION,IHL,lock_head.dscp,ENC};
                        m_axis_tkeep        <= {KEEP_W{1'b1}};
                        m_axis_tlast        <= 'd0;
                        m_axis_tvalid       <= 'd1;
                        rcnt                <= 'd0;
                        ram_addr_r         <= ram_addr_r;
                    end 
                    'd1:begin //赋值 ip 帧头 143-16
                        wait_cnt            <= 'd2;
                        //发送数据
                        m_axis_tdata        <= {short_ip_head[143:80],hdr_checksum,short_ip_head[63:16]};
                        m_axis_tkeep        <= {KEEP_W{1'b1}};
                        m_axis_tlast        <= 'd0;
                        m_axis_tvalid       <= 'd1;
                        rcnt                <= 'd0;
                        ram_addr_r         <= ram_addr_r + 'd1;
                    end 
                    'd2: begin 
                        wait_cnt            <= 'd0;
                        st                  <= lock_head.msg_len <= 'd6 ? S9_DONE : S4_SHORT_PAYLOAD;
                        lock_up_tdata       <= i_ram_rdata;//锁住i_ram_rdata
                        lock_short_len      <= lock_head.msg_len <= 'd6 ? lock_short_len : lock_head.msg_len - 'd6;//移位6字节，所以需要减掉6字节长度
                        //发送数据
                        m_axis_tdata        <= {short_ip_head[15:0],short_udp_head,i_ram_rdata[127-:48]};
                        m_axis_tkeep        <= lock_head.msg_len <  'd6 ? gen_last_tkeep('d10 + lock_head.msg_len) : {KEEP_W{1'b1}};
                        m_axis_tlast        <= lock_head.msg_len <= 'd6 ? 'd1 : 'd0;
                        m_axis_tvalid       <= 'd1;
                        rcnt                <= 'd0;
                        ram_addr_r         <= ram_addr_r + 'd1;
                        //前级fifo 读使能
                        o_txbuf_done        <= lock_head.msg_len <= 'd6 ? 'd1 : 'd0;
                        o_sfifo_ren         <= lock_head.msg_len <= 'd6 ? 'd1 : 'd0;
                    end 
                    default:begin 
                        wait_cnt            <= 'd0;
                        m_axis_tvalid       <= 'd0;
                    end 
                endcase
            end
            S4_SHORT_PAYLOAD: begin//短帧 数据payload
                if (lock_head.msg_len[3:0] > 6 || lock_head.msg_len[3:0] == 0) begin
                    rcnt                    <= (rcnt == lock_num_16B) ? 'd0 : rcnt + 'd1;
                    st                      <= (rcnt == lock_num_16B) ? S9_DONE : S4_SHORT_PAYLOAD;
                    m_axis_tlast            <= (rcnt == lock_num_16B - 'd1) ? 'd1 : 'd0;
                    m_axis_tkeep            <= (rcnt == lock_num_16B - 'd1) ? gen_last_tkeep(lock_short_len[3:0]) : {KEEP_W{1'b1}};

                    //前级fifo 读使能
                    o_txbuf_done            <= (rcnt == lock_num_16B) ? 'd1 : 'd0;
                    o_sfifo_ren             <= (rcnt == lock_num_16B) ? 'd1 : 'd0;
                end else begin
                    rcnt                    <= (rcnt == lock_num_16B - 'd1) ? 'd0 : rcnt + 'd1;
                    st                      <= (rcnt == lock_num_16B - 'd1) ? S9_DONE : S4_SHORT_PAYLOAD;
                    m_axis_tlast            <= (rcnt == lock_num_16B - 'd2) ? 'd1 : 'd0;
                    m_axis_tkeep            <= (rcnt == lock_num_16B - 'd2) ? gen_last_tkeep(lock_short_len[3:0]) : {KEEP_W{1'b1}};

                    //前级fifo 读使能
                    o_txbuf_done            <= (rcnt == lock_num_16B - 'd1) ? 'd1 : 'd0;
                    o_sfifo_ren             <= (rcnt == lock_num_16B - 'd1) ? 'd1 : 'd0;
                end
                ram_addr_r                 <= ram_addr_r + 'd1;
                lock_up_tdata               <= i_ram_rdata;
                //发送数据
                m_axis_tdata                <= {lock_up_tdata[79:0],i_ram_rdata[127-:48]};
                m_axis_tvalid               <= m_axis_tlast ? 'd0 : 'd1;
            end 
            S10_LKUP_ID: begin //查 流ID
                vlan_info.port_inf.rtag_en  <= 'd1;
                vlan_info.port_inf.port0_en <= i_txport_en[0];
                vlan_info.port_inf.port1_en <= i_txport_en[1];
                vlan_info.port_inf.vlan_en  <= 'd1;

                st                          <= flow_id_valid ? S5_LONG_HEAD : S10_LKUP_ID;
                flow_lkup_en                <= 'd0;

                udp_wen                     <= 'd0;
                udp_raddr                   <= flow_id;
                
                vlan_info.stream_id         <= flow_id_valid ? flow_id : vlan_info.stream_id;
                //long_ip_head.offset_8byte   <= lock_head.sop ? 'd0 : long_ip_head.offset_8byte;
            end
            S5_LONG_HEAD: begin//长帧 帧头
                //结束一个流的发送需要将ram 信息归0
                udp_wen                     <= txlen == 'd1 ? 'd1 : 'd0;
                udp_waddr                   <= udp_raddr;
                udp_ram_winfo.frag_seq      <= txlen == 'd1 ? 'd0 : udp_ram_rinfo.frag_seq;
                //udp_ram_winfo.offset_8byte  <= txlen == 'd1 ? 'd0 : udp_ram_winfo.offset_8byte;

                o_sfifo_ren                 <= 'd0;
                long_udp_head.udp_dport     <= i_udp_dport;
                long_udp_head.udp_checksum  <= 'd0;
                long_ip_head.total_len      <= buf_remain <= MAX_LEN ? buf_remain + 'd28 : MAX_LEN + 'd28;
                long_ip_head.flag_df        <= 1'b1;
                long_ip_head.flag_mf        <= 1'b0; 
                
                //long_ip_head.flag_df        <= lock_head.msg_len <= MAX_LEN ? 'd1 : 'd0; //1 -- 不分片  0 -- 分片报文
                //long_ip_head.flag_mf        <= (lock_head.msg_len <= MAX_LEN) || (lock_head.eop && buf_remain <= MAX_LEN) ? 'd0 : 'd1; //1 -- 表示后面“还有分片”  0 -- 表示最后一个分片
                //long_ip_head.offset_8byte   <= udp_ram_rinfo.offset_8byte;

                case (wait_cnt)
                    'd0: begin //dmac 6 / smac 6 / type 2 / ip_head[159:144] 2
                        wait_cnt            <= 'd1;
                        //发送数据
                        m_axis_tdata        <= {i_dmac[47:16],lock_head.dip,i_smac[47:16],lock_head.sip,FRAME_TYPE,IPV4_VERSION,IHL,lock_head.dscp,ENC};
                        m_axis_tkeep        <= {KEEP_W{1'b1}};
                        m_axis_tlast        <= 'd0;
                        m_axis_tvalid       <= 'd1;
                        // 分片长度：满片固定为 MAX_LEN(1472)，仅尾片使用剩余长度，
                        // 否则满片的尾拍 tkeep 会随整个消息剩余长度变化，导致分片末尾丢数/多字节
                        lock_buf_remain     <= (buf_remain > MAX_LEN ? MAX_LEN : buf_remain) + 'd10;
                        // IP分片偏移：S7->S5 连续分片时 udp_wen==1，流表RAM的写入在本拍末才生效，
                        // 此时 rinfo 仍是上一分片的旧值；应取 S7 已算好的 winfo(offset)。
                        // S10->S5 新buffer首片时 udp_wen==0，流表值早已稳定，直接取 rinfo。
                        //long_ip_head.offset_8byte <= udp_wen ? udp_ram_winfo.offset_8byte : udp_ram_rinfo.offset_8byte;
                    end
                    'd1: begin //upd帧头查表 序号 、 长度 / ip_head[143:16]
                        if(rcnt == lock_ram_info.dlen - 'd1 && !lock_ram_info.eop && i_sfifo_empty)begin
                            wait_cnt            <= 'd1; 
                            m_axis_tkeep        <= 'd0;
                            m_axis_tlast        <= 'd0;
                            m_axis_tvalid       <= 'd0;
                        end
                        else begin
                            wait_cnt            <= 'd2;
                            if(rcnt == lock_ram_info.dlen - 'd1)begin
                                if(!lock_ram_info.eop)begin
                                    rcnt        <= 'd0;
                                    if(i_sfifo_empty == 1'b0)begin
                                        lock_ram_info       <= ram_info ;
                                        chunk_popped        <= 1'b0      ;
                                    end
                                end
                                // eop=1时rcnt保持在dlen-1，不允许递增越过chunk末尾
                            end
                            else begin
                                rcnt        <= rcnt + 1'b1;
                            end
                            if(!(lock_ram_info.eop && rcnt == lock_ram_info.dlen - 'd1))begin
                                ram_addr_r     <= ram_addr_r  + 'd1;
                            end
                            if(rcnt == lock_ram_info.dlen - 'd3 && !chunk_popped)begin
                                o_sfifo_ren     <= 1'b1;
                                chunk_popped    <= 1'b1;
                            end
                            //发送数据
                            m_axis_tdata        <= {long_ip_head[143:80],hdr_checksum,long_ip_head[63:16]};
                            m_axis_tkeep        <= {KEEP_W{1'b1}};
                            m_axis_tlast        <= 'd0;
                            m_axis_tvalid       <= 'd1;
                            //udp head
                            long_udp_head.sop       <= long_eff_sop;
                            long_udp_head.msg_seq   <= long_eff_sop ?
                                                    (udp_ram_rinfo.msg_open ? (udp_ram_rinfo.msg_seq + 'd1) : udp_ram_rinfo.msg_seq)
                                                    : udp_ram_rinfo.msg_seq;
                            long_udp_head.frag_seq  <= long_eff_sop ? 'd0 : udp_ram_rinfo.frag_seq;
                            //只有当前片发完整条消息才置EOP，跨32K缓存的中间片保持EOP=0
                            long_udp_head.eop       <= (long_rem_before == long_frag_len) ? 1'b1 : 1'b0;
                            msg_remain_next         <= (long_rem_before <= long_frag_len) ? 'd0 : (long_rem_before - long_frag_len);
                            long_udp_head.udp_len<= buf_remain < MAX_LEN ? buf_remain + 'd8 : MAX_LEN + 'd8;
    
                            txlen                <= buf_remain < MAX_LEN  ? lock_buf_remain[20:4] + |lock_buf_remain[3:0] : MAX_LEN/16 + 'd1;
                        end
                    end 
                    'd2: begin // ip_head[15:0] 2 / upd_head 8 / payload 6
                        if(rcnt == lock_ram_info.dlen - 'd1 && !lock_ram_info.eop && i_sfifo_empty)begin
                            wait_cnt            <= 'd2; 
                            m_axis_tkeep        <= 'd0;
                            m_axis_tlast        <= 'd0;
                            m_axis_tvalid       <= 'd0;
                        end
                        else begin
                            st                  <= txlen == 'd1 ? 
                                                   ((s5_wait2_wrap_load ? ram_info.eop : lock_ram_info.eop) ? S9_DONE : S11_DRAIN_DESC) : S6_LONG_FLOW;
                            wait_cnt            <= 'd0;
                            if(rcnt == lock_ram_info.dlen - 'd1)begin
                                if(!lock_ram_info.eop)begin
                                    rcnt        <= 'd0;
                                    if(i_sfifo_empty == 1'b0)begin
                                        lock_ram_info       <= ram_info ;
                                        chunk_popped        <= 1'b0      ;
                                    end
                                end
                                // eop=1时rcnt保持在dlen-1，不允许递增越过chunk末尾
                            end
                            else begin
                                rcnt        <= rcnt + 1'b1;
                            end
                            if(!(lock_ram_info.eop && rcnt == lock_ram_info.dlen - 'd1))begin
                                ram_addr_r     <= ram_addr_r  + 'd1;
                            end
                            if(rcnt == lock_ram_info.dlen - 'd3 && !chunk_popped)begin
                                o_sfifo_ren     <= 1'b1;
                                chunk_popped    <= 1'b1;
                            end
                            lock_up_tdata       <= m_axis_tlast ? lock_up_tdata : i_ram_rdata;
                            //发送数据 
                            m_axis_tkeep        <= txlen == 'd1 ? gen_last_tkeep(lock_buf_remain) : {KEEP_W{1'b1}};
                            m_axis_tlast        <= txlen == 'd1 ? 'd1 : 'd0;
                            m_axis_tvalid       <= 'd1;
                            lock_last_keep      <= lock_buf_remain[3:0];
    
                            buf_remain          <= buf_remain <= MAX_LEN ? 'd0 : buf_remain - MAX_LEN;
                            if (txlen == 'd1) begin
                                // 尾片<=6字节时整帧在wait2一拍发完，直接跳S9，需在此完成
                                // 原本由 S6/S7 完成的收尾：buf完成脉冲、fifo读使能、流表更新
                                o_txbuf_done               <= s5_wait2_wrap_load ? ram_info.eop : lock_ram_info.eop;
                                o_sfifo_ren                <= s5_wait2_wrap_load ? 1'b1: !chunk_popped;
                                chunk_popped               <= 1'b1;
                                udp_ram_winfo.msg_seq      <= long_udp_head.eop ? (long_udp_head.msg_seq + 'd1) : long_udp_head.msg_seq;
                                udp_ram_winfo.frag_seq     <= long_udp_head.eop ? 'd0 :
                                                            ((long_udp_head.frag_seq == 'd1023) ? 'd1023 : (long_udp_head.frag_seq + 'd1));
                                udp_ram_winfo.msg_open     <= ~long_udp_head.eop;
                                udp_ram_winfo.msg_remain   <= msg_remain_next;
                                m_axis_tdata        <= {long_ip_head[15:0],long_udp_head,i_ram_rdata[127-:48]};
                                //udp_ram_winfo.offset_8byte <= long_udp_head.eop ? 'd0 : udp_ram_rinfo.offset_8byte + (long_udp_head.udp_len>>3);
                            end
                            else begin
                                m_axis_tdata        <= {long_ip_head[15:0],long_udp_head,i_ram_rdata[127-:48]};
                                //udp_ram_winfo.offset_8byte <= udp_ram_rinfo.offset_8byte + (long_udp_head.udp_len>>3);
                            end
                        end
                    end
                    default:begin 
                        st                  <= S5_LONG_HEAD ;
                        wait_cnt            <= 'd0 ;
                    end 
                endcase
            end     
            S6_LONG_FLOW: begin//发送数据
                if (wait_cnt == 'd0 || wait_cnt == 'd1) begin
                    // 正常流式发送
                    st                          <= txlen == 'd1 && m_axis_tvalid ? S7_JUDGE_DONE : S6_LONG_FLOW;
                    lock_up_tdata               <= i_ram_rdata;
                    m_axis_tdata                <= {lock_up_tdata[79:0],i_ram_rdata[127-:48]};
                    m_axis_tkeep                <= txlen == 'd2 ? gen_last_tkeep(lock_last_keep) : {KEEP_W{1'b1}};
                    m_axis_tlast                <= txlen == 'd2 ? 'd1 : 'd0;

                    if (txlen > 'd3 && !(lock_ram_info.eop && rcnt == lock_ram_info.dlen - 'd1)) begin
                        ram_addr_r             <= ram_addr_r + 'd1;
                        rcnt                    <= rcnt == lock_ram_info.dlen - 'd1 ? 'd0 : rcnt + 'd1;
                    end

                    if (m_axis_tvalid) begin
                        txlen                   <= txlen == 'd1 ? 'd0 : txlen - 'd1;
                    end

                    m_axis_tvalid               <= txlen == 'd1 ? 'd0 : 'd1;

                    if (txlen == 1 && rcnt!=0 && buf_remain == 0) begin //判断是否是新的buf
                        o_sfifo_ren             <= ~chunk_popped;;
                        chunk_popped            <= 1'b1;
                    end 
                    else begin
                        o_sfifo_ren             <= (rcnt == lock_ram_info.dlen - 'd3) ? !chunk_popped : 'd0;
                        if(rcnt == lock_ram_info.dlen - 'd3)
                            chunk_popped        <= 1'b1;
                    end

                    if (wait_cnt == 'd0) begin
                        dly_cnt             <= 'd0;
                        if (rcnt == lock_ram_info.dlen - 'd2 && !lock_ram_info.eop) begin
                            wait_cnt        <= 'd1;
                        end 
                        else begin
                            wait_cnt        <= 'd0;
                        end
                    end 
                    else begin // wait_cnt == 1
                        if (i_sfifo_empty==0) begin //下一块描述符已到，地址连续，直接切块
                            wait_cnt        <= 'd0;
                            lock_ram_info   <= ram_info;
                            chunk_popped    <= 1'b0;
                            dly_cnt         <= 'd0;
                        end 
                        else begin             //下一块未到，进入stall等待
                            wait_cnt        <= 'd2;
                            dly_cnt         <= 'd0;
                            rcnt            <= 'd0;
                        end
                    end
                end 
                else if (wait_cnt == 'd2) begin
                    // stall阶段：先把pipeline里剩余的拍发完(dly0,dly1)，再冻结等待sfifo非空(dly2)
                    st                          <= S6_LONG_FLOW;
                    o_sfifo_ren                 <= 'd0;
                    if (dly_cnt == 'd0) begin
                        // 把当前已预取的数据组成的最后一拍发出（与正常流式一致）
                        lock_up_tdata           <= i_ram_rdata;
                        m_axis_tdata            <= {lock_up_tdata[79:0],i_ram_rdata[127-:48]};
                        m_axis_tkeep            <= txlen == 'd2 ? gen_last_tkeep(lock_last_keep) : {KEEP_W{1'b1}};
                        m_axis_tlast            <= txlen == 'd2 ? 'd1 : 'd0;
                        m_axis_tvalid           <= txlen == 'd1 ? 'd0 : 'd1;
                        if (m_axis_tvalid)
                            txlen               <= txlen == 'd1 ? 'd0 : txlen - 'd1;
                        rcnt                    <= rcnt + 'd1;
                        dly_cnt                 <= 'd1;
                    end 
                    else if (dly_cnt == 'd1) begin
                        // 让上一拍以tvalid=1稳定输出，然后关断valid并冻结
                        m_axis_tvalid           <= 'd0;
                        dly_cnt                 <= 'd2;
                    end 
                    else begin
                        // 冻结等待下一块描述符
                        m_axis_tvalid           <= 'd0;
                        if (i_sfifo_empty == 'd0) begin
                            lock_ram_info       <= ram_info;
                            ram_addr_r         <= ram_info.saddr;
                            chunk_popped        <= 1'b0;
                            wait_cnt            <= 'd3;
                            dly_cnt             <= 'd0;
                        end
                    end
                end 
                else begin // wait_cnt == 'd3：从新块saddr重新启动RAM读流水
                    st                          <= S6_LONG_FLOW;
                    o_sfifo_ren                 <= 'd0;
                    m_axis_tvalid               <= 'd0;
                    if (dly_cnt == 'd0) begin
                        // raddr此时为新saddr，下一拍让RAM输出saddr处数据
                        ram_addr_r             <= ram_addr_r + 'd1;
                        dly_cnt                 <= 'd1;
                    end 
                    else begin
                        // i_ram_rdata已是新块第一个字，与上一块最后一个字拼出续发数据
                        lock_up_tdata           <= i_ram_rdata;
                        m_axis_tdata            <= {lock_up_tdata[79:0],i_ram_rdata[127-:48]};
                        m_axis_tkeep            <= txlen == 'd2 ? gen_last_tkeep(lock_last_keep) : {KEEP_W{1'b1}};
                        m_axis_tlast            <= txlen == 'd2 ? 'd1 : 'd0;
                        m_axis_tvalid           <= txlen == 'd1 ? 'd0 : 'd1;
                        txlen                   <= txlen == 'd1 ? 'd0 : txlen - 'd1;
                        rcnt                    <= rcnt + 'd1;
                        ram_addr_r             <= ram_addr_r + 'd1;
                        wait_cnt                <= 'd0;
                        dly_cnt                 <= 'd0;
                    end
                end
            end
            S7_JUDGE_DONE: begin  
                
                udp_waddr                   <= vlan_info.stream_id;
                udp_ram_winfo.msg_seq       <= long_udp_head.eop ? (long_udp_head.msg_seq + 'd1) : long_udp_head.msg_seq;
                udp_ram_winfo.frag_seq      <= long_udp_head.eop ? 'd0 :
                                                 ((long_udp_head.frag_seq == 'd1023) ? 'd1023 : (long_udp_head.frag_seq + 'd1));
                udp_ram_winfo.msg_open      <= ~long_udp_head.eop;
                udp_ram_winfo.msg_remain    <= msg_remain_next;
                //udp_ram_winfo.offset_8byte  <= long_udp_head.eop ? 'd0 : udp_ram_winfo.offset_8byte;
                if (buf_remain == 'd0) begin
                    st                      <= lock_ram_info.eop ? S9_DONE : S11_DRAIN_DESC;
                    udp_wen                 <= 'd1;
                end 
                else if (m_axis_tready) begin
                    st                      <= S5_LONG_HEAD;
                    udp_wen                 <= 'd1;
                end 
                else begin
                    st                      <= S7_JUDGE_DONE;
                end
                o_txbuf_done                <= buf_remain == 'd0 ? 'd1 : 'd0;
                o_sfifo_ren                 <= 'd0;
                //udp head
                long_udp_head.sop           <= 'd0;

                m_axis_tdata                <= i_ram_rdata;
                m_axis_tkeep                <= 'd0;
                m_axis_tlast                <= 'd0;
                m_axis_tvalid               <= 'd0;
            end 
            S8_OTHER_LEN : begin //异常处理：丢弃非法优先级/空长度消息，弹出本buf所有chunk描述符
                m_axis_tvalid               <= 1'b0;
                m_axis_tkeep                <= 'd0;
                m_axis_tlast                <= 1'b0;
                o_txbuf_done                <= 1'b0;
                if (!i_sfifo_empty) begin
                    o_sfifo_ren             <= 1'b1;
                    drop_last               <= ram_info.eop;
                    o_txbuf_done            <= ram_info.eop; //仅在本buf最后一个chunk上通知完成
                    st                      <= S12_DROP_WAIT;
                end else begin
                    o_sfifo_ren             <= 1'b0;
                end
            end
            S12_DROP_WAIT : begin //等待上一拍o_sfifo_ren把描述符真正弹出，避免重复弹/吞下一buf
                m_axis_tvalid               <= 1'b0;
                m_axis_tkeep                <= 'd0;
                m_axis_tlast                <= 1'b0;
                o_sfifo_ren                 <= 1'b0;
                o_txbuf_done                <= 1'b0;
                st                          <= drop_last ? S9_DONE : S8_OTHER_LEN;
            end
            S9_DONE : begin //结束
                udp_wen                     <= 'd0;
                m_axis_tdata                <= i_ram_rdata;
                m_axis_tkeep                <= 'd0;
                m_axis_tlast                <= 'd0;
                m_axis_tvalid               <= 'd0;
                //前级fifo 读使能
                st                          <= S0_IDLE;
                wait_cnt                    <= 'd0;
                o_txbuf_done                <= 'd0;
                o_sfifo_ren                 <= 'd0;
            end
            S11_DRAIN_DESC : begin
                udp_wen                     <= 'd0;
                m_axis_tdata                <= i_ram_rdata;
                m_axis_tkeep                <= 'd0;
                m_axis_tlast                <= 'd0;
                m_axis_tvalid               <= 'd0;
                o_txbuf_done                <= 'd0;
                st                          <= S9_DONE;
                if(o_sfifo_ren)begin
                    o_sfifo_ren             <= 1'b0;
                end
                else if(!i_sfifo_empty)begin
                    if(chunk_popped == 1'b0)begin
                        o_sfifo_ren             <= 1'b1;
                        if(ram_info.eop)begin
                            o_txbuf_done        <= 1'b1; 
                        end
                    end
                    else begin
                        o_sfifo_ren             <= 1'b0;
                    end
                end
            end
            default: st                     <= S0_IDLE;
        endcase
    end
end

//---------------------------------------------------------------------------------------
// 查表udp帧头查表 帧序号 、帧长度      
//---------------------------------------------------------------------------------------
xpm_ram_sdpram#(
    .VIVADO_VERSION                     ("2022.2"                  ),//"2017.4"
    .ADDR_WIDTH_A                       (FLOW_AW                   ),//Range: 1 - 20. Default value = 6.
    .ADDR_WIDTH_B                       (FLOW_AW                   ),//Range: 1 - 20. Default value = 6.
    .CLOCKING_MODE                      ("common_clock"            ),//Allowed values: common_clock, independent_clock. Default value = common_clock.
    .MEMORY_PRIMITIVE                   ("distributed"             ),//Allowed values: auto, block, distributed, ultra. Default value = auto.
    .READ_DATA_WIDTH_B                  (SEQ_OFFSET_AW             ),//Range: 1 - 4608. Default value = 32.
    .READ_LATENCY_B                     (0                         ),//Range: 0 - 100. Default value = 2.
    .WRITE_DATA_WIDTH_A                 (SEQ_OFFSET_AW             ),//Range: 1 - 4608. Default value = 32.
    .WRITE_MODE_B                       ("read_first"              ) //Allowed values: read_first, no_change, write_first. Default value = read_first.
)u_bram_cache(
    .i_wrclk                            (i_sys_clk                 ),
    .i_ena                              (1'b1                      ),
    .i_wen                              (udp_wen                   ),
    .i_wraddra                          (udp_waddr                 ),
    .i_wrdataa                          (udp_ram_winfo             ),
    .i_rdclk                            (i_sys_clk                 ),
    .i_enb                              (1'b1                      ),
    .i_rdaddrb                          (udp_raddr                 ),
    .o_rddatab                          (udp_ram_rinfo             ) 
);

//---------------------------------------------------------------------------------------
// 统计计数                                                                                    
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    count_en.q0_tframe_cnt_en                    <= st == S9_DONE && lock_head.dscp == PRI_Q0;
    count_en.q3_tframe_cnt_en                    <= st == S9_DONE && lock_head.dscp == PRI_Q3;
    count_en.q6_tframe_cnt_en                    <= st == S9_DONE && lock_head.dscp == PRI_Q6;
    count_en.q7_tframe_cnt_en                    <= st == S9_DONE && lock_head.dscp == PRI_Q7;
    count_en.q5_tframe_cnt_en                    <= (st == S7_JUDGE_DONE && (buf_remain==0  || m_axis_tready)) ||
                                                    (st == S5_LONG_HEAD && wait_cnt == 'd2 && txlen == 'd1);
    count_en.q5_txiu_cnt_en                      <= (st == S1_RHEAD && head0_info.sop && head0_info.dscp == PRI_Q5);
end


//---------------------------------------------------------------------------------------
// function                                                                                    
//---------------------------------------------------------------------------------------

function logic [KEEP_W-1:0] gen_last_tkeep;
    input [$clog2(KEEP_W):0] valid_byte_cnt;   // 字节个数
    integer i;
    logic [KEEP_W-1:0] tmp;
    gen_last_tkeep = {KEEP_W{1'b0}};
    tmp = 1'b0;
    if (valid_byte_cnt == 0) begin
        tmp = {KEEP_W{1'b1}};
    end else begin
        for (i = 0; i < KEEP_W; i++) begin
            if (valid_byte_cnt > i)
                tmp[KEEP_W - 1 - i] = 1'b1;
            else
                break;
        end
    end
    gen_last_tkeep = tmp;
endfunction

function logic [1:0] pri_sel;
    input [2:0] pri;
    begin 
        case (pri)
            'd3: pri_sel = 'd0;
            'd5: pri_sel = 'd1;
            'd6: pri_sel = 'd2;
            'd7: pri_sel = 'd3;
            default: pri_sel = 'd0;
        endcase
    end 
    
endfunction

endmodule
