`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/19 14:46:34
// Design Name:
// Module Name: udp_unpack_mod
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

module udp_unpack_mod(
input                       sys_clk,
input                       sys_rst,

output logic[31:0]          udp_rxpkt_dst_ip,
output logic[15:0]          udp_rxpkt_dst_port,
(* keep="true" *)output logic                udp_rxpkt_query_req,
input logic[11:0]           udp_rxpkt_rchnl_code,
input logic                 udp_rxpkt_rchnl_hit,

udp_rxintf.source           udp_rx_out,
udp_rxintf.source           udp_user_seginf,

input[127:0]                s_mac_axis_rx_tdata,
input[15:0]                 s_mac_axis_rx_tkeep,
input                       s_mac_axis_rx_tlast,
input[15:0]                 s_mac_axis_rx_tuser,
input[15:0]                 s_mac_axis_rx_tlen,
input                       s_mac_axis_rx_tvalid
);

localparam SEG_TMOUT_VAL = 16'd750;        // ms

typedef struct packed {
logic[31:0]                 ip;
logic[15:0]                 port;
logic[5:0]                  dscp;
logic[15:0]                 segm_id;
logic[10:0]                 chnl;
logic[15:0]                 pktlen;
logic                       busy;
logic[15:0]                 tmout;
}ip_segminfo_t;
localparam IP_SEGMINFO_BITW = $bits(ip_segminfo_t);

typedef enum logic[3:0]{
    ST_MAC,
    ST_IP,
    ST_NOP0,
    ST_JUDG,
    ST_UDP_SF,
    ST_UDP_SM,
    ST_UDP_ST0,
    ST_UDP_ST1,
    ST_UDP_LF,
    ST_UDP_LM,
    ST_UDP_LT0,
    ST_UDP_LT1,
    ST_PSTH,
    ST_DISC
}state_t;

state_t                         st;
logic[9:0]                      rx_pkt_cnt;
logic[31:0]                     ptsh_rxpkt_cnt;
logic[19:0]                     pulse_1ms_cnt;
logic[15:0]                     seg_tmout_cnt;

logic[127:0]                    s_mac_axis_rx_tdata_d0;
logic[15:0]                     s_mac_axis_rx_tkeep_d0;
logic                           s_mac_axis_rx_tlast_d0;
logic[15:0]                     s_mac_axis_rx_tuser_d0;
logic[15:0]                     s_mac_axis_rx_tlen_d0;
logic                           s_mac_axis_rx_tvalid_d0;

logic[127:0]                    s_mac_axis_rx_tdata_d1;
logic[15:0]                     s_mac_axis_rx_tkeep_d1;
logic                           s_mac_axis_rx_tlast_d1;
logic[15:0]                     s_mac_axis_rx_tuser_d1;
logic                           s_mac_axis_rx_tvalid_d1;
logic[15:0]                     s_mac_axis_rx_tlen_d1;

logic[127:0]                    s_mac_axis_rx_tdata_d2;
logic[15:0]                     s_mac_axis_rx_tkeep_d2;
logic                           s_mac_axis_rx_tlast_d2;
logic[15:0]                     s_mac_axis_rx_tuser_d2;
logic                           s_mac_axis_rx_tvalid_d2;
logic[15:0]                     s_mac_axis_rx_tlen_d2;

logic[127:0]                    s_mac_axis_rx_tdata_d3;
logic[15:0]                     s_mac_axis_rx_tkeep_d3;
logic                           s_mac_axis_rx_tlast_d3;
logic[15:0]                     s_mac_axis_rx_tuser_d3;
logic                           s_mac_axis_rx_tvalid_d3;
logic[15:0]                     s_mac_axis_rx_tlen_d3;

udp_netpkt_hdr                  udp_rxpkt_info;
logic[3:0]                      udp_netf_d;
logic                           udp_shoft_packet_flag;
logic[127:0]                    int_axis_data_buf;
logic[15:0]                     int_axis_keep_buf;

logic                           tsof_d;
logic                           teof_d;
logic[15:0]                     udp_rx_len_dr;
logic[31:0]                     unpack_pktnum_cnt;
logic[31:0]                     inmod_pktnum_cnt;

logic[31:0]                     ip_rxpkt_src_ip;
logic[15:0]                     ip_rxpkt_frag_id;
logic[11:0]                     segm_inx;
ip_segminfo_t                   segminfo_buf[(MAX_BLKBUF_NUM-1):0];
logic[(MAX_BLKBUF_NUM-1):0]     segminfo_buf_tmout;
logic                           pkt_first_pkt_flag;
logic[1:0]                      fragm_shift_flag;
logic                           ip_rxpkt_chnl_hit;
logic                           pkt_last_pkt_flag;
logic[3:0]                      step;
logic                           udp_rxpkt_query_req_d;

always @(posedge sys_clk)begin
    s_mac_axis_rx_tdata_d0  <= s_mac_axis_rx_tdata;
    s_mac_axis_rx_tkeep_d0  <= (s_mac_axis_rx_tvalid)? s_mac_axis_rx_tkeep : 16'b0;
    s_mac_axis_rx_tlast_d0  <= s_mac_axis_rx_tlast & s_mac_axis_rx_tvalid;
    s_mac_axis_rx_tuser_d0  <= s_mac_axis_rx_tuser;
    s_mac_axis_rx_tvalid_d0 <= s_mac_axis_rx_tvalid;
    s_mac_axis_rx_tlen_d0   <= s_mac_axis_rx_tlen;


    s_mac_axis_rx_tdata_d1  <= s_mac_axis_rx_tdata_d0;
    s_mac_axis_rx_tkeep_d1  <= s_mac_axis_rx_tkeep_d0;
    s_mac_axis_rx_tlast_d1  <= s_mac_axis_rx_tlast_d0;
    s_mac_axis_rx_tuser_d1  <= s_mac_axis_rx_tuser_d0;
    s_mac_axis_rx_tvalid_d1 <= s_mac_axis_rx_tvalid_d0;
    s_mac_axis_rx_tlen_d1   <= s_mac_axis_rx_tlen_d0;

    s_mac_axis_rx_tdata_d2  <= s_mac_axis_rx_tdata_d1;
    s_mac_axis_rx_tkeep_d2  <= s_mac_axis_rx_tkeep_d1;
    s_mac_axis_rx_tlast_d2  <= s_mac_axis_rx_tlast_d1;
    s_mac_axis_rx_tuser_d2  <= s_mac_axis_rx_tuser_d1;
    s_mac_axis_rx_tvalid_d2 <= s_mac_axis_rx_tvalid_d1;
    s_mac_axis_rx_tlen_d2   <= s_mac_axis_rx_tlen_d1;

    s_mac_axis_rx_tdata_d3  <= s_mac_axis_rx_tdata_d2;
    s_mac_axis_rx_tkeep_d3  <= s_mac_axis_rx_tkeep_d2;
    s_mac_axis_rx_tlast_d3  <= s_mac_axis_rx_tlast_d2;
    s_mac_axis_rx_tuser_d3  <= s_mac_axis_rx_tuser_d2;
    s_mac_axis_rx_tvalid_d3 <= s_mac_axis_rx_tvalid_d2;
    s_mac_axis_rx_tlen_d3   <= s_mac_axis_rx_tlen_d2;
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        pulse_1ms_cnt <= 20'd0;
    end
    else begin
        if(pulse_1ms_cnt == 20'd124999)begin
            pulse_1ms_cnt <= 20'd0;
        end
        else begin
            pulse_1ms_cnt <= pulse_1ms_cnt + 20'd1;
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        inmod_pktnum_cnt <= 32'b0;
    end
    else begin
        if(s_mac_axis_rx_tvalid & s_mac_axis_rx_tlast)begin
            inmod_pktnum_cnt <= inmod_pktnum_cnt + 32'd1;
        end
        else begin
            inmod_pktnum_cnt <= inmod_pktnum_cnt;
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        unpack_pktnum_cnt <= 32'b0;
    end
    else begin
        if(udp_rx_out.udp_teof & udp_rx_out.udp_tvalid)begin
            unpack_pktnum_cnt <= unpack_pktnum_cnt +1;
        end
        else begin
            unpack_pktnum_cnt <= unpack_pktnum_cnt;
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        rx_pkt_cnt <= 10'b0;
    end
    else begin
        if( s_mac_axis_rx_tvalid )begin
            rx_pkt_cnt <= (s_mac_axis_rx_tlast)? 10'b0 : (rx_pkt_cnt + 10'd1);
        end
        else begin
            rx_pkt_cnt <= rx_pkt_cnt;
        end
    end
end

assign udp_rx_out.udp_tsop          = (udp_shoft_packet_flag || (st == ST_PSTH))? udp_rx_out.udp_tvalid : udp_rx_out.udp_tvalid & pkt_first_pkt_flag;
assign udp_rx_out.udp_teop          = (udp_shoft_packet_flag || (st == ST_PSTH))? udp_rx_out.udp_tvalid : udp_rx_out.udp_tvalid & pkt_last_pkt_flag;

assign udp_rx_out.udp_tsof          = udp_rx_out.udp_tvalid & tsof_d;
assign udp_rx_out.udp_teof          = udp_rx_out.udp_tvalid & teof_d;
assign udp_user_seginf.udp_tsof     = udp_user_seginf.udp_tvalid & tsof_d;
assign udp_user_seginf.udp_teof     = udp_user_seginf.udp_tvalid & teof_d;

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        tsof_d <= 1'b1;
    end
    else begin
        if(udp_rx_out.udp_teof | udp_user_seginf.udp_teof)
            tsof_d <= 1'b1;
        else if(udp_rx_out.udp_tvalid | udp_user_seginf.udp_tvalid)
            tsof_d <= 1'b0;
        else
            tsof_d <= tsof_d;
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        udp_rx_len_dr <= 16'b0;
        teof_d <= 1'b0;
    end
    else begin
        case(st)
            ST_JUDG:
            begin
                teof_d <= 1'b0;
                if(udp_shoft_packet_flag || pkt_first_pkt_flag)begin
                    udp_rx_len_dr <= (udp_rxpkt_info.ip.total_len - 16'd28);
                end
                else begin
                    udp_rx_len_dr <= (udp_rxpkt_info.ip.total_len - 16'd20);
                end
            end
            ST_UDP_SF,ST_UDP_SM,ST_UDP_LF,ST_UDP_LM:
            begin
                teof_d <= (udp_rx_len_dr <= 16'd16);
                if(s_mac_axis_rx_tvalid_d0)begin
                    udp_rx_len_dr <= (udp_rx_len_dr > 16'd16)? (udp_rx_len_dr - 16'd16) : 16'b0;
                end
            end
            ST_UDP_ST0,ST_UDP_ST1,ST_UDP_LT0,ST_UDP_LT1:
            begin
                teof_d <= 1'b1;
                udp_rx_len_dr <= 16'b0;
            end
            ST_PSTH:
            begin
                udp_rx_len_dr <= 16'b0;
                teof_d <= s_mac_axis_rx_tlast_d3;
            end
        endcase
    end
end

always @(*)begin
    segm_inx = 12'b0;
    ip_rxpkt_chnl_hit = 1'b0;
    for(int ii=0; ii<MAX_BLKBUF_NUM; ii=ii+1)begin
        if( segminfo_buf[ii].busy && ({segminfo_buf[ii].ip,segminfo_buf[ii].segm_id} == {ip_rxpkt_src_ip,ip_rxpkt_frag_id}) )begin
            ip_rxpkt_chnl_hit = 1'b1;
            segm_inx = ii;
        end
        else if( (segminfo_buf[ii].busy == 1'b0) && pkt_first_pkt_flag )begin
            ip_rxpkt_chnl_hit = 1'b1;
            segm_inx = ii;
        end
    end
end

//------------------------------------------------------------------------------------------------
// 提取分片报文数据
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        udp_user_seginf.udp_tchnl   <= 'b0;
        udp_user_seginf.udp_sip      <= 32'b0;
        udp_user_seginf.udp_sport    <= 16'b0;
        udp_user_seginf.udp_dscp     <= 6'b0;
        udp_user_seginf.udp_length  <= 16'b0;
        udp_user_seginf.udp_offset  <= 13'b0;
        udp_user_seginf.udp_segid   <= 16'b0;
    end
    else begin
        udp_user_seginf.udp_segid   <= udp_rxpkt_info.ip.identif;
        udp_user_seginf.udp_offset  <= (|udp_rxpkt_info.ip.frag_offet[12:0])?({udp_rxpkt_info.ip.frag_offet[12:0],3'b0}-16'd8) : 16'b0;
        if((st == ST_UDP_LF))begin
            if(pkt_first_pkt_flag)begin
                udp_user_seginf.udp_tchnl   <= {4'b0,udp_rxpkt_rchnl_code};
                udp_user_seginf.udp_sip      <= udp_rxpkt_info.ip.src_ip;
                udp_user_seginf.udp_sport    <= udp_rxpkt_info.udp.src_port;
                udp_user_seginf.udp_dscp     <= udp_rxpkt_info.ip.diff_serv[7:2];
                udp_user_seginf.udp_length  <= udp_rxpkt_info.udp.length;           //  此长度是告知软件报文的有效长�?
            end
            else begin
                udp_user_seginf.udp_tchnl   <= segminfo_buf[segm_inx].chnl;
                udp_user_seginf.udp_sip      <= segminfo_buf[segm_inx].ip;
                udp_user_seginf.udp_sport    <= segminfo_buf[segm_inx].port;
                udp_user_seginf.udp_dscp     <= segminfo_buf[segm_inx].dscp;
                udp_user_seginf.udp_length  <= udp_rxpkt_info.udp.length;
            end
        end
    end
end

assign udp_user_seginf.udp_tsop = udp_user_seginf.udp_tvalid & pkt_first_pkt_flag;
assign udp_user_seginf.udp_teop = udp_user_seginf.udp_tvalid & pkt_last_pkt_flag;

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        udp_user_seginf.udp_tvalid <= 1'b0;
        udp_user_seginf.udp_tdata <= 128'b0;
        udp_user_seginf.udp_tkeep <= 16'b0;
    end
    else begin
        udp_user_seginf.udp_tvalid <= 1'b0;
        case(st)
            ST_UDP_LF,ST_UDP_LT0:
            begin
                udp_user_seginf.udp_tvalid <= (s_mac_axis_rx_tvalid_d0 || (st == ST_UDP_LT0));
                udp_user_seginf.udp_tdata <= {int_axis_data_buf[47:0],s_mac_axis_rx_tdata_d0[127:48]};
            //    udp_user_seginf.udp_tkeep <= {int_axis_keep_buf[5:0],s_mac_axis_rx_tkeep_d0[15:6]};
                case(udp_rx_len_dr)
                    16'd1  :  begin udp_user_seginf.udp_tkeep <= 16'b1000_0000_0000_0000;end
                    16'd2  :  begin udp_user_seginf.udp_tkeep <= 16'b1100_0000_0000_0000;end
                    16'd3  :  begin udp_user_seginf.udp_tkeep <= 16'b1110_0000_0000_0000;end
                    16'd4  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_0000_0000_0000;end
                    16'd5  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1000_0000_0000;end
                    16'd6  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1100_0000_0000;end
                    16'd7  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1110_0000_0000;end
                    16'd8  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_0000_0000;end
                    16'd9  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1000_0000;end
                    16'd10 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1100_0000;end
                    16'd11 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1110_0000;end
                    16'd12 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1111_0000;end
                    16'd13 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1111_1000;end
                    16'd14 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1111_1100;end
                    16'd15 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1111_1110;end
                    default : begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1111_1111; end
                endcase
            end
            ST_UDP_LM,ST_UDP_LT1:
            begin
                udp_user_seginf.udp_tvalid <= (s_mac_axis_rx_tvalid_d0 || (st == ST_UDP_LT1));
                udp_user_seginf.udp_tdata <= {int_axis_data_buf[111:0],s_mac_axis_rx_tdata_d0[127:112]};
            //   udp_user_seginf.udp_tkeep <= {int_axis_keep_buf[13:0],s_mac_axis_rx_tkeep_d0[15:14]};
                case(udp_rx_len_dr)
                    16'd1  :  begin udp_user_seginf.udp_tkeep <= 16'b1000_0000_0000_0000;end
                    16'd2  :  begin udp_user_seginf.udp_tkeep <= 16'b1100_0000_0000_0000;end
                    16'd3  :  begin udp_user_seginf.udp_tkeep <= 16'b1110_0000_0000_0000;end
                    16'd4  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_0000_0000_0000;end
                    16'd5  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1000_0000_0000;end
                    16'd6  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1100_0000_0000;end
                    16'd7  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1110_0000_0000;end
                    16'd8  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_0000_0000;end
                    16'd9  :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1000_0000;end
                    16'd10 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1100_0000;end
                    16'd11 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1110_0000;end
                    16'd12 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1111_0000;end
                    16'd13 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1111_1000;end
                    16'd14 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1111_1100;end
                    16'd15 :  begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1111_1110;end
                    default : begin udp_user_seginf.udp_tkeep <= 16'b1111_1111_1111_1111; end
                endcase
            end
        endcase
    end
end

//------------------------------------------------------------------------------------------------
// 提取短帧报文数据
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        udp_rx_out.udp_tvalid   <= 1'b0;
        udp_rx_out.udp_tdata    <= 128'b0;
        udp_rx_out.udp_tchnl    <= 1'b0;
        udp_rx_out.udp_sip      <= 32'b0;
        udp_rx_out.udp_sport    <= 16'b0;
        udp_rx_out.udp_tkeep    <= 16'b0;
        udp_rx_out.udp_dscp     <= 6'b0;
        udp_rx_out.udp_length   <= 16'b0;
        udp_rx_out.udp_segid    <= 16'b0;
        udp_rx_out.udp_fraglen  <= 16'b0;
        udp_rx_out.udp_offset   <= 16'b0;
        udp_rx_out.udp_netf     <= 4'b0;
    end
    else begin
        udp_rx_out.udp_tvalid <= 1'b0;
        case(st)
            ST_UDP_SF:
            begin
                udp_rx_out.udp_tchnl        <= {4'b0,udp_rxpkt_rchnl_code};
                udp_rx_out.udp_sport         <= udp_rxpkt_info.udp.src_port;
                udp_rx_out.udp_sip           <= udp_rxpkt_info.ip.src_ip;
                udp_rx_out.udp_dscp          <= udp_rxpkt_info.ip.diff_serv[7:2];
                udp_rx_out.udp_length       <= udp_rxpkt_info.udp.length;
                udp_rx_out.udp_segid        <= udp_rxpkt_info.ip.identif;
                udp_rx_out.udp_fraglen      <= (udp_rxpkt_info.ip.total_len - 16'd28);
                udp_rx_out.udp_offset       <= 16'b0;
                udp_rx_out.udp_netf         <= udp_netf_d;

                if( (s_mac_axis_rx_tvalid_d0) && (st==ST_UDP_SF) )begin
                    udp_rx_out.udp_tdata    <= {int_axis_data_buf[47:0],s_mac_axis_rx_tdata_d0[127:48]};
                    udp_rx_out.udp_tvalid   <= (|udp_rx_len_dr);

                    case(udp_rx_len_dr)
                        16'd1  : begin udp_rx_out.udp_tkeep <= 16'b1000_0000_0000_0000;end
                        16'd2  : begin udp_rx_out.udp_tkeep <= 16'b1100_0000_0000_0000;end
                        16'd3  : begin udp_rx_out.udp_tkeep <= 16'b1110_0000_0000_0000;end
                        16'd4  : begin udp_rx_out.udp_tkeep <= 16'b1111_0000_0000_0000;end
                        16'd5  : begin udp_rx_out.udp_tkeep <= 16'b1111_1000_0000_0000;end
                        16'd6  : begin udp_rx_out.udp_tkeep <= 16'b1111_1100_0000_0000;end
                        16'd7  : begin udp_rx_out.udp_tkeep <= 16'b1111_1110_0000_0000;end
                        16'd8  : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_0000_0000;end
                        16'd9  : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1000_0000;end
                        16'd10 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1100_0000;end
                        16'd11 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1110_0000;end
                        16'd12 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_0000;end
                        16'd13 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1000;end
                        16'd14 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1100;end
                        16'd15 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1110;end
                        default : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1111; end
                    endcase
                end
            end
            ST_UDP_ST0:
            begin
                udp_rx_out.udp_tchnl        <= {4'b0,udp_rxpkt_rchnl_code};
                udp_rx_out.udp_sport         <= udp_rxpkt_info.udp.src_port;
                udp_rx_out.udp_sip           <= udp_rxpkt_info.ip.src_ip;
                udp_rx_out.udp_dscp          <= udp_rxpkt_info.ip.diff_serv[7:2];
                udp_rx_out.udp_length       <= udp_rxpkt_info.udp.length;
                udp_rx_out.udp_fraglen      <= (udp_rxpkt_info.ip.total_len - 16'd28);
                udp_rx_out.udp_segid        <= udp_rxpkt_info.ip.identif;
                udp_rx_out.udp_offset       <= 16'b0;
                udp_rx_out.udp_netf         <= udp_netf_d;

                udp_rx_out.udp_tdata        <= {int_axis_data_buf[47:0],s_mac_axis_rx_tdata_d0[127:48]};
                udp_rx_out.udp_tvalid       <= (|udp_rx_len_dr);

                case(udp_rx_len_dr)
                    16'd1  : begin udp_rx_out.udp_tkeep <= 16'b1000_0000_0000_0000;end
                    16'd2  : begin udp_rx_out.udp_tkeep <= 16'b1100_0000_0000_0000;end
                    16'd3  : begin udp_rx_out.udp_tkeep <= 16'b1110_0000_0000_0000;end
                    16'd4  : begin udp_rx_out.udp_tkeep <= 16'b1111_0000_0000_0000;end
                    16'd5  : begin udp_rx_out.udp_tkeep <= 16'b1111_1000_0000_0000;end
                    16'd6  : begin udp_rx_out.udp_tkeep <= 16'b1111_1100_0000_0000;end
                    16'd7  : begin udp_rx_out.udp_tkeep <= 16'b1111_1110_0000_0000;end
                    16'd8  : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_0000_0000;end
                    16'd9  : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1000_0000;end
                    16'd10 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1100_0000;end
                    16'd11 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1110_0000;end
                    16'd12 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_0000;end
                    16'd13 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1000;end
                    16'd14 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1100;end
                    16'd15 : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1110;end
                    default : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1111; end
                endcase
            end
            ST_UDP_SM:
            begin
                udp_rx_out.udp_tvalid       <=  (s_mac_axis_rx_tvalid_d0);
                udp_rx_out.udp_tdata        <=  {int_axis_data_buf[111:0],s_mac_axis_rx_tdata_d0[127:112]};
                udp_rx_out.udp_tchnl        <=  segminfo_buf[segm_inx].chnl;
                udp_rx_out.udp_sip           <=  segminfo_buf[segm_inx].ip;
                udp_rx_out.udp_sport         <=  segminfo_buf[segm_inx].port;
                udp_rx_out.udp_dscp          <=  segminfo_buf[segm_inx].dscp;
                udp_rx_out.udp_length       <=  segminfo_buf[segm_inx].pktlen;
                udp_rx_out.udp_segid        <=  udp_rxpkt_info.ip.identif;
                udp_rx_out.udp_fraglen      <= (udp_rxpkt_info.ip.total_len - 16'd20);
                udp_rx_out.udp_offset       <= ({udp_rxpkt_info.ip.frag_offet[12:0],3'b0}-16'd8);
                udp_rx_out.udp_netf         <= udp_netf_d;

                case(udp_rx_len_dr)
                    16'd1  :  begin udp_rx_out.udp_tkeep <= 16'b1000_0000_0000_0000;end
                    16'd2  :  begin udp_rx_out.udp_tkeep <= 16'b1100_0000_0000_0000;end
                    16'd3  :  begin udp_rx_out.udp_tkeep <= 16'b1110_0000_0000_0000;end
                    16'd4  :  begin udp_rx_out.udp_tkeep <= 16'b1111_0000_0000_0000;end
                    16'd5  :  begin udp_rx_out.udp_tkeep <= 16'b1111_1000_0000_0000;end
                    16'd6  :  begin udp_rx_out.udp_tkeep <= 16'b1111_1100_0000_0000;end
                    16'd7  :  begin udp_rx_out.udp_tkeep <= 16'b1111_1110_0000_0000;end
                    16'd8  :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_0000_0000;end
                    16'd9  :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1000_0000;end
                    16'd10 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1100_0000;end
                    16'd11 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1110_0000;end
                    16'd12 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_0000;end
                    16'd13 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1000;end
                    16'd14 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1100;end
                    16'd15 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1110;end
                    default : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1111; end
                endcase
            end
            ST_UDP_ST1:
            begin
                udp_rx_out.udp_tvalid       <= (|udp_rx_len_dr);
                udp_rx_out.udp_tdata        <=  {int_axis_data_buf[111:0],s_mac_axis_rx_tdata_d0[127:112]};
                udp_rx_out.udp_tchnl        <=  segminfo_buf[segm_inx].chnl;
                udp_rx_out.udp_sip       	<=  segminfo_buf[segm_inx].ip;
                udp_rx_out.udp_sport      	<=  segminfo_buf[segm_inx].port;
                udp_rx_out.udp_dscp       	<=  segminfo_buf[segm_inx].dscp;
                udp_rx_out.udp_length       <=  segminfo_buf[segm_inx].pktlen;
                udp_rx_out.udp_segid        <=  udp_rxpkt_info.ip.identif;
                udp_rx_out.udp_fraglen      <= (udp_rxpkt_info.ip.total_len - 16'd20);
                udp_rx_out.udp_offset       <= ({udp_rxpkt_info.ip.frag_offet[12:0],3'b0}-16'd8);
                udp_rx_out.udp_netf         <= udp_netf_d;

                case(udp_rx_len_dr)
                    16'd1  :  begin udp_rx_out.udp_tkeep <= 16'b1000_0000_0000_0000;end
                    16'd2  :  begin udp_rx_out.udp_tkeep <= 16'b1100_0000_0000_0000;end
                    16'd3  :  begin udp_rx_out.udp_tkeep <= 16'b1110_0000_0000_0000;end
                    16'd4  :  begin udp_rx_out.udp_tkeep <= 16'b1111_0000_0000_0000;end
                    16'd5  :  begin udp_rx_out.udp_tkeep <= 16'b1111_1000_0000_0000;end
                    16'd6  :  begin udp_rx_out.udp_tkeep <= 16'b1111_1100_0000_0000;end
                    16'd7  :  begin udp_rx_out.udp_tkeep <= 16'b1111_1110_0000_0000;end
                    16'd8  :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_0000_0000;end
                    16'd9  :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1000_0000;end
                    16'd10 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1100_0000;end
                    16'd11 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1110_0000;end
                    16'd12 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_0000;end
                    16'd13 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1000;end
                    16'd14 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1100;end
                    16'd15 :  begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1110;end
                    default : begin udp_rx_out.udp_tkeep <= 16'b1111_1111_1111_1111; end
                endcase
            end
            ST_PSTH:
            begin
                udp_rx_out.udp_tdata    	<= s_mac_axis_rx_tdata_d3;
                udp_rx_out.udp_tvalid   	<= s_mac_axis_rx_tvalid_d3;
                udp_rx_out.udp_tchnl    	<= PSTH_CHNL;
                udp_rx_out.udp_tkeep    	<= s_mac_axis_rx_tkeep_d3;
                udp_rx_out.udp_length   	<= s_mac_axis_rx_tlen_d3;
                udp_rx_out.udp_fraglen  	<= s_mac_axis_rx_tlen_d3;
				
				udp_rx_out.udp_netf    		<= udp_netf_d;
				
                udp_rx_out.udp_sport     	<= 16'b0;
                udp_rx_out.udp_sip       	<= 32'b0;
                udp_rx_out.udp_dscp      	<= 6'b0;
                udp_rx_out.udp_offset  		<= 16'b0;
                udp_rx_out.udp_segid    	<= 16'b0;
            end
        endcase
    end
end

//------------------------------------------------------------------------------------------------------------------------------------------
assign udp_rxpkt_query_req      = (((st== ST_IP) && (udp_rxpkt_info.ip.protocol == IP_PRO_UDP)) || udp_rxpkt_query_req_d);
assign udp_rxpkt_dst_port       = (st== ST_IP)? s_mac_axis_rx_tdata[80 +: 16] : udp_rxpkt_info.udp.dst_port[15:0];
assign udp_rxpkt_dst_ip         = (st== ST_IP)? {udp_rxpkt_info.ip.dst_ip[31:16], s_mac_axis_rx_tdata[112 +: 16]} : udp_rxpkt_info.ip.dst_ip;

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        seg_tmout_cnt <= 16'd0;
    end
    else begin
        if(pulse_1ms_cnt == 20'd124999)begin
            seg_tmout_cnt <= seg_tmout_cnt + 1;
        end
        else begin
            seg_tmout_cnt <= seg_tmout_cnt;
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        st <= ST_MAC;
        step <= 4'd0;
        ptsh_rxpkt_cnt <= 32'b0;
        udp_rxpkt_query_req_d <= 1'b0;
        udp_rxpkt_info <= {BITW_UDPHDR{1'b0}};
        int_axis_keep_buf <= 16'b0;
        int_axis_data_buf <= 128'b0;
        ip_rxpkt_src_ip <= 32'b0;
        ip_rxpkt_frag_id <= 16'b0;
        pkt_first_pkt_flag <= 1'b0;
        pkt_last_pkt_flag <= 1'b0;
        fragm_shift_flag <= 2'b00;
        udp_shoft_packet_flag <= 1'b0;
        udp_netf_d <= 4'b0;
        segminfo_buf_tmout <= {MAX_BLKBUF_NUM{1'b0}};
        for(integer ii=0; ii<MAX_BLKBUF_NUM; ii=ii+1)begin
            segminfo_buf[ii] <= {IP_SEGMINFO_BITW{1'b0}};
        end
    end
    else begin

        segminfo_buf_tmout <= {MAX_BLKBUF_NUM{1'b0}};

        for(integer ii=0; ii<MAX_BLKBUF_NUM; ii=ii+1)begin
            if(segminfo_buf[ii].busy && (segminfo_buf[ii].tmout == seg_tmout_cnt))begin
                segminfo_buf[ii]                <= {IP_SEGMINFO_BITW{1'b0}};
                segminfo_buf_tmout[ii]          <= 1'b1;
            end
        end

        case(st)
            ST_MAC:
            begin
                step <= 4'd0;
                udp_rxpkt_query_req_d           <= 1'b0;
                pkt_first_pkt_flag              <= 1'b0;
                pkt_last_pkt_flag               <= 1'b0;
                fragm_shift_flag                <= 2'b00;
                udp_shoft_packet_flag           <= 1'b0;
                udp_rxpkt_info                  <= {BITW_UDPHDR{1'b0}};

                udp_rxpkt_info.mac.src_mac      <= s_mac_axis_rx_tdata[79:32];
                udp_rxpkt_info.mac.dst_mac      <= s_mac_axis_rx_tdata[127:80];
                udp_rxpkt_info.mac.net_type     <= s_mac_axis_rx_tdata[31:16];
                udp_rxpkt_info.ip.ver           <= s_mac_axis_rx_tdata[15:12];
                udp_rxpkt_info.ip.hdr_len       <= s_mac_axis_rx_tdata[11:8];
                udp_rxpkt_info.ip.diff_serv     <= s_mac_axis_rx_tdata[7:0];
                udp_netf_d                      <= (s_mac_axis_rx_tuser[0]==1'b0)? 4'b0001 : 4'b0010;

                if(s_mac_axis_rx_tvalid)begin
                    if(s_mac_axis_rx_tdata[31:16] == IP_TYPE)begin
                        st <= ST_IP;
                    end
                    else begin
                        st <= ST_PSTH;
                    end
                end
            end
            ST_IP:
            begin
                if(s_mac_axis_rx_tvalid)begin
                    case(rx_pkt_cnt)
                        10'd1:
                        begin
                            udp_rxpkt_info.ip.total_len     <= s_mac_axis_rx_tdata[127:112];
                            udp_rxpkt_info.ip.identif       <= s_mac_axis_rx_tdata[111:96];
                            udp_rxpkt_info.ip.resv          <= s_mac_axis_rx_tdata[95];
                            udp_rxpkt_info.ip.dont_frag     <= s_mac_axis_rx_tdata[94];
                            udp_rxpkt_info.ip.more_frag     <= s_mac_axis_rx_tdata[93];
                            udp_rxpkt_info.ip.frag_offet    <= s_mac_axis_rx_tdata[92:80];
                            udp_rxpkt_info.ip.time_to_live  <= s_mac_axis_rx_tdata[79:72];
                            udp_rxpkt_info.ip.protocol      <= s_mac_axis_rx_tdata[71:64];
                            udp_rxpkt_info.ip.chksum        <= s_mac_axis_rx_tdata[63:48];
                            udp_rxpkt_info.ip.src_ip        <= s_mac_axis_rx_tdata[47:16];
                            udp_rxpkt_info.ip.dst_ip[31:16] <= s_mac_axis_rx_tdata[15:0];

                            fragm_shift_flag                <= s_mac_axis_rx_tdata[94:93];
                            ip_rxpkt_src_ip                 <= s_mac_axis_rx_tdata[47:16];
                            ip_rxpkt_frag_id                <= s_mac_axis_rx_tdata[111:96];
                        end
                        10'd2:
                        begin
                            udp_rxpkt_query_req_d               <= (udp_rxpkt_info.ip.protocol == IP_PRO_UDP);
                            udp_rxpkt_info.ip.dst_ip[15:0]      <= s_mac_axis_rx_tdata[112 +: 16];
                            udp_rxpkt_info.udp.src_port[15:0]   <= s_mac_axis_rx_tdata[96 +: 16];
                            udp_rxpkt_info.udp.dst_port[15:0]   <= s_mac_axis_rx_tdata[80 +: 16];
                            udp_rxpkt_info.udp.length[15:0]     <= (s_mac_axis_rx_tdata[79:64] - 16'd8);
                            pkt_first_pkt_flag                  <= ((fragm_shift_flag == 2'b01) && (udp_rxpkt_info.ip.frag_offet == 13'b0));
                            pkt_last_pkt_flag                   <= ((udp_rxpkt_info.ip.more_frag==1'b0) && (|udp_rxpkt_info.ip.frag_offet));

                            if(udp_rxpkt_info.ip.protocol == IP_PRO_UDP)begin
                                st <= ST_JUDG;
                                if(((udp_rxpkt_info.ip.more_frag==1'b0) && (udp_rxpkt_info.ip.frag_offet==0)))begin //udp_rxpkt_info.ip.dont_frag ||
                                    udp_shoft_packet_flag <= 1'b1;
                                end
                                else begin
                                    udp_shoft_packet_flag <= 1'b0;
                                end
                            end
                            else begin
                                st <= ST_PSTH;
                            end
                        end
                    endcase
                end
            end
            ST_JUDG:
            begin
                if(s_mac_axis_rx_tvalid_d0)begin
                    if((udp_shoft_packet_flag==1'b0) && (pkt_first_pkt_flag==1'b0))begin
                        if(ip_rxpkt_chnl_hit)begin
                            st <= (BLK_TRANS_ENA)? ST_UDP_LM : ST_UDP_SM;
                        end
                        else begin
                            st <= ST_PSTH;
                        end
                    end
                    else begin
                        if((udp_rxpkt_rchnl_hit==1'b0) || (udp_rxpkt_rchnl_code == 0))begin
                            st <= ST_PSTH;
                        end
                        else if(udp_shoft_packet_flag)begin
                            st <= (s_mac_axis_rx_tlast_d0)? ST_UDP_ST0 : ST_UDP_SF;
                        end
                        else begin
                            if(s_mac_axis_rx_tlast_d0)begin
                                st <= (BLK_TRANS_ENA)? ST_UDP_LT1 : ST_UDP_ST1;
                            end
                            else begin
                                st <= (BLK_TRANS_ENA)? ST_UDP_LF : ST_UDP_SF;
                            end
                        end
                    end
                end
                if((udp_shoft_packet_flag==1'b0) && (pkt_first_pkt_flag==1'b0))begin
                    int_axis_data_buf <= {16'b0,s_mac_axis_rx_tdata_d0[111:0]};
                    int_axis_keep_buf <= {2'b00,s_mac_axis_rx_tkeep_d0[13:0]};
                end
                else if( s_mac_axis_rx_tvalid_d0 )begin
                    int_axis_data_buf <= {80'b0,s_mac_axis_rx_tdata_d0[47:0]};
                    int_axis_keep_buf <= {10'b00,s_mac_axis_rx_tkeep_d0[5:0]};
                end
            end
//-----------------------------------------------------------------------------------------------------------------------------
            ST_UDP_SF:
            begin
                if( s_mac_axis_rx_tvalid_d0)begin
                    if(s_mac_axis_rx_tlast_d0)begin
                        if(|s_mac_axis_rx_tkeep_d0[5:0])begin
                            st <= ST_UDP_ST0;
                        end
                        else begin
                            st <= ST_MAC;
                            udp_rxpkt_query_req_d <= 1'b0;
                        end
                    end
                end
                else begin
                    st <= ST_UDP_SF;
                end
                if( s_mac_axis_rx_tvalid_d0 )begin
                    int_axis_data_buf <= {80'b0,s_mac_axis_rx_tdata_d0[47:0]};
                    int_axis_keep_buf <= {10'b00,s_mac_axis_rx_tkeep_d0[5:0]};
                end

                if(udp_shoft_packet_flag == 1'b0)begin
                    segminfo_buf[segm_inx].chnl     <= {4'b0,udp_rxpkt_rchnl_code};
                    segminfo_buf[segm_inx].ip       <= udp_rxpkt_info.ip.src_ip;
                    segminfo_buf[segm_inx].port     <= udp_rxpkt_info.udp.src_port;
                    segminfo_buf[segm_inx].dscp      <= udp_rxpkt_info.ip.diff_serv[7:2];
                    segminfo_buf[segm_inx].pktlen   <= udp_rxpkt_info.udp.length;           //  此长度是告知软件报文的有效长�?
                    segminfo_buf[segm_inx].segm_id  <= udp_rxpkt_info.ip.identif;
                    segminfo_buf[segm_inx].busy     <= 1'b1;
                    segminfo_buf[segm_inx].tmout    <= (seg_tmout_cnt + SEG_TMOUT_VAL);
                end
            end
            ST_UDP_SM:
            begin
                if(s_mac_axis_rx_tvalid_d0 & s_mac_axis_rx_tlast_d0)begin
                    if(|s_mac_axis_rx_tkeep_d0[13:0])begin
                        st <= ST_UDP_ST1;
                    end
                    else begin
                        st <= ST_MAC;
                        udp_rxpkt_query_req_d <= 1'b0;
                        if(pkt_last_pkt_flag)begin
                            segminfo_buf[segm_inx] <= {IP_SEGMINFO_BITW{1'b0}};
                        end
                        else begin
                            segminfo_buf[segm_inx] <= segminfo_buf[segm_inx];
                        end
                    end
                end
                else begin
                    st <= ST_UDP_SM;
                end

                if( s_mac_axis_rx_tvalid_d0 )begin
                    int_axis_data_buf <= {16'b0,s_mac_axis_rx_tdata_d0[111:0]};
                    int_axis_keep_buf <= {2'b00,s_mac_axis_rx_tkeep_d0[13:0]};
                end
            end
            ST_UDP_ST0: begin st <= ST_MAC; end
            ST_UDP_ST1:
            begin
                st <= ST_MAC;
                if(pkt_last_pkt_flag)begin
                    segminfo_buf[segm_inx] <= {IP_SEGMINFO_BITW{1'b0}};
                end
                else begin
                    segminfo_buf[segm_inx] <= segminfo_buf[segm_inx];
                end
            end
//-----------------------------------------------------------------------------------------------------------------------------
            ST_UDP_LF:
            begin
                if(s_mac_axis_rx_tvalid_d0)begin
                    if(s_mac_axis_rx_tlast_d0)begin
                        if(|s_mac_axis_rx_tkeep_d0[5:0])begin
                            st <= ST_UDP_LT0;
                        end
                        else begin
                            st <= ST_MAC;
                            udp_rxpkt_query_req_d <= 1'b0;
                        end
                    end
                end
                else begin
                    st <= ST_UDP_LF;
                end

                if( s_mac_axis_rx_tvalid_d0 )begin
                    int_axis_data_buf <= {80'b0,s_mac_axis_rx_tdata_d0[47:0]};
                    int_axis_keep_buf <= {10'b00,s_mac_axis_rx_tkeep_d0[5:0]};
                end

                segminfo_buf[segm_inx].chnl     <= udp_user_seginf.udp_tchnl;
                segminfo_buf[segm_inx].ip       <= udp_user_seginf.udp_sip;
                segminfo_buf[segm_inx].port     <= udp_user_seginf.udp_sport;
                segminfo_buf[segm_inx].dscp      <= udp_user_seginf.udp_dscp;
                segminfo_buf[segm_inx].segm_id  <= udp_rxpkt_info.ip.identif;
                segminfo_buf[segm_inx].busy     <= 1'b1;
                segminfo_buf[segm_inx].tmout    <= (seg_tmout_cnt + SEG_TMOUT_VAL);
            end
            ST_UDP_LM :
            begin
                if(s_mac_axis_rx_tvalid_d0)begin
                    if(udp_rx_len_dr <= 16'd16)begin
                        st <= (s_mac_axis_rx_tlast_d0)? ST_MAC : ST_DISC;
                    end
                    else if(s_mac_axis_rx_tlast_d0)begin
                        if(|s_mac_axis_rx_tkeep_d0[13:0])begin
                            st <= ST_UDP_LT1;
                        end
                        else begin
                            st <= ST_MAC;
                            udp_rxpkt_query_req_d <= 1'b0;
                        end
                    end
                    else begin
                        st <= ST_UDP_LM;
                    end
                end
                else begin
                    st <= ST_UDP_LM;
                end

                if( s_mac_axis_rx_tvalid_d0 )begin
                    int_axis_data_buf <= {16'b0,s_mac_axis_rx_tdata_d0[111:0]};
                    int_axis_keep_buf <= {2'b00,s_mac_axis_rx_tkeep_d0[13:0]};
                end
            end
            ST_UDP_LT0 : begin st <= ST_MAC; end
            ST_UDP_LT1 : begin st <= ST_MAC; end
//-----------------------------------------------------------------------------------------------------------------------------
            ST_PSTH:
            begin
                if(s_mac_axis_rx_tlast_d3 & s_mac_axis_rx_tvalid_d3)begin
                    st <= ST_MAC;
                    udp_rxpkt_query_req_d <= 1'b0;
                    ptsh_rxpkt_cnt <= ptsh_rxpkt_cnt + 1;
                end
                else begin
                    st <= ST_PSTH;
                    ptsh_rxpkt_cnt <= ptsh_rxpkt_cnt;
                end
            end
            ST_DISC:
            begin
                if(s_mac_axis_rx_tvalid_d0 & s_mac_axis_rx_tlast_d0)begin
                    st <= ST_MAC;
                end
                else begin
                    st <= ST_DISC;
                end
            end
        endcase
    end
end

`ifndef SIM_MOD
generate
if(0)begin
ila_udp_unpack_mod u_ila_udp_unpack_mod(
    .clk(sys_clk),
    .probe0(
    {

        rx_pkt_cnt,
        ptsh_rxpkt_cnt,
        unpack_pktnum_cnt,
        inmod_pktnum_cnt,
        s_mac_axis_rx_tdata,
        s_mac_axis_rx_tkeep,
        s_mac_axis_rx_tlast,
        s_mac_axis_rx_tuser,
        s_mac_axis_rx_tlen,
        s_mac_axis_rx_tvalid,
        udp_rx_out.udp_tchnl,
        udp_rx_out.udp_segid,
        udp_rx_out.udp_offset,
        udp_rxpkt_dst_ip,
        udp_rxpkt_dst_port,
        udp_rxpkt_query_req,
        udp_rxpkt_rchnl_code,
        udp_rxpkt_rchnl_hit,
        segminfo_buf[0].ip,
        segminfo_buf[0].segm_id,
        segminfo_buf[0].busy,
        segminfo_buf[0].chnl,
        segminfo_buf[15].ip,
        segminfo_buf[15].segm_id,
        segminfo_buf[15].busy,
        segminfo_buf[15].chnl,
        segm_inx,
        ip_rxpkt_src_ip,
        ip_rxpkt_frag_id,
        pkt_first_pkt_flag,
        pkt_last_pkt_flag,
        udp_shoft_packet_flag,
        ip_rxpkt_chnl_hit,
        segminfo_buf_tmout,
        st
    }
    )
);
end
endgenerate
`endif

endmodule
