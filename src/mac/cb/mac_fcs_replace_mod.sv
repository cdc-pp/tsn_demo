`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/09/28 09:31:53
// Design Name: 
// Module Name: mac_fcs_replace_mod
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


module mac_fcs_replace_mod#(
	parameter 						UW		= 8			,
	parameter 						ILA_ENA	= 0
)(
	input							sys_clk				,
	input							sys_rst				,
	
	mac_user_intf.sink				s_axis_intf			,
	mac_user_intf.source			m_axis_intf
);

mac_user_intf#(.DW(64),.UW(UW))		net_axis_intf()		;

assign net_axis_intf.tready		= m_axis_intf.tready	;	

fcs_remove_mod  #(
	.UW							(UW						)
)u_fcs_remove_mod(
	.sys_clk					(sys_clk				),
	.sys_rst					(sys_rst				),

	.s_axis_intf				(s_axis_intf			),
	.m_axis_intf                (net_axis_intf          )
);

send_deal #(
	.UW							(UW						)
)u_send_deal(
	.i_clk						(sys_clk				),
	.i_rstn						(~sys_rst				),

	.s_axis_tvalid				(net_axis_intf.tvalid	),
	.s_axis_tdata				(net_axis_intf.tdata	),
	.s_axis_tkeep				(net_axis_intf.tkeep	),
	.s_axis_tuser				(net_axis_intf.tuser	),
	.s_axis_tlast				(net_axis_intf.tlast	),

	.m_axis_tvalid				(m_axis_intf.tvalid		),
	.m_axis_tdata				(m_axis_intf.tdata		),
	.m_axis_tkeep				(m_axis_intf.tkeep		),
	.m_axis_tuser				(m_axis_intf.tuser		),
	.m_axis_tlast				(m_axis_intf.tlast		)
);

endmodule
