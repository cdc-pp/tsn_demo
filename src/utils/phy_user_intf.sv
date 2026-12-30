`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/24 09:43:31
// Design Name: 
// Module Name: phy_user_intf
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


interface phy_user_intf#(
    parameter DW = 64  ,
    parameter UW = 1
)();

logic			               	tready	;
logic			               	tvalid	;
logic			[(DW-1):0]     	tdata	;
logic			[(DW/8-1):0]   	tkeep	;
logic			[(UW-1):0]      tuser	;
logic			               	tlast	;


modport source(
	input						tready	,
	output						tvalid	,
	output						tdata	,
	output						tkeep	,
	output						tuser	,
	output						tlast	
);


modport sink(
	output						tready	,
	input						tvalid	,
	input						tdata	,
	input						tkeep	,
	input						tuser	,
	input						tlast
);

endinterface