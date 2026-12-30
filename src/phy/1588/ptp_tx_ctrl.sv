`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/04/21 15:16:33
// Design Name: 
// Module Name: ptp_tx_ctrl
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


module ptp_tx_ctrl#(
    parameter						DEBUG_EN	= 1
)(
	input							i_clk				,
	input							i_rstn 				,

	output							send_start_en		,
	input			[79:0]			ptp_rtc				,

	phy_user_intf.sink				phy_user_tx_intf	,
	phy_user_intf.sink				ptp_tx_intf			,
	phy_user_intf.source			phy_tx_intf
);

phy_user_intf					phy_usertime_tx_intf()	;
logic							tuser					;

assign send_start_en = tuser && phy_tx_intf.tready && phy_tx_intf.tvalid;
assign phy_tx_intf.tuser = 1'b0;

// wdt_timestamp_tx_mod u_wdt_timestamp_tx_mod_0 (
// 	.i_clk								(i_clk							),
// 	.i_rstn 							(i_rstn                         ),

// 	.ptp_time							(ptp_rtc                        ),

// 	.s_axis_tkeep						(phy_user_tx_intf.tkeep			),
// 	.s_axis_tdata						(phy_user_tx_intf.tdata	    	),
// 	.s_axis_tvalid						(phy_user_tx_intf.tvalid	    ),
// 	.s_axis_tlast						(phy_user_tx_intf.tlast	    	),
// 	.s_axis_tready						(phy_user_tx_intf.tready	    ),

// 	.m_axis_tkeep						(phy_usertime_tx_intf.tkeep    	),
// 	.m_axis_tdata						(phy_usertime_tx_intf.tdata    	),
// 	.m_axis_tvalid						(phy_usertime_tx_intf.tvalid   	),
// 	.m_axis_tlast						(phy_usertime_tx_intf.tlast    	),
// 	.m_axis_tready              		(phy_usertime_tx_intf.tready   	)
// );

arbitrate_tx_mod #(
	.CHNL								(2							),
	.DA_DW								(64							),
	.KE_DW								(8							),
	.USR_DW								(1							),		
	.ILA_ENA							(DEBUG_EN					)
)u_arbitrate_tx_mod(
	.sys_clk							(i_clk						),
	.sys_rst							(~i_rstn					),
	
	.arb_tx_count						(							),
	.s_axis_tready						({ptp_tx_intf.tready,phy_user_tx_intf.tready}),	
	.s_axis_tvalid	                    ({ptp_tx_intf.tvalid,phy_user_tx_intf.tvalid}),
	.s_axis_tdata	                    ({ptp_tx_intf.tdata	,phy_user_tx_intf.tdata	}),
	.s_axis_tkeep	                    ({ptp_tx_intf.tkeep	,phy_user_tx_intf.tkeep	}),
	.s_axis_tuser	                    ({ptp_tx_intf.tuser	,1'b0}	),
	.s_axis_tlast	                    ({ptp_tx_intf.tlast	,phy_user_tx_intf.tlast	}),

	.m_axis_tready						(phy_tx_intf.tready			),		
	.m_axis_tvalid                      (phy_tx_intf.tvalid			),
	.m_axis_tdata                       (phy_tx_intf.tdata			),
	.m_axis_tkeep                       (phy_tx_intf.tkeep			),
	.m_axis_tuser                       (tuser						),
	.m_axis_tlast                       (phy_tx_intf.tlast			)
);

endmodule
