`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2024/01/10 16:56:47
// Design Name: 
// Module Name: eth_core_top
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

module eth_core_top#(
	parameter 						ETH_MODE_SEL= 0		,
	parameter						PNUM 		= 2
)(	
	input							dclk				,	
	input							sys_rst				,
	output							refclk				,
	output	wire 	[PNUM-1:0]		net_phy_link		,	

	output							qplllock_out		,	
    input       					eth_refclk_p		,
    input       					eth_refclk_n		,

	output			[PNUM-1:0]		send_start_en		,
	output			[PNUM-1:0]		receive_start_en	,
	
    input			[PNUM-1:0]		eth_rxp				,
    input	    	[PNUM-1:0]		eth_rxn				,
    output	    	[PNUM-1:0]		eth_txp				,
    output	    	[PNUM-1:0]		eth_txn				,

	output			[PNUM-1:0]		m_axis_tvalid		,
	output			[PNUM-1:0][63:0]m_axis_tdata		,
	output			[PNUM-1:0][7:0]	m_axis_tkeep		,
	output			[PNUM-1:0]		m_axis_tuser		,
	output			[PNUM-1:0]		m_axis_tlast		,
	
	output			[PNUM-1:0]		s_axis_tready		,
	input			[PNUM-1:0]		s_axis_tvalid		,
	input			[PNUM-1:0][63:0]s_axis_tdata		,
	input			[PNUM-1:0][7:0]	s_axis_tkeep		,
	input			[PNUM-1:0]		s_axis_tuser		,
	input			[PNUM-1:0]		s_axis_tlast
);

wire							gt_refclk					;

IBUFDS_GTE2 ibufds_inst
(
	.O       					(gt_refclk					),
	.ODIV2						(							),
	.CEB						(1'b0						),
	.I     						(eth_refclk_p				),
	.IB    						(eth_refclk_n				)
);

BUFG coreclk_bufg
(
	.I       					(gt_refclk					),
	.O       					(refclk						)
);

generate if(ETH_MODE_SEL == 0) begin 
tsn_10g_wrapper#(
	.PNUM						(PNUM						)
)u_tsn_10g_wrapper(
    .dclk                       (dclk						),
	.sys_rst                    (sys_rst					),
    .net_phy_link               (net_phy_link      			),
	
    .qplllock_out               (qplllock_out				),
    .gt_refclk					(gt_refclk      			),
    .refclk						(refclk      				),

	.send_start_en				(send_start_en				),
	.receive_start_en			(receive_start_en			),

    .eth_txp                    (eth_txp                    ),
    .eth_txn                    (eth_txn                    ),
    .eth_rxp                    (eth_rxp                    ),
    .eth_rxn                    (eth_rxn                    ),

	.m_axis_tvalid				(m_axis_tvalid				),
	.m_axis_tdata	            (m_axis_tdata				),
	.m_axis_tkeep	            (m_axis_tkeep				),
	.m_axis_tuser	            (m_axis_tuser				),
	.m_axis_tlast	            (m_axis_tlast				),

	.s_axis_tready	            (s_axis_tready				),
	.s_axis_tvalid	            (s_axis_tvalid				),
	.s_axis_tdata	            (s_axis_tdata				),
	.s_axis_tkeep	            (s_axis_tkeep				),
	.s_axis_tuser	            (s_axis_tuser				),
	.s_axis_tlast               (s_axis_tlast	 			)
);
end
else if(ETH_MODE_SEL == 1) begin 
tsn_1g_wrapper#(
	.PNUM						(PNUM						)
)u_tsn_1g_wrapper(
    .dclk                       (dclk						),
	.sys_rst                    (sys_rst					),
    .net_phy_link               (net_phy_link      			),
	
    .qplllock_out               (qplllock_out				),
    .gt_refclk					(gt_refclk      			),
    .refclk						(refclk      				),

	.send_start_en				(send_start_en				),
	.receive_start_en			(receive_start_en			),

    .eth_txp                    (eth_txp                    ),
    .eth_txn                    (eth_txn                    ),
    .eth_rxp                    (eth_rxp                    ),
    .eth_rxn                    (eth_rxn                    ),

	.m_axis_tvalid				(m_axis_tvalid				),
	.m_axis_tdata	            (m_axis_tdata				),
	.m_axis_tkeep	            (m_axis_tkeep				),
	.m_axis_tuser	            (m_axis_tuser				),
	.m_axis_tlast	            (m_axis_tlast				),

	.s_axis_tready	            (s_axis_tready				),
	.s_axis_tvalid	            (s_axis_tvalid				),
	.s_axis_tdata	            (s_axis_tdata 				),
	.s_axis_tkeep	            (s_axis_tkeep 				),
	.s_axis_tuser	            (s_axis_tuser 				),
	.s_axis_tlast               (s_axis_tlast				)
);
end 
endgenerate 

endmodule
