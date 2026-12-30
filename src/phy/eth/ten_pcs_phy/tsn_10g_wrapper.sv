`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/08/14 15:59:34
// Design Name: 
// Module Name: udp_10g_wrapper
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
module tsn_10g_wrapper#(
	parameter						PNUM 		= 2
)(	
	input				        	dclk				,
	input							sys_rst				,
	output	wire 	[PNUM-1:0]		net_phy_link		,

	output							qplllock_out		,
	input 							gt_refclk			,
	input 							refclk				,

	output 			[PNUM-1:0]		send_start_en		,
	output 			[PNUM-1:0]		receive_start_en	,

    input	    	[PNUM-1:0]		eth_rxp				,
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

wire								core_clk			;
wire								qplllock			;
wire								qplloutclk			;
wire								qplloutrefclk		;

wire			[PNUM-1:0]			s_axis_tready_t		;
wire			[PNUM-1:0]			s_axis_tvalid_t		;
wire			[PNUM-1:0][63:0]	s_axis_tdata_t		;
wire			[PNUM-1:0][7:0]		s_axis_tkeep_t      ;
wire			[PNUM-1:0]			s_axis_tuser_t		;
wire			[PNUM-1:0]			s_axis_tlast_t		;
wire			[PNUM-1:0]			axis_prog_full		;


assign qplllock_out	= qplllock ;

ten_gig_eth_pcs_pma_0_gt_common # (
	.WRAPPER_SIM_GTRESET_SPEEDUP("TRUE"					)  //Does not affect hardware
)u0_gt_common_block_i
(
	.refclk						(gt_refclk				),
	.qpllreset					(sys_rst				),
	.qplllock					(qplllock				),
	.qplloutclk					(qplloutclk				),
	.qplloutrefclk				(qplloutrefclk			)
);

generate for(genvar ii = 0; ii < PNUM; ii = ii + 1)begin 

sync_axis_npacket_fifo u0_sync_axis_npacket_fifo (
	.wr_rst_busy				(						), // output wire wr_rst_busy
	.rd_rst_busy				(						), // output wire rd_rst_busy
	.s_aclk						(refclk					), // input wire s_aclk
	.s_aresetn					(~sys_rst				), // input wire s_aresetn
	.s_axis_tvalid				(s_axis_tvalid	[ii] & s_axis_tready[ii]	), // input wire s_axis_tvalid
	.s_axis_tready				(	), // output wire s_axis_tready
	.s_axis_tdata				(s_axis_tdata	[ii]	), // input wire [63 : 0] s_axis_tdata
	.s_axis_tkeep				(s_axis_tkeep	[ii]	), // input wire [7 : 0] s_axis_tkeep
	.s_axis_tlast				(s_axis_tlast	[ii]	), // input wire s_axis_tlast
	.m_axis_tvalid				(s_axis_tvalid_t[ii]	), // output wire m_axis_tvalid
	.m_axis_tready				(s_axis_tready_t[ii]	), // input wire m_axis_tready
	.m_axis_tdata				(s_axis_tdata_t	[ii]	), // output wire [63 : 0] m_axis_tdata
	.m_axis_tkeep				(s_axis_tkeep_t	[ii]	), // output wire [7 : 0] m_axis_tkeep
	.m_axis_tlast				(s_axis_tlast_t	[ii]	), // output wire m_axis_tlast
	.axis_prog_full				(axis_prog_full	[ii]	)  // output wire axis_prog_full
);

assign s_axis_tready[ii] = ~axis_prog_full[ii] ;

Tengig_pcs_phy_design u_Tengig_pcs_phy_design (
	.drp_clk				(dclk					),
	.sys_rst				(sys_rst				),

	.crc_rx_en				(0						),
	.vlan_rx_en				(1						),
	.rtag_rx_en				(1						),
	.pri_rx_flag			(						),

	.core_clk				(),
	.refclk					(refclk					),
	.qplllock				(qplllock				),
	.qplloutclk				(qplloutclk				),
	.qplloutrefclk			(qplloutrefclk			),
	.phy_txp				(eth_txp		[ii]	),
	.phy_txn				(eth_txn		[ii]	),
	.phy_rxp				(eth_rxp		[ii]	),
	.phy_rxn				(eth_rxn		[ii]	),
	.core_ready				(net_phy_link	[ii]	),
	.phy_resetdone_out		(),

	.send_start_en			(send_start_en		[ii]),
	.receive_start_en		(receive_start_en	[ii]),

	.m_axis_tdata			(m_axis_tdata	[ii]	),
	.m_axis_tkeep			(m_axis_tkeep	[ii]	),
	.m_axis_tlast			(m_axis_tlast	[ii]	),
	.m_axis_tvalid			(m_axis_tvalid	[ii]	),
	.m_axis_tuser			(m_axis_tuser	[ii]	),
	
	.s_axis_tkeep			(s_axis_tkeep_t	[ii]	),
	.s_axis_tdata			(s_axis_tdata_t	[ii]	),
	.s_axis_tvalid			(s_axis_tvalid_t[ii]	),
	.s_axis_tlast			(s_axis_tlast_t	[ii]	),
	.s_axis_tready			(s_axis_tready_t[ii]	)
);	
end 
endgenerate

assign core_clk = refclk ;

endmodule      
                	