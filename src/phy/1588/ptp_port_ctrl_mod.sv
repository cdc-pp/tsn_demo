`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_port_ctrl_mod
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
module ptp_port_ctrl_mod#(
	parameter					PORT_ID		= 0 			,
	parameter					DOMAINNUM	= 1				,
	parameter					DEBUG_EN	= 1				,
	localparam					BYTE_WIDE	= 8			
)(
	input						i_clk						,
	input						i_rstn 						,
	//配置
	input						device_work_en				,
	input	[DOMAINNUM-1:0]		master_en					,
	input	[47:0]				ptp_src_mac					,
	input	[7:0]				delay_domainNumber			, //延时请求工作域
	input	[DOMAINNUM-1:0][7:0]sync_domainNumber			, //基于多域的sync 报文域ID
	input	[DOMAINNUM-1:0][7:0]sync_Intervald				, //基于多域的域ID
	input	[DOMAINNUM-1:0][3:0]port_state					, //基于多域的通道状态信息
	//
	input						sync_send_en				,
	input						pdelay_send_en				,
	//本地时间戳
	input	[95:0]				i_local_rtc					,
	input	[95:0]				i_ptp_rtc					,
	//
	input						send_start_en				,
	input						receive_start_en			,
	//数据输入接口
	input	[BYTE_WIDE-1:0]		s_axis_tkeep				,
	input	[BYTE_WIDE*8-1:0]	s_axis_tdata				,
	input						s_axis_tvalid				,
	input						s_axis_tlast				,
	//数据输出接口
	output	[BYTE_WIDE-1:0]		m_axis_tkeep				,
	output	[BYTE_WIDE*8-1:0]	m_axis_tdata				,
	output						m_axis_tvalid				,
	output						m_axis_tuser				,
	output						m_axis_tlast				,
	input						m_axis_tready				,
	//同步信息
	output	[DOMAINNUM-1:0]		sync_tvalid					,
	output	[DOMAINNUM-1:0][47:0]sync_sec					,
	output	[DOMAINNUM-1:0][47:0]sync_ns					,
	output 	[DOMAINNUM-1:0]		offset_tvalid				,
	output 	[DOMAINNUM-1:0][31:0]offset_dat					,	
	output						nr_frequency_done			,
	output	[55:0]				nr_frequency_ratio
);

logic							calc_en						;
logic							start						;
logic	[95:0]					Dividend					;
logic	[95:0]					Divisor						;

logic	[47:0]					delay_o						;

logic	[DOMAINNUM-1:0]			sync_req_tvalid				;
logic	[DOMAINNUM-1:0][15:0]	sync_req_tdata				;
logic	[DOMAINNUM-1:0]			sync_req_tlast				;
logic	[DOMAINNUM-1:0]			sync_req_tready				;

req_if							ann_req[DOMAINNUM]()		;
req_if							sync_req[DOMAINNUM-1:0]()	;
req_if							pdelay_req()				;
req_if							pdelay_ack()				;
req_if							tx_req()					;

logic	[4:0][7:0]				axis_tkeep					;
logic	[4:0][63:0]				axis_tdata					;
logic	[4:0]					axis_tvalid					;
logic	[4:0]					axis_tlast					;

logic	[1:0][95:0]				local_rtc					;
logic	[1:0][95:0]				ptp_rtc 					;	

logic							pdelay_ack_tx_tvalid		;
logic	[95:0]					pdelay_ack_tx_time			;

logic							pdelay_req_tx_tvalid		;
logic	[95:0]					pdelay_req_tx_time			;

logic	[DOMAINNUM-1:0]			sync_tx_tvalid				;
logic	[DOMAINNUM-1:0][95:0]	sync_tx_time				;

logic							rcv_start_en_r				;


//发送端口仲裁
ptp_tx_req_abrit #(
	.DOMAINNUM					(DOMAINNUM					)
) u_ptp_tx_req_abrit (
	.i_clk						(i_clk						),
	.i_rstn						(i_rstn						),

	.send_start_en				(send_start_en				),
	.i_local_rtc				(i_local_rtc				),
	.i_ptp_rtc					(i_ptp_rtc					),

	.ann_req					(ann_req[0]					),

	.sync_req_tvalid			(sync_req_tvalid			),
	.sync_req_tdata				(sync_req_tdata				),
	.sync_req_tlast				(sync_req_tlast				),
	.sync_req_tready			(sync_req_tready			),

	.pdelay_req					(pdelay_req					),
	.pdelay_ack					(pdelay_ack					),	

	.tx_req						(tx_req						),

	.pdelay_ack_tx_tvalid		(pdelay_ack_tx_tvalid		),
	.pdelay_ack_tx_time			(pdelay_ack_tx_time			),

	.pdelay_req_tx_tvalid		(pdelay_req_tx_tvalid		),
	.pdelay_req_tx_time			(pdelay_req_tx_time			),

	.sync_tx_tvalid				(sync_tx_tvalid				),
	.sync_tx_time				(sync_tx_time				)
);

//发送组帧模块
ptp_tx_deal_8byte_mod #(
	.PORT_ID					(PORT_ID					)
) u_ptp_tx_deal_8byte_mod (
	.i_clk						(i_clk						),
	.i_rstn						(i_rstn						),

	.sync_Intervald				(sync_Intervald				),
	.ptp_src_mac				(ptp_src_mac				),

	.m_axis_tdata				(m_axis_tdata				),
	.m_axis_tkeep				(m_axis_tkeep				),
	.m_axis_tvalid				(m_axis_tvalid				),
	.m_axis_tuser				(m_axis_tuser				),
	.m_axis_tlast				(m_axis_tlast				),
	.m_axis_tready				(m_axis_tready				),

	.req						(tx_req						)
);

//延时响应模块
ptp_pdelay_ack_mod u_ptp_pdelay_ack_mod (		
	.i_clk						(i_clk						),
	.i_rstn						(i_rstn						),

	.device_work_en				(device_work_en				),
	.receive_start_en			(receive_start_en			),
	.ptp_src_mac				(ptp_src_mac				),
	.i_local_rtc				(i_local_rtc				),
	.i_ptp_rtc					(i_ptp_rtc					),
	.domainNumber				(delay_domainNumber			),

	.send_tvalid				(pdelay_ack_tx_tvalid		),
	.send_time					(pdelay_ack_tx_time			),

	.s_axis_tkeep				(s_axis_tkeep				),
	.s_axis_tdata				(s_axis_tdata				),
	.s_axis_tvalid				(s_axis_tvalid				),
	.s_axis_tlast				(s_axis_tlast				),

	.m_axis_tkeep				(axis_tkeep[0]				),
	.m_axis_tdata				(axis_tdata[0]				),
	.m_axis_tvalid				(axis_tvalid[0]				),
	.m_axis_tlast				(axis_tlast[0]				),
	//
	.rcv_start_en_r				(rcv_start_en_r				),
	.o_local_rtc				(local_rtc[0]				),
	.o_ptp_rtc 					(ptp_rtc[0] 				),

	.req						(pdelay_ack					)
);

//延时请求模块
ptp_pdelay_req_mod #(
	.DEBUG_EN					(DEBUG_EN					),
	.PORT_ID					(PORT_ID					)
) u_ptp_pdelay_req_mod (		
	.i_clk						(i_clk						),
	.i_rstn						(i_rstn						),

	.receive_start_en			(rcv_start_en_r				),
	.pdelay_send_en				(pdelay_send_en				),
	.domainNumber				(delay_domainNumber			),

	.ptp_src_mac				(ptp_src_mac				),
	.i_local_rtc				(local_rtc[0]				),
	.i_ptp_rtc					(ptp_rtc[0]					),

	.send_tvaild				(pdelay_req_tx_tvalid		),
	.send_time					(pdelay_req_tx_time			),

	.s_axis_tkeep				(axis_tkeep[0]				),
	.s_axis_tdata				(axis_tdata[0]				),
	.s_axis_tvalid				(axis_tvalid[0]				),
	.s_axis_tlast				(axis_tlast[0]				),

	.m_axis_tkeep				(axis_tkeep[1]				),
	.m_axis_tdata				(axis_tdata[1]				),
	.m_axis_tvalid				(axis_tvalid[1]				),
	.m_axis_tlast				(axis_tlast[1]				),

	.o_local_rtc				(local_rtc[1]				),
	.o_ptp_rtc 					(ptp_rtc[1]					),

	.start						(start						),
	.Dividend					(Dividend					),
	.Divisor					(Divisor					),

	.req						(pdelay_req					),

	.delay_done_o				(),
	.delay_o					(delay_o					)
);

//邻居频率比计算
ptp_nrfrequency_ratio_calculation #(
	.DEBUG_EN					(DEBUG_EN					)
) u_ptp_nrfrequency_ratio_calculation (		
	.i_clk						(i_clk						),
	.i_rstn						(i_rstn						),

	.calc_en					(calc_en					),
	.start						(start						),
	.Dividend					(Dividend					),
	.Divisor					(Divisor					),

	.frequency_done				(nr_frequency_done			),
	.frequency_ratio			(nr_frequency_ratio			)
);

//频率比计算模块
generate
	for(genvar i=0;i<DOMAINNUM;i++) begin 
		//
		 ptp_announce_req  u_ptp_announce_req (		
			.i_clk						(i_clk						),
			// .i_rstn						(i_rstn						),
			.i_rstn						(1'b0						),
	
			.domainNumber				(sync_domainNumber[i]		),
			.port_state					(port_state[i]				),

			.req						(ann_req[i]					)	
		);
		//同步报文请求
		ptp_sync_req_mod #(
			.DEBUG_EN					(DEBUG_EN					)
		) u_ptp_sync_req_mod(
			.i_clk						(i_clk						),
			.i_rstn						(i_rstn						),

			.port_state					(port_state[i]				),
			.sync_send_en				(sync_send_en				),

			.domainNumber				(sync_domainNumber[i]		),
			.master_en					(master_en[i]				),
			.sync_Intervald				(sync_Intervald[i]			),

			.send_tvalid				(sync_tx_tvalid[i]			),
			.send_time					(sync_tx_time[i]			),

			.req						(sync_req[i]				)
		);

		//同步报文响应
		ptp_sync_ack_mod #(
			.DEBUG_EN					(DEBUG_EN					)
		) u_ptp_sync_ack_mod (
			.i_clk						(i_clk						),
			.i_rstn						(i_rstn						),

			.port_state					(port_state[i]				),
			.receive_start_en			(receive_start_en			),
			.master_en					(master_en[i]				),
			.domainNumber				(sync_domainNumber[i]		),
			.local_rtc					(i_local_rtc				),
			.ptp_rtc					(i_ptp_rtc					),
			.delay_time					(delay_o					),

			.offset_tvalid				(offset_tvalid[i]			),
			.offset_dat					(offset_dat[i]				),


			.s_axis_tkeep				(s_axis_tkeep				),
			.s_axis_tdata				(s_axis_tdata				),
			.s_axis_tvalid				(s_axis_tvalid				),
			.s_axis_tlast				(s_axis_tlast				),

			.sync_tvalid				(sync_tvalid[i]				),
			.sync_sec					(sync_sec[i]				),
			.sync_ns					(sync_ns[i]					)
		);
	end
endgenerate

assign calc_en = ~master_en[0] ;

generate
	for(genvar i=0;i<DOMAINNUM;i++) begin 
		assign sync_req_tvalid[i]		= sync_req[i].tvalid ;
		assign sync_req_tdata[i]		= sync_req[i].tdata	;
		assign sync_req_tlast[i]		= sync_req[i].tlast	;
		assign sync_req[i].tready		= sync_req_tready[i] ;
	end
endgenerate


endmodule