`timescale 1ns/1ps

interface xgmii_intf(input clk);

    logic [63:0]     txd=64'h07070707_07070707;
    logic [7:0]      txc=8'hff;

    wire [63:0]     rxd;
    wire [7:0]      rxc;
    
endinterface
