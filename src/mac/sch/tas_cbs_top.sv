`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/11/20 15:35:15
// Design Name: 
// Module Name: tas_cbs_top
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
module tas_cbs_top (
	input									i_sys_clk,
	input									i_rstn,	
		
	input									lb_wren,
	input			[11:0]					lb_wadddr,
	input			[31:0]					lb_wdata,
	input									lb_rden,
	input			[11:0]					lb_raddr,
	output			[31:0]					lb_rdata,
	output									lb_rvld,
	//
	input									eth_mod,
	output			[7:0]					switch,
	//data in
	mac_8user_intf.sink						sch_rx_axis,
	mac_user_intf.source					sch_tx_axis,
	input									gptp_lock,
	input			[79:0]					gptp_rtc
);

mac_user_intf #(.DW(64))					sch2width() ;

wire	[7:0][31:0]							idleslope;    
wire	[7:0][31:0]							hicredit;   
wire	[7:0][31:0]							locredit;
wire	[7:0]								sendslope_info_raddr;
wire	[31:0]								sendslope_info_rdata;
wire	[7:0][31:0]							sendslope_default;
wire	[7:0]								cbs_enable;   
wire	[31:0]								gap_num  ;   
wire	[7 :0]								switch_cbs   ;   
wire										cfg_done ; 	
wire										gate_worken ;
wire	[31:0]								frame_time  ; 	
						
wire	[8:0]								o_gate_num	;	
wire	[31:0]								o_guard_band_time;		//门控保护�?
wire	[31:0]								o_gate_cycle_time;		//循环时间
wire	[31:0]								o_gate_time	;			//
wire	[31:0]								Q7_time_out_cnt	;
wire 	[8:0]								swt_raddr;
wire 	[31:0]								swt_rdata;
wire	[31:0]								gate_zero_data;

wire	[79:0]								base_rtc;

tx_dispatch_top u_tx_dispatch_top(
    .i_sys_clk						(i_sys_clk						),
    .i_rstn							(i_rstn							), 
	
    .idleslope              		(idleslope            			),   
    .hicredit               		(hicredit             			),   
    .locredit               		(locredit             			),
    .cbs_enable             		(cbs_enable           			), 
	
	.sendslope_info_raddr			(sendslope_info_raddr			),
	.sendslope_info_rdata			(sendslope_info_rdata			),
	.sendslope_default				(sendslope_default				),
									
    .gap_num                		(frame_time						),
    .switch                 		(switch							),
    .switch_cbs						(switch_cbs						),
    .cfg_done               		(cfg_done						),
	
	.sch_rx_axis					(sch_rx_axis					),  
	.sch_tx_axis					(sch_tx_axis					)  
);
gate_list_cfg  gate_list_cfg(	
	.i_sys_clk						(i_sys_clk						),
	.i_rstn							(i_rstn							),

	.gate_worken					(gate_worken					),
	.gptp_lock						(gptp_lock						),
	.gptp_rtc						(gptp_rtc						),
	.base_rtc						(base_rtc						),
																
	.i_cfg_done						(cfg_done						),//配置完成信号
	.i_guard_band_time				(o_guard_band_time				),//门控的保护时间缓冲带
	.i_gate_cycle_time				(o_gate_cycle_time				),//门控的循环时�?
	.i_gate_time					(o_gate_time					),//门控持续时间
	.i_game_num						(o_gate_num						),//门控数量
	.swt_raddr						(swt_raddr						),
	.swt_rdata						(swt_rdata						),
	.gate_zero_data					(gate_zero_data					),
																	
	.o_switch						(switch							), //门控�?�?	
	.o_switch_cbs					(switch_cbs						)
);	

cbs_register cbs_register(	
	//pcie register		
	.i_sys_clk						(i_sys_clk						),
	.i_rstn							(i_rstn							),	
									
	.i_pcie_w_en  					(lb_wren  						),
	.i_pcie_w_addr                 	(lb_wadddr						),
	.i_pcie_w_data                 	(lb_wdata              			),
	.i_pcie_r_en                   	(lb_rden						),
	.i_pcie_r_addr                 	(lb_raddr              			),
	.o_pcie_r_data					(lb_rdata						),
	.o_pcie_r_valid					(lb_rvld						),
	
	.swt_raddr						(swt_raddr						),
	.swt_rdata						(swt_rdata						),
	.gate_zero_data					(gate_zero_data					),
	.i_axis_tkeep					({sch_rx_axis.tkeep[7],sch_rx_axis.tkeep[6],sch_rx_axis.tkeep[5],sch_rx_axis.tkeep[4] ,
										sch_rx_axis.tkeep[3],sch_rx_axis.tkeep[2],sch_rx_axis.tkeep[1],sch_rx_axis.tkeep[0]}),
	.i_axis_tvalid					(sch_rx_axis.tvalid				),
	.i_axis_tlast					(sch_rx_axis.tlast				),
	.o_axis_tready					(sch_rx_axis.tready				),
	.Q7_time_out_cnt				(/* Q7_time_out_cnt */0			),
	
									
	.i_eth_mod						(eth_mod						),
	.o_cbs_en						(cbs_enable						),//CBS使能
	.o_gate_num						(o_gate_num						),//门控数量
	.o_gate_time					(o_gate_time					),//时隙 保留
	.o_guard_band_time				(o_guard_band_time				),//门控保护�?
	.o_gate_cycle_time				(o_gate_cycle_time				),//循环时间
	.o_frame_time					(frame_time						),//帧间隔时�?
	.o_gate_worken					(gate_worken					),
	.o_cfg_done						(cfg_done						),//时间单位

	.o_base_rtc						(base_rtc						),

	.sendslope_info_raddr			(sendslope_info_raddr			),
	.sendslope_info_rdata			(sendslope_info_rdata			),
	.sendslope_default				(sendslope_default				),

	.o_idleslope					(idleslope						),//空闲�?
	.o_hicredit						(hicredit						),//信用累计�?大�??
	.o_locredit						(locredit						) //信用累计�?小�??
);	

endmodule
