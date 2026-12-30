`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/03/24 15:23:33
// Design Name: 
// Module Name: data_queue_mod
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


module data_queue_mod (
	input							sys_clk				,
	input							i_rstn				,

	mac_8user_intf.sink				s_axis				,
	mac_8user_intf.source			m_axis				,
	output	[7:0]					axis_fifo_pfull
);


endmodule
