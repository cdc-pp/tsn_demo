`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/17 20:40:57
// Design Name:
// Module Name: mac_layer_wrapper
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
module mac_layer_wrapper#(
	parameter						ILA_ENA 	= 0
)(
	input							sys_clk				,
	input							sys_rst				,
	input							net_clk				,
	input							net_rst				,
	input							i_rxlist_rst    	,
	input 			[15:0] 			i_h16_ip			,

	input							eth_mod				,
	input			[1:0]			net_phy_link		,
	output	logic	[1:0]			eth_dis				,

	input  			          		lb_mac_wren			,//寄存器
	input  			[15:0]    		lb_mac_waddr		,
	input  			[31:0]    		lb_mac_wdata		,
	input  			          		lb_mac_rden			,
	input  			[15:0]    		lb_mac_raddr		,
	output  		[31:0]    		lb_mac_rdata		,
	output  	   					lb_mac_rvld			,

	input							gptp_lock			,
	input			[79:0]			gptp_rtc			,
	output			[4:0]			sel_pulse			,
	output			[7:0]			switch				,
	output 			[7:0]			sch_pri_tready		,//7—0:8路优先级反压

	mac_user_intf.sink				mac_user_rx_intf	,//protocol->mac的数据流接口
	phy_user_intf.source			phy_user_tx0_intf	,//mac->eth,通道1发送报文	
	phy_user_intf.source			phy_user_tx1_intf	,//mac->eth,通道2发送报文	
	
	phy_user_intf.sink				phy_user_rx0_intf	,//eth->mac,通道1接收报文	
	phy_user_intf.sink				phy_user_rx1_intf	,//eth->mac,通道2接收报文		
	mac_user_intf.source			mac_user_tx_intf	 //mac->protocol的数据流接口
);

//基础寄存器接口
logic			          		base_mac_wren				;
logic			          		base_mac_rden				;
logic			[31:0]    		base_mac_rdata				;
logic							base_mac_rvld				;
//调度寄存器接口
logic			          		sch_mac_wren				;
logic			          		sch_mac_rden				;
logic			[31:0]    		sch_mac_rdata				;
logic							sch_mac_rvld				;
//基础寄存器
logic							dscp_pri_flag				;
logic			[1:0]			cfg_rxen					;
logic			[1:0]			cfg_txen					;
logic			[15:0]			cfg_max_lenth				;
logic			[47:0]			local_mac_porta				;
logic			[47:0]			local_mac_portb				;
logic			[47:0]			local_mac_porta_mask		;
logic			[47:0]			local_mac_portb_mask		;
logic			[47:0]			mult_mac					;
logic			[47:0]			mult_mac_mask				;
logic							cnt_rst						;
logic			[11:0]			net_vlan_id_chnl			;
logic			[11:0]			net_vlan_id                 ;

logic							indiv_recovery_en			;	
logic							vector_recovery_en			;		
logic           [31:0]     		cfg_timeout_ms_1g			;
logic           [31:0]     		cfg_timeout_ms_10g	        ;
logic           [15:0]     		cfg_recov_seqnum			;
logic           	     		cfg_seqnumout_disen			;
logic			[HASH_CNT-1:0]	stream_ram_wren				;
logic			[HASH_DW-1:0]	stream_ram_waddr			;
logic			[31:0]			stream_ram_wdata			;
logic			[HASH_CNT-1:0][31:0]stream_ram_rdata_cfg	;

logic							latent_error_en				;
logic			[31:0]			latent_error_period			;
logic			[31:0]			latent_error_reset_period	;
logic			[15:0]			latent_error_thresh 		;
logic			[63:0]			latend_error_difference		;

logic			[7:0][63:0]		vlan_pritx_count			;//vlan添加模块,发送链路,8个优先级的发送帧计数
logic			[7:0][63:0]		vlande_pritx_count			;//vlan移除模块,接收链路,8个优先级的发送帧计数
logic			[63:0]			redund_tx_count				;//余度模块,	发送链路,发送帧计数
logic			[63:0]			redund_rx_count				;//余度模块,	接收链路,接收帧计数
logic			[63:0]			mac0_tx_cnt					;//MAC0,		发送链路,发送帧计数
logic			[63:0]			mac0_rx_cnt					;//MAC0,		接收链路,接收帧计数
logic			[63:0]			mac0_rx_dis_cnt				;//MAC0,		接收链路,接收溢出丢帧计数
logic			[63:0]			mac0_rx_crcerr_cnt			;//MAC0,		接收链路,接收CRC错误丢帧计数
logic			[63:0]			mac0_rx_macerr_cnt			;//MAC0,		接收链路,接收MAC错误丢帧计数
logic			[63:0]			mac0_rx_maxlenerr_cnt		;//MAC0,		接收链路,接收超长错误丢帧计数
logic			[63:0]			mac1_tx_cnt					;//MAC1,		发送链路,发送帧计数
logic			[63:0]			mac1_rx_cnt					;//MAC1,		接收链路,接收帧计数
logic			[63:0]			mac1_rx_dis_cnt				;//MAC1,		接收链路,接收溢出丢帧计数
logic			[63:0]			mac1_rx_crcerr_cnt			;//MAC1,		接收链路,接收CRC错误丢帧计数
logic			[63:0]			mac1_rx_macerr_cnt			;//MAC1,		接收链路,接收MAC错误丢帧计数
logic			[63:0]			mac1_rx_maxlenerr_cnt		;//MAC1,		接收链路,接收超长错误丢帧计数

logic 			[63:0]			mac0_cb_fram_cnt			;//帧解析模块，	MAC0接收链路，接收CB帧计数
logic 			[63:0]			mac0_nocb_fram_cnt			;//帧解析模块，	MAC0接收链路，接收非CB帧计数
logic 			[63:0]			mac1_cb_fram_cnt			;//帧解析模块, 	MAC1接收链路，接收CB帧计数
logic 			[63:0]			mac1_nocb_fram_cnt			;//帧解析模块, 	MAC1接收链路，接收非CB帧计数

logic 			[63:0]			mac0_indiv_rx_count			;//独立恢复模块，MAC0接收链路,接收帧计数
logic 			[63:0]			mac0_indiv_dis_count		;//独立恢复模块，MAC0接收链路,接收丢帧计数
logic 			[63:0]			mac0_indiv_stream_dis_count	;//独立恢复模块，MAC0接收链路,接收丢帧计数
logic 			[63:0]			mac1_indiv_rx_count			;//独立恢复模块，MAC1接收链路,接收帧计数
logic 			[63:0]			mac1_indiv_dis_count		;//独立恢复模块，MAC1接收链路,接收丢帧计数
logic 			[63:0]			mac1_indiv_stream_dis_count;//独立恢复模块，MAC1接收链路,接收丢帧计数

logic			[63:0]			vector_rx_cb_count			;//序列恢复模块，MAC0接收链路,接收帧计数
logic			[63:0]			vector_rx_cb_dis_count		;//序列恢复模块，MAC0接收链路,接收丢帧计数
logic			[63:0]			vector_rx_nocb_count		;//序列恢复模块，MAC1接收链路,接收帧计数
logic			[63:0]			vector_rx_nocb_dis_count	;//序列恢复模块，MAC1接收链路,接收丢帧计数
//接口
logic			[7:0]			sch_tx_en					;

logic			[15:0]			h16_ip	    				;

xpm_cdc_array_single #(
	.DEST_SYNC_FF(4),.INIT_SYNC_FF(0),.SIM_ASSERT_CHK(0),.SRC_INPUT_REG(1),.WIDTH(16)
)
xpm_cdc_dip (
	.dest_out(h16_ip),.dest_clk(net_clk),.src_clk(sys_clk),.src_in(i_h16_ip)
);

//发送链路
mac_user_intf#(.UW(RTAG_INFO_BW))			vlan_data_intf()	;
mac_user_intf#(.UW(PRI_INFO_BW))			rtag_data_intf()	;
mac_user_intf#(.DW(64),.UW(REP_INFO_BW))	pri_data_intf()		;

//接收链路
mac_user_intf#(.DW(64) ,.UW(1))				rx_axis_c0_intf()	;
mac_user_intf#(.DW(64) ,.UW(1))				rx_axis_c1_intf()	;
mac_user_intf#(.DW(256),.UW(ETH_INFO_BW))	m_axis_chnl0_intf()	;
mac_user_intf#(.DW(256),.UW(ETH_INFO_BW))	m_axis_chnl1_intf()	;
mac_user_intf#(.DW(256),.UW(RSTRM_DW+1+6+1))m_axis_mac_intf()	;//UW: trans(1bit 透传使能) + dscp + stream_id + port
mac_user_intf#(.DW(256),.UW(RSTRM_DW+1+6+1))vlande_net_intf()	;//UW: trans(1bit 透传使能) + dscp + stream_id + port
mac_user_intf#(.DW(128),.UW(RSTRM_DW+1+6+1))async_net_intf()    ;//UW: trans(1bit 透传使能) + dscp + stream_id + port

//寄存器仲裁
assign base_mac_wren 	= lb_mac_wren & (lb_mac_waddr < 16'h4000)		;
assign sch_mac_wren		= lb_mac_wren & (lb_mac_waddr[15:12] == 4'h4) 	;
assign base_mac_rden 	= lb_mac_rden & (lb_mac_raddr < 16'h4000)		;
assign sch_mac_rden		= lb_mac_rden & (lb_mac_raddr[15:12] == 4'h4) 	;
assign lb_mac_rdata  	= (lb_mac_raddr[15:12] == 4'h4) ? sch_mac_rdata : base_mac_rdata;
assign lb_mac_rvld	 	= (lb_mac_raddr[15:12] == 4'h4) ? sch_mac_rvld  : base_mac_rvld;

//异步处理
xpm_cdc_array_single #(
	.DEST_SYNC_FF						(4							),	// DECIMAL; range: 2-10
	.INIT_SYNC_FF						(1							),	// DECIMAL; 0=disable simulation init values, 1=enable simulation init values
	.SIM_ASSERT_CHK						(1							),	// DECIMAL; 0=disable simulation messages, 1=enable simulation messages
	.SRC_INPUT_REG						(1							),	// DECIMAL; 0=do not register input, 1=register input
	.WIDTH								(8							)	// DECIMAL; range: 1-1024
) xpm_cdc_array_single_inst (
	.dest_out							(sch_pri_tready				), 	// WIDTH-bit output: src_in synchronized to the destination clock domain. This
	.dest_clk							(sys_clk					), 	// 1-bit input: Clock signal for the destination clock domain.
	.src_clk							(net_clk					),	// 1-bit input: optional; required when SRC_INPUT_REG = 1
	.src_in								(sch_tx_en					)	// WIDTH-bit input: Input single-bit array to be synchronized to destination clock
);


//MAC层寄存器模块
//上传MAC各模块的计数，配置pfc模块的参数
maclayer_basereg_mod #(
	.ILA_ENA							(ILA_ENA					)
)u_maclayer_basereg_mod(
	.sys_clk							(net_clk					),
	.sys_rst							(net_rst					),
	.eth_mod							(eth_mod					),
	.net_phy_link						(net_phy_link				),
	.eth_dis							(eth_dis					),
	.sel_pulse							(sel_pulse					),
	.cnt_rst							(cnt_rst					),

	.lb_mac_wren						(base_mac_wren				),
	.lb_mac_wdata						(lb_mac_wdata				),
	.lb_mac_waddr						(lb_mac_waddr				),
	.lb_mac_rden						(base_mac_rden				),
	.lb_mac_raddr						(lb_mac_raddr				),
	.lb_mac_rvld						(base_mac_rvld				),
	.lb_mac_rdata						(base_mac_rdata				),

	.local_mac_porta	                (local_mac_porta	        ),
	.local_mac_portb	                (local_mac_portb	        ),
	.local_mac_porta_mask               (local_mac_porta_mask       ),
	.local_mac_portb_mask               (local_mac_portb_mask       ),
	.mult_mac							(mult_mac					),
	.mult_mac_mask						(mult_mac_mask				),
	.cfg_max_lenth						(cfg_max_lenth				),
	.dscp_pri_flag						(dscp_pri_flag				),
	.cfg_rxen							(cfg_rxen					),
	.cfg_txen							(cfg_txen					),

	.net_vlan_id_chnl					(net_vlan_id_chnl			),
	.net_vlan_id						(net_vlan_id				),
	.indiv_recovery_en					(indiv_recovery_en			),
	.vector_recovery_en	                (vector_recovery_en	        ),
	.cfg_timeout_ms_1g					(cfg_timeout_ms_1g			),
	.cfg_timeout_ms_10g					(cfg_timeout_ms_10g			),
	.cfg_recov_seqnum					(cfg_recov_seqnum			),
	.cfg_seqnumout_disen				(cfg_seqnumout_disen		),

	.stream_ram_wren					(stream_ram_wren			),
	.stream_ram_waddr	                (stream_ram_waddr	        ),
	.stream_ram_wdata	                (stream_ram_wdata	        ),
	.stream_ram_rdata_cfg               (stream_ram_rdata_cfg       ),

	.latent_error_en					(latent_error_en			),
	.latent_error_period				(latent_error_period		),
	.latent_error_reset_period			(latent_error_reset_period	),
	.latent_error_thresh 				(latent_error_thresh 		),
	.latend_error_difference			(latend_error_difference	),

	.vlan_pritx_count					(vlan_pritx_count			),
	.vlande_pritx_count			        (vlande_pritx_count			),
	.redund_tx_count				    (redund_tx_count			),
	.redund_rx_count				    (redund_rx_count			),
	.mac0_tx_cnt					    (mac0_tx_cnt				),
	.mac0_rx_cnt					    (mac0_rx_cnt				),
	.mac0_rx_dis_cnt					(mac0_rx_dis_cnt			),
	.mac0_rx_crcerr_cnt					(mac0_rx_crcerr_cnt			),
	.mac0_rx_macerr_cnt					(mac0_rx_macerr_cnt			),
	.mac0_rx_maxlenerr_cnt				(mac0_rx_maxlenerr_cnt		),
	.mac1_tx_cnt					    (mac1_tx_cnt				),
	.mac1_rx_cnt					    (mac1_rx_cnt				),
	.mac1_rx_dis_cnt					(mac1_rx_dis_cnt			),
	.mac1_rx_crcerr_cnt					(mac1_rx_crcerr_cnt			),
	.mac1_rx_macerr_cnt					(mac1_rx_macerr_cnt			),
	.mac1_rx_maxlenerr_cnt				(mac1_rx_maxlenerr_cnt		),

	.mac0_cb_fram_cnt					(mac0_cb_fram_cnt			),		
	.mac0_nocb_fram_cnt		            (mac0_nocb_fram_cnt		    ),
	.mac1_cb_fram_cnt		            (mac1_cb_fram_cnt		    ),
	.mac1_nocb_fram_cnt		            (mac1_nocb_fram_cnt		    ),

	.mac0_indiv_rx_count		        (mac0_indiv_rx_count		),
	.mac0_indiv_dis_count	            (mac0_indiv_dis_count	    ),
	.mac0_indiv_stream_dis_count		(mac0_indiv_stream_dis_count),
	.mac1_indiv_rx_count		        (mac1_indiv_rx_count		),
	.mac1_indiv_dis_count	            (mac1_indiv_dis_count	    ),
	.mac1_indiv_stream_dis_count		(mac1_indiv_stream_dis_count),

	.vector_rx_cb_count		            (vector_rx_cb_count		    ),
	.vector_rx_cb_dis_count	            (vector_rx_cb_dis_count	    ),
	.vector_rx_nocb_count	            (vector_rx_nocb_count	    ),
	.vector_rx_nocb_dis_count           (vector_rx_nocb_dis_count   )
);	

//______________________________________tx_____________________________________________

//数据发送帧vlan标识添加模块
//给1-255的通道的以太网帧加上vlan_tag，256通道默认为OS协议栈旁路，257默认为CNP报文
//更换时钟域
vlan_append_mod #(
	.ILA_ENA							(ILA_ENA					)
)u_vlan_append_mod(		
	.wr_clk								(sys_clk					),
	.rd_clk								(net_clk					),
	.wr_rst								(sys_rst					),
	.rd_rst								(net_rst					),
	.cnt_rst							(cnt_rst					),

	.dscp_pri_flag						(dscp_pri_flag				),
	.net_vlan_id_chnl					(net_vlan_id_chnl			),
	.net_vlan_id						(net_vlan_id				),
	.vlan_pritx_count					(vlan_pritx_count			),

	.s_axis_tready						(mac_user_rx_intf.tready	),
	.s_axis_tvalid						(mac_user_rx_intf.tvalid	),
	.s_axis_tdata						(mac_user_rx_intf.tdata		),
	.s_axis_tkeep						(mac_user_rx_intf.tkeep		),
	.s_axis_tuser						(mac_user_rx_intf.tuser		),
	.s_axis_tlast						(mac_user_rx_intf.tlast		),

	.m_axis_sch_tready					(vlan_data_intf.tready		),
	.m_axis_sch_tvalid					(vlan_data_intf.tvalid		),	
	.m_axis_sch_tdata					(vlan_data_intf.tdata		),
	.m_axis_sch_tkeep					(vlan_data_intf.tkeep		),
	.m_axis_sch_tuser					(vlan_data_intf.tuser		),
	.m_axis_sch_tlast					(vlan_data_intf.tlast		)
);

//rtag生成与添加模块：根据配置添加rtag
rtag_add_wrapper #(
	.ILA_ENA							(ILA_ENA					)
)u_rtag_add_wrapper(
	.sys_clk							(net_clk					),
    .sys_rst				        	(net_rst	        		),
    .cnt_rst				        	(cnt_rst	        		),

    .rtag_pritx_count					(redund_tx_count			),
	
	.s_axis_intf						(vlan_data_intf				),
	.m_axis_intf						(rtag_data_intf				)
);

//优先级队列划分模块
//tas模块
//cbs模块
//qbu模块
pri_tas_cbs_top#(
	.ILA_ENA							(ILA_ENA					)
)u_pri_tas_cbs_top(
	.sys_clk							(net_clk					),
	.sys_rst					        (net_rst                    ),
	
	.eth_mod							(eth_mod					),
	
	.sch_tx_en							(sch_tx_en					),
	.sch_mac_wren			            (sch_mac_wren	        	),
	.lb_mac_waddr			            (lb_mac_waddr[11:0]         ),
	.lb_mac_wdata			            (lb_mac_wdata	            ),
	.sch_mac_rden			            (sch_mac_rden	        	),
	.lb_mac_raddr			            (lb_mac_raddr[11:0]			),
	.sch_mac_rdata			            (sch_mac_rdata	        	),
	.sch_mac_rvld			            (sch_mac_rvld				),
	.switch					            (switch						),
	.gptp_lock				            (gptp_lock	            	),
	.gptp_rtc				            (gptp_rtc					),

	.s_axis_intf						(rtag_data_intf				),
	.m_axis_intf						(pri_data_intf				)
);
 
//余度发送：根据配置输出指定端口数据
frame_replication_wrapper #(
	.ILA_ENA							(ILA_ENA					)
)u_frame_replication_wrapper(
	.sys_clk							(net_clk					),
    .sys_rst				        	(net_rst	        		),
    .cnt_rst				        	(cnt_rst	        		),

	.local_mac_porta					(local_mac_porta			),
    .local_mac_portb	                (local_mac_portb	        ),
	.local_mac_porta_mask               (local_mac_porta_mask       ),
	.local_mac_portb_mask               (local_mac_portb_mask       ),
	.net_phy_link						(net_phy_link				),
	.cfg_txen							(cfg_txen					),

	.mac0_tx_cnt			        	(mac0_tx_cnt        		),
	.mac1_tx_cnt			        	(mac1_tx_cnt        		),

	.s_axis_mac_intf					(pri_data_intf				),
	.m_axis_c0_intf	                    (phy_user_tx0_intf		   	),
	.m_axis_c1_intf	                    (phy_user_tx1_intf		   	)
);

//______________________________________rx_____________________________________________

fram_recv_ana_wrapper#(
	.ILA_ENA 							(0							)
)u_fram_recv_ana_wrapper_c0(
	.sys_clk							(net_clk					),
	.sys_rst				            (net_rst                    ),
	.cnt_rst				            (cnt_rst                    ),

	.port					            (1'b0                       ),
	.cfg_rxen					        (cfg_rxen[0]                ),
	.net_phy_link			            (net_phy_link[0]            ),
	.local_mac_port			            (local_mac_porta            ),
	.local_mac_port_mask                (local_mac_porta_mask       ),
	.mult_mac							(mult_mac					),
	.mult_mac_mask						(mult_mac_mask				),
	.cfg_max_lenth						(cfg_max_lenth				),

	.mac_rx_cnt				            (mac0_rx_cnt			    ),
	.mac_rx_dis_cnt			            (mac0_rx_dis_cnt		    ),
	.mac_rx_crcerr_cnt		            (mac0_rx_crcerr_cnt	        ),
	.mac_rx_macerr_cnt		            (mac0_rx_macerr_cnt	        ),
	.mac_rx_maxlenerr_cnt		        (mac0_rx_maxlenerr_cnt	    ),
	.mac_cb_fram_cnt		            (mac0_cb_fram_cnt	        ),
	.mac_nocb_fram_cnt		            (mac0_nocb_fram_cnt	        ),

	.s_axis_intf			            (phy_user_rx0_intf          ),
	.m_axis_intf                        (m_axis_chnl0_intf          )
);

fram_recv_ana_wrapper#(
	.ILA_ENA 							(0							)
)u_fram_recv_ana_wrapper_c1(
	.sys_clk							(net_clk					),
	.sys_rst				            (net_rst                    ),
	.cnt_rst				            (cnt_rst                    ),

	.port					            (1'b1                       ),
	.cfg_rxen					        (cfg_rxen[1]                ),
	.net_phy_link			            (net_phy_link[1]            ),
	.local_mac_port			            (local_mac_portb            ),
	.local_mac_port_mask                (local_mac_portb_mask       ),
	.mult_mac							(mult_mac					),
	.mult_mac_mask						(mult_mac_mask				),
	.cfg_max_lenth						(cfg_max_lenth				),

	.mac_rx_cnt				            (mac1_rx_cnt			    ),
	.mac_rx_dis_cnt			            (mac1_rx_dis_cnt		    ),
	.mac_rx_crcerr_cnt		            (mac1_rx_crcerr_cnt	        ),
	.mac_rx_macerr_cnt		            (mac1_rx_macerr_cnt	        ),
	.mac_rx_maxlenerr_cnt		        (mac1_rx_maxlenerr_cnt	    ),
	.mac_cb_fram_cnt		            (mac1_cb_fram_cnt	        ),
	.mac_nocb_fram_cnt		            (mac1_nocb_fram_cnt	        ),

	.s_axis_intf			            (phy_user_rx1_intf          ),
	.m_axis_intf                        (m_axis_chnl1_intf          )
);

//frame_elimination_wrapper:接收模块
frame_elimination_wrapper #(
	.ILA_ENA							(ILA_ENA					)
)u_frame_elimination_wrapper( 
	.sys_clk							(net_clk					),
	.sys_rst					        (net_rst                    ),
	.cnt_rst					        (cnt_rst                    ),
    .i_rxlist_rst                       (i_rxlist_rst               ),

    .local_mac_porta                    (local_mac_porta           ),
    .local_mac_portb                    (local_mac_portb           ),
    .local_mac_mask_porta               (local_mac_porta_mask      ),
    .local_mac_mask_portb               (local_mac_portb_mask      ),
    .mult_mac                           (mult_mac                  ),
    .mult_mac_mask                      (mult_mac_mask             ),
    .local_h16_dip                      (h16_ip                    ),

    .cfg_eth_mod		                (eth_mod					),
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
	.mac0_indiv_rx_count				(mac0_indiv_rx_count		),
	.mac0_indiv_dis_count               (mac0_indiv_dis_count       ),
	.mac0_indiv_stream_dis_count		(mac0_indiv_stream_dis_count),
	.mac1_indiv_rx_count	            (mac1_indiv_rx_count	    ),
	.mac1_indiv_dis_count               (mac1_indiv_dis_count       ),
	.mac1_indiv_stream_dis_count		(mac1_indiv_stream_dis_count),
	
	.vector_rx_cb_count					(vector_rx_cb_count			),
	.vector_rx_cb_dis_count				(vector_rx_cb_dis_count		),
	.vector_rx_nocb_count				(vector_rx_nocb_count		),
	.vector_rx_nocb_dis_count			(vector_rx_nocb_dis_count	),

	.s_axis_c0_intf						(m_axis_chnl0_intf			),
	.s_axis_c1_intf						(m_axis_chnl1_intf			),
	.m_axis_mac_intf					(m_axis_mac_intf			)
);

//数据接收帧vlan标识移除模块
//给以太网帧移除vlan_tag
//更换时钟域
vlan_delect_mod #(
	.DW									(256						),
    .UW                                 (RSTRM_DW + 1 + 6 + 1       ),
	.ILA_ENA							(ILA_ENA					)
) u_vlan_delect_mod(
	.sys_clk							(net_clk					),
	.sys_rst							(net_rst					),
	.cnt_rst							(cnt_rst					),

	.vlande_pritx_count					(vlande_pritx_count			),

	.s_axis_intf						(m_axis_mac_intf			),
	.m_axis_intf                        (vlande_net_intf      		)
);


width_trans_mod #(
	.ILA_ENA							(ILA_ENA					),
	.DW_IN								(256						),
	.DW_OUT								(128						),
	.UW									(RSTRM_DW + 1 + 6 + 1		),
	.DI_FIFO_DEPTH						(128						),
	.DI_FIFO_PFULL						(64							),
	.DO_FIFO_DEPTH						(256						),
	.DO_FIFO_PFULL						(128						)
)u_width_trans_mod_out(
	.sys_clk							(net_clk					),
	.sys_rst							(net_rst					),

  	.s_axis_tready						(vlande_net_intf.tready 	),
	.s_axis_tvalid						(vlande_net_intf.tvalid 	),
	.s_axis_tdata						(vlande_net_intf.tdata	 	),
	.s_axis_tkeep						(vlande_net_intf.tkeep	 	),
	.s_axis_tuser						(vlande_net_intf.tuser	 	),
	.s_axis_tlast						(vlande_net_intf.tlast	 	),
	
	.m_axis_tready						(async_net_intf.tready		),
	.m_axis_tvalid						(async_net_intf.tvalid		),
	.m_axis_tdata						(async_net_intf.tdata		),
	.m_axis_tkeep						(async_net_intf.tkeep		),
	.m_axis_tuser						(async_net_intf.tuser		),
	.m_axis_tlast						(async_net_intf.tlast		)
);


// assign mac_user_tx_intf.tuser[15:1] = 15'b0;
async_data_storage_wrapper #(
	.CHNL								(1							),
	.ILA_ENA							(ILA_ENA					),
	.DW									(128						),
    .UW                                 (RSTRM_DW + 1 + 6 + 1       ),
	.FIFO_WRITE_DEPTH					(256						),
	.PROG_FULL_THRESH					(128						)
)u_async_data_storage_wrapper(
	.wr_clk								(net_clk					),
	.rd_clk								(sys_clk					),
	.sys_rst							(net_rst					),
	
	.prog_full							(							),
	.s_axis_tready						(async_net_intf.tready		),
	.s_axis_tvalid						(async_net_intf.tvalid		),
	.s_axis_tdata						(async_net_intf.tdata		),
	.s_axis_tkeep						(async_net_intf.tkeep		),
	.s_axis_tuser						(async_net_intf.tuser		),
	.s_axis_tlast						(async_net_intf.tlast		),

	.m_axis_tready						(mac_user_tx_intf.tready	),
	.m_axis_tvalid						(mac_user_tx_intf.tvalid	),	
	.m_axis_tdata						(mac_user_tx_intf.tdata		),
	.m_axis_tkeep						(mac_user_tx_intf.tkeep		),
    .m_axis_tuser                       (mac_user_tx_intf.tuser     ),
	.m_axis_tlast						(mac_user_tx_intf.tlast		)
);

//________________________________________debug_________________________________________________________
`ifndef SIM_MOD
	generate
		if(ILA_ENA)begin
			ila_mac_layer_wrapper u_mac_layer_wrapper(
				.clk	(net_clk								),	
				.probe0	(rxredund_net_intf.tready				),  //[0:0]
				.probe1	(rxredund_net_intf.tvalid				),  //[0:0]
				.probe2	(rxredund_net_intf.tdata				),  //[127:0]
				.probe3	(rxredund_net_intf.tkeep				),  //[15:0]
				.probe4	(rxredund_net_intf.tuser				),  //[15:0]
				.probe5	(rxredund_net_intf.tlast				),  //[0:0]
				.probe6	(vlan_data_intf.tready					),  //[0:0]
				.probe7	(vlan_data_intf.tvalid					),  //[0:0]
				.probe8	(vlan_data_intf.tdata					),  //[127:0]
				.probe9	(vlan_data_intf.tkeep					),  //[15:0]
				.probe10(vlan_data_intf.tuser					),  //[15:0]
				.probe11(vlan_data_intf.tlast					),  //[0:0]
				.probe12(mac_user_tx_intf.tready				),  //[0]
				.probe13(mac_user_tx_intf.tvalid				),  //[0]
				.probe14(mac_user_tx_intf.tlast 				)   //[0]
			);
		end
	endgenerate
`endif

endmodule
