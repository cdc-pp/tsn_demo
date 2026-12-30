`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2021/05/27 10:27:54
// Design Name:
// Module Name: eth_phy_wrapper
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


module eth_phy_wrapper#(
	parameter 						ETH_MODE_SEL= 0		,
	parameter 						ILA_ENA		= 0
)(
	input                   		dclk				,
	output                  		coreclk				,
	input                   		sys_rst				,
	output			[1:0]			net_phy_link		,
	output			[1:0]			o_pluse_sec			,

	output			[1:0]			gptp_lock			,
	output			[1:0][79:0]		gptp_rtc			,

	input 			                lb_phy_wren			,
	input 			[15:0]			lb_phy_waddr		,
	input 			[31:0]          lb_phy_wdata		,
	input 			                lb_phy_rden			,
	input 			[15:0]          lb_phy_raddr		,
	output 		 	[31:0]          lb_phy_rdata		,
	output 		 	                lb_phy_rvld			,

	output                  		qplllock_out		,
	input                   		eth_refclk_p		,
	input                   		eth_refclk_n		,
	output			[1:0]			eth_txp				,
	output			[1:0]			eth_txn				,
	input			[1:0]			eth_rxp				,
	input			[1:0]			eth_rxn				,

	phy_user_intf.sink				phy_user_tx0_intf	,
	phy_user_intf.sink				phy_user_tx1_intf	,
	phy_user_intf.source			phy_user_rx0_intf	,
	phy_user_intf.source			phy_user_rx1_intf
);

logic	[1:0]						send_start_en		;
logic	[1:0]						receive_start_en	;

phy_user_intf						phy_tx0_intf()	;
phy_user_intf						phy_tx1_intf()	;
phy_user_intf						phy_rx0_intf()	;
phy_user_intf						phy_rx1_intf()	;

ptp_top #(
	.PORTNUM					(2							), //端口设置
	.DOMAINNUM					(1							), //单通道多域设置
    .DEBUG_EN					(ILA_ENA					)
)u_ptp_top(
	.i_clk						(coreclk					),			
	.i_rstn 					(~sys_rst					),
	.eth_link					(net_phy_link               ),
	.o_pluse_sec				(o_pluse_sec				),
	.gptp_lock					(gptp_lock					),
	.gptp_rtc					(gptp_rtc					),

	.send_start_en				(send_start_en				),
	.receive_start_en			(receive_start_en			),

	.lb_wren					(lb_phy_wren	            ),
	.lb_waddr					(lb_phy_waddr               ),
	.lb_wdata					(lb_phy_wdata               ),
	.lb_rden					(lb_phy_rden	            ),
	.lb_raddr					(lb_phy_raddr               ),
	.lb_rdata					(lb_phy_rdata               ),
	.lb_rvalid					(lb_phy_rvld	            ),
	//ptp_top<-> mac_layer_wrapper
	.phy_user_tx0_intf			(phy_user_tx0_intf			),
    .phy_user_tx1_intf          (phy_user_tx1_intf          ),
    .phy_user_rx0_intf          (phy_user_rx0_intf          ),
    .phy_user_rx1_intf          (phy_user_rx1_intf          ),
	//ptp_top<-> eth_mac_wrapper
	.phy_tx0_intf				(phy_tx0_intf				),
    .phy_tx1_intf          		(phy_tx1_intf          		),
    .phy_rx0_intf          		(phy_rx0_intf          		),
    .phy_rx1_intf          		(phy_rx1_intf          		)
);

eth_core_top#(
	.ETH_MODE_SEL 				(ETH_MODE_SEL				),
    .PNUM                       (2							)
)u_eth_core_top(
    .dclk                       (dclk						),
    .refclk						(coreclk                    ),
    .sys_rst                    (sys_rst					),
    .net_phy_link               (net_phy_link              	),
	
    .qplllock_out               (qplllock_out				),
    .eth_refclk_p               (eth_refclk_p               ),
    .eth_refclk_n               (eth_refclk_n               ),
	
	.send_start_en				(send_start_en				),
	.receive_start_en			(receive_start_en			),

    .eth_txp                    (eth_txp                    ),
    .eth_txn                    (eth_txn                    ),
    .eth_rxp                    (eth_rxp                    ),
    .eth_rxn                    (eth_rxn                    ),

	.m_axis_tvalid				({phy_rx1_intf.tvalid	,phy_rx0_intf.tvalid}),		
	.m_axis_tdata	            ({phy_rx1_intf.tdata	,phy_rx0_intf.tdata	}),
	.m_axis_tkeep	            ({phy_rx1_intf.tkeep	,phy_rx0_intf.tkeep	}),
	.m_axis_tuser	            ({phy_rx1_intf.tuser	,phy_rx0_intf.tuser	}),
	.m_axis_tlast	            ({phy_rx1_intf.tlast	,phy_rx0_intf.tlast	}),

	.s_axis_tready	            ({phy_tx1_intf.tready	,phy_tx0_intf.tready}),		
	.s_axis_tvalid	            ({phy_tx1_intf.tvalid	,phy_tx0_intf.tvalid}),	
	.s_axis_tdata	            ({phy_tx1_intf.tdata	,phy_tx0_intf.tdata	}),
	.s_axis_tkeep	            ({phy_tx1_intf.tkeep	,phy_tx0_intf.tkeep	}),
	.s_axis_tuser	            ({phy_tx1_intf.tuser	,phy_tx0_intf.tuser	}),
	.s_axis_tlast               ({phy_tx1_intf.tlast    ,phy_tx0_intf.tlast })
);

`ifndef SIM_MOD
	generate
		if(1)begin 
			ila_eth_phy_wrapper u_ila_eth_phy_wrapper(
				.clk	(coreclk					),	
				.probe0	(phy_user_tx0_intf.tdata  	),  //[63:0]
				.probe1	(phy_user_tx0_intf.tkeep  	),  //[7:0]
				.probe2	(phy_user_tx0_intf.tlast  	),  //[0]
				.probe3	(phy_user_tx0_intf.tready 	),  //[0]
				.probe4	(phy_user_tx0_intf.tvalid 	),  //[0]
				.probe5	(phy_user_tx1_intf.tdata  	),  //[63:0]
				.probe6	(phy_user_tx1_intf.tkeep  	),  //[7:0]
				.probe7	(phy_user_tx1_intf.tlast  	),  //[0]
				.probe8	(phy_user_tx1_intf.tready 	),  //[0]
				.probe9	(phy_user_tx1_intf.tvalid 	),  //[0]
				.probe10(phy_user_rx0_intf.tdata    ),  //[63:0]
				.probe11(phy_user_rx0_intf.tkeep    ),  //[7:0]
				.probe12(phy_user_rx0_intf.tlast    ),  //[0]
				.probe13(phy_user_rx0_intf.tvalid   ),  //[0]
				.probe14(phy_user_rx1_intf.tdata    ),  //[63:0]
				.probe15(phy_user_rx1_intf.tkeep    ),  //[7:0]
				.probe16(phy_user_rx1_intf.tlast    ),  //[0]
				.probe17(phy_user_rx1_intf.tvalid   )   //[0]
			);
		end
	endgenerate
`endif

endmodule
