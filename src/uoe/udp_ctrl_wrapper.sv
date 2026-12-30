`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2024/05/02 13:46:48
// Design Name:
// Module Name: udp_ctrl_wrapper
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
import oc_crc_func::*;
import utils_func::*;

module udp_ctrl_wrapper(
input                               sys_clk,
input                               sys_rst,

input logic[47:0]                   local_mac_porta,
input logic[47:0]                   local_mac_portb,
input logic[31:0]                   local_ip_porta,
input logic[31:0]                   local_ip_portb,

input                               uoe_count_clr,
output logic[63:0]                  uoe_chnltx_count,
output logic[63:0]                  uoe_chnlrx_count,
output logic[63:0]                  uoe_unpack_count,

input[63:0]                         rtc_time,
input                               rtc_frame_req,
output                              rtc_frame_ack,

input                               arp_chnl_wren,
input[8:0]                          arp_chnl_addr,
input[31:0]                         arp_chnl_write_ip,
input[47:0]                         arp_chnl_write_mac,
output logic[31:0]                  arp_chnl_read_ip,
output logic[47:0]                  arp_chnl_read_mac,

output logic[11:0]                  udp_txpkt_txchnl,
input logic[31:0]                   udp_txpkt_srcip,
input logic[15:0]                   udp_txpkt_srcport,
input logic[3:0]                    udp_netf_port,
output logic[31:0]                  udp_rxpkt_dstip,
output logic[15:0]                  udp_rxpkt_dstport,
output logic                        udp_rxpkt_query_req,
input[11:0]                         udp_rxpkt_rchnl_num,
input                               udp_rxpkt_rchnl_hit,

// udp tx user inf
udp_txintf.sink                     udp_user_txinf,
udp_rxintf.source                   udp_user_rxinf,
udp_rxintf.source                   udp_user_seginf,
udp_txintf.sink                     cnp_user_txinf,

//mac inf
output                              s_mac_axis_rx_tready,
input[127:0]                        s_mac_axis_rx_tdata,
input[15:0]                         s_mac_axis_rx_tkeep,
input                               s_mac_axis_rx_tlast,
input[15:0]                         s_mac_axis_rx_tuser,
input                               s_mac_axis_rx_tvalid,

output [127:0]                      s_mac_axis_tx_tdata,
output [15:0]                       s_mac_axis_tx_tkeep,
output [31:0]                       s_mac_axis_tx_tuser,
output                              s_mac_axis_tx_tlast,
input                               s_mac_axis_tx_tready,
output                              s_mac_axis_tx_tvalid
);

udp_txintf                          udp_user_txinf_w();
logic [127:0]                       s_mac_axis_tx_tdata_w;
logic [15:0]                        s_mac_axis_tx_tkeep_w;

assign udp_user_txinf_w.udp_tsop    = udp_user_txinf.udp_tsop;
assign udp_user_txinf_w.udp_teop    = udp_user_txinf.udp_teop;
assign udp_user_txinf_w.udp_tsof    = udp_user_txinf.udp_tsof;
assign udp_user_txinf_w.udp_teof    = udp_user_txinf.udp_teof;
assign udp_user_txinf_w.udp_tvalid  = udp_user_txinf.udp_tvalid;
assign udp_user_txinf_w.udp_tdata   = reverse_16Byte(udp_user_txinf.udp_tdata);
assign udp_user_txinf_w.udp_tkeep   = reverse_16b(udp_user_txinf.udp_tkeep);
assign udp_user_txinf.udp_tready    = udp_user_txinf_w.udp_tready;
assign udp_user_txinf_w.udp_tchnl   = udp_user_txinf.udp_tchnl;
assign udp_user_txinf_w.udp_length  = udp_user_txinf.udp_length;
assign udp_user_txinf_w.udp_dport   = udp_user_txinf.udp_dport;
assign udp_user_txinf_w.udp_dip     = udp_user_txinf.udp_dip;
assign udp_user_txinf_w.udp_dscp    = udp_user_txinf.udp_dscp;
assign udp_user_txinf_w.udp_dmac    = udp_user_txinf.udp_dmac;
assign udp_user_txinf_w.udp_strmid  = udp_user_txinf.udp_strmid;

assign s_mac_axis_tx_tdata          = reverse_16Byte(s_mac_axis_tx_tdata_w);
assign s_mac_axis_tx_tkeep          = reverse_16b(s_mac_axis_tx_tkeep_w);

udp_packet_mod u_udp_packet_mod(
    .sys_clk                        (sys_clk                        ),
    .sys_rst                        (sys_rst                        ),

    .uoe_count_clr                  (uoe_count_clr                  ),
    .uoe_chnltx_count               (uoe_chnltx_count               ),

    .udp_user_txinf                 (udp_user_txinf_w               ),
    .cnp_user_txinf                 (cnp_user_txinf                 ),
    .udp_src_mac                    (local_mac_porta                ),
    .src_ip                         (local_ip_porta                 ),

    .udp_txchnl                     (udp_txpkt_txchnl               ),
    .udp_src_ip                     (udp_txpkt_srcip                ),
    .udp_src_port                   (udp_txpkt_srcport              ),
    .netf_port                 		(udp_netf_port                	),

    .rtc_time                       (rtc_time                       ),
    .rtc_frame_req                  (rtc_frame_req                  ),
    .rtc_frame_ack                  (rtc_frame_ack                  ),

    .s_mac_axis_tx_tready           (s_mac_axis_tx_tready           ),
    .s_mac_axis_tx_tdata            (s_mac_axis_tx_tdata_w          ),
    .s_mac_axis_tx_tkeep            (s_mac_axis_tx_tkeep_w          ),
    .s_mac_axis_tx_tuser            (s_mac_axis_tx_tuser            ),
    .s_mac_axis_tx_tlast            (s_mac_axis_tx_tlast            ),
    .s_mac_axis_tx_tvalid           (s_mac_axis_tx_tvalid           )
);

udp_rxctrl_mod u_udp_rxctrl_mod(
    .sys_clk                        (sys_clk                        ),
    .sys_rst                        (sys_rst                        ),

    .uoe_count_clr                  (uoe_count_clr                  ),
    .uoe_chnlrx_count               (uoe_chnlrx_count               ),
    .uoe_unpack_count               (uoe_unpack_count               ),

    .udp_rxpkt_dst_ip               (udp_rxpkt_dstip                ),
    .udp_rxpkt_dst_port             (udp_rxpkt_dstport              ),
    .udp_rxpkt_query_req            (udp_rxpkt_query_req            ),
    .udp_rxpkt_rchnl_code           (udp_rxpkt_rchnl_num            ),
    .udp_rxpkt_rchnl_hit            (udp_rxpkt_rchnl_hit            ),

    .udp_rx_out                     (udp_user_rxinf                 ),
    .udp_user_seginf                (udp_user_seginf                ),

    .s_mac_axis_rx_tready           (s_mac_axis_rx_tready           ),
    .s_mac_axis_rx_tdata            (s_mac_axis_rx_tdata            ),
    .s_mac_axis_rx_tkeep            (s_mac_axis_rx_tkeep            ),
    .s_mac_axis_rx_tlast            (s_mac_axis_rx_tlast            ),
    .s_mac_axis_rx_tuser            (s_mac_axis_rx_tuser            ),
    .s_mac_axis_rx_tvalid           (s_mac_axis_rx_tvalid           )
);



endmodule
