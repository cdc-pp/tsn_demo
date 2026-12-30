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
module ptp_wrapper_top#(
	parameter					PORTNUM		= 2				, //�?口�?�置
	parameter					DOMAINNUM	= 1				, //单通道多域设置
    parameter					DEBUG_EN	= 1
)(
	input						i_clk						,
	input						i_rstn 						,
	input	[PORTNUM-1:0]		eth_link					,
	//
	input						lb_wren						,
	input	[15:0]				lb_waddr					,
	input 	[31:0]				lb_wdata					,

	input 						lb_rden						,
	input	[15:0]				lb_raddr					,
	output	[31:0]				lb_rdata					,
	output						lb_rvalid					,
	//
	input	[PORTNUM-1:0]		send_start_en				,
	input	[PORTNUM-1:0]		receive_start_en			,
	//	
	input	[PORTNUM*8-1:0]		s_axis_tkeep				,
	input	[PORTNUM*64-1:0]	s_axis_tdata				,
	input	[PORTNUM-1:0]		s_axis_tvalid				,
	input	[PORTNUM-1:0]		s_axis_tlast				,
	//
	output	[PORTNUM*8-1:0]		m_axis_tkeep				,
	output	[PORTNUM*64-1:0]	m_axis_tdata				,
	output	[PORTNUM-1:0]		m_axis_tlast				,
	output	[PORTNUM-1:0]		m_axis_tuser				,
	output	[PORTNUM-1:0]		m_axis_tvalid				,
	input	[PORTNUM-1:0]		m_axis_tready				,
	//
	output	[1:0][79:0]			o_ptp_rtc_aot				,
	output	[1:0][79:0]			o_ptp_rtc					,
	output	[1:0]				o_ptp_lock					,
	output 	[1:0]				o_pluse_sec
);

logic			 				device_work_mod				;
logic		[1:0]				device_work_en				;
logic		[1:0][47:0]			ptp_src_mac					;
logic		[1:0][15:0]			pdelay_period				;

logic		[1:0]				domain0_master_en			;
logic		[1:0][7:0]			domain0_domain_ID			;
logic		[1:0][15:0]			domain0_sync_period			;
logic		[1:0][7:0]			domain0_sync_Intervald		;

logic		[1:0][7:0]			delay_domainNumber			;

logic		[1:0]				init_en						;
logic		[1:0][31:0]			init_ns						;
logic		[1:0][47:0]			init_sec					;

logic		[1:0][95:0]			local_rtc					;
logic 		[1:0][95:0]			ptp_rtc						;
logic 		[1:0][95:0]			ptp_rtc_aot					;

logic	[1:0]					ch_sync_en					;
logic	[1:0][47:0]				ch_sync_ns					;
logic	[1:0][47:0]				ch_sync_sec					;

logic	[PORTNUM-1:0][DOMAINNUM-1:0]	ch_frequency_done	;
logic	[PORTNUM-1:0][DOMAINNUM-1:0][55:0]	ch_frequency_ratio	;
logic	[PORTNUM-1:0][DOMAINNUM-1:0]	ch_offset_tvalid		;		
logic	[PORTNUM-1:0][DOMAINNUM-1:0][31:0]	ch_offset_dat		;	

logic	[PORTNUM-1:0][DOMAINNUM-1:0][3:0]	port_state	;

logic	[1:0]					sync_en						;
logic	[1:0][47:0]				sync_ns						;
logic	[1:0][47:0]				sync_sec					;
	


logic	[1:0]					frequency_done				;
logic	[1:0][55:0]				frequency_ratio				;

logic	[PORTNUM-1:0]			nrfrequency_done			;
logic	[PORTNUM-1:0][55:0]		nrfrequency_ratio			;

logic	[PORTNUM-1:0]			offset_tvalid				;		
logic	[PORTNUM-1:0][31:0]		offset_dat					;	


logic	[1:0]					sync_send_en				;
logic	[1:0]					pdelay_send_en				;

logic	[1:0]					port_rstn					;
logic	[3:0]					port_rstn_cnt[1:0]			;

always @(posedge i_clk , negedge i_rstn) begin
	if(i_rstn == 0)
		port_rstn_cnt[0]	<=	'0 ;
	else if(eth_link[0] == 0)
		port_rstn_cnt[0]	<=	'0 ;
	else 
		port_rstn_cnt[0]	<=	{port_rstn_cnt[0][2:0],1'b1} ;
end

always @(posedge i_clk , negedge i_rstn) begin
	if(i_rstn == 0)
		port_rstn_cnt[1]	<=	'0 ;
	else if(eth_link[1] == 0)
		port_rstn_cnt[1]	<=	'0 ;
	else 
		port_rstn_cnt[1]	<=	{port_rstn_cnt[1][2:0],1'b1} ;
end

// assign port_rstn[0] = port_rstn_cnt[0][3] ;
// assign port_rstn[1] = port_rstn_cnt[1][3] ;
always@(posedge i_clk) begin
	port_rstn[0] <= port_rstn_cnt[0][3] ;
	port_rstn[1] <= port_rstn_cnt[1][3] ;
end


//rtc 管理模块

generate
	for(genvar i=0;i<2;i++) begin 
	ptp_rtc_mod u_ptp_rtc_mod(
		.i_clk					(i_clk						),
		.i_rstn					(i_rstn						),

		.master_en				(domain0_master_en[i]		),

		.i_init_en				(init_en[i]					),
		.i_init_ns				(init_ns[i]					),
		.i_inti_sec				(init_sec[i]				),

		.sync_en				(sync_en[i]					),
		.sync_ns				(sync_ns[i]					),
		.sync_sec				(sync_sec[i]				),

		.frequency_ratio		(frequency_ratio[i]			),

		.local_rtc				(local_rtc[i]				),
		.ptp_rtc				(ptp_rtc[i]					),
		.ptp_rtc_aot			(ptp_rtc_aot[i]				),

		.sec_pulse				(o_pluse_sec[i]				)
	);
	
	//时钟频率计算
	ptp_frequency_ratio_calculation#(
		.DEBUG_ENA					(0							),
		.DOMNUM						(DOMAINNUM					)
	) u_ptp_frequency_ratio_calculation (		
		.i_clk						(i_clk						),
		.i_rstn						(i_rstn						),

		.offset_tvalid				(offset_tvalid[i]			), //上级时钟频率�?�?
		.offset_dat					(offset_dat[i]				), //上级时钟频率�?�?

		.nrfrequency_done			(nrfrequency_done[i]		), //邻居时钟频率比信�?
		.nrfrequency_ratio 			(nrfrequency_ratio[i]		), //邻居时钟频率比信�?

		.frequency_done				(							), //主从时钟频率比信�?
		.frequency_ratio   			(frequency_ratio[i]			)  //主从时钟频率比信�?
	);

	end
endgenerate

//ptp 瀵勫瓨鍣ㄧ?＄悊

ptp_reg_ctrl_mod u_ptp_reg_ctrl_mod (
	.i_clk						(i_clk						),
	.i_rstn 					(i_rstn 					),

	.lb_wren					(lb_wren					),
	.lb_waddr					(lb_waddr					),
	.lb_wdata					(lb_wdata					),

	.lb_rden					(lb_rden					),
	.lb_raddr					(lb_raddr					),
	.lb_rdata					(lb_rdata					),
	.lb_rvalid					(lb_rvalid					),

	.chnA_mac					(ptp_src_mac[0]				),
	.chnB_mac					(ptp_src_mac[1]				),

	.device_work_mod			(device_work_mod			),
	.o_device_work_en			(device_work_en				),
	.o_pdelay_period			(pdelay_period				),
	.o_delay_domainNumber		(delay_domainNumber			),

	.o_domain0_master_en		(domain0_master_en			),
	.o_domain0_domain_ID		(domain0_domain_ID			),
	.o_domain0_sync_period		(domain0_sync_period		),
	.o_domain0_sync_Intervald	(domain0_sync_Intervald		),

	.init_en					(init_en					),
	.init_ns					(init_ns					),
	.init_sec					(init_sec					),
	.ptp_rtc					(o_ptp_rtc					),
	.ptp_lock					(o_ptp_lock					)
);

//工作模式
ptp_work_st_ctrl u_ptp_work_st_ctrl (
	.i_clk						(i_clk						),
	.i_rstn						(i_rstn						),

	.device_work_mod			(device_work_mod			),
	.device_work_en				(device_work_en				),
	.eth_link					(eth_link					),
	.master_en					(domain0_master_en			),
	.sync_period				(domain0_sync_period		),
	.pdelay_period				(pdelay_period				),

	.sync_Intervald				(domain0_sync_Intervald		),
	.sync_send_en				(sync_send_en				),
	.pdelay_send_en				(pdelay_send_en				),

	.ch_sync_en					(ch_sync_en					),
	.ch_sync_sc					(ch_sync_sec				),
	.ch_sync_ns					(ch_sync_ns					),
	.ch_offset_tvalid			({ch_offset_tvalid[1][0]	,ch_offset_tvalid[0][0]			}	),
	.ch_offset_dat				({ch_offset_dat[1][0]	 	,ch_offset_dat[0][0]			}	),
	.ch_frequency_done			({ch_frequency_done[1][0] 	,ch_frequency_done[0][0]		}	),
	.ch_frequency_ratio			({ch_frequency_ratio[1][0] 	,ch_frequency_ratio[0][0]		}	),

	.ch0_portstate				(port_state[0][0]			),
	.ch1_portstate				(port_state[1][0]			),

	.sync_en					(sync_en					),
	.sync_sc					(sync_sec					),
	.sync_ns 					(sync_ns 					),
	.offset_tvalid				(offset_tvalid				),
	.offset_dat					(offset_dat					),
	.frequency_done				(nrfrequency_done			),
	.frequency_ratio			(nrfrequency_ratio			),

	.o_ptp_lock					(o_ptp_lock					)
);

generate 
	for(genvar i=0;i<PORTNUM;i++) begin 
	ptp_port_ctrl_mod#(
		.PORT_ID				(i							),
		.DOMAINNUM				(DOMAINNUM					),
		.DEBUG_EN				(0							)
	) u_ptp_port_ctrl_mod (
		.i_clk					(i_clk						),
		.i_rstn 				(port_rstn[i] 				),
		//配置
		.device_work_en			(device_work_en[i]			),
		.master_en				(domain0_master_en[i]		),
		.ptp_src_mac			(ptp_src_mac[i]				),
		.delay_domainNumber		(delay_domainNumber[i]		),
		.sync_domainNumber		(domain0_domain_ID[i]		),
		.sync_Intervald			(domain0_sync_Intervald[i]	),
		.port_state				(port_state[i][0]			),
		//
		.sync_send_en			(sync_send_en[i]			),
		.pdelay_send_en			(pdelay_send_en[i]			),
		//�?地时间戳
		.i_local_rtc			(local_rtc[i]				),
		.i_ptp_rtc				(ptp_rtc[i]					),
		//
		.offset_tvalid			(ch_offset_tvalid[i]		),
		.offset_dat				(ch_offset_dat[i]			),
		//
		.send_start_en			(send_start_en[i]			),
		.receive_start_en		(receive_start_en[i]		),
		//数据输入接口
		.s_axis_tkeep			(s_axis_tkeep[i*8+:8]		),
		.s_axis_tdata			(s_axis_tdata[i*64+:64]		),
		.s_axis_tvalid			(s_axis_tvalid[i]			),
		.s_axis_tlast			(s_axis_tlast[i]			),
		//数据输出接口
		.m_axis_tkeep			(m_axis_tkeep[i*8+:8]		),
		.m_axis_tdata			(m_axis_tdata[i*64+:64]		),
		.m_axis_tvalid			(m_axis_tvalid[i]			),
		.m_axis_tuser			(m_axis_tuser[i]			),
		.m_axis_tlast			(m_axis_tlast[i]			),
		.m_axis_tready			(m_axis_tready[i]			),
		//同�?�信�?
		.sync_tvalid			(ch_sync_en[i]				),
		.sync_sec				(ch_sync_sec[i]				),
		.sync_ns				(ch_sync_ns[i]				),
		.nr_frequency_done		(ch_frequency_done[i]		),
		.nr_frequency_ratio		(ch_frequency_ratio[i]		)
	);

	end
endgenerate

assign o_ptp_rtc[0] = ptp_rtc[0][95:16] ;
assign o_ptp_rtc[1] = ptp_rtc[1][95:16] ;
assign o_ptp_rtc_aot[0] = ptp_rtc_aot[0][95:16] ;
assign o_ptp_rtc_aot[1] = ptp_rtc_aot[1][95:16] ;

endmodule