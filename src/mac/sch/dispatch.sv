`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/03/01 11:19:21
// Design Name: 
// Module Name: dispatch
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

import eth_pkg::*;
module dispatch(
    input								i_sys_clk				,
    input								i_rstn					,

	output	logic[7:0]					sendslope_info_raddr	,
	input	[31:0]						sendslope_info_rdata	,
	input	[7:0][31:0]					sendslope_default 		,

	mac_8user_intf.sink					sch_rx_axis				,
	mac_user_intf.source				sch_tx_axis				,	
	
	output	reg[7:0]					tx_en 					,
	output	logic[31:0]					sendslope				,
	input	[7:0]						cbs_permit				,
    input	[31:0]						wait_num             	,   
    input	[7:0]           			switch                 	,
    input								cfg_done               	
);


//========================================================================\
// =========== Define Paramter and Internal signals =========== 
//========================================================================/

typedef enum bit[3:0] { ST_IDLE , ST_DATA } ST_STATE ;
pctrl_info				frm_info;
ST_STATE				sta		;
logic	[3:0]			sel_cnt	;

assign frm_info				= 	sch_rx_axis.tuser[sel_cnt];
assign sch_tx_axis.tdata	=	sch_rx_axis.tdata[sel_cnt] ;
assign sch_tx_axis.tvalid	=	sch_rx_axis.tvalid[sel_cnt] & sch_rx_axis.tready[sel_cnt] ;
assign sch_tx_axis.tlast	=	sch_rx_axis.tlast[sel_cnt] ;
assign sch_tx_axis.tkeep	=	sch_rx_axis.tkeep[sel_cnt] ;
assign sch_tx_axis.tuser	=	frm_info.port_inf; 
assign sendslope_info_raddr	=	frm_info.addr;

always @(posedge i_sys_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		tx_en		<=	'0 ;
		sta			<=	ST_IDLE ;
		sel_cnt		<=	'0 ;
		sendslope	<=	'0 ;
		sch_rx_axis.tready	<=	'0 ;
	end 
	else begin 
		case(sta)
			ST_IDLE : begin
				tx_en		<=	'0 ;
				if(sch_tx_axis.tready == 0) begin 
					sta		<=	ST_IDLE ;
				end 
				else begin 
					for(int i=0;i<8;i++) begin 
						if(switch[i] & cbs_permit[i] & sch_rx_axis.tvalid[i]) begin 
							sta						<=	ST_DATA ;
							sel_cnt					<=	i	;
							sch_rx_axis.tready		<=	'0 ;
							sch_rx_axis.tready[i]	<=	1 ;
							tx_en					<=	'0 ;
							tx_en[i]				<=	1 ;
							sendslope				<=	sch_rx_axis.tlast[i] ? sendslope_info_rdata : sendslope_default[i] ;
						end
					end
				end
			end 
			ST_DATA : begin 
				sta					<=	sch_rx_axis.tlast[sel_cnt] ? ST_IDLE : ST_DATA ;	
				sendslope			<=	sch_rx_axis.tlast[sel_cnt] ? sendslope_info_rdata : sendslope_default[sel_cnt] ;
				tx_en				<=	sch_rx_axis.tlast[sel_cnt] ? '0 : tx_en ;
				sch_rx_axis.tready	<=	sch_rx_axis.tlast[sel_cnt] ? '0 : sch_rx_axis.tready ;
			end
		endcase
	end
end


endmodule
