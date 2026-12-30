`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/19 16:42:18
// Design Name:
// Module Name: eth_declares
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




package eth_declares;

localparam ARP_TYPE     = 16'h0806;
localparam IP_TYPE      = 16'h0800;
localparam IP_PRO_ICMP  = 8'h01;
localparam IP_PRO_IGMP  = 8'h02;
localparam IP_PRO_UDP   = 8'h11;

localparam PSTH_CHNL       = 0;
localparam IP_MTU        = 16'd1500;

typedef struct packed {
logic[7:0]          net_type;
logic[47:0]         src_mac;
logic[47:0]         dst_mac;
}mac_layer_hdr;

typedef struct packed {
logic[3:0]          ver;
logic[3:0]          hdr_len;
logic[7:0]          diff_serv;
logic[15:0]         total_len;
logic[15:0]         identif;
logic               resv;
logic               dont_frag;
logic               more_frag;
logic[13:0]         frag_offet;
logic[7:0]          time_to_live;
logic[7:0]          protocol;
logic[15:0]         chksum;
logic[31:0]         src_ip;
logic[31:0]         dst_ip;
}ip_layer_hdr;

typedef struct packed {
logic[15:0]         src_port;
logic[15:0]         dst_port;
logic[15:0]         length;
logic[15:0]         chksum;
}udp_layer_hdr;

typedef struct packed {
mac_layer_hdr       mac;
ip_layer_hdr        ip;
udp_layer_hdr       udp;
}udp_netpkt_hdr;

localparam BITW_UDPHDR = $bits(udp_netpkt_hdr);

typedef struct packed{
logic[15:0]             chnl;
logic[31:0]             dip;
logic[15:0]             dport;
logic[5:0]              dscp;
logic[47:0]             dmac;
logic[19:0]             len;
logic[15:0]             strmid;
}user_udptype_t;
localparam UUDPTYPE_BITW = $bits(user_udptype_t);

endpackage
