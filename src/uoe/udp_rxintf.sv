`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2026/06/04 16:33:01
// Design Name:
// Module Name: udp_rxintf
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


interface udp_rxintf #(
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
logic[15:0]             udp_sport;
logic[31:0]             udp_sip;
logic[5:0]              udp_dscp;
logic[15:0]             udp_length;
logic[15:0]             udp_fraglen;
logic[15:0]             udp_offset;
logic[15:0]             udp_segid;
logic[3:0]              udp_netf;

modport source(
    output          udp_tsop,
    output          udp_teop,
    output          udp_tsof,
    output          udp_teof,
    output          udp_tvalid,
    output          udp_tdata,
    output          udp_tkeep,
    output          udp_tchnl,
    output          udp_sport,
    output          udp_sip,
    output          udp_dscp,
    output          udp_length,
    output          udp_fraglen,
    output          udp_offset,
    output          udp_segid,
    output          udp_netf,
    input           udp_tready
);

modport sink(
    input           udp_tsop,
    input           udp_teop,
    input           udp_tsof,
    input           udp_teof,
    input           udp_tvalid,
    input           udp_tdata,
    input           udp_tkeep,
    input           udp_tchnl,
    input           udp_sport,
    input           udp_sip,
    input           udp_dscp,
    input           udp_length,
    input           udp_fraglen,
    input           udp_offset,
    input           udp_segid,
    input           udp_netf,
    output          udp_tready
);

endinterface

