`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/24 09:32:18
// Design Name: 
// Module Name: mac_8user_intf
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


interface mac_8user_intf#(
	parameter DW = 128				,
	parameter UW = 16
)();

logic			[7:0]                tready	;
logic			[7:0]                tvalid	;
logic			[7:0][(DW-1):0]      tdata	;
logic			[7:0][(DW/8-1):0]    tkeep	;
logic			[7:0][UW-1:0]		 tuser	;
logic			[7:0]                tlast	;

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