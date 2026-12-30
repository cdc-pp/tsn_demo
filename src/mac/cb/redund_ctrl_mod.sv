`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/24 14:39:17
// Design Name: 
// Module Name: redund_ctrl_mod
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
module redund_ctrl_mod#(
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk					,
	input 							sys_rst					,
	input 							cnt_rst					,

	input 			[1:0]			net_phy_link			,
	input			[47:0]			local_mac_porta			,
	input			[47:0]			local_mac_portb			,
	input			[47:0]			mult_mac				,
	input			[47:0]			mult_mac_mask			,
	input 							cfg_eth_mod				,
	input							indiv_recovery_en		,
	input							vector_recovery_en		,	
	input 			[31:0]			cfg_timeout_ms_1g		,	
	input 			[31:0]			cfg_timeout_ms_10g		,	
	input 			[15:0]			cfg_recov_seqnum		,	
	input 							cfg_seqnumout_disen		,	
	
	input			[HASH_CNT-1:0]	stream_ram_wren			,
	input			[HASH_DW-1:0]	stream_ram_waddr		,
	input			[31:0]			stream_ram_wdata		,
	output	logic	[HASH_CNT-1:0][31:0]stream_ram_rdata_cfg,

	input							latent_error_en			,
	input			[31:0]			latent_error_period		,
	input			[31:0]			latent_error_reset_period,
	input			[15:0]			latent_error_thresh 	,
	output			[63:0]			latend_error_difference	,

	output			[63:0]			redund_tx_count			,
	output			[63:0]			redund_rx_count			,
	output			[63:0]			mac0_tx_cnt				,
	output			[63:0]			mac0_rx_cnt				,
	output			[63:0]			mac0_rx_dis_cnt			,
	output			[63:0]			mac0_rx_crcerr_cnt		,
	output			[63:0]			mac0_rx_macerr_cnt		,
	output			[63:0]			mac1_tx_cnt				,
	output			[63:0]			mac1_rx_cnt				,
	output			[63:0]			mac1_rx_dis_cnt			,
	output			[63:0]			mac1_rx_crcerr_cnt		,
	output			[63:0]			mac1_rx_macerr_cnt		,

	output 			[63:0]			mac0_cb_fram_cnt		,
	output 			[63:0]			mac0_nocb_fram_cnt		,
	output 			[63:0]			mac1_cb_fram_cnt		,
	output 			[63:0]			mac1_nocb_fram_cnt		,

	output 			[63:0]			mac0_indiv_rx_count		,
	output 			[63:0]			mac0_indiv_dis_count	,
	output 			[63:0]			mac1_indiv_rx_count		,
	output 			[63:0]			mac1_indiv_dis_count	,
	
	output			[63:0]			vector_rx_cb_count		,
	output			[63:0]			vector_rx_cb_dis_count	,
	output			[63:0]			vector_rx_nocb_count	,
	output			[63:0]			vector_rx_nocb_dis_count,

	mac_user_intf.sink				s_axis_mac_intf			,
	mac_user_intf.source			m_axis_c0_intf			,
	mac_user_intf.source			m_axis_c1_intf			,
	
	phy_user_intf.sink				s_axis_c0_intf			,
	phy_user_intf.sink				s_axis_c1_intf			,
	mac_user_intf.source			m_axis_mac_intf
);

frame_replication_wrapper #(
	.ILA_ENA							(ILA_ENA					)
)u_frame_replication_wrapper(
	.sys_clk							(sys_clk					),
    .sys_rst				        	(sys_rst	        		),
    .cnt_rst				        	(cnt_rst	        		),

	.local_mac_porta					(local_mac_porta			),
    .local_mac_portb	                (local_mac_portb	        ),
	.net_phy_link						(net_phy_link				),

    .redund_tx_count					(redund_tx_count			),
	.mac0_tx_cnt			        	(mac0_tx_cnt        		),
	.mac1_tx_cnt			        	(mac1_tx_cnt        		),

	.s_axis_mac_intf					(s_axis_mac_intf			),
	.m_axis_c0_intf	                    (m_axis_c0_intf	            ),
	.m_axis_c1_intf	                    (m_axis_c1_intf	            )
);

//frame_elimination_wrapper:接收模块
frame_elimination_wrapper #(
	.ILA_ENA							(ILA_ENA					)
)u_frame_elimination_wrapper( 
	.sys_clk							(sys_clk					),
	.sys_rst					        (sys_rst                    ),
	.cnt_rst					        (cnt_rst                    ),

    .net_phy_link	                    (net_phy_link               ),
	.local_mac_porta					(local_mac_porta			),
    .local_mac_portb	                (local_mac_portb	        ),
	.mult_mac							(mult_mac					),
	.mult_mac_mask                      (mult_mac_mask              ),	
    .cfg_eth_mod		                (cfg_eth_mod				),
	.indiv_recovery_en					(indiv_recovery_en			),
	.vector_recovery_en	                (vector_recovery_en         ),
    .cfg_timeout_ms_1g	                (cfg_timeout_ms_1g			),
    .cfg_timeout_ms_10g	                (cfg_timeout_ms_10g			),
    .cfg_recov_seqnum	                (cfg_recov_seqnum			),
    .cfg_seqnumout_disen	            (cfg_seqnumout_disen		),

	.stream_ram_wren					(stream_ram_wren			),
	.stream_ram_waddr	                (stream_ram_waddr	        ),
	.stream_ram_wdata	                (stream_ram_wdata	        ),
	.stream_ram_rdata_cfg               (stream_ram_rdata_cfg       ),
	
	.latent_error_en					(latent_error_en			),
	.latent_error_period				(latent_error_period		),
	.latent_error_reset_period			(latent_error_reset_period	),
	.latent_error_thresh 				(latent_error_thresh 		),
	.latend_error_difference			(latend_error_difference	),
	
	.redund_rx_count					(redund_rx_count			),
    .mac0_rx_cnt		                (mac0_rx_cnt                ),
    .mac0_rx_dis_cnt					(mac0_rx_dis_cnt			),
    .mac0_rx_crcerr_cnt					(mac0_rx_crcerr_cnt			),
    .mac0_rx_macerr_cnt					(mac0_rx_macerr_cnt			),
    .mac1_rx_cnt		                (mac1_rx_cnt                ),
    .mac1_rx_dis_cnt					(mac1_rx_dis_cnt			),
    .mac1_rx_crcerr_cnt					(mac1_rx_crcerr_cnt			),
    .mac1_rx_macerr_cnt					(mac1_rx_macerr_cnt			),

	.mac0_cb_fram_cnt					(mac0_cb_fram_cnt			),
	.mac0_nocb_fram_cnt		            (mac0_nocb_fram_cnt		    ),
	.mac1_cb_fram_cnt		            (mac1_cb_fram_cnt		    ),
	.mac1_nocb_fram_cnt		            (mac1_nocb_fram_cnt		    ),

	.mac0_indiv_rx_count				(mac0_indiv_rx_count		),
	.mac0_indiv_dis_count               (mac0_indiv_dis_count       ),
	.mac1_indiv_rx_count	            (mac1_indiv_rx_count	    ),
	.mac1_indiv_dis_count               (mac1_indiv_dis_count       ),
	
	.vector_rx_cb_count					(vector_rx_cb_count			),
	.vector_rx_cb_dis_count				(vector_rx_cb_dis_count		),
	.vector_rx_nocb_count				(vector_rx_nocb_count		),
	.vector_rx_nocb_dis_count			(vector_rx_nocb_dis_count	),

	.s_axis_c0_intf						(s_axis_c0_intf				),
	.s_axis_c1_intf						(s_axis_c1_intf				),
	.m_axis_mac_intf					(m_axis_mac_intf			)
);

endmodule
