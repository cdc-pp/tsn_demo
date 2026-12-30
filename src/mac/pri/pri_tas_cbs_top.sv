`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/04/08 14:37:41
// Design Name: 
// Module Name: tas_cbs_top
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
module pri_tas_cbs_top#(
	parameter 						ILA_ENA		= 0
)(
	input 							sys_clk					,
	input 							sys_rst					,

    input                           eth_mod                 ,
    input                           eth_mod_cfg             ,
	output			[7:0]			sch_tx_en				,
	input							sch_mac_wren			,
	input			[11:0]			lb_mac_waddr			,
	input			[31:0]			lb_mac_wdata			,
	input							sch_mac_rden			,
	input			[11:0]			lb_mac_raddr			,
	output			[31:0]			sch_mac_rdata			,
	output							sch_mac_rvld			,
	output			[7:0]			switch					,
	input							gptp_lock				,
	input			[79:0]			gptp_rtc				,

	mac_user_intf.sink				s_axis_intf				,
	mac_user_intf.source			m_axis_intf
);

mac_user_intf	#(.DW(64),.UW(PRI_INFO_BW))	wit_data_intf()	;
mac_user_intf	#(.DW(64),.UW(PRI_INFO_BW))	fcs_data_intf()	;
mac_8user_intf	#(.DW(64),.UW(PCTL_INFO_BW))pri_data_intf()	;

width_trans_mod #(
	.FIFO_EN							(1							),
	.ILA_ENA							(ILA_ENA					),
	.DW_IN								(128						),
	.DW_OUT								(64							),
	.UW									(PRI_INFO_BW				),
	.DI_FIFO_DEPTH						(64							),
	.DI_FIFO_PFULL						(48							),
	.DO_FIFO_DEPTH						(128						),
	.DO_FIFO_PFULL						(116						)
)u_width_trans_mod_out(
	.sys_clk							(sys_clk					),
	.sys_rst							(sys_rst					),

  	.s_axis_tready						(s_axis_intf.tready 		),
	.s_axis_tvalid						(s_axis_intf.tvalid 		),
	.s_axis_tdata						(s_axis_intf.tdata	 		),
	.s_axis_tkeep						(s_axis_intf.tkeep	 		),
	.s_axis_tuser						(s_axis_intf.tuser	 		),
	.s_axis_tlast						(s_axis_intf.tlast	 		),
	
	.m_axis_tready						(wit_data_intf.tready		),
	.m_axis_tvalid						(wit_data_intf.tvalid		),
	.m_axis_tdata						(wit_data_intf.tdata		),
	.m_axis_tkeep						(wit_data_intf.tkeep		),
	.m_axis_tuser						(wit_data_intf.tuser		),
	.m_axis_tlast						(wit_data_intf.tlast		)
);

mac_fcs_ctrl_mod #(
	.UW									(PRI_INFO_BW				),
	.ILA_ENA							(ILA_ENA					)
)u0_mac_fcs_ctrl_mod (
	.sys_clk							(sys_clk					),
	.sys_rst					        (sys_rst                    ),

	.s_axis_tready						(wit_data_intf.tready		),	
    .s_axis_tvalid	                    (wit_data_intf.tvalid		),
    .s_axis_tdata	                    (wit_data_intf.tdata		),
    .s_axis_tkeep	                    (wit_data_intf.tkeep		),
    .s_axis_tuser	                    (wit_data_intf.tuser		),
    .s_axis_tlast	                    (wit_data_intf.tlast		),

	.m_axis_tready	                    (fcs_data_intf.tready		),
    .m_axis_tvalid	                    (fcs_data_intf.tvalid		),
    .m_axis_tdata	                    (fcs_data_intf.tdata		),
    .m_axis_tkeep	                    (fcs_data_intf.tkeep		),
    .m_axis_tuser	                    (fcs_data_intf.tuser		),
    .m_axis_tlast	                    (fcs_data_intf.tlast		)
);

//优先级队列
//s_axis_intf.tuser:[5:3] priority [2]:rtag_en [1]:port1_en  [0]:port0_en
//m_axis_intf.tuser:[6]:rtag_en [5]:port1_en  [4]:port0_en [3:0]addr
pri_ctrl_mod #(
	.CHNL								(8							),
	.DW									(64							),
	.KW									(8							),
	.ILA_ENA							(ILA_ENA					)
)u_pri_ctrl_mod(
	.sys_clk							(sys_clk					),
	.sys_rst							(sys_rst                    ),

	.s_axis_tready						(fcs_data_intf.tready		),	
    .s_axis_tvalid	                    (fcs_data_intf.tvalid		),
    .s_axis_tdata	                    (fcs_data_intf.tdata		),
    .s_axis_tkeep	                    (fcs_data_intf.tkeep		),
    .s_axis_tuser	                    (fcs_data_intf.tuser		),
    .s_axis_tlast	                    (fcs_data_intf.tlast		),

	.m_axis_tready	                    (pri_data_intf.tready		),
    .m_axis_tvalid	                    (pri_data_intf.tvalid		),
    .m_axis_tdata	                    (pri_data_intf.tdata		),
    .m_axis_tkeep	                    (pri_data_intf.tkeep		),
    .m_axis_tuser	                    (pri_data_intf.tuser		),
    .m_axis_tlast	                    (pri_data_intf.tlast		),

	.sch_tx_en							(sch_tx_en					)
);

//tas cbs
//sch_rx_axis.tuser:[6]:rtag_en [5]:port1_en  [4]:port0_en [3:0]addr
//sch_tx_axis.tuser:[2]:rtag_en [1]:port1_en  [0]:port0_en
tas_cbs_top u_tas_cbs_top (
	.i_sys_clk							(sys_clk					),
	.i_rstn								(~sys_rst					),

	.lb_wren							(sch_mac_wren				),
	.lb_wadddr							(lb_mac_waddr[11:0]			),
	.lb_wdata							(lb_mac_wdata				),
	.lb_rden							(sch_mac_rden				),
	.lb_raddr							(lb_mac_raddr[11:0]			),
	.lb_rdata							(sch_mac_rdata				),
	.lb_rvld							(sch_mac_rvld				),

	.eth_mod							(eth_mod					),
	.switch								(switch						),

	.sch_rx_axis						(pri_data_intf				),
	.sch_tx_axis						(m_axis_intf				),
	.gptp_lock							(gptp_lock					),
	.gptp_rtc 							(gptp_rtc					)
);

endmodule
