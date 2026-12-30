`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/14 11:52:19
// Design Name: 
// Module Name: frame_elimination_wrapper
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
module frame_elimination_wrapper#(
	parameter						ILA_ENA 	= 0
)(
	input							sys_clk					,
	input							sys_rst					,
	input							cnt_rst					,
	input							i_rxlist_rst            ,

	input 			[1:0]			net_phy_link			,
	input			[47:0]			local_mac_porta			,
	input			[47:0]			local_mac_portb			,
	input			[47:0]			local_mac_mask_porta	,
	input			[47:0]			local_mac_mask_portb	,
	input			[47:0]			mult_mac				,
	input			[47:0]			mult_mac_mask			,
	input			[15:0]			local_h16_dip			,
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
	output			[HASH_CNT-1:0][31:0]stream_ram_rdata_cfg,
	
	input							latent_error_en			,
	input			[31:0]			latent_error_period		,
	input			[31:0]			latent_error_reset_period,
	input			[15:0]			latent_error_thresh 	,
	output			[63:0]			latend_error_difference	,

	output			[63:0]			redund_rx_count			,
	output 			[63:0]			mac0_indiv_rx_count		,
	output 			[63:0]			mac0_indiv_dis_count	,
	output 			[63:0]			mac0_indiv_stream_dis_count	,
	output 			[63:0]			mac1_indiv_rx_count		,
	output 			[63:0]			mac1_indiv_dis_count	,
	output 			[63:0]			mac1_indiv_stream_dis_count	,
	
	output			[63:0]			vector_rx_cb_count		,
	output			[63:0]			vector_rx_cb_dis_count	,
	output			[63:0]			vector_rx_nocb_count	,
	output			[63:0]			vector_rx_nocb_dis_count,	

	mac_user_intf.sink				s_axis_c0_intf			,
	mac_user_intf.sink				s_axis_c1_intf			,	
	mac_user_intf.source			m_axis_mac_intf
);

mac_user_intf#(.DW(256),.UW(ETH_INFO_BW))	m_axis_trs_intf()		;
mac_user_intf#(.DW(256),.UW(ETH_INFO_BW))	s_axis_rtg_intf()		;
mac_user_intf#(.DW(256),.UW(ETH_INFO_BW))	m_axis_inq_intf()		;
mac_user_intf#(.DW(256),.UW(ETH_INFO_BW))	m_axis_ind_intf()		;
mac_user_intf#(.DW(256),.UW(RSTRM_DW+1+6+1))  m_axis_vec_intf()		;//UW:stream_id + port


//frame_elimination_mod:2个端口数据流合成1个数据流输出
//s_axis_c0_intf 的tready与tvalid同步
//s_axis_c1_intf 的tready与tvalid同步
//m_axis_trs_intf  的tready与tvalid同步
frame_elimination_mod#(
	.ILA_ENA							(ILA_ENA					)
)u_frame_elimination_mod( 
	.sys_clk							(sys_clk					),
	.sys_rst					        (sys_rst                    ),
	.cnt_rst					        (cnt_rst                    ),

	.cb_rx_count				        (redund_rx_count	        ),

	.s_axis_intf_c0						(s_axis_c0_intf				),
	.s_axis_intf_c1						(s_axis_c1_intf				),
	.m_axis_intf						(m_axis_trs_intf			)
);

//rtag_delect_mod:CB帧去RTAG，非CB帧透传
//m_axis_trs_intf  的tready与tvalid同步
//s_axis_rtg_intf  的tready与tvalid不同步，以tvalid为准
rtag_delect_mod #(
	.ILA_ENA							(ILA_ENA					)
)u_rtag_delect_mod(
	.sys_clk							(sys_clk					),
    .sys_rst				        	(sys_rst	        		),

    .s_axis_intf						(m_axis_trs_intf			),
    .m_axis_intf                        (s_axis_rtg_intf            )
);

//流识别模块
//s_axis_rtg_intf  的tready与tvalid不同步，以tvalid为准
//m_axis_inq_intf  的tready与tvalid不同步，以tvalid为准，valid比ready延迟1拍
stream_id_inquire_mod #(
	.ILA_ENA							(ILA_ENA					)
)u_stream_id_inquire_mod(
	.sys_clk							(sys_clk					),
    .sys_rst				        	(sys_rst	        		),
    .i_rxlist_rst                       (i_rxlist_rst              ),

	.stream_ram_wren					(stream_ram_wren			),
	.stream_ram_waddr	                (stream_ram_waddr	        ),
	.stream_ram_wdata	                (stream_ram_wdata	        ),
	.stream_ram_rdata_cfg               (stream_ram_rdata_cfg       ),

    .s_axis_intf						(s_axis_rtg_intf			),
    .m_axis_intf                        (m_axis_inq_intf            )
);

//独立恢复算法模块
//s_axis_rtg_intf  的tready与tvalid不同步，以tvalid为准，valid比ready延迟1拍
//m_axis_ind_intf  的tready与tvalid不同步，以tvalid为准，valid比ready延迟3拍
individual_recovery_mod #(
	.DW 								(256						),
	.UW 								(32							),
	.ILA_ENA 							(0							)
)u_individual_recovery_mod(
	.sys_clk							(sys_clk					),
	.sys_rst							(sys_rst					),
	.cnt_rst							(cnt_rst					),

	.indiv_recovery_en					(indiv_recovery_en			),
	.cfg_eth_mod						(cfg_eth_mod				),
	.cfg_timeout_ms_1g					(cfg_timeout_ms_1g			),
	.cfg_timeout_ms_10g                 (cfg_timeout_ms_10g         ),
	.mac0_indiv_rx_count				(mac0_indiv_rx_count		),
	.mac0_indiv_dis_count		        (mac0_indiv_dis_count		),
	.mac0_indiv_stream_dis_count		(mac0_indiv_stream_dis_count),
	.mac1_indiv_rx_count		        (mac1_indiv_rx_count		),
	.mac1_indiv_dis_count		        (mac1_indiv_dis_count		),
	.mac1_indiv_stream_dis_count		(mac1_indiv_stream_dis_count),

    .s_axis_intf						(m_axis_inq_intf			),
    .m_axis_intf                        (m_axis_ind_intf            )
);

//向量恢复算法模块
//m_axis_ind_intf  的tready与tvalid不同步，以tvalid为准，valid比ready延迟3拍
//m_axis_vec_intf上  的tready与tvalid不同步，以tvalid为准，valid比ready延迟5拍
vector_recovery_mod #(
	.DW 								(256						),
	.UW 								(32							),
	.ILA_ENA 							(0							)
)u_vector_recovery_mod(
	.sys_clk							(sys_clk					),
	.sys_rst							(sys_rst					),
    .cnt_rst                            (cnt_rst                    ),

    .multi_mac_porta                    (mult_mac                  ),
    .multi_mac_mask_porta               (mult_mac_mask             ),
    .local_mac_porta                    (local_mac_porta           ),
    .local_mac_mask_porta               (local_mac_mask_porta      ),
    .local_mac_portb                    (local_mac_portb           ),
    .local_mac_mask_portb               (local_mac_mask_portb      ),
    .local_h16_dip                      (local_h16_dip             ),

	.vector_recovery_en					(vector_recovery_en			),
	.cfg_eth_mod						(cfg_eth_mod				),
	.cfg_timeout_ms_1g					(cfg_timeout_ms_1g			),
	.cfg_timeout_ms_10g					(cfg_timeout_ms_10g			),
	.cfg_recov_seqnum					(cfg_recov_seqnum			),
	.cfg_seqnumout_disen				(cfg_seqnumout_disen		),
	
	.latent_error_en					(latent_error_en			),
	.latent_error_period				(latent_error_period		),
	.latent_error_reset_period			(latent_error_reset_period	),
	.latent_error_thresh 				(latent_error_thresh 		),
	.latend_error_difference			(latend_error_difference	),

	.vector_rx_cb_count		 			(vector_rx_cb_count		 	),
	.vector_rx_cb_dis_count	            (vector_rx_cb_dis_count	    ),
	.vector_rx_nocb_count	            (vector_rx_nocb_count	    ),
	.vector_rx_nocb_dis_count           (vector_rx_nocb_dis_count   ),

    .s_axis_intf						(m_axis_ind_intf			),
    .m_axis_intf                        (m_axis_vec_intf            )
);

//width_trans_mod:256转128的位宽转换
//m_axis_vec_intf  的tready与tvalid不同步，以tvalid为准
//m_axis_mac_intf  的tready与tvalid同步
// width_trans_mod #(
	// .FIFO_EN							(1							),
	// .ILA_ENA							(ILA_ENA					),
	// .DW_IN								(256						),
	// .DW_OUT								(128						),
	// .UW									(1							),
	// .DI_FIFO_DEPTH						(64							),
	// .DI_FIFO_PFULL						(48							),
	// .DO_FIFO_DEPTH						(128						),
	// .DO_FIFO_PFULL						(116						)
// )u_width_trans_mod_out(
	// .sys_clk							(sys_clk					),
	// .sys_rst							(sys_rst					),

  	// .s_axis_tready						(m_axis_vec_intf.tready 	),
	// .s_axis_tvalid						(m_axis_vec_intf.tvalid 	),
	// .s_axis_tdata						(m_axis_vec_intf.tdata	 	),
	// .s_axis_tkeep						(m_axis_vec_intf.tkeep	 	),
	// .s_axis_tuser						(m_axis_vec_intf.tuser	 	),
	// .s_axis_tlast						(m_axis_vec_intf.tlast	 	),
	
	// .m_axis_tready						(m_axis_mac_intf.tready		),
	// .m_axis_tvalid						(m_axis_mac_intf.tvalid		),
	// .m_axis_tdata						(m_axis_mac_intf.tdata		),
	// .m_axis_tkeep						(m_axis_mac_intf.tkeep		),
	// .m_axis_tuser						(m_axis_mac_intf.tuser[0]	),
	// .m_axis_tlast						(m_axis_mac_intf.tlast		)
// );

sync_data_storage_wrapper #(
	.CHNL								(1							),
	.ILA_ENA							(ILA_ENA					),
	.DW									(256						),
    .UW                                 (RSTRM_DW+1+6+1             ),
	.FIFO_WRITE_DEPTH					(128						),
	.PROG_FULL_THRESH					(64							)
)u_sync_data_storage_wrapper(
	.sys_clk							(sys_clk					),
	.sys_rst							(sys_rst					),
	
	.read_cnt							(							),
	.prog_full							(							),
	.prog_full2							(							),
	.s_axis_tready						(m_axis_vec_intf.tready		),
	.s_axis_tvalid						(m_axis_vec_intf.tvalid		),
	.s_axis_tdata						(m_axis_vec_intf.tdata		),
	.s_axis_tkeep						(m_axis_vec_intf.tkeep		),
	.s_axis_tuser						(m_axis_vec_intf.tuser   	),
	.s_axis_tlast						(m_axis_vec_intf.tlast		),

	.m_axis_tready						(m_axis_mac_intf.tready		),
	.m_axis_tvalid						(m_axis_mac_intf.tvalid		),	
	.m_axis_tdata						(m_axis_mac_intf.tdata		),
	.m_axis_tkeep						(m_axis_mac_intf.tkeep		),
	.m_axis_tuser						(m_axis_mac_intf.tuser		),
	.m_axis_tlast						(m_axis_mac_intf.tlast		)
);

endmodule
