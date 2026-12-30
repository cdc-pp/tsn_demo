`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/07/01 13:52:07
// Design Name: 
// Module Name: rtag_add_wrapper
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

import eth_pkg::*;
module rtag_add_wrapper#(
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk				,
	input 							sys_rst				,
	input 							cnt_rst				,

	output			[63:0]			rtag_pritx_count	,

	mac_user_intf.sink				s_axis_intf			,
	mac_user_intf.source			m_axis_intf	
);

rtagadd_info							frm_rtagadd_info	;
pri_info								frm_pri_info		;
mac_user_intf#(.UW(RTAGADD_INFO_BW))	rtaggen_data_intf()	;
mac_user_intf#(.UW(RTAGADD_INFO_BW))	rtagadd_data_intf()	;

assign rtagadd_data_intf.tready = m_axis_intf.tready		;
assign frm_rtagadd_info			= rtagadd_data_intf.tuser	;
assign m_axis_intf.tvalid		= rtagadd_data_intf.tvalid	;	
assign m_axis_intf.tdata		= rtagadd_data_intf.tdata	;
assign m_axis_intf.tkeep		= rtagadd_data_intf.tkeep	;
assign m_axis_intf.tuser		= frm_pri_info				;
assign m_axis_intf.tlast		= rtagadd_data_intf.tlast	;

always @(*)begin
	frm_pri_info.port_inf	=frm_rtagadd_info.port_inf	;
	frm_pri_info.pri		=frm_rtagadd_info.pri		;
end 

//生成RTAG
rtag_generate_mod#(
	.ILA_ENA							(ILA_ENA					)
)u_rtag_generate_mod(
	.sys_clk							(sys_clk					),
    .sys_rst				        	(sys_rst	        		),

	.s_axis_intf						(s_axis_intf				),
	.m_axis_intf						(rtaggen_data_intf			)
); 

//插入RTAG或者透传
rtag_append_mod #(
	.ILA_ENA							(ILA_ENA					)
)u_rtag_append_mod(	
	.sys_clk							(sys_clk					),
    .sys_rst				        	(sys_rst	        		),
    .cnt_rst				        	(cnt_rst	        		),

    .rtag_pritx_count					(rtag_pritx_count			),

    .s_axis_tready		            	(rtaggen_data_intf.tready	),
    .s_axis_tvalid		            	(rtaggen_data_intf.tvalid	),
    .s_axis_tdata		            	(rtaggen_data_intf.tdata	),
    .s_axis_tkeep		            	(rtaggen_data_intf.tkeep	),
    .s_axis_tuser		            	(rtaggen_data_intf.tuser	),
    .s_axis_tlast		            	(rtaggen_data_intf.tlast	),

    .m_axis_tready		            	(rtagadd_data_intf.tready	),
    .m_axis_tvalid		            	(rtagadd_data_intf.tvalid	),
    .m_axis_tdata		            	(rtagadd_data_intf.tdata	),
    .m_axis_tkeep		            	(rtagadd_data_intf.tkeep	),
    .m_axis_tuser		            	(rtagadd_data_intf.tuser	),
    .m_axis_tlast                   	(rtagadd_data_intf.tlast	)
);

endmodule
