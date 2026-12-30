`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/05/13 14:03:06
// Design Name: 
// Module Name: one_gig_eth_support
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


module one_gig_eth_support#(
	parameter       				IP_DEBUG 	= 0		,
	parameter       				DEBUG_ENA 	= 0  
)(
	input							dclk				,
	input							sys_rst				,
	input							core_rst			,
	input 			[2:0]			gt0_loopback_in		,

	input							refclk				,
	input 							refclk_buf			,
	output							gt0_txoutclk_out	,
	input 							core_clk			,
	input 							core_clk_locked		,
	output 							core_ready			,

	output							m_axis_tvalid		, 
	output			[63:0]			m_axis_tdata		,
	output							m_axis_tlast		,
	output			[7:0]			m_axis_tkeep		,
	output							m_axis_tuser		,

	output							s_axis_tready		, 
	input							s_axis_tvalid		,
	input	    	[63:0]			s_axis_tdata		,
	input							s_axis_tlast		,
	input	    	[7:0]			s_axis_tkeep		,

	output 							send_start_en		,
	output 							receive_start_en	,
	
	output         					txp					,
	output         					txn					,
	input          					rxp					,
	input          					rxn
);
wire 							resetdone_out		;		
wire			[15:0]			rxdata				;
wire			[1:0]			rxcharisk			;
wire			[15:0]			txdata				;
wire			[1:0]			txcharisk			;
wire							phy_reset			;

reg 							initial_link		;
reg 							gig_link_d0			;			
reg 			[26:0]			gt_rts_cnt			;
reg 							gt_rst				;

assign phy_reset = ( (resetdone_out==1'b0) || core_rst || gt_rst || (core_ready==0));

always @(posedge core_clk,posedge core_rst) begin 
	if(core_rst) 
		initial_link <= 1'b0;
	else if(core_ready) 
		initial_link <= 1'b1;
	else 
		initial_link <= initial_link;
end

always @(posedge core_clk,posedge core_rst) begin 
	if(core_rst) 
		gig_link_d0	<= 1'b0; 
	else 
		gig_link_d0 <= core_ready;
end	

always @(posedge core_clk,posedge core_rst) begin 
	if(core_rst)  
		gt_rts_cnt 	<= 'b0; 
	else if(gt_rst)  
		gt_rts_cnt <=  gt_rts_cnt + 1'b1;
	else 
		gt_rts_cnt 	<= 'b0;
end

always @(posedge core_clk,posedge core_rst) begin 
	if(core_rst) 
		gt_rst	<= 1'b0;
	else if(gt_rst == 1'b1 && gt_rts_cnt >= 'd1000000 )  
		gt_rst 	<= 1'b0;
	else if(core_ready == 1'b0 && gig_link_d0 == 1'b1 && initial_link==1'b1)  
		gt_rst 	<= 1'b1;
	else 
		gt_rst 	<= gt_rst;
end

gtwizard_0_support_c #(
    .DEBUG_ENA              (IP_DEBUG              	)
)u_1gcore_support_c(
	.drp_clk				(dclk					),//i
	.core_rst				(core_rst 		    	),//i
	.sys_rst				(sys_rst 		    	),//i
	.gt_rst					(gt_rst 		    	),//i
	.gt0_loopback_in		(gt0_loopback_in		),//o
	
	.refclk					(refclk					),//i
	.refclk_buf				(refclk_buf				),//i	
	.gt0_txoutclk_out		(gt0_txoutclk_out		),//o
	.core_clk				(core_clk				),//i
	.core_clk_locked		(core_clk_locked		),//i
	.core_link				(core_ready				),//o	
	.reset_done				(resetdone_out			),//o

	.gt0_rxdata_out			(rxdata					),//o
	.gt0_rxcharisk_out		(rxcharisk				),//o									  
	.gt0_txdata_in			(txdata					),//i
	.gt0_txcharisk_in		(txcharisk				),//i

	.gt0_gtxrxn_in			(rxn					),//i
	.gt0_gtxrxp_in			(rxp					),//i
	.gt0_gtxtxn_out			(txn					),//o
	.gt0_gtxtxp_out			(txp					) //o
);
	
eth_mac#(
	.DEBUG_ENA				(DEBUG_ENA				)
)u_1g_mac(
	.res_n					(~phy_reset				),//i
	.clk					(core_clk				),//i

	.soft_rst_n				(~phy_reset				),//i
	.send_start_en			(send_start_en			),//o
	.receive_start_en		(receive_start_en		),//o

	.m_axis_tvalid			(m_axis_tvalid			),//o													  
	.m_axis_tdata			(m_axis_tdata			),//o
	.m_axis_tlast			(m_axis_tlast			),//o
	.m_axis_tkeep			(m_axis_tkeep			),//o
	.m_axis_tuser			(m_axis_tuser			),//o

	.s_axis_tready			(s_axis_tready			),//o
	.s_axis_tvalid			(s_axis_tvalid			),//i
	.s_axis_tdata			(s_axis_tdata			),//i
	.s_axis_tlast			(s_axis_tlast			),//i
	.s_axis_tkeep			(s_axis_tkeep			),//i

	.rxdata					(rxdata					),//i
	.rxcharisk				(rxcharisk				),//i
	.txdata					(txdata					),//o
	.txcharisk				(txcharisk				) //o
);	

endmodule
