`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/05/13 15:23:56
// Design Name: 
// Module Name: tsn_1g_wrapper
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

module tsn_1g_wrapper#(
	parameter						PNUM	= 2
)(
	input				        	dclk				,
	input							sys_rst				,
	output wire 	[PNUM-1:0]		net_phy_link		,

	output							qplllock_out		,
	input							gt_refclk			,
	input							refclk				,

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

wire								core_rst			;
wire								core_clk			;
wire								core_clk_locked		;

wire			[PNUM-1:0]			gt0_txoutclk_out	;
wire			[2:0]				gt0_loopback_in		;

wire			[PNUM-1:0]			s_axis_tready_t		;
wire			[PNUM-1:0]			s_axis_tvalid_t		;
wire			[PNUM-1:0][63:0]	s_axis_tdata_t		;
wire			[PNUM-1:0][7:0]		s_axis_tkeep_t      ;
wire			[PNUM-1:0]			s_axis_tuser_t		;
wire			[PNUM-1:0]			s_axis_tlast_t		;

wire			[PNUM-1:0]			m_axis_tready_t		;
wire			[PNUM-1:0]			m_axis_tvalid_t		;
wire			[PNUM-1:0][63:0]	m_axis_tdata_t		;
wire			[PNUM-1:0][7:0]		m_axis_tkeep_t      ;
wire			[PNUM-1:0]			m_axis_tuser_t		;
wire			[PNUM-1:0]			m_axis_tlast_t		;

wire			[PNUM-1:0]			axis_prog_full		;

wire			[PNUM-1:0]			net_phy_link_r		;

assign gt0_loopback_in = 3'b000;

//156.25M到core_clk的sys_rst异步复位
xpm_cdc_async_rst #(
   .DEST_SYNC_FF				(4						), 	// DECIMAL; range: 2-10
   .INIT_SYNC_FF				(0						), 	// DECIMAL; 0=disable simulation init values, 1=enable simulation init values
   .RST_ACTIVE_HIGH				(1						)  	// DECIMAL; 0=active low reset, 1=active high reset
)xpm_cdc_async_rst_inst_sys_rst(
   .dest_arst					(core_rst				), 	// 1-bit output: src_arst asynchronous reset signal synchronized to destination
															// clock domain. This output is registered. NOTE: Signal asserts asynchronously
															// but deasserts synchronously to dest_clk. Width of the reset signal is at least
															// (DEST_SYNC_FF*dest_clk) period.
   .dest_clk					(core_clk				),	// 1-bit input: Destination clock.
   .src_arst					(sys_rst				)	// 1-bit input: Source asynchronous reset signal.
);

//异步处理
xpm_cdc_array_single #(
	.DEST_SYNC_FF				(4							),	// DECIMAL; range: 2-10
	.INIT_SYNC_FF				(1							),	// DECIMAL; 0=disable simulation init values, 1=enable simulation init values
	.SIM_ASSERT_CHK				(1							),	// DECIMAL; 0=disable simulation messages, 1=enable simulation messages
	.SRC_INPUT_REG				(1							),	// DECIMAL; 0=do not register input, 1=register input
	.WIDTH						(2							)	// DECIMAL; range: 1-1024
) xpm_cdc_array_single_inst (
	.dest_out					(net_phy_link				), 	// WIDTH-bit output: src_in synchronized to the destination clock domain. This
	.dest_clk					(refclk						), 	// 1-bit input: Clock signal for the destination clock domain.
	.src_clk					(core_clk					),	// 1-bit input: optional; required when SRC_INPUT_REG = 1
	.src_in						(net_phy_link_r				)	// WIDTH-bit input: Input single-bit array to be synchronized to destination clock
);


gtwizard_0_CLOCK_MODULE #(
    .MULT                       (4.0					),
    .DIVIDE                     (1						),
    .CLK_PERIOD                 (6.4					),
    .OUT0_DIVIDE                (10.0					),
    .OUT1_DIVIDE                (1						),
    .OUT2_DIVIDE                (1						),
    .OUT3_DIVIDE                (1						)
)txoutclk_mmcm0_i(
    .CLK0_OUT                   (core_clk				),
    .CLK1_OUT                   (						),
    .CLK2_OUT                   (						),
    .CLK3_OUT                   (						),
    .CLK_IN                     (gt0_txoutclk_out[0]	),
    .MMCM_LOCKED_OUT            (core_clk_locked		),
    .MMCM_RESET_IN              (1'b0					)
);


generate for(genvar ii = 0; ii < PNUM; ii = ii + 1)begin 

assign s_axis_tready[ii] = ~axis_prog_full[ii] ;
async_axis_fifo u_async_axis_fifo (
	.wr_rst_busy				(						), // output wire wr_rst_busy
	.rd_rst_busy				(						), // output wire rd_rst_busy
	.s_aclk						(refclk					), // input wire s_aclk
	.s_aresetn					(~sys_rst				), // input wire s_aresetn
	.s_axis_tvalid				(s_axis_tvalid	[ii] & s_axis_tready[ii]	), // input wire s_axis_tvalid
	.s_axis_tready				(/* s_axis_tready	[ii] */	), // output wire s_axis_tready
	.s_axis_tdata				(s_axis_tdata	[ii]	), // input wire [63 : 0] s_axis_tdata
	.s_axis_tkeep				(s_axis_tkeep	[ii]	), // input wire [7 : 0] s_axis_tkeep
	.s_axis_tlast				(s_axis_tlast	[ii]	), // input wire s_axis_tlast
	.m_aclk						(core_clk				), // input wire m_aclk
	.m_axis_tvalid				(s_axis_tvalid_t[ii]	), // output wire m_axis_tvalid
	.m_axis_tready				(s_axis_tready_t[ii]	), // input wire m_axis_tready
	.m_axis_tdata				(s_axis_tdata_t	[ii]	), // output wire [63 : 0] m_axis_tdata
	.m_axis_tkeep				(s_axis_tkeep_t	[ii]	), // output wire [7 : 0] m_axis_tkeep
	.m_axis_tlast				(s_axis_tlast_t	[ii]	), // output wire m_axis_tlast
	.axis_prog_full				(axis_prog_full [ii]	)  // output wire axis_prog_full
);

async_user_axis_fifo u_async_user_axis_fifo (
	.wr_rst_busy				(						), // output wire wr_rst_busy
	.rd_rst_busy				(						), // output wire rd_rst_busy
	.s_aclk						(core_clk				), // input wire s_aclk
	.s_aresetn					(~core_rst				), // input wire s_aresetn
	.s_axis_tvalid				(m_axis_tvalid_t[ii]	), // input wire s_axis_tvalid
	.s_axis_tready				(m_axis_tready_t[ii]	), // output wire s_axis_tready
	.s_axis_tdata				(m_axis_tdata_t	[ii]	), // input wire [63 : 0] s_axis_tdata
	.s_axis_tkeep				(m_axis_tkeep_t	[ii]	), // input wire [7 : 0] s_axis_tkeep
	.s_axis_tuser				(m_axis_tuser_t	[ii]	), // input wire [0 : 0] s_axis_tkeep
	.s_axis_tlast				(m_axis_tlast_t	[ii]	), // input wire s_axis_tlast
	.m_aclk						(refclk					), // input wire m_aclk
	.m_axis_tvalid				(m_axis_tvalid	[ii]	), // output wire m_axis_tvalid
	.m_axis_tready				(1'b1					), // input wire m_axis_tready
	.m_axis_tdata				(m_axis_tdata	[ii]	), // output wire [63 : 0] m_axis_tdata
	.m_axis_tkeep				(m_axis_tkeep	[ii]	), // output wire [7 : 0] m_axis_tkeep
	.m_axis_tuser				(m_axis_tuser	[ii]	), // output wire [7 : 0] m_axis_tkeep
	.m_axis_tlast				(m_axis_tlast	[ii]	), // output wire m_axis_tlast
	.axis_prog_full				(						)  // output wire axis_prog_full
);

one_gig_eth_support #(
	.IP_DEBUG               	(0						),
	.DEBUG_ENA              	(0						)
) one_gig_eth_support(		
	.dclk						(dclk					),
	.sys_rst					(sys_rst				),
	.core_rst					(core_rst				),
	.gt0_loopback_in			(gt0_loopback_in		),

	.refclk						(gt_refclk				),
	.refclk_buf					(refclk					),
	.gt0_txoutclk_out			(gt0_txoutclk_out[ii]	),	
	.core_clk					(core_clk				),
	.core_clk_locked			(core_clk_locked		),
	.core_ready					(net_phy_link_r	[ii]	),

	.m_axis_tvalid				(m_axis_tvalid_t[ii]	),
	.m_axis_tdata				(m_axis_tdata_t	[ii]	),
	.m_axis_tlast				(m_axis_tlast_t	[ii]	),
	.m_axis_tkeep				(m_axis_tkeep_t	[ii]	),
	.m_axis_tuser				(m_axis_tuser_t	[ii]	),

	.s_axis_tready				(s_axis_tready_t[ii]	),
	.s_axis_tvalid				(s_axis_tvalid_t[ii]	),
	.s_axis_tdata				(s_axis_tdata_t	[ii]	),
	.s_axis_tlast				(s_axis_tlast_t	[ii]	),
	.s_axis_tkeep				(s_axis_tkeep_t	[ii]	),

	.send_start_en				(send_start_en		[ii]),
	.receive_start_en			(receive_start_en	[ii]),

	.txp						(eth_txp		[ii]	),
	.txn						(eth_txn		[ii]	),
	.rxp						(eth_rxp		[ii]	),
	.rxn						(eth_rxn		[ii]	)	
);
end 
endgenerate

endmodule
