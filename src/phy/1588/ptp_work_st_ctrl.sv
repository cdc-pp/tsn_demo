`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/11/17 14:18:23
// Design Name: 
// Module Name: ptp_work_st_ctrl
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
module ptp_work_st_ctrl(
	input					i_clk				,
	input					i_rstn				,

	input					device_work_mod		,
	input	[1:0]			device_work_en		,

	input	[1:0]			eth_link			,
	input	[1:0]			master_en			,
	input	[1:0][15:0]		sync_period			,
	input	[1:0][7:0]		sync_Intervald		,
	input	[1:0][15:0]		pdelay_period		,

	output	logic[1:0]		sync_send_en		,
	output	logic[1:0]		pdelay_send_en		,

	input	[1:0]			ch_sync_en			,
	input	[1:0][47:0]		ch_sync_sc			,
	input	[1:0][47:0]		ch_sync_ns			,
	input	[1:0]			ch_offset_tvalid	,
	input	[1:0][31:0]		ch_offset_dat		,
	input	[1:0]			ch_frequency_done	,
	input	[1:0][55:0]		ch_frequency_ratio	,
	
	output	reg[1:0]		sel_sta				,
	output	PORT_STATE		ch0_portstate		,
	output	PORT_STATE		ch1_portstate		,
	
	output	reg[1:0]		sync_en				,
	output	reg[1:0][47:0]	sync_sc				,
	output	reg[1:0][47:0]	sync_ns 			,
	output 	reg[1:0]		offset_tvalid		,
	output	reg[1:0][31:0]	offset_dat			,
	output	reg[1:0]		frequency_done		,
	output 	reg[1:0][55:0]	frequency_ratio		,

	output	reg[1:0]		o_ptp_lock
);

typedef enum bit[3:0] { SEL_IDLE , SEL_CH0 , SEL_CH1 , SEL_REDUN } SEL_STATE ;
SEL_STATE					ch0_sel_sta			;
SEL_STATE					ch1_sel_sta			;
wire 	[1:0]				time_out			;
reg 	[1:0][15:0]			time_out_cnt		;

logic	[1:0]				sel_cnt				;
logic	[1:0][19:0]			ms_cnt				;
logic	[1:0][15:0]			sync_period_cnt		;

logic	[31:0]				sec_cnt				;
logic	[1:0][15:0]			pdelay_req_cnt		;

logic	[1:0][39:0]			sync_Intervald_cnt	;
logic	[1:0][39:0]			sync_Intervald_cnt_num	;
PORT_STATE	[1:0]			portstate			;

//sync 报文周期请求
always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) 
		sec_cnt	<=	'0 ;
	else 
		sec_cnt	<=	(sec_cnt >= (ONE_SEC_CNT-1)) ? '0 : sec_cnt + 1 ;
end
generate
	for(genvar i=0;i<2;i++) begin 
always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0)
		sync_Intervald_cnt_num[i]	<=	40'h0 ;
	else 
		sync_Intervald_cnt_num[i]	<=	sync_Intervald_to_period(sync_Intervald[i]) ;
end
always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0)
		sync_Intervald_cnt[i]	<=	40'h0 ;
	else if(sync_Intervald_cnt[i] >= (sync_Intervald_cnt_num[i]-1))
		sync_Intervald_cnt[i]	<=	40'h0 ;
	else 
		sync_Intervald_cnt[i]	<=	sync_Intervald_cnt[i] + 1 ;
end
always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		sync_send_en[i]		<=	1'b0 ;
		ms_cnt[i]			<=	16'h0 ;
		sync_period_cnt[i]	<=	16'h0 ;
	end 
	else if(master_en[i] == 0 || device_work_en[i] == 0) begin 
		sync_send_en[i]		<=	1'b0 ;
		ms_cnt[i]			<=	16'h0 ;
		sync_period_cnt[i]	<=	16'h0 ;
	end
	else if(sync_period[i]==0) begin 
		sync_send_en[i]	<= (sync_Intervald_cnt[i] >= (sync_Intervald_cnt_num[i]-1)) ;
	end
	else if(ms_cnt[i] >= (ONE_MS_CNT-1)) begin 
		ms_cnt[i]			<=	16'h0 ;
		sync_period_cnt[i]	<=	sync_period_cnt[i] + 1 ;
		if(sync_period_cnt[i] >= (sync_period[i]-1)) begin 
			sync_send_en[i]		<=	1'b1 ;
			sync_period_cnt[i]	<=	16'h0 ;
		end
	end
	else begin 
		ms_cnt[i]			<=	ms_cnt[i]	+ 1 ;
		sync_send_en[i]		<=	1'b0 ;
	end
end

//周期请求计数
always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		pdelay_req_cnt[i]	<=	'0 ;
		pdelay_send_en[i]	<=	'0 ;
	end
	else if(master_en[i]  || device_work_en[i] == 0) begin 
		pdelay_req_cnt[i]	<=	'0 ;
		pdelay_send_en[i]	<=	'0 ;
	end
	else if(sec_cnt >= (ONE_SEC_CNT-1)) begin 
		pdelay_req_cnt[i]	<= pdelay_req_cnt[i] + 1 ;
		if(pdelay_req_cnt[i] >= (pdelay_period[i]-1)) begin 
			pdelay_send_en[i]	<=	1'b1 ;
			pdelay_req_cnt[i]	<=	'0 ;
		end
	end
	else
		pdelay_send_en[i]	<= 1'b0 ;
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0)
		portstate[i] <= DISABLED ;
	else if(device_work_en[i] == 0)
		portstate[i] <= DISABLED ;
	else begin 
		case(portstate[i])
			DISABLED	: begin 
				if(eth_link[i] == 0) 
					portstate[i] <= DISABLED ;
				else if(master_en[i]) 
					portstate[i] <= MASTER ;
				else if((master_en[i] == 0) && (ch_sync_en[i]))  
					portstate[i] <= device_work_mod ? SLAVE : PASSIVE ;
			end 
			MASTER		: begin 
				if(eth_link[i] == 0) 
					portstate[i] <= DISABLED ;
				else if(master_en[i] == 0) 
					portstate[i] <= DISABLED ;
			end
			PASSIVE	: begin 
				if(eth_link[i] == 0) 
					portstate[i] <= DISABLED ;
				else if(master_en[i])
					portstate[i] <= DISABLED ;
				else if(sel_cnt == i)
					portstate[i] <= SLAVE ;
				else if(time_out[i])
					portstate[i] <= DISABLED ;
			end
			SLAVE		: begin 
				if(eth_link[i] == 0) 
					portstate[i] <= DISABLED ;
				else if(master_en[i])
					portstate[i] <= DISABLED ;
				else if(time_out[i])
					portstate[i] <= DISABLED ;
			end
			default : portstate[i] <= DISABLED ;
		endcase
	end
end
always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0)
		time_out_cnt[i] <= 16'h0 ;
	else if(ch_sync_en[i])
		time_out_cnt[i] <= 16'h0 ;
	else if((portstate[i] == PASSIVE)||(portstate[i] == SLAVE)) 
		time_out_cnt[i] <= (sync_send_en[i]) ? time_out_cnt[i] + 1'b1 :  time_out_cnt[i];
	else 
		time_out_cnt[i] <= 16'h0 ;
end
	end
endgenerate

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		sel_sta		<= SEL_IDLE ;
		sel_cnt		<= '1 ;
		sync_en		<= '0 ;
		sync_sc		<= 47'h0 ;
		sync_ns		<= 47'h0 ;
		o_ptp_lock		<=	'0 ;
		offset_tvalid	<=	'0 ;
		offset_dat		<=	'0 ;
		frequency_done	<=	'0 ;
		frequency_ratio	<=	56'h10_0000_0000_0000 ;
	end 
	else begin 
		sync_en 	<= '0 ;
		sync_sc 	<= 96'h0 ;
		sync_ns 	<= 64'h0 ;
		case(sel_sta)
			SEL_IDLE: begin
				o_ptp_lock		<= 1'b0 ;
				frequency_done	<= 1'b0 ;
				offset_tvalid	<= 1'b0 ;
				sel_cnt			<=	'1 ;
				if(device_work_mod) //独立模式
					sel_sta			<=	SEL_REDUN ;
				else if(master_en == 2'b11) begin 
					sel_sta			<=	SEL_IDLE ;
					sync_en			<=	'0 ;
					sync_sc			<=	47'h0 ;
					sync_ns			<=	47'h0 ;
					o_ptp_lock		<=	2'b11 ;
					offset_tvalid	<=	'0 ;
					offset_dat		<=	'0 ;
					frequency_done	<=	'0 ;
					frequency_ratio	<=	56'h10_0000_0000_0000 ;
				end
				else if((portstate[0] == DISABLED)&(master_en==0)&(eth_link[0])&(ch_sync_en[0])) begin
					sel_cnt			<= 0 ;
					sel_sta			<= SEL_CH0 ;
					o_ptp_lock		<= 2'b11 ;
					sync_en			<= {ch_sync_en[0] 			, ch_sync_en[0] };
					sync_sc			<= {ch_sync_sc[0] 			, ch_sync_sc[0] };
					sync_ns 		<= {ch_sync_ns[0] 			, ch_sync_ns[0] };
					offset_dat		<= {ch_offset_dat[0]		, ch_offset_dat[0] };
					offset_tvalid	<= {ch_offset_tvalid[0] 	, ch_offset_tvalid[0] };
					frequency_done	<= {ch_frequency_done[0]	, ch_frequency_done[0] };
					frequency_ratio	<= {ch_frequency_ratio[0] 	, ch_frequency_ratio[0] };
				end
				else if((portstate[1] == DISABLED)&(master_en==0)&(eth_link[1])&(ch_sync_en[1])) begin
					sel_cnt			<= 1 ;
					sel_sta			<= SEL_CH1 ;
					o_ptp_lock		<= 2'b11 ;
					sync_en			<= {ch_sync_en[1]			, ch_sync_en[1] };
					sync_sc			<= {ch_sync_sc[1]			, ch_sync_sc[1] };
					sync_ns 		<= {ch_sync_ns[1]			, ch_sync_ns[1] };
					offset_dat		<= {ch_offset_dat[1]		, ch_offset_dat[1] };
					offset_tvalid	<= {ch_offset_tvalid[1]		, ch_offset_tvalid[1] };
					frequency_done	<= {ch_frequency_done[1] 	, ch_frequency_done[1] };
					frequency_ratio	<= {ch_frequency_ratio[1]	, ch_frequency_ratio[1] };
				end
				else if(portstate[0] == PASSIVE) begin 
					sel_sta 		<= SEL_CH0 ;
					o_ptp_lock		<= 1'b1 ;
				end
				else if(portstate[1] == PASSIVE) begin
					sel_sta 		<= SEL_CH1 ;
					o_ptp_lock		<= 1'b1 ;
				end
			end 
			SEL_CH0	: begin 
				sync_en			<= {ch_sync_en[0] 			, ch_sync_en[0] };
				sync_sc			<= {ch_sync_sc[0] 			, ch_sync_sc[0] };
				sync_ns 		<= {ch_sync_ns[0] 			, ch_sync_ns[0] };
				offset_dat		<= {ch_offset_dat[0]		, ch_offset_dat[0] };
				offset_tvalid	<= {ch_offset_tvalid[0] 	, ch_offset_tvalid[0] };
				frequency_done	<= {ch_frequency_done[0]	, ch_frequency_done[0] };
				frequency_ratio	<= {ch_frequency_ratio[0] 	, ch_frequency_ratio[0] };
				sel_sta 		<= ((portstate[0] != PASSIVE)&&(portstate[0] != SLAVE)) ? SEL_IDLE : SEL_CH0 ;
			end
			SEL_CH1	: begin 
				sync_en			<= {ch_sync_en[1]			, ch_sync_en[1] };
				sync_sc			<= {ch_sync_sc[1]			, ch_sync_sc[1] };
				sync_ns 		<= {ch_sync_ns[1]			, ch_sync_ns[1] };
				offset_dat		<= {ch_offset_dat[1]		, ch_offset_dat[1] };
				offset_tvalid	<= {ch_offset_tvalid[1]		, ch_offset_tvalid[1] };
				frequency_done	<= {ch_frequency_done[1] 	, ch_frequency_done[1] };
				frequency_ratio	<= {ch_frequency_ratio[1]	, ch_frequency_ratio[1] };
				sel_sta <= ((portstate[1] != PASSIVE)&&(portstate[1] != SLAVE)) ? SEL_IDLE : SEL_CH1 ;
			end
			SEL_REDUN : begin
				for(int i=0;i<2;i++) begin 
					sync_en[i]				<=	'0 ;
					sync_sc[i]				<=	47'h0 ;
					sync_ns[i]				<=	47'h0 ;
					offset_tvalid[i]		<=	'0 ;
					offset_dat[i]			<=	'0 ;
					frequency_done[i]		<=	'0 ;
					frequency_ratio[i]		<=	56'h10_0000_0000_0000 ;
					if(device_work_en[i] == 0)
						o_ptp_lock[i]		<=	'0 ;
					else if(portstate[i] == MASTER)
						o_ptp_lock[i]		<=	'1 ;
					else if(portstate[i] == SLAVE) begin 
						o_ptp_lock[i]		<=	'1 ;
						sync_en[i]			<=	ch_sync_en[i] 			;
						sync_sc[i]			<=	ch_sync_sc[i] 			;
						sync_ns[i]			<=	ch_sync_ns[i] 			;
						offset_tvalid[i]	<=	ch_offset_dat[i]		;
						offset_dat[i]		<=	ch_offset_tvalid[i]		;
						frequency_done[i]	<=	ch_frequency_done[i]	;
						frequency_ratio[i]	<=	ch_frequency_ratio[i] 	;
					end
				end
				sel_sta			<=	device_work_mod ? SEL_REDUN : SEL_IDLE ;
			end
			default : sel_sta <= SEL_IDLE ;
		endcase
	end
end

assign time_out[0] 		= (time_out_cnt[0] >= NSYNC_NUM) ;
assign time_out[1] 		= (time_out_cnt[1] >= NSYNC_NUM) ;
assign ch0_portstate	= portstate[0] ;
assign ch1_portstate	= portstate[1] ;

`ifndef SIM_MOD
generate
	if(0) begin 
ila_0 u_ila_0 (
	.clk(i_clk), // input wire clk
	.probe0({
		i_rstn,
		time_out0	,	
		time_out1	,	
		device_work_en	,
		eth_link		,
		master_en		,
		sync_period		,
		pdelay_send_en	,
		o_ptp_lock		,
		ch_sync_en,
		ch_sync_en,
		sel_sta		,
		portstate[0],
		portstate[1],
		sync_Intervald_cnt,
		sync_Intervald_cnt_num,
		sync_Intervald,
		sync_send_en,
		pdelay_period
	}) // input wire [255:0] probe0
);
	end
endgenerate
`endif

endmodule
