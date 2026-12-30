`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/31 19:36:55
// Design Name:
// Module Name: udp_packet_mod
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

import pcie_declares::*;
import eth_declares::*;
import oc_crc_func::*;
import utils_func::*;

module udp_packet_mod(
input                           sys_clk,
input                           sys_rst,

input                           uoe_count_clr,
output logic[63:0]              uoe_chnltx_count,

udp_txintf.sink                 udp_user_txinf,
udp_txintf.sink                 cnp_user_txinf,
input logic[47:0]               udp_src_mac,
input logic[31:0]               src_ip,

output logic[15:0]              udp_txchnl,
input logic[31:0]               udp_src_ip,
input logic[15:0]               udp_src_port,
input logic[3:0]                netf_port,

input[63:0]                     rtc_time,
input                           rtc_frame_req,
output logic                    rtc_frame_ack,

input                           s_mac_axis_tx_tready,
output logic [127:0]            s_mac_axis_tx_tdata,
output logic [15:0]             s_mac_axis_tx_tkeep,
output logic [31:0]             s_mac_axis_tx_tuser,
output logic                    s_mac_axis_tx_tlast,
output logic                    s_mac_axis_tx_tvalid
);

typedef struct packed{
logic[15:0]                 pkt_len;
logic[15:0]                 pkt_sn;
logic[31:0]                 pkt_dst_ip;
logic[5:0]                  pkt_dscp;
logic[15:0]                 pkt_offset;
logic[47:0]                 pkt_dmac;
}fragm_info_t;
localparam FRAGM_INFO_BITW = $bits(fragm_info_t);

typedef enum logic[3:0]{
    PKT_IDLE,
    PKT_PSTH,
    PKT_NOP0,
    PKT_NOP1,
    PKT_UDPF,
    PKT_UDPM,
    PKT_RTC ,
    PKT_DONE
} pkt_state_t;

pkt_state_t                 pkt_st;
logic[5:0]                  pkt_step;
logic[31:0]                 ip_udp_chksum;
logic[31:0]                 ip_udp_chksum_w;
logic[15:0]                 ip_sum_len;
logic[16:0]                 ip_remain_len;
logic[31:0]                 udp_dst_ip;
logic[47:0]                 udp_dst_mac;
logic[15:0]                 udp_stream_id;

logic                       udp_datfifo_empty;
logic                       udp_datfifo_rden;
logic[127:0]                udp_datfifo_rdata;
logic[15:0]                 udp_datfifo_rkeep;

logic                       udp_datfifo_rsof;
logic                       udp_datfifo_reof;
logic                       udp_datfifo_rsop;
logic                       udp_datfifo_reop;

logic                       udp_datfifo_rsof_w;
logic                       udp_datfifo_reof_w;
logic                       udp_datfifo_rsop_w;
logic                       udp_datfifo_reop_w;

logic                       udp_datfifo_pfull;
logic                       udp_datfifo_full;
logic                       udp_datfifo_rvld;
logic                       udp_infofifo_empty;
logic                       udp_infofifo_rden;
user_udptype_t              udp_infofifo_rdata;
user_udptype_t              udp_infofifo_wdata;
logic                       udp_infofifo_pfull;
logic                       udp_infofifo_full;

logic                       cnp_datfifo_empty;
logic                       cnp_datfifo_rden;
logic[127:0]                cnp_datfifo_rdata;
logic[15:0]                 cnp_datfifo_rkeep;
logic                       cnp_datfifo_rsof;
logic                       cnp_datfifo_reof;

logic                       cnp_datfifo_rsop_w;
logic                       cnp_datfifo_reop_w;
logic                       cnp_datfifo_rsof_w;
logic                       cnp_datfifo_reof_w;
logic                       cnp_datfifo_pfull;
logic                       cnp_datfifo_full;
logic                       cnp_datfifo_rvld;
logic                       cnp_infofifo_empty;
logic                       cnp_infofifo_rden;
user_udptype_t              cnp_infofifo_rdata;
user_udptype_t              cnp_infofifo_wdata;
logic                       cnp_infofifo_pfull;
logic                       cnp_infofifo_full;

logic                       tx_datfifo_empty;
logic                       tx_datfifo_rden;
logic[127:0]                tx_datfifo_rdata;
logic[15:0]                 tx_datfifo_rkeep;
logic                       tx_datfifo_pfull;
logic                       tx_datfifo_full;
logic                       tx_datfifo_rvld;
logic                       tx_infofifo_empty;
logic                       tx_infofifo_rden;
user_udptype_t              tx_infofifo_rdata;

logic[15:0]                 ident_flag;
logic[9:0]                  udp_rkeep_bufr;
logic[79:0]                 udp_rdata_bufr;
logic[1:0]                  udp_txsel;

logic                       udp_fragmbuf_wren;
logic[CAW:0]                udp_fragmbuf_waddr;
fragm_info_t                udp_fragmbuf_wdata;

logic[CAW:0]                udp_fragmbuf_raddr;
fragm_info_t                udp_fragmbuf_rdata;
logic[31:0]                 udp_srctx_cnt;

assign ip_udp_chksum_w              = (ip_udp_chksum[15:0] + ip_udp_chksum[31:16]);

assign udp_datfifo_rsof             = udp_datfifo_rsof_w & udp_datfifo_rvld;
assign udp_datfifo_reof             = udp_datfifo_reof_w & udp_datfifo_rvld;
assign udp_datfifo_rsop             = udp_datfifo_rsof_w & udp_datfifo_rsop_w;
assign udp_datfifo_reop             = udp_datfifo_rsof_w & udp_datfifo_reop_w;

assign udp_user_txinf.udp_tready    = ((udp_datfifo_pfull==1'b0) && (udp_infofifo_pfull==1'b0));
assign udp_infofifo_wdata.chnl      = udp_user_txinf.udp_tchnl;
assign udp_infofifo_wdata.dip       = udp_user_txinf.udp_dip;
assign udp_infofifo_wdata.dport     = udp_user_txinf.udp_dport;
assign udp_infofifo_wdata.dscp      = udp_user_txinf.udp_dscp;
assign udp_infofifo_wdata.dmac      = udp_user_txinf.udp_dmac;
assign udp_infofifo_wdata.len       = udp_user_txinf.udp_length;
assign udp_infofifo_wdata.strmid    = udp_user_txinf.udp_strmid;

assign cnp_datfifo_rsof             = cnp_datfifo_rsof_w & cnp_datfifo_rvld;
assign cnp_datfifo_reof             = cnp_datfifo_reof_w & cnp_datfifo_rvld;
assign cnp_user_txinf.udp_tready    = ((cnp_datfifo_pfull==1'b0) && (cnp_infofifo_pfull==1'b0));
assign cnp_infofifo_wdata.chnl      = cnp_user_txinf.udp_tchnl;
assign cnp_infofifo_wdata.dip       = cnp_user_txinf.udp_dip;
assign cnp_infofifo_wdata.dport     = cnp_user_txinf.udp_dport;
assign cnp_infofifo_wdata.dscp      = cnp_user_txinf.udp_dscp;
assign cnp_infofifo_wdata.dmac      = cnp_user_txinf.udp_dmac;
assign cnp_infofifo_wdata.len       = cnp_user_txinf.udp_length;

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        udp_srctx_cnt <= 32'd0;
    end
    else begin
        if(udp_user_txinf.udp_teof & udp_user_txinf.udp_tready & udp_user_txinf.udp_tvalid)begin
            udp_srctx_cnt <= udp_srctx_cnt + 1;
        end
        else begin
            udp_srctx_cnt <= udp_srctx_cnt;
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        uoe_chnltx_count <= 64'b0;
    end
    else begin
        if(uoe_count_clr)begin
            uoe_chnltx_count <= 64'b0;
        end
        else if(s_mac_axis_tx_tvalid & s_mac_axis_tx_tlast)begin
            uoe_chnltx_count <= uoe_chnltx_count + 1;
        end
        else begin
            uoe_chnltx_count <= uoe_chnltx_count;
        end
    end
end

always @(*)begin
    case(udp_txsel)
        2'd1:
        begin
            tx_datfifo_empty    = udp_datfifo_empty;
            tx_datfifo_rdata    = udp_datfifo_rdata;
            tx_datfifo_rkeep    = udp_datfifo_rkeep;
            tx_datfifo_pfull    = udp_datfifo_pfull;
            tx_datfifo_full     = udp_datfifo_full;
            tx_datfifo_rvld     = udp_datfifo_rvld;
            tx_infofifo_empty   = udp_infofifo_empty;
            tx_infofifo_rdata   = udp_infofifo_rdata;
        end
        2'd2:
        begin
            tx_datfifo_empty    = cnp_datfifo_empty;
            tx_datfifo_rdata    = cnp_datfifo_rdata;
            tx_datfifo_rkeep    = cnp_datfifo_rkeep;
            tx_datfifo_pfull    = cnp_datfifo_pfull;
            tx_datfifo_full     = cnp_datfifo_full;
            tx_datfifo_rvld     = cnp_datfifo_rvld;
            tx_infofifo_empty   = cnp_infofifo_empty;
            tx_infofifo_rdata   = cnp_infofifo_rdata;
        end
        default:
        begin
            tx_datfifo_empty    = 1'b1;
            tx_datfifo_rdata    = 128'b0;
            tx_datfifo_rkeep    = 16'b0;
            tx_datfifo_pfull    = 1'b0;
            tx_datfifo_full     = 1'b0;
            tx_datfifo_rvld     = 1'b0;
            tx_infofifo_empty   = 1'b1;
            tx_infofifo_rdata   = 128'b0;
        end
    endcase
end

assign udp_datfifo_rden             = (udp_txsel == 2'd1)? tx_datfifo_rden : 1'b0;
assign udp_infofifo_rden            = (udp_txsel == 2'd1)? tx_infofifo_rden : 1'b0;
assign cnp_datfifo_rden             = (udp_txsel == 2'd2)? tx_datfifo_rden : 1'b0;
assign cnp_infofifo_rden            = (udp_txsel == 2'd2)? tx_infofifo_rden : 1'b0;

assign udp_fragmbuf_raddr           = udp_infofifo_rdata.chnl;
assign s_mac_axis_tx_tuser         = (pkt_st == PKT_IDLE) ? {16'b0,udp_infofifo_rdata.chnl} : {udp_stream_id,netf_port[2:0],netf_port[3],udp_txchnl[11:0]};


always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
        rtc_frame_ack   <= 1'b0;
    else if(pkt_st == PKT_RTC && pkt_step == 0)
        rtc_frame_ack   <= 1'b1;
    else
        rtc_frame_ack   <= 1'b0;
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        pkt_st <= PKT_IDLE;
        ip_remain_len <= 17'd0;
        ip_sum_len <= 16'd0;
        udp_txchnl <= 16'd0;
        udp_stream_id <= 16'd0;
        pkt_step <= 6'd0;
        ip_udp_chksum <= 32'b0;
        udp_dst_ip <= 32'b0;
        tx_datfifo_rden <= 1'b0;
        tx_infofifo_rden <= 1'b0;
        s_mac_axis_tx_tdata <= 128'b0;
        s_mac_axis_tx_tkeep <= 16'b0;
        s_mac_axis_tx_tlast <= 1'b0;
        s_mac_axis_tx_tvalid <= 1'b0;
        udp_rkeep_bufr <= 10'b0;
        udp_rdata_bufr <= 80'b0;
        udp_txsel <= 2'd0;
        ident_flag <= 16'd0;
        udp_fragmbuf_wren <= 1'b0;
        udp_fragmbuf_waddr <= 'b0;
        udp_fragmbuf_wdata <= {FRAGM_INFO_BITW{1'b0}};
    end
    else begin
        udp_fragmbuf_wren <= 1'b0;
        case(pkt_st)
            PKT_IDLE:
            begin
                pkt_step <= 0;
                tx_datfifo_rden <= 1'b0;
                tx_infofifo_rden <= 1'b0;
                s_mac_axis_tx_tdata <= 128'b0;
                s_mac_axis_tx_tkeep <= 16'b0;
                s_mac_axis_tx_tlast <= 1'b0;
                s_mac_axis_tx_tvalid <= 1'b0;
                if((cnp_datfifo_empty==1'b0) && s_mac_axis_tx_tready)begin
                    ip_remain_len <= cnp_infofifo_rdata.len + 17'h1C;
                    pkt_st <= PKT_UDPF;
                    udp_dst_ip <= cnp_infofifo_rdata.dip;
                    udp_txchnl <= cnp_infofifo_rdata.chnl;
                    udp_txsel <= 2'd2;
                    udp_stream_id <= 16'b0;
                end
                else if(rtc_frame_req) begin
                    pkt_st      <= PKT_RTC;
                    udp_txchnl  <= 16'd0;
                    udp_stream_id <= 16'b0;
                end
                else if((udp_infofifo_empty == 1'b0) && s_mac_axis_tx_tready && udp_datfifo_rsop)begin
                    ip_remain_len <= udp_infofifo_rdata.len + 17'h14 + 16'd8;
                    pkt_st <= (udp_infofifo_rdata.chnl == PSTH_CHNL)? PKT_PSTH : PKT_UDPF;
                    tx_datfifo_rden <= (udp_infofifo_rdata.chnl == PSTH_CHNL);
                    udp_txchnl <= udp_infofifo_rdata.chnl;
                    udp_dst_ip <= udp_infofifo_rdata.dip;
                    udp_dst_mac <= udp_infofifo_rdata.dmac;
                    udp_stream_id <= udp_infofifo_rdata.strmid;

                    udp_txsel <= 2'd1;

                    udp_fragmbuf_waddr <= udp_infofifo_rdata.chnl;
                    udp_fragmbuf_wdata.pkt_len <= udp_infofifo_rdata.len[15:0] + 16'd8;     // 在短帧或者分片帧的第0帧，获取报文总长
                    udp_fragmbuf_wdata.pkt_sn <= ident_flag;
                    udp_fragmbuf_wdata.pkt_dst_ip <= udp_infofifo_rdata.dip;
                    udp_fragmbuf_wdata.pkt_dscp <= udp_infofifo_rdata.dscp;
                    udp_fragmbuf_wdata.pkt_offset <= 16'b0;
                    udp_fragmbuf_wdata.pkt_dmac <= udp_infofifo_rdata.dmac;
                end
                else if((udp_infofifo_empty == 1'b0) && s_mac_axis_tx_tready && (udp_datfifo_rsop == 1'b0))begin
                    pkt_st <= PKT_NOP0;
                    tx_datfifo_rden <= 1'b0;
                    udp_txsel <= 2'd1;

                    udp_txchnl <= udp_infofifo_rdata.chnl;
                    udp_fragmbuf_waddr <= udp_infofifo_rdata.chnl;

                    udp_stream_id <= udp_infofifo_rdata.strmid;
                end
                else begin
                    pkt_st <= PKT_IDLE;
                    udp_txsel <= 2'd0;
                end
            end
            PKT_NOP0: begin pkt_st <= PKT_NOP1; end
            PKT_NOP1:
            begin
                pkt_st <= PKT_UDPM;
                ip_remain_len <= (udp_fragmbuf_rdata.pkt_len - udp_fragmbuf_rdata.pkt_offset) + 17'h14;       // 分片包后续剩下长�?
                udp_dst_ip <= udp_fragmbuf_rdata.pkt_dst_ip;
                // 在发送分片报文的过程中，�?要更新的信息只有 offset、sn�?
                // 其他信息保持不变
                udp_fragmbuf_wdata <= udp_fragmbuf_rdata;
            end

            // 透传报文
            PKT_PSTH:
            begin
                s_mac_axis_tx_tvalid <= tx_datfifo_rvld;
                s_mac_axis_tx_tdata  <= tx_datfifo_rdata;
                s_mac_axis_tx_tkeep  <= tx_datfifo_rkeep;
                s_mac_axis_tx_tlast  <= udp_datfifo_reof;
                if(udp_datfifo_reof & tx_datfifo_rvld)begin
                    pkt_st <= PKT_DONE;
                    tx_datfifo_rden <= 1'b0;
                    tx_infofifo_rden <= 1'b1;
                end
                else begin
                    pkt_st <= PKT_PSTH;
                    tx_datfifo_rden <= 1'b1;
                    tx_infofifo_rden <= 1'b0;
                end
            end

            // 短帧或则分片帧第1帧
            PKT_UDPF:
            begin
                pkt_step <= pkt_step + 1;
                s_mac_axis_tx_tvalid <= 1'b1;
                case(pkt_step)
                    6'd0:
                    begin
                        s_mac_axis_tx_tlast <= 1'b0;
                        s_mac_axis_tx_tkeep <= 16'hFFFF;
                        s_mac_axis_tx_tdata <= {
                                                    udp_dst_mac,
                                                    udp_src_mac,
                                                    16'h0800,
                                                    8'h45,udp_fragmbuf_wdata.pkt_dscp[5:0],2'b0
                                                };

                        ip_udp_chksum       <= {8'h45,udp_fragmbuf_wdata.pkt_dscp[5:0],2'b0};

                        if(ip_remain_len >= IP_MTU)begin
                            ip_sum_len <= IP_MTU;
                            ip_remain_len <= ip_remain_len - IP_MTU;
                        end
                        else begin
                            ip_sum_len <= ip_remain_len;
                            ip_remain_len <= 17'd0;
                        end
                    end
                    6'd1:
                    begin
                        s_mac_axis_tx_tvalid <= 1'b0;
                        ip_udp_chksum <= ip_udp_chksum + ident_flag[15:0]  + {1'b0,(~(|ip_remain_len)),(|ip_remain_len),13'b0} + 16'h8011;
                    end
                    6'd2:
                    begin
                        s_mac_axis_tx_tvalid <= 1'b0;
                        ip_udp_chksum <= ip_udp_chksum + udp_src_ip[31:16] + udp_src_ip[15:0] + udp_dst_ip[31:16] + udp_dst_ip[15:0];
                    end
                    6'd3:
                    begin
                        s_mac_axis_tx_tvalid <= 1'b0;
                        ip_udp_chksum <= ip_udp_chksum[31:16] + ip_udp_chksum[15:0] + ip_sum_len;
                        udp_fragmbuf_wdata.pkt_offset <= (ip_sum_len - 16'd20);
                    end
                    6'd4:
                    begin
                        tx_datfifo_rden <= 1'b1;
                        ip_sum_len <= ip_sum_len - 16'd18;
                        s_mac_axis_tx_tdata <= {
                                                    ip_sum_len,                                                             // IP 长度
                                                    ident_flag[15:0],
                                                    {1'b0,(~(|ip_remain_len)),(|ip_remain_len),13'b0},                     // more flag offset
                                                    16'h8011,
                                                    (~ip_udp_chksum_w[15:0]),
                                                    udp_src_ip[31:0],
                                                    udp_dst_ip[31:16]
                                                };
                    end
                    6'd5:
                    begin
                        s_mac_axis_tx_tdata <= {
                                                    udp_dst_ip[15:0],
                                                    udp_src_port[15:0],
                                                    tx_infofifo_rdata.dport[15:0],
                                                    udp_fragmbuf_wdata.pkt_len[15:0],               // UDP 报文长度
                                                    16'b0,
                                                    tx_datfifo_rdata[127:80]
                                                };

                        udp_rkeep_bufr <= tx_datfifo_rkeep[9:0];
                        udp_rdata_bufr <= tx_datfifo_rdata[79:0];

                        if(tx_datfifo_rvld)begin
                            ip_sum_len <= (ip_sum_len > 16'd16)? (ip_sum_len - 16'd16) : 16'b0;
                            if(ip_sum_len <= 16'd16)begin
                                // 剩余长度数据，当前时钟节拍就能全部发�?
                                pkt_step <= 6'd8;
                                tx_datfifo_rden <= 1'b0;
                                tx_infofifo_rden <= 1'b1;

                                s_mac_axis_tx_tkeep <= {10'h3FF,tx_datfifo_rkeep[15:10]};
                                s_mac_axis_tx_tlast <= 1'b1;
                            end
                            else if((ip_sum_len <= 16'd26) && (ip_sum_len > 16'd16))begin
                                // 后续FIFO中没有数据了，中间数据保存到 udp_rkeep_bufr �? udp_rdata_bufr
                                pkt_step <= 6'd7;
                                tx_datfifo_rden <= 1'b0;
                                tx_infofifo_rden <= 1'b0;
                                s_mac_axis_tx_tkeep <= 16'hFFFF;
                                s_mac_axis_tx_tlast <= 1'b0;
                            end
                            else begin
                                pkt_step <= 6'd6;
                                tx_datfifo_rden <= 1'b1;
                                tx_infofifo_rden <= 1'b0;
                                s_mac_axis_tx_tkeep <= 16'hFFFF;
                                s_mac_axis_tx_tlast <= 1'b0;
                            end
                        end
                        else begin
                            pkt_step <= pkt_step;
                            s_mac_axis_tx_tvalid <= 1'b0;
                        end
                    end
                    6'd6:
                    begin
                        s_mac_axis_tx_tdata <= {udp_rdata_bufr[79:0],udp_datfifo_rdata[127:80]};
                        udp_rkeep_bufr <= tx_datfifo_rkeep[9:0];
                        udp_rdata_bufr <= tx_datfifo_rdata[79:0];

                        if(tx_datfifo_rvld)begin
                            ip_sum_len <= (ip_sum_len > 16'd16)? (ip_sum_len - 16'd16) : 16'b0;
                            if(ip_sum_len <= 16'd16)begin
                                // 剩余长度数据，当前时钟节拍就能全部发�?
                                pkt_step <= 6'd8;
                                tx_datfifo_rden <= 1'b0;
                                tx_infofifo_rden <= 1'b1;
                                s_mac_axis_tx_tkeep <= {10'h3FF,tx_datfifo_rkeep[15:10]};
                                s_mac_axis_tx_tlast <= 1'b1;
                            end
                            else if((ip_sum_len <= 16'd26) && (ip_sum_len > 16'd16))begin
                                // 后续FIFO中没有数据了，中间数据保存到 udp_rkeep_bufr �? udp_rdata_bufr
                                pkt_step <= 6'd7;
                                tx_datfifo_rden <= 1'b0;
                                tx_infofifo_rden <= 1'b0;
                                s_mac_axis_tx_tkeep <= 16'hFFFF;
                                s_mac_axis_tx_tlast <= 1'b0;
                            end
                            else begin
                                pkt_step <= 6'd6;
                                tx_datfifo_rden <= 1'b1;
                                tx_infofifo_rden <= 1'b0;
                                s_mac_axis_tx_tkeep <= 16'hFFFF;
                                s_mac_axis_tx_tlast <= 1'b0;
                            end
                        end
                        else begin
                            pkt_step <= pkt_step;
                            s_mac_axis_tx_tvalid <= 1'b0;
                        end
                    end
                    6'd7:
                    begin
                        pkt_step <= 6'd8;
                        ip_sum_len <= 16'b0;
                        tx_datfifo_rden <= 1'b0;
                        tx_infofifo_rden <= 1'b1;
                        s_mac_axis_tx_tdata <= {udp_rdata_bufr[79:0],48'b0};
                        s_mac_axis_tx_tkeep <= {udp_rkeep_bufr[9:0],6'b0};
                        s_mac_axis_tx_tlast <= 1'b1;
                    end
                    6'd8:
                    begin
                        tx_datfifo_rden <= 1'b0;
                        tx_infofifo_rden <= 1'b0;
                        s_mac_axis_tx_tdata <= 128'b0;
                        s_mac_axis_tx_tkeep <= 16'b0;
                        s_mac_axis_tx_tvalid <= 1'b0;
                        s_mac_axis_tx_tlast <= 1'b0;
                        udp_rdata_bufr <= 80'b0;
                        udp_rkeep_bufr <= 10'b0;
                        pkt_step <= 6'd0;
                        ident_flag <= ident_flag + 1;
                        pkt_st <= PKT_DONE;
                    end
                endcase
            end

            //分片报文的后续报�?
            PKT_UDPM:
            begin
                pkt_step <= pkt_step + 1;
                s_mac_axis_tx_tvalid <= 1'b1;
                case(pkt_step)
                    6'd0:
                    begin
                        s_mac_axis_tx_tlast <= 1'b0;
                        s_mac_axis_tx_tkeep <= 16'hFFFF;
                        s_mac_axis_tx_tdata <= {
                                                    udp_fragmbuf_rdata.pkt_dmac[47:0],
                                                    udp_src_mac,
                                                    16'h0800,
                                                    8'h45,udp_fragmbuf_rdata.pkt_dscp[5:0],2'b0
                                                };
                        ip_udp_chksum <= {8'h45,udp_fragmbuf_rdata.pkt_dscp[5:0],2'b0};

                        if(ip_remain_len >= IP_MTU)begin
                            ip_sum_len <= IP_MTU;
                            ip_remain_len <= ip_remain_len - IP_MTU;
                        end
                        else begin
                            ip_sum_len <= ip_remain_len;
                            ip_remain_len <= 17'd0;
                        end
                    end
                    6'd1:
                    begin
                        s_mac_axis_tx_tvalid <= 1'b0;
                        ip_udp_chksum <= ip_udp_chksum + ip_sum_len + udp_fragmbuf_rdata.pkt_sn[15:0]  + {2'b00,(|ip_remain_len),udp_fragmbuf_rdata.pkt_offset[15:3]} + 16'h8011;
                    end
                    6'd2:
                    begin
                        s_mac_axis_tx_tvalid <= 1'b0;
                        ip_udp_chksum <= ip_udp_chksum + udp_src_ip[31:16] + udp_src_ip[15:0] + udp_fragmbuf_rdata.pkt_dst_ip[31:16] + udp_fragmbuf_rdata.pkt_dst_ip[15:0];
                    end
                    6'd3:
                    begin
                        s_mac_axis_tx_tvalid <= 1'b0;
                        ip_udp_chksum <= ip_udp_chksum[31:16] + ip_udp_chksum[15:0];
                    end
                    6'd4:
                    begin
                        tx_datfifo_rden <= 1'b1;
                        ip_sum_len <= (ip_sum_len - 16'd18);
                        udp_fragmbuf_wdata.pkt_offset <= udp_fragmbuf_rdata.pkt_offset + ip_sum_len - 16'd20;
                        s_mac_axis_tx_tdata <= {
                                                ip_sum_len,       // IP报文长度，如果是分片报文，则表示报文总长
                                                udp_fragmbuf_rdata.pkt_sn[15:0],
                                                {2'b00,(|ip_remain_len),udp_fragmbuf_rdata.pkt_offset[15:3]},    // offset �?8Bytes倍数
                                                16'h8011,
                                                (~ip_udp_chksum_w[15:0]),
                                                udp_src_ip[31:0],
                                                udp_fragmbuf_rdata.pkt_dst_ip[31:16]
                                            };
                    end
                    6'd5:
                    begin
                        udp_rkeep_bufr <= tx_datfifo_rkeep[1:0];
                        udp_rdata_bufr <= tx_datfifo_rdata[15:0];
                        s_mac_axis_tx_tdata <= {udp_fragmbuf_rdata.pkt_dst_ip[15:0],tx_datfifo_rdata[127:16]};

                        if(tx_datfifo_rvld)begin
                            ip_sum_len <= (ip_sum_len > 16'd16)? (ip_sum_len - 16'd16) : 16'b0;

                            if(ip_sum_len <= 16'd16)begin
                                // 剩余长度数据，当前时钟节拍就能全部发�?
                                pkt_step <= 6'd8;
                                tx_datfifo_rden <= 1'b0;
                                tx_infofifo_rden <= 1'b1;

                                s_mac_axis_tx_tkeep <= {2'b11,tx_datfifo_rkeep[15:2]};        // �?2Bytes 放到udp_rdata_bufr
                                s_mac_axis_tx_tlast <= 1'b1;
                            end
                            else if((ip_sum_len <= 16'd18) && (ip_sum_len > 16'd16))begin
                                // 后续FIFO中没有数据了，中间数据保存到 udp_rkeep_bufr �? udp_rdata_bufr
                                pkt_step <= 6'd7;
                                tx_datfifo_rden <= 1'b0;
                                tx_infofifo_rden <= 1'b0;
                                s_mac_axis_tx_tkeep <= 16'hFFFF;
                                s_mac_axis_tx_tlast <= 1'b0;
                            end
                            else begin
                                pkt_step <= 6'd6;
                                tx_datfifo_rden <= 1'b1;
                                tx_infofifo_rden <= 1'b0;
                                s_mac_axis_tx_tkeep <= 16'hFFFF;
                                s_mac_axis_tx_tlast <= 1'b0;
                            end
                        end
                        else begin
                            pkt_step <= pkt_step;
                            s_mac_axis_tx_tvalid <= 1'b0;
                        end
                    end
                    6'd6:
                    begin
                        udp_rkeep_bufr <= tx_datfifo_rkeep[1:0];
                        udp_rdata_bufr <= tx_datfifo_rdata[15:0];
                        s_mac_axis_tx_tdata <= {udp_rdata_bufr[15:0],tx_datfifo_rdata[127:16]};
                        if(tx_datfifo_rvld)begin
                            ip_sum_len <= (ip_sum_len > 16'd16)? (ip_sum_len - 16'd16) : 16'b0;
                            if(ip_sum_len <= 16'd16)begin
                                // 剩余长度数据，当前时钟节拍就能全部发�?
                                pkt_step <= 6'd8;
                                tx_datfifo_rden <= 1'b0;
                                tx_infofifo_rden <= 1'b1;

                                s_mac_axis_tx_tkeep <= {2'b11,tx_datfifo_rkeep[15:2]};        // �?2Bytes 放到udp_rdata_bufr
                                s_mac_axis_tx_tlast <= 1'b1;
                            end
                            else if((ip_sum_len <= 16'd18) && (ip_sum_len > 16'd16))begin
                                // 后续FIFO中没有数据了，中间数据保存到 udp_rkeep_bufr �? udp_rdata_bufr
                                pkt_step <= 6'd7;
                                tx_datfifo_rden <= 1'b0;
                                tx_infofifo_rden <= 1'b0;
                                s_mac_axis_tx_tkeep <= 16'hFFFF;
                                s_mac_axis_tx_tlast <= 1'b0;
                            end
                            else begin
                                pkt_step <= 6'd6;
                                tx_datfifo_rden <= 1'b1;
                                tx_infofifo_rden <= 1'b0;
                                s_mac_axis_tx_tkeep <= 16'hFFFF;
                                s_mac_axis_tx_tlast <= 1'b0;
                            end
                        end
                        else begin
                            pkt_step <= pkt_step;
                            s_mac_axis_tx_tvalid <= 1'b0;
                        end
                    end
                    6'd7:
                    begin
                        pkt_step <= 6'd8;
                        ip_sum_len <= 16'b0;
                        tx_datfifo_rden <= 1'b0;
                        tx_infofifo_rden <= 1'b1;
                        s_mac_axis_tx_tkeep <= {udp_rkeep_bufr[1:0],14'b0};
                        s_mac_axis_tx_tdata <= {udp_rdata_bufr[15:0],112'b0};
                        s_mac_axis_tx_tlast <= 1'b1;
                    end
                    6'd8:
                    begin
                        tx_datfifo_rden <= 1'b0;
                        tx_infofifo_rden <= 1'b0;
                        s_mac_axis_tx_tdata <= 128'b0;
                        s_mac_axis_tx_tkeep <= 16'b0;
                        s_mac_axis_tx_tvalid <= 1'b0;
                        s_mac_axis_tx_tlast <= 1'b0;
                        udp_rdata_bufr <= 80'b0;
                        udp_rkeep_bufr <= 10'b0;
                        pkt_step <= 6'd0;
                        pkt_st <= PKT_DONE;
                    end
                endcase
            end
            PKT_RTC:begin
                pkt_step <= pkt_step + 1;
                case(pkt_step)
                    6'd0:begin
                        s_mac_axis_tx_tlast <= 1'b0;
                        s_mac_axis_tx_tvalid<= 1'b1;
                        s_mac_axis_tx_tkeep <= 16'hFFFF;
                        s_mac_axis_tx_tdata <= {48'hFFFF_FFFF_FFFF,udp_src_mac,16'h88F8,8'h45,8'b0};
                        ip_udp_chksum       <= {8'h45,8'b0};
                        ip_sum_len          <= 16'd45;
                    end
                    6'd1:begin
                        s_mac_axis_tx_tvalid<= 1'b0;
                        ip_udp_chksum       <= ip_udp_chksum + ip_sum_len + ident_flag[15:0]  + 16'd0 + 16'h2011;
                    end
                    6'd2:begin
                        s_mac_axis_tx_tvalid<= 1'b0;
                        ip_udp_chksum       <= ip_udp_chksum + src_ip[31:16] + src_ip[15:0] + 16'hE0_E0 + 16'h00_00;
                    end
                    6'd3:begin
                        s_mac_axis_tx_tvalid<= 1'b0;
                        ip_udp_chksum       <= ip_udp_chksum[31:16] + ip_udp_chksum[15:0];
                    end
                    6'd4:begin
                        s_mac_axis_tx_tvalid<= 1'b1;
                        s_mac_axis_tx_tdata <= {ip_sum_len,ident_flag[15:0],16'd0,16'h2011,(~ip_udp_chksum_w[15:0]),src_ip[31:0],16'hE0_E0};
                    end
                    6'd5:begin
                        s_mac_axis_tx_tvalid<= 1'b1;
                        s_mac_axis_tx_tdata <= {16'h0,16'h0,16'h0,16'h00_19,16'h0,48'h0};
                    end
                    6'd6:
                    begin
                        s_mac_axis_tx_tvalid<= 1'b1;
                        s_mac_axis_tx_tdata <= {rtc_time,64'h0};
                        s_mac_axis_tx_tkeep <= 16'hFF_E0;
                        s_mac_axis_tx_tlast <= 1'b1;
                        ident_flag          <= ident_flag + 1;
                        pkt_st              <= PKT_DONE;
                    end
                endcase
            end
            PKT_DONE:
            begin
                pkt_st <= PKT_IDLE;
                tx_datfifo_rden <= 1'b0;
                tx_infofifo_rden <= 1'b0;
                s_mac_axis_tx_tdata <= 128'b0;
                s_mac_axis_tx_tkeep <= 16'b0;
                s_mac_axis_tx_tlast <= 1'b0;
                s_mac_axis_tx_tvalid <= 1'b0;
                udp_fragmbuf_wren <= (|ip_remain_len);
            end
        endcase
    end
end

//--------------------------------------------------------------------------------------------------------
// UDP 发�?�缓�?
sfifo_ctrl_mod #(
//    .FIFO_MEMORY_TYPE       ("distributed"              ),
    .WRITE_DATA_WIDTH       (UUDPTYPE_BITW              ),
    .READ_DATA_WIDTH        (UUDPTYPE_BITW              ),
    .FIFO_WRITE_DEPTH       (512                        ),
    .PROG_FULL_THRESH       (400                        )
)u_udp_infofifo_mod(
    .rst                    (sys_rst                    ),
    .clk                    (sys_clk                    ),
    .din                    (udp_infofifo_wdata         ),
    .wr_en                  (udp_user_txinf.udp_tvalid & udp_user_txinf.udp_tsof ),
    .rd_en                  (udp_infofifo_rden          ),
    .dout                   (udp_infofifo_rdata         ),
    .full                   (udp_infofifo_full          ),
    .almost_full            (),
    .empty                  (udp_infofifo_empty         ),
    .almost_empty           (),
    .prog_full              (udp_infofifo_pfull         ),
    .rd_data_count          (),
    .wr_data_count          (),
    .wr_rst_busy            (),
    .rd_rst_busy            ()
);

assign udp_datfifo_rvld = (udp_datfifo_rden && (udp_datfifo_empty==1'b0));

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH       (148                        ),
    .READ_DATA_WIDTH        (148                        ),
    .FIFO_WRITE_DEPTH       (256                        ),
    .PROG_FULL_THRESH       (120                        )
)u_udp_datfifo_mod(
    .rst                    (sys_rst                    ),
    .clk                    (sys_clk                    ),
    .din                    ({
                                udp_user_txinf.udp_tsop,
                                udp_user_txinf.udp_teop,
                                udp_user_txinf.udp_tsof,
                                udp_user_txinf.udp_teof,
                                udp_user_txinf.udp_tkeep,
                                udp_user_txinf.udp_tdata
                            }                           ),
    .wr_en                  (udp_user_txinf.udp_tvalid      ),
    .rd_en                  (udp_datfifo_rden           ),
    .dout                   ({
                                udp_datfifo_rsop_w,
                                udp_datfifo_reop_w,
                                udp_datfifo_rsof_w,
                                udp_datfifo_reof_w,
                                udp_datfifo_rkeep,
                                udp_datfifo_rdata
                            }                           ),
    .full                   (udp_datfifo_full           ),
    .almost_full            (),
    .empty                  (udp_datfifo_empty          ),
    .almost_empty           (),
    .prog_full              (udp_datfifo_pfull          ),
    .rd_data_count          (),
    .wr_data_count          (),
    .wr_rst_busy            (),
    .rd_rst_busy            ()
);

sdpram_ctrl_mod #(
    .WWIDTH                 (FRAGM_INFO_BITW            ),
    .RWIDTH                 (FRAGM_INFO_BITW            ),
    .DEPTH                  (MAX_CHNL_NUM               )
)u_udp_fragmbuf_mod(
    .rst                    (sys_rst                    ),
    .clka                   (sys_clk                    ),
    .wea                    (udp_fragmbuf_wren          ),
    .addra                  (udp_fragmbuf_waddr         ),
    .dina                   (udp_fragmbuf_wdata         ),

    .clkb                   (sys_clk                    ),
    .addrb                  (udp_fragmbuf_raddr         ),
    .doutb                  (udp_fragmbuf_rdata         )
);

//--------------------------------------------------------------------------------------------------------
// CNP发�?�缓�?
sfifo_ctrl_mod #(
    .FIFO_MEMORY_TYPE       ("distributed"              ),
    .WRITE_DATA_WIDTH       (UUDPTYPE_BITW              ),
    .READ_DATA_WIDTH        (UUDPTYPE_BITW              ),
    .FIFO_WRITE_DEPTH       (64                         ),
    .PROG_FULL_THRESH       (32                         )
)u_cnp_infofifo_mod(
    .rst                    (sys_rst                    ),
    .clk                    (sys_clk                    ),
    .din                    (cnp_infofifo_wdata         ),
    .wr_en                  (cnp_user_txinf.udp_tvalid & cnp_user_txinf.udp_tsof          ),
    .rd_en                  (cnp_infofifo_rden          ),
    .dout                   (cnp_infofifo_rdata         ),
    .full                   (cnp_infofifo_full          ),
    .almost_full            (),
    .empty                  (cnp_infofifo_empty         ),
    .almost_empty           (),
    .prog_full              (cnp_infofifo_pfull         ),
    .rd_data_count          (),
    .wr_data_count          (),
    .wr_rst_busy            (),
    .rd_rst_busy            ()
);

assign cnp_datfifo_rvld = (cnp_datfifo_rden && (cnp_datfifo_empty==1'b0));

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH       (148                        ),
    .READ_DATA_WIDTH        (148                        ),
    .FIFO_WRITE_DEPTH       (256                        ),
    .PROG_FULL_THRESH       (120                        )
)u_cnp_datfifo_mod(
    .rst                    (sys_rst                    ),
    .clk                    (sys_clk                    ),
    .din                    ({
                                cnp_user_txinf.udp_tsop,
                                cnp_user_txinf.udp_teop,
                                cnp_user_txinf.udp_tsof,
                                cnp_user_txinf.udp_teof,
                                cnp_user_txinf.udp_tkeep,
                                cnp_user_txinf.udp_tdata
                            }                           ),
    .wr_en                  (cnp_user_txinf.udp_tvalid      ),
    .rd_en                  (cnp_datfifo_rden           ),
    .dout                   ({
                                cnp_datfifo_rsop_w,
                                cnp_datfifo_reop_w,
                                cnp_datfifo_rsof_w,
                                cnp_datfifo_reof_w,
                                cnp_datfifo_rkeep,
                                cnp_datfifo_rdata
                            }                           ),
    .full                   (cnp_datfifo_full           ),
    .almost_full            (),
    .empty                  (cnp_datfifo_empty          ),
    .almost_empty           (),
    .prog_full              (cnp_datfifo_pfull          ),
    .rd_data_count          (),
    .wr_data_count          (),
    .wr_rst_busy            (),
    .rd_rst_busy            ()
);
//--------------------------------------------------------------------------------------------------------

`ifndef SIM_MOD
generate
if(0)begin
ila_udp_packet_mod u_ila_udp_packet_mod(
    .clk(sys_clk),
    .probe0({
        udp_user_txinf.udp_tsof,
        udp_user_txinf.udp_teof,
        udp_user_txinf.udp_tvalid,
        udp_user_txinf.udp_tready,
        udp_user_txinf.udp_tchnl,
        udp_user_txinf.udp_length,
        udp_user_txinf.udp_tdata,

        s_mac_axis_tx_tready,
        s_mac_axis_tx_tdata,
        s_mac_axis_tx_tkeep,
        s_mac_axis_tx_tuser,
        s_mac_axis_tx_tlast,
        s_mac_axis_tx_tvalid,
        pkt_st,
        pkt_step,
        uoe_chnltx_count,
        udp_src_mac,
        udp_txchnl,
        udp_src_ip,
        udp_src_port,
        udp_user_txinf.udp_strmid,
        udp_user_txinf.udp_tchnl
    })
);
end
endgenerate
`endif

endmodule
