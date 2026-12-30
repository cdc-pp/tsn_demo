`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/06/27 16:01:30
// Design Name: 
// Module Name: frame_replication_wrapper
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
module frame_replication_wrapper#(
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk					,
	input 							sys_rst					,
	input 							cnt_rst					,

	input			[47:0]			local_mac_porta			,
	input			[47:0]			local_mac_portb			,
	input			[47:0]			local_mac_porta_mask	,
	input			[47:0]			local_mac_portb_mask	,
	input 			[1:0]			net_phy_link			,	
	input 			[1:0]			cfg_txen				,	

	output			[63:0]			mac0_tx_cnt				,
	output			[63:0]			mac1_tx_cnt				,

	mac_user_intf.sink				s_axis_mac_intf			,
	phy_user_intf.source			m_axis_c0_intf			,
	phy_user_intf.source			m_axis_c1_intf
);

mac_user_intf#(.DW(64),.UW(REP_INFO_BW))rep_data_c0_intf()	;
mac_user_intf#(.DW(64),.UW(REP_INFO_BW))rep_data_c1_intf()	;
mac_user_intf#(.DW(64),.UW(REP_INFO_BW))mac_data_c0_intf()	;
mac_user_intf#(.DW(64),.UW(REP_INFO_BW))mac_data_c1_intf()	;
mac_user_intf#(.DW(64),.UW(REP_INFO_BW))crc_data_c0_intf()	;
mac_user_intf#(.DW(64),.UW(REP_INFO_BW))crc_data_c1_intf()	;

//frame_replication_mod：CB帧�?�制，透传帧按通道透传
//m_axis_intf 的tready与tvalid不同步，�?tvalid为准
//m_axis_c0_intf 与m_axis_c1_intf 的tready与tvalid同�?�，后级的tvalid需要为tready&tvalid
frame_replication_mod#(
	.DW									(64							),
	.ILA_ENA							(ILA_ENA					)
)u_frame_replication_mod(		
	.sys_clk							(sys_clk					),
	.sys_rst				        	(sys_rst            		),
	.cnt_rst				        	(cnt_rst            		),

	.cfg_txen							(cfg_txen					),
	.net_phy_link						(net_phy_link				),
	.mac0_tx_cnt			        	(mac0_tx_cnt        		),
	.mac1_tx_cnt			        	(mac1_tx_cnt        		),

	.s_axis_intf						(s_axis_mac_intf			),
	.m_axis_intf_c0                     (rep_data_c0_intf       	),
	.m_axis_intf_c1                     (rep_data_c1_intf       	)
);

mac_replace_mod#(
	.ILA_ENA							(ILA_ENA					)
)u_mac_replace_mod_c0(
	.sys_clk							(sys_clk					),
	.sys_rst				        	(sys_rst            		),
	
	.port								(2'b01						),
	.local_mac							(local_mac_porta			),
	.local_mac_port_mask    			(local_mac_porta_mask		),

	.s_axis_intf						(rep_data_c0_intf			),
	.m_axis_intf						(mac_data_c0_intf			)
);

mac_replace_mod#(
	.ILA_ENA							(ILA_ENA					)
)u_mac_replace_mod_c1(
	.sys_clk							(sys_clk					),
	.sys_rst				        	(sys_rst            		),

	.port								(2'b10						),	
	.local_mac							(local_mac_portb			),
	.local_mac_port_mask    			(local_mac_portb_mask		),

	.s_axis_intf						(rep_data_c1_intf			),
	.m_axis_intf						(mac_data_c1_intf			)
);

mac_fcs_replace_mod #(
	.UW									(REP_INFO_BW				),
	.ILA_ENA							(ILA_ENA					)
)u_mac_fcs_replace_mod_port0(
	.sys_clk							(sys_clk					),
	.sys_rst					        (sys_rst                    ),

	.s_axis_intf						(mac_data_c0_intf			),
	.m_axis_intf						(crc_data_c0_intf           )
);

mac_fcs_replace_mod #(
	.UW									(REP_INFO_BW				),
	.ILA_ENA							(ILA_ENA					)
)u_mac_fcs_replace_mod_port1(
	.sys_clk							(sys_clk					),
	.sys_rst					        (sys_rst                    ),

	.s_axis_intf						(mac_data_c1_intf			),
	.m_axis_intf						(crc_data_c1_intf           )
);

sync_data_storage_wrapper #(
	.CHNL								(2							),
	.ILA_ENA							(ILA_ENA					),
	.DW									(64							),
	.UW									(1							),	
	.FIFO_WRITE_DEPTH					(512						),
	.PROG_FULL_THRESH					(12							)
)u_sync_data_storage_wrapper_out(
	.sys_clk							(sys_clk					),
	.sys_rst							(sys_rst					),
	
	.read_cnt							(							),
	.prog_full							(							),
	.prog_full2							(							),
	.s_axis_tready						({crc_data_c1_intf.tready	,crc_data_c0_intf.tready}),
	.s_axis_tvalid						({crc_data_c1_intf.tvalid	,crc_data_c0_intf.tvalid}),
	.s_axis_tdata						({crc_data_c1_intf.tdata	,crc_data_c0_intf.tdata	}),
	.s_axis_tkeep						({crc_data_c1_intf.tkeep	,crc_data_c0_intf.tkeep	}),
	.s_axis_tuser						({1'b0	,1'b0}),
	.s_axis_tlast						({crc_data_c1_intf.tlast	,crc_data_c0_intf.tlast	}),

	.m_axis_tready						({m_axis_c1_intf.tready		,m_axis_c0_intf.tready	}),
	.m_axis_tvalid						({m_axis_c1_intf.tvalid		,m_axis_c0_intf.tvalid	}),	
	.m_axis_tdata						({m_axis_c1_intf.tdata		,m_axis_c0_intf.tdata	}),
	.m_axis_tkeep						({m_axis_c1_intf.tkeep		,m_axis_c0_intf.tkeep	}),
	.m_axis_tuser						({m_axis_c1_intf.tuser		,m_axis_c0_intf.tuser	}),
	.m_axis_tlast						({m_axis_c1_intf.tlast		,m_axis_c0_intf.tlast	})
);


endmodule
