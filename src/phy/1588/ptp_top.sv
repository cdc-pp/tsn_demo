`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_wrapper_top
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

import ptp_pkg::*;
module ptp_top#(
	parameter					PORTNUM		= 2			, //端口设置
	parameter					DOMAINNUM	= 1			, //单通道多域设置
    parameter					DEBUG_EN	= 1
)(
	input						i_clk					,
	input						i_rstn 					,
	input	[PORTNUM-1:0]		eth_link				,
	output	[1:0]				o_pluse_sec				,
	output 	[1:0]				gptp_lock				,
	output 	[1:0][79:0]			gptp_rtc				,
	//
	input 	[PORTNUM-1:0]		send_start_en			,
	input 	[PORTNUM-1:0]		receive_start_en		,
	//
	input						lb_wren					,
	input	[15:0]				lb_waddr				,
	input 	[31:0]				lb_wdata				,
	input 						lb_rden					,
	input	[15:0]				lb_raddr				,
	output	[31:0]				lb_rdata				,
	output						lb_rvalid				,
	//
	phy_user_intf.sink			phy_user_tx0_intf		,
	phy_user_intf.sink			phy_user_tx1_intf		,
	phy_user_intf.source		phy_user_rx0_intf		,
	phy_user_intf.source		phy_user_rx1_intf		,
	//
	phy_user_intf.source		phy_tx0_intf			,
	phy_user_intf.source		phy_tx1_intf			,
	phy_user_intf.sink			phy_rx0_intf			,
	phy_user_intf.sink			phy_rx1_intf
);

// logic			[PORTNUM-1:0]	send_start_en			;
// logic			[PORTNUM-1:0]	receive_start_en		;
logic			[1:0][79:0]		o_ptp_rtc				;
phy_user_intf					ptp_tx0_intf()			;
phy_user_intf					ptp_tx1_intf()			;

assign phy_rx0_intf.tready = 1'b1;
assign phy_rx1_intf.tready = 1'b1;

assign phy_user_rx0_intf.tvalid = phy_rx0_intf.tvalid ;
assign phy_user_rx0_intf.tdata	= phy_rx0_intf.tdata ;
assign phy_user_rx0_intf.tlast	= phy_rx0_intf.tlast ;
assign phy_user_rx0_intf.tuser	= phy_rx0_intf.tuser ;
assign phy_user_rx0_intf.tkeep	= phy_rx0_intf.tkeep ;

assign phy_user_rx1_intf.tvalid = phy_rx1_intf.tvalid ;
assign phy_user_rx1_intf.tdata	= phy_rx1_intf.tdata ;
assign phy_user_rx1_intf.tlast	= phy_rx1_intf.tlast ;
assign phy_user_rx1_intf.tuser	= phy_rx1_intf.tuser ;
assign phy_user_rx1_intf.tkeep	= phy_rx1_intf.tkeep ;

ptp_wrapper_top #(
	.PORTNUM					(PORTNUM					), //端口设置
	.DOMAINNUM					(DOMAINNUM					), //单通道多域设置
    .DEBUG_EN					(DEBUG_EN					)
)u_ptp_wrapper_top(
	.i_clk						(i_clk						),			
	.i_rstn 					(i_rstn	                  	),
	.eth_link					(eth_link	               	),

	.lb_wren					(lb_wren	            	),
	.lb_waddr					(lb_waddr            		),
	.lb_wdata					(lb_wdata            		),
	.lb_rden					(lb_rden	            	),
	.lb_raddr					(lb_raddr            		),
	.lb_rdata					(lb_rdata            		),
	.lb_rvalid					(lb_rvalid            		),

	.send_start_en				(send_start_en	            ),
	.receive_start_en			(receive_start_en           ),

	.s_axis_tkeep				({phy_rx1_intf.tkeep	,phy_rx0_intf.tkeep	}),
	.s_axis_tdata				({phy_rx1_intf.tdata	,phy_rx0_intf.tdata	}),
	.s_axis_tvalid				({phy_rx1_intf.tvalid	,phy_rx0_intf.tvalid}),
	.s_axis_tlast				({phy_rx1_intf.tlast	,phy_rx0_intf.tlast	}),

	.m_axis_tkeep				({ptp_tx1_intf.tkeep	,ptp_tx0_intf.tkeep	}),
	.m_axis_tdata				({ptp_tx1_intf.tdata	,ptp_tx0_intf.tdata	}),
	.m_axis_tuser				({ptp_tx1_intf.tuser	,ptp_tx0_intf.tuser	}),
	.m_axis_tlast				({ptp_tx1_intf.tlast	,ptp_tx0_intf.tlast	}),
	.m_axis_tvalid				({ptp_tx1_intf.tvalid	,ptp_tx0_intf.tvalid}),
	.m_axis_tready				({ptp_tx1_intf.tready	,ptp_tx0_intf.tready}),

	.o_ptp_rtc_aot				(gptp_rtc					),
	.o_ptp_rtc					(o_ptp_rtc		            ),
	.o_ptp_lock					(gptp_lock					),
	.o_pluse_sec                (o_pluse_sec                )
);

ptp_tx_ctrl #(
    .DEBUG_EN					(DEBUG_EN					)
)u_ptp_tx_ctrl_0(
	.i_clk						(i_clk						),
	.i_rstn 					(i_rstn	                  	),

	.send_start_en				(							),
	.ptp_rtc					(o_ptp_rtc					),

	.phy_user_tx_intf			(phy_user_tx0_intf			),
	.ptp_tx_intf				(ptp_tx0_intf          		),
	.phy_tx_intf				(phy_tx0_intf				)
);

ptp_tx_ctrl #(
    .DEBUG_EN					(DEBUG_EN					)
)u_ptp_tx_ctrl_1(
	.i_clk						(i_clk						),
	.i_rstn 					(i_rstn	                  	),

	.send_start_en				(				),
	.ptp_rtc					(o_ptp_rtc					),

	.phy_user_tx_intf			(phy_user_tx1_intf			),
	.ptp_tx_intf				(ptp_tx1_intf          		),
	.phy_tx_intf				(phy_tx1_intf				)
);

// wdt_timestamp_rx_mod u_wdt_timestamp_rx_mod_0 (
// 	.i_clk						(i_clk						),		
// 	.i_rstn 				    (i_rstn	                    ),

// 	.ptp_time				    (o_ptp_rtc                  ),
// 	.receive_start_en		    (	       ),

// 	.s_axis_tkeep			    (phy_rx0_intf.tkeep         ),
// 	.s_axis_tdata			    (phy_rx0_intf.tdata         ),
// 	.s_axis_tvalid			    (phy_rx0_intf.tvalid        ),
// 	.s_axis_tlast			    (phy_rx0_intf.tlast         ),

// 	.m_axis_tkeep			    (phy_user_rx0_intf.tkeep    ),
// 	.m_axis_tdata			    (phy_user_rx0_intf.tdata    ),
// 	.m_axis_tvalid			    (phy_user_rx0_intf.tvalid   ),
// 	.m_axis_tlast               (phy_user_rx0_intf.tlast    )
// );

// wdt_timestamp_rx_mod u_wdt_timestamp_rx_mod_1 (
// 	.i_clk						(i_clk						),		
// 	.i_rstn 				    (i_rstn	                    ),

// 	.ptp_time				    (o_ptp_rtc                  ),
// 	.receive_start_en		    (	        ),

// 	.s_axis_tkeep			    (phy_rx1_intf.tkeep         ),
// 	.s_axis_tdata			    (phy_rx1_intf.tdata         ),
// 	.s_axis_tvalid			    (phy_rx1_intf.tvalid        ),
// 	.s_axis_tlast			    (phy_rx1_intf.tlast         ),

// 	.m_axis_tkeep			    (phy_user_rx1_intf.tkeep    ),
// 	.m_axis_tdata			    (phy_user_rx1_intf.tdata    ),
// 	.m_axis_tvalid			    (phy_user_rx1_intf.tvalid   ),
// 	.m_axis_tlast               (phy_user_rx1_intf.tlast    )
// );

endmodule