`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/01/20 09:06:48
// Design Name:
// Module Name: udp_user_intf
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


interface udp_user_intf #(
localparam DW = 128
)();

logic                   udp_tsop;
logic                   udp_teop;
logic                   udp_tsof;
logic                   udp_teof;
logic                   udp_tvalid;
logic[(DW-1):0]         udp_tdata;
logic[(DW/8-1):0]       udp_tkeep;
logic                   udp_tready;

logic[15:0]             udp_tchnl;
logic[15:0]             udp_length;
logic[15:0]             udp_fraglen;
logic[15:0]             udp_port;
logic[31:0]             udp_ip;
logic[2:0]              udp_pri;
logic[15:0]             udp_offset;
logic[15:0]             udp_segid;
logic[47:0]             udp_dmac;
logic[15:0]             udp_streamid;

modport source(
    output udp_tsof,udp_teof,udp_tvalid,udp_tdata,udp_tkeep,udp_length,udp_fraglen,
    output udp_port,udp_ip,udp_tchnl,udp_pri,udp_offset,udp_tsop,udp_teop,udp_segid,
    output udp_dmac,udp_streamid,
    input udp_tready
);

modport sink(
    output udp_tready,
    input udp_dmac,udp_streamid,
    input udp_tsof,udp_teof,udp_tvalid,udp_tdata,udp_tkeep,udp_length,udp_fraglen,
    input udp_port,udp_ip,udp_tchnl,udp_pri,udp_offset,udp_tsop,udp_teop,udp_segid
);

endinterface
