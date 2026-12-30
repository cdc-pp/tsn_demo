`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/07/01 14:06:32
// Design Name: 
// Module Name: fram_recv_ana_wrapper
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
module fram_recv_ana_wrapper#(
	parameter						ILA_ENA 	= 0
)(
	input							sys_clk					,
	input							sys_rst					,
	input							cnt_rst					,

	input 							port					,
	input 							cfg_rxen				,
	input 							net_phy_link			,
	input			[47:0]			local_mac_port			,	
	input			[47:0]			local_mac_port_mask 	,	
	input			[47:0]			mult_mac				,
	input			[47:0]			mult_mac_mask			,
	input			[15:0]			cfg_max_lenth			,

	output			[63:0]			mac_rx_cnt				,
	output			[63:0]			mac_rx_dis_cnt			,
	output			[63:0]			mac_rx_crcerr_cnt		,
	output 			[63:0]			mac_rx_macerr_cnt		,
	output 			[63:0]			mac_rx_maxlenerr_cnt	,
	output 			[63:0]			mac_cb_fram_cnt			,
	output 			[63:0]			mac_nocb_fram_cnt		,
	
	phy_user_intf.sink				s_axis_intf				,	
	mac_user_intf.source			m_axis_intf
);
logic										crc_flag				;
phy_user_intf								m_axis_crc_intf()		;
mac_user_intf#(.DW(256),.UW(1))				s_axis_trs_intf()		;
phyrx_info									frm_info				;
assign frm_info = s_axis_intf.tuser;
//redund_rx_crc_mod:CRC错误/断帧/超长帧过滤与计数
//接收端口1
//s_axis_c0_intf 以tvalid为准，无tready
//m_axis_crc0_intf 的tready与tvalid同步
redund_rx_crc_mod #(
	.UW									(1							),
	.ILA_ENA							(ILA_ENA					)
)u_redund_rx_crc_mod(
	.sys_clk							(sys_clk					),
	.sys_rst							(sys_rst					),
	.cnt_rst							(cnt_rst					),

	.dmac_filter_en						(1'b0						),
	.crcerr_filter_en	                (1'b1						),
	.maxlenth_filter_en	                (1'b1						),
	.cfg_rxen			                (cfg_rxen					),
	.max_lenth			                (cfg_max_lenth				),

	.local_mac_port						(local_mac_port				),
	.local_mac_port_mask				(local_mac_port_mask		),
	.mult_mac							(mult_mac					),
	.mult_mac_mask						(mult_mac_mask				),
	.net_phy_link						(net_phy_link				),
	.mac_rx_cnt							(mac_rx_cnt					),
	.mac_rx_dis_cnt						(mac_rx_dis_cnt				),
	.mac_rx_crcerr_cnt					(mac_rx_crcerr_cnt			),
	.mac_rx_macerr_cnt					(mac_rx_macerr_cnt			),
	.mac_rx_maxlenerr_cnt				(mac_rx_maxlenerr_cnt		),

  	.s_axis_tready						(s_axis_intf.tready			),
	.s_axis_tvalid						(s_axis_intf.tvalid			),
	.s_axis_tdata						(s_axis_intf.tdata			),
	.s_axis_tkeep						(s_axis_intf.tkeep			),
	.s_axis_tuser						(frm_info.crc_flag			),
	.s_axis_tlast						(s_axis_intf.tlast			),
	
	.m_axis_tready						(m_axis_crc_intf.tready		),
	.m_axis_tvalid						(m_axis_crc_intf.tvalid		),
	.m_axis_tdata						(m_axis_crc_intf.tdata		),
	.m_axis_tkeep						(m_axis_crc_intf.tkeep		),
	.m_axis_tuser						(m_axis_crc_intf.tuser		),
	.m_axis_tlast						(m_axis_crc_intf.tlast		)
);

//width_trans_mod:64转256的位宽转换
//接收端口1
//m_axis_crc0_intf 的tready与tvalid同步
//s_axis_trs0_intf 的tready与tvalid同步
width_trans_mod #(
	.FIFO_EN							(1							),
	.ILA_ENA							(ILA_ENA					),
	.DW_IN								(64							),
	.DW_OUT								(256						),
	.UW									(1							),
	.DI_FIFO_DEPTH						(64							),
	.DI_FIFO_PFULL						(52							),
	.DO_FIFO_DEPTH						(64							),
	.DO_FIFO_PFULL						(52							)
)u_width_trans_mod(
	.sys_clk							(sys_clk					),
	.sys_rst							(sys_rst					),

  	.s_axis_tready						(m_axis_crc_intf.tready		),
	.s_axis_tvalid						(m_axis_crc_intf.tvalid		),
	.s_axis_tdata						(m_axis_crc_intf.tdata		),
	.s_axis_tkeep						(m_axis_crc_intf.tkeep		),
	.s_axis_tuser						(1'b0						),
	.s_axis_tlast						(m_axis_crc_intf.tlast		),
	
	.m_axis_tready						(s_axis_trs_intf.tready		),
	.m_axis_tvalid						(s_axis_trs_intf.tvalid		),
	.m_axis_tdata						(s_axis_trs_intf.tdata		),
	.m_axis_tkeep						(s_axis_trs_intf.tkeep		),
	.m_axis_tuser						(s_axis_trs_intf.tuser		),
	.m_axis_tlast						(s_axis_trs_intf.tlast		)
);

//cb_frame_analysis_mod:解析帧格式，提取{cb_cnt[15:0],cb_info[2:0],pri[2:0],dst_ip[31:0],src_ip[31:0]}至m_axis_chnl0_intf.tuser
//接收端口1
//s_axis_trs0_intf 的tready与tvalid同步
//m_axis_chnl0_intf 的tready与tvalid同步
cb_frame_analysis_mod #(
	.DW 								(256						),
	.UW_IN 								(1							),
	.UW_OUT 							(ETH_INFO_BW				),
	.ILA_ENA 							(0							)
)u_cb_frame_analysis_mod(
	.sys_clk							(sys_clk					),		
	.sys_rst			                (sys_rst		    		),
	.cnt_rst			                (cnt_rst		    		),

	.port								(port						),
	.cb_fram_cnt						(mac_cb_fram_cnt			),
	.nocb_fram_cnt                      (mac_nocb_fram_cnt			),

	.s_axis_intf						(s_axis_trs_intf			),
	.m_axis_intf						(m_axis_intf				)
);

endmodule
