`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2026/06/04 14:31:35
// Design Name:
// Module Name: udp_txintf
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


interface udp_txintf#(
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
logic[15:0]             udp_dport;
logic[31:0]             udp_dip;
logic[5:0]              udp_dscp;
logic[47:0]             udp_dmac;
logic[15:0]             udp_strmid;

modport source(
    output udp_tsop,
    output udp_teop,
    output udp_tsof,
    output udp_teof,
    output udp_tvalid,
    output udp_tdata,
    output udp_tkeep,
    output udp_tchnl,
    output udp_length,
    output udp_dport,
    output udp_dip,
    output udp_dscp,
    output udp_dmac,
    output udp_strmid,
    input  udp_tready
);

modport sink(
    input udp_tsop,
    input udp_teop,
    input udp_tsof,
    input udp_teof,
    input udp_tvalid,
    input udp_tdata,
    input udp_tkeep,
    input udp_tchnl,
    input udp_length,
    input udp_dport,
    input udp_dip,
    input udp_dscp,
    input udp_dmac,
    input udp_strmid,
    output udp_tready
);

endinterface
