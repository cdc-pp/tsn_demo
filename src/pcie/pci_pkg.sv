`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/19 13:47:30
// Design Name: 
// Module Name: pci_pkg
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


package pci_pkg;
    parameter                           PRJ_CODE                   = 32'h3412;
    parameter                           C_VTB                      = 32'h010101;//客户版本
    parameter                           G_VTB                      = 32'h010000;//公司版本
    parameter                           NMD                        = {16'd2026,8'd12,8'd1};//年月日
    parameter                           SMS                        = {8'd0,8'd16,8'd34,8'd10};//时分秒
    parameter                           DMA_DW                     = 32'd128   ;//xdma数据宽度
    parameter                           DMA_AW                     = 32'd64    ;//xdma地址宽度
    parameter                           TX_BUF_NUM                 = 32'd1024  ;//发送每个优先级buf数量
    parameter                           RX_BUF_NUM                 = 32'd1024  ;//接收每个优先级buf数量
    
    parameter                           Multi_dip_3byte            = 8'd128;//接收组播判别字段

    //---------------------------------------------------------------------------------------
    // 发送buf 间接寄存器 偏移地址                                                                                    
    //---------------------------------------------------------------------------------------
    parameter                           TXBUF_BASE_L0              = 17'h0_5000;
    parameter                           TXBUF_BASE_L3              = 17'h0_6000;
    parameter                           TXBUF_BASE_L5              = 17'h0_7000;
    parameter                           TXBUF_BASE_L6              = 17'h0_8000;
    parameter                           TXBUF_BASE_L7              = 17'h0_9000;

    parameter                           TXBUF_BASE_H0              = 17'h1_5000;
    parameter                           TXBUF_BASE_H3              = 17'h1_6000;
    parameter                           TXBUF_BASE_H5              = 17'h1_7000;
    parameter                           TXBUF_BASE_H6              = 17'h1_8000;
    parameter                           TXBUF_BASE_H7              = 17'h1_9000;
    //---------------------------------------------------------------------------------------
    // 接收buf 间接寄存器 偏移地址                                                                                    
    //---------------------------------------------------------------------------------------
    parameter                           RXBUF_BASE_L0              = 17'h0_0000;
    parameter                           RXBUF_BASE_L3              = 17'h0_1000;
    parameter                           RXBUF_BASE_L5              = 17'h0_2000;
    parameter                           RXBUF_BASE_L6              = 17'h0_3000;
    parameter                           RXBUF_BASE_L7              = 17'h0_4000;

    parameter                           RXBUF_BASE_H0              = 17'h1_0000;
    parameter                           RXBUF_BASE_H3              = 17'h1_1000;
    parameter                           RXBUF_BASE_H5              = 17'h1_2000;
    parameter                           RXBUF_BASE_H6              = 17'h1_3000;
    parameter                           RXBUF_BASE_H7              = 17'h1_4000;
    
    
    //head0_info.sip[2:0],head0_info.dip[12:8],head0_info.dip[2:0],pri_sel(head0_info.dscp[2:0])
    localparam                          TXLIST_DP                  = 8192;//发送查表的深度 sip - 3bit / dip - 8bit / pri - 2bit 
    localparam                          FLOW_NUM                   = 8192; //发送流消息ID数量 后级模块mac使用
    localparam                          FLOW_AW                    = $clog2(FLOW_NUM);
    localparam                          MAX_LEN                    = 1472;//最大MTU 1500 ;减去IP头部20 减去UDP头部 8 ；1472=1500-20-8
    
    localparam                          PRI_Q0                     = 3'd0;
    localparam                          PRI_Q3                     = 3'd3;
    localparam                          PRI_Q5                     = 3'd5;
    localparam                          PRI_Q6                     = 3'd6;
    localparam                          PRI_Q7                     = 3'd7;
    


    typedef struct packed {
        logic                          exte_reg_wr              ;
        logic                          exte_reg_rd              ;
        logic                          exte_reg_rec             ;
        logic                          exte_reg_send            ;
        logic             [  16: 0]    exte_reg_addr            ;
        logic             [  31: 0]    exte_reg_data            ;
        logic                          exte_addr_valid          ;
        logic             [  31: 0]    exte_rdata               ;
        logic                          exte_rdata_valid         ;
        logic             [  16: 0]    exte_lock_raddr          ;
    } ext_reg;

    typedef struct packed {
        logic         [  31: 0]        flash_ctl_datao             ;
        logic                          flash_ctl_vld               ;
        logic                          flash_write_done            ;
        logic                          flash_read_done             ;
        logic         [   7: 0]        flash_read_data             ;
        logic                          flash_chip_sel              ;
    } flash_ctl;
    //模块dam_cache
    typedef struct packed {
        logic                          sop                         ;
        logic                          eop                         ;
        logic [1:0]                    ch                          ;//通道号(低2bit，仅调试保留)
        logic [11:0]                   saddr                       ;//RAM 起始地址，双buffer(4096x16B)需要12bit
        logic [8:0]                    dlen                        ;//单位16字节，单次DMA最大256字(4K分块)/129字(2K短包)，9bit足够
    } dma_cache_info;

    localparam DMA_CACHE_BW = $bits(dma_cache_info);
    
    //dma描述帧头
    typedef struct packed {
        logic                          sop                         ;
        logic                          eop                         ;
        logic [5:0]                    dscp                        ;
        logic [16:0]                   buf_len                     ;
        logic [15:0]                   dip                         ;
        logic [15:0]                   sip                         ;
        logic [20:0]                   msg_len                     ;
        logic [FLOW_AW-1:0]            flow_id                     ;
    } dma_head;
    
    //dma接收描述帧头
    typedef struct packed {
        logic                          port                        ;//端口号
        logic                          sop                         ;
        logic                          eop                         ;
        logic [5:0]                    dscp                        ;
        logic [16:0]                   buf_len                     ;
        logic [15:0]                   dip                         ;
        logic [15:0]                   sip                         ;
        logic [FLOW_AW-1:0]            flow_id                     ;
        logic [2:0]                    frame_state                 ;// bit0-seq_err bit1-超长帧，bit2-透传使能
        logic [7:0]                    fdma_wsize                  ;//写DMA长度 单位16字节
    } dma_rxhead;
   
    localparam DMA_RHEAD_W = $bits(dma_rxhead);
    
    //dma接收描述帧头
    typedef struct packed {
        logic                          sop                         ;
        logic                          eop                         ;
        logic [2:0]                    frame_state                 ;// bit0-seq_err bit1-超长帧，bit2-透传使能
        logic [5:0]                    dscp                        ;
        logic [3:0]                    rev0                        ;
        logic [16:0]                   msg_len                     ;
        logic [15:0]                   dip                         ;
        logic [15:0]                   sip                         ;
        logic [18:0]                   rev1                        ;
        logic [12:0]                   flow_id                     ;
        logic [31:0]                   rev2                        ;
    } dma_rx_dsc_head;
    
    localparam DMA_DSC_RHEAD_W = $bits(dma_rx_dsc_head);
    
    //dma发送描述帧头
    typedef struct packed {
        logic                          sop                         ;
        logic                          eop                         ;
        logic [2:0]                    rev0                        ; 
        logic [5:0]                    dscp                        ;
        logic [3:0]                    rev1                        ;
        logic [16:0]                   msg_len                     ;
        logic [15:0]                   dip                         ;
        logic [15:0]                   sip                         ;
        logic [10:0]                   rev2                        ;
        logic [20:0]                   msg_total                   ;
        logic [31:0]                   rev3                        ;
    } dma_tx_dsc_head;
    
    localparam DMA_DSC_WHEAD_W = $bits(dma_tx_dsc_head);
    
    //发送建表
    typedef struct packed {
        logic [2:0]                    sip                         ;//取第一字节低3bit
        logic [4:0]                    sdip                        ;//取第二节接的低5bit
        logic [2:0]                    fdip                        ;//取第一字节的低3bit
        logic [1:0]                    pri                         ;//Q7 Q6 Q5 Q3优先级 左到右 3 2 1 0
    } txlist_id;
    //IPV4帧头
    typedef struct packed {
        logic [3:0]                    version                     ;//IPv4 固定为 4
        logic [3:0]                    IHL                         ;//固定 5 
        logic [5:0]                    DSCP                        ;//优先级
        logic [1:0]                    ECN                         ;//默认0
        logic [15:0]                   total_len                   ;//IP 首部 + IP 数据，最大 65535 字节
        logic [15:0]                   ident                       ;//用txlist_id 填充
        logic                          flag_0                      ;//bit0 默认0
        logic                          flag_df                     ;//1 -- 不分片  0 -- 分片报文
        logic                          flag_mf                     ;//1 -- 表示后面“还有分片”  0 -- 表示最后一个分片
        logic [12:0]                   offset_8byte                ;//以 8 字节为单位
        logic [7:0]                    TTL                         ;//默认FF
        logic [7:0]                    protocol                    ;//默认UDP 8'd17
        logic [15:0]                   head_checksum               ;//校验和
        logic [31:0]                   sip                         ;
        logic [31:0]                   dip                         ;
    } IPv4_head;

    //UDP帧头
    //SrcPort = {SOP(1), EOP(1), MsgSeq(4), FragSeq(10)}
    typedef struct packed {
        logic                          sop                         ;//消息首片标志
        logic                          eop                         ;//消息尾片标志
        logic [3:0]                    msg_seq                     ;//消息序号 0..15
        logic [9:0]                    frag_seq                    ;//片序号 0..1023
        logic [15:0]                   udp_dport                   ;//目的端口号
        logic [15:0]                   udp_len                     ;//数据payload UDP 头(8) + 数据(payload)
        logic [15:0]                   udp_checksum                ;//数据校验和
    } udp_head;

    
    
endpackage


/*
127–80	DMAC（6B）
79–32	SMAC（6B）
31–16	EtherType（2B）
15–12	IP Version
11–8	IP IHL
7–2	IP DSCP
1–0	IP ECN
128bit 字 1（byte 16–31）

bit 位置	字段
127–112	IP Total Length
111–96	IP Identification
95–80	IP Flags + Fragment Offset
79–72	IP TTL
71–64	IP Protocol
63–48	IP Header Checksum
47–16	IP 源地址（4B）
15–0	IP 目的地址高 16bit（byte 30–31）
128bit 字 2（byte 32–47）

bit 位置	字段
127–112	IP 目的地址低 16bit（byte 32–33）
111–96	UDP 源端口
95–80	UDP 目的端口
79–64	UDP Length
63–48	UDP Checksum
47–0	Payload 前 4 字节（byte 42–45）
*/