`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/12/03 17:00:02
// Design Name: 
// Module Name: mac_fcs_ctrl_mod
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


module mac_fcs_ctrl_mod#(
	parameter 								UW		= 8			,
	parameter 								ILA_ENA	= 0
)(
	input									sys_clk				,
	input									sys_rst				,

//接收报文 	
	output 	logic							s_axis_tready		,
	input 	 								s_axis_tvalid		,
	input	[63:0]							s_axis_tdata		,
	input	[7:0]							s_axis_tkeep		,
	input	[UW-1:0]						s_axis_tuser		,
	input									s_axis_tlast		,
//发送报文
	input 									m_axis_tready		,
	output	logic							m_axis_tvalid		,
	output	logic[63:0]						m_axis_tdata		,
	output	logic[7:0]						m_axis_tkeep		,
	output	logic[UW-1:0]					m_axis_tuser		,
	output	logic							m_axis_tlast
);

logic										net_axis_tvalid		;
logic		[63:0]							net_axis_tdata		;
logic		[7:0]							net_axis_tkeep		;
logic		[UW-1:0]						net_axis_tuser		;
logic										net_axis_tlast		;

send_data_completion #(
	.UW					(UW					)
)u_send_data_completion(
	.i_clk				(sys_clk			),
	.i_rstn				(~sys_rst			),

	.s_axis_tvalid		(s_axis_tvalid		),
	.s_axis_tkeep		(s_axis_tkeep		),
	.s_axis_tdata		(s_axis_tdata		),
	.s_axis_tuser		(s_axis_tuser		),
	.s_axis_tlast		(s_axis_tlast		),
	.s_axis_tready		(s_axis_tready		),

	.m_axis_tvalid		(net_axis_tvalid	),
	.m_axis_tkeep		(net_axis_tkeep		),
	.m_axis_tdata		(net_axis_tdata		),
	.m_axis_tuser		(net_axis_tuser		),
	.m_axis_tlast		(net_axis_tlast		),
	.m_axis_tready		(m_axis_tready		)
);

send_deal #(
	.UW					(UW					)
)u_send_deal(
	.i_clk				(sys_clk			),
	.i_rstn				(~sys_rst			),

	.s_axis_tvalid		(net_axis_tvalid	),
	.s_axis_tkeep		(net_axis_tkeep		),
	.s_axis_tdata		(net_axis_tdata		),
	.s_axis_tuser		(net_axis_tuser		),
	.s_axis_tlast		(net_axis_tlast		),

	.m_axis_tvalid		(m_axis_tvalid		),
	.m_axis_tkeep		(m_axis_tkeep		),
	.m_axis_tdata		(m_axis_tdata		),
	.m_axis_tuser		(m_axis_tuser		),
	.m_axis_tlast		(m_axis_tlast		)
);
endmodule
