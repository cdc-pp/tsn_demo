
`timescale 1ns / 1ps

module eth_mac #(
	parameter 						DEBUG_ENA = 1	
)(
	input							res_n				,
	input	 						clk					,
	
	input 							soft_rst_n			,
	output							send_start_en		,
	output							receive_start_en	,

	output			[63:0]			m_axis_tdata		,
	output			[7:0]			m_axis_tkeep		,
	output							m_axis_tlast		,
	output							m_axis_tvalid		,
	output							m_axis_tuser		,
	
	input			[7:0]			s_axis_tkeep		,
	input			[63:0]			s_axis_tdata		,
	input							s_axis_tvalid		,
	input							s_axis_tlast		,
	output							s_axis_tready		,

	input			[15:0]			rxdata				,
	input			[1:0]			rxcharisk			,
	output			[15:0]			txdata				,
	output			[1:0]			txcharisk
);

wire		[63:0]			net_axis_tdata		;
wire		[7:0]			net_axis_tkeep		;
wire						net_axis_tvalid		;
wire						net_axis_tlast		;

rx_deal u_rx_deal(
	.i_clk					(clk					),
	.i_rstn					(res_n					),

	.crc_rx_en				(0						),
	.vlan_rx_en				(1						),
	.rtag_rx_en				(1						),
	.pri_rx_flag			(						),

	.s_axis_tvalid			(net_axis_tvalid		),
	.s_axis_tkeep			(net_axis_tkeep			),
	.s_axis_tdata			(net_axis_tdata			),
	.s_axis_tlast			(net_axis_tlast			),

	.m_axis_tvalid			(m_axis_tvalid			),
	.m_axis_tkeep			(m_axis_tkeep			),
	.m_axis_tuser			(m_axis_tuser			),
	.m_axis_tdata			(m_axis_tdata			),
	.m_axis_tlast			(m_axis_tlast			)
);

eth_2p5g_rx_ctrl #(
	.DEBUG_ENA				(DEBUG_ENA				)
) u_eth_2p5g_rx_ctrl(
	.clk					(clk					),
	.res_n					(res_n					),
	.soft_rst_n				(soft_rst_n				),
	.receive_start_en		(receive_start_en		),

	.rxdata_in				(rxdata					),	
	.rxcharisk_in			(rxcharisk				),

	.m_axis_tdata			(net_axis_tdata			),
	.m_axis_tkeep			(net_axis_tkeep			),
	.m_axis_tlast			(net_axis_tlast			),
	.m_axis_tvalid			(net_axis_tvalid		)
);

eth_2p5g_tx_ctrl #(
	.DEBUG_ENA				(DEBUG_ENA				)
) u_eth_2p5g_tx_ctrl(
	.clk					(clk					),
	.res_n					(res_n					),
	.soft_rst_n				(soft_rst_n				),
	.send_start_en			(send_start_en			),

	.s_axis_tkeep			(bit_filp(s_axis_tkeep)),
	.s_axis_tdata			(byte_filp(s_axis_tdata)),
	.s_axis_tvalid			(s_axis_tvalid			),
	.s_axis_tlast			(s_axis_tlast			),
	.s_axis_tready			(s_axis_tready			),	

	.txdata					(txdata					),
	.txcharisk				(txcharisk				)
);

function [7:0]	bit_filp;	
	input [7 : 0] j;
	begin
		bit_filp[0] = j[(7-0)] ;
		bit_filp[1] = j[(7-1)] ;
		bit_filp[2] = j[(7-2)] ;
		bit_filp[3] = j[(7-3)] ;
		bit_filp[4] = j[(7-4)] ;
		bit_filp[5] = j[(7-5)] ;
		bit_filp[6] = j[(7-6)] ;
		bit_filp[7] = j[(7-7)] ;
	end
endfunction	
function [63:0]	byte_filp;	
	input [63 : 0] k;
	begin
		byte_filp[0*8+:8] = k[(7-0)*8+:8] ;
		byte_filp[1*8+:8] = k[(7-1)*8+:8] ;
		byte_filp[2*8+:8] = k[(7-2)*8+:8] ;
		byte_filp[3*8+:8] = k[(7-3)*8+:8] ;
		byte_filp[4*8+:8] = k[(7-4)*8+:8] ;
		byte_filp[5*8+:8] = k[(7-5)*8+:8] ;
		byte_filp[6*8+:8] = k[(7-6)*8+:8] ;
		byte_filp[7*8+:8] = k[(7-7)*8+:8] ;
	end
endfunction

endmodule



