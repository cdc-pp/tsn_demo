`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2024/03/07 09:52:46
// Design Name: 
// Module Name: pcs_phy_design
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


module Tengig_pcs_phy_design (
	input					drp_clk			,
	input					sys_rst			,
	
	input					crc_rx_en		,
	input					vlan_rx_en		,
	input					rtag_rx_en		,
	output	[7:0]			pri_rx_flag		,

	output					core_clk		,
	input 					refclk			,
	input 					qplllock		,
	input 					qplloutclk		,
	input 					qplloutrefclk	,
	output         			phy_txp			,
	output         			phy_txn			,
	input          			phy_rxp			,
	input          			phy_rxn			,
	output					core_ready		,
	output 					phy_resetdone_out,
	
	output					send_start_en	,
	output					receive_start_en,

	output	[63:0]			m_axis_tdata	,
	output	[7:0]			m_axis_tkeep	,
	output					m_axis_tlast	,
	output					m_axis_tvalid	,
	output					m_axis_tuser	,

	input	[7:0]			s_axis_tkeep	,
	input	[63:0]			s_axis_tdata	,
	input					s_axis_tvalid	,
	input					s_axis_tlast	,
	output					s_axis_tready	
);
wire 	[63:0]			xgmii_rxd	;
wire 	[7:0]			xgmii_rxc	;
wire 	[7:0]			xgmii_txc	;
wire	[63:0]			xgmii_txd	;
wire 					phy_reset	;
wire	[7:0]			phy_core_status	;
assign phy_reset = ( (phy_resetdone_out==1'b0) || sys_rst || (core_ready==0));
oc_mac u_oc_mac(
	.res_n					(~phy_reset				),
	.clk					(refclk					),
	.xgmii_rxd				(xgmii_rxd				),
	.xgmii_rxc				(xgmii_rxc				),

	.send_start_en			(send_start_en			),
	.receive_start_en		(receive_start_en		),

	.crc_rx_en				(crc_rx_en				),
	.vlan_rx_en				(vlan_rx_en				),
	.rtag_rx_en				(rtag_rx_en				),
	.pri_rx_flag			(pri_rx_flag			),

	.m_axis_tdata			(m_axis_tdata			),
	.m_axis_tkeep			(m_axis_tkeep			),
	.m_axis_tlast			(m_axis_tlast			),
	.m_axis_tvalid			(m_axis_tvalid			),
	.m_axis_tuser			(m_axis_tuser			),

	.s_axis_tkeep			(s_axis_tkeep			),
	.s_axis_tdata			(s_axis_tdata			),
	.s_axis_tvalid			(s_axis_tvalid			),
	.s_axis_tlast			(s_axis_tlast			),
	.s_axis_tready			(s_axis_tready			),

	.xgmii_txc				(xgmii_txc				),
	.xgmii_txd				(xgmii_txd				)
);		

phy_ctrl_top u_phy_ctrl_top(		
	.phy_dclk				(drp_clk				),
	.sys_rst				(sys_rst				),

	.refclk					(refclk					),
	.qplllock				(qplllock				),
	.qplloutclk				(qplloutclk				),
	.qplloutrefclk			(qplloutrefclk			),
	// .core_clk			(core_clk				),
	.xgmii_txd				(xgmii_txd				),
	.xgmii_txc				(xgmii_txc				),
	.xgmii_rxd				(xgmii_rxd				),
	.xgmii_rxc				(xgmii_rxc				),
	.phy_resetdone_out		(phy_resetdone_out		),
	.phy_core_status		(phy_core_status		),

	.sim_speedup_control	(1'b0					),					
	// .phy_refclk_p		(phy_refclk_p			),
	// .phy_refclk_n		(phy_refclk_n			),
	.phy_txp				(phy_txp				),
	.phy_txn				(phy_txn				),
	.phy_rxp				(phy_rxp				),
	.phy_rxn				(phy_rxn				)
);	
assign core_clk = refclk ;
assign core_ready = phy_core_status[0] ;

endmodule
