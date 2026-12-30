`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_sync_ack_mod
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
module ptp_sync_ack_mod#(
	parameter					DEBUG_EN=	1
)(
	input						i_clk			,
	input						i_rstn			,

	input	[3:0]				port_state		,
	input						receive_start_en,
	input						master_en		,
	input	[7:0]				domainNumber	,
	input	[95:0]				local_rtc		,
	input	[95:0]				ptp_rtc			,
	input	[47:0]				delay_time		,

	input	[7:0]				s_axis_tkeep	,
	input	[63:0]				s_axis_tdata	,
	input						s_axis_tvalid	,
	input						s_axis_tlast	,
	//频率差信息
	output	logic				offset_tvalid	,
	output	logic[31:0]			offset_dat		,
	//同步信息
	output	logic				sync_tvalid		,
	output	logic[47:0]			sync_sec		,
	output	logic[47:0]			sync_ns	
);

typedef enum bit[3:0] { RX_IDLE , RX_SYNC , RX_SYNC_DATA , RX_FOLLOWUP , RX_FU_WAIT , RX_DONE , RX_CLCR } RX_STATE ;
RX_STATE						rx_sta			;
logic		[3:0]				rx_cnt			;
//同步所需参数
logic							sync_calc_en	;
logic		[95:0]				arrive_time		;
logic		[95:0]				send_time		;
logic		[63:0]				correctionField	;		
logic		[15:0]				sequenceID		;
logic		[47:0]				deal_time		;
logic		[47:0]				delay_time_r	;
logic		[7:0]				domainNumber_r	;
logic		[95:0]				ptp_rtc_lock	;
logic		[95:0]				ptp_rtc_lock_n	;
logic		[3:0]				port_state_r	;
//follow up state use
logic							sync_flag		;
logic							follow_flag		;

logic		[2:0]				receive_start_en_r ;

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		delay_time_r			<=	'0 ;
		domainNumber_r			<=	'0 ;
		ptp_rtc_lock			<=	'0 ;
		ptp_rtc_lock_n			<=	'0 ;
		port_state_r			<=	4'h3 ;
		receive_start_en_r		<=	4'b0;
	end
	else begin 
		port_state_r			<=	port_state ;
		delay_time_r			<=	delay_time ;
		domainNumber_r			<=	domainNumber ;
		receive_start_en_r[0]	<=	receive_start_en ;
		receive_start_en_r[1]	<=	receive_start_en_r[0] ;
		receive_start_en_r[2]	<=	receive_start_en_r[1] ;
		ptp_rtc_lock			<=	((receive_start_en_r[2] == 0) & (receive_start_en_r[1])) ? local_rtc : ptp_rtc_lock ;
		ptp_rtc_lock_n			<=	((receive_start_en_r[2]) & (receive_start_en_r[1] == 0)) ? ptp_rtc_lock : ptp_rtc_lock_n ;
	end
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		rx_sta			<=	RX_IDLE ;
		rx_cnt			<=	'0 ;
		sequenceID		<=	'0 ;
		sync_calc_en	<=	'0 ;
		deal_time		<=	'0 ;
		sync_flag		<=	'0 ;
		follow_flag		<=	'0 ;
		offset_tvalid	<=	'0 ;
		offset_dat		<=	'0 ;
		arrive_time		<=	'0 ;
		correctionField	<=	'0 ;
		send_time		<=	'0 ;
	end
	else begin 
		sync_calc_en<=	'0 ;
		offset_tvalid<=	'0 ;
		case(rx_sta)
			RX_IDLE : begin
				if(s_axis_tvalid) begin 
					rx_cnt		<=	'0 ;
					rx_sta		<=	master_en ? RX_CLCR : RX_SYNC ;
					arrive_time	<=	ptp_rtc_lock_n ;
				end
			end
			RX_SYNC : begin 
				if(s_axis_tvalid & (s_axis_tdata[31:16] == PTP_ETH_type) & (s_axis_tdata[11:8] == sync_mgType)) 
					rx_sta	<=	RX_SYNC_DATA ;
				else if(s_axis_tvalid)
					rx_sta	<=	s_axis_tlast ? RX_IDLE : RX_CLCR ;
			end
			RX_SYNC_DATA : begin 
				if(s_axis_tvalid) begin 
					rx_cnt	<=	rx_cnt + 1 ;
					if(s_axis_tlast) begin 
						rx_cnt		<=	4'h0 ;
						rx_sta		<=	(rx_cnt >3) ? RX_FOLLOWUP : RX_IDLE ; //至少需要接收到ID number才算有效
					end
					case(rx_cnt)
						4'h0 : begin 
							if((s_axis_tdata[47:40] != domainNumber_r)&(s_axis_tdata[47:40] != 0)) //域匹配
								rx_sta	<=	s_axis_tlast ? RX_IDLE : RX_CLCR ;
						end
						4'h1 : ;
						4'h2 : ;
						4'h3 : begin 
							sequenceID				<=	s_axis_tdata[31:16] ;
						end
						default : ;
					endcase
				end
			end
			RX_FOLLOWUP : begin 
				if(s_axis_tvalid) begin 
					rx_cnt	<=	rx_cnt	+ 1 ;
					if(s_axis_tlast) begin 
						rx_cnt		<=	4'h0 ;
						rx_sta		<=	(rx_cnt > 6 ) ? RX_DONE : RX_IDLE ; //至少需要接收到ID number才算有效
					end
					case(rx_cnt)
						4'h0 : ;
						4'h1 : begin 
							if((s_axis_tdata[31:16] == PTP_ETH_type) & (s_axis_tdata[11:8] == sync_mgType)) //后续检测sync是否为同一个域发出
								sync_flag	<=	1'b1 ;
							else if((s_axis_tdata[31:16] == PTP_ETH_type) & (s_axis_tdata[11:8] == follow_up_mgType)) //后续检测ID号是否与sync ID一致
								follow_flag	<=	1'b1 ;
							else begin 
								rx_cnt		<=	'0 ;
								rx_sta		<=	RX_FU_WAIT ;
							end

						end
						4'h2 :	begin
							if(s_axis_tdata[47:40] != domainNumber_r) begin //非当前域消息跳转到等待状态
								rx_cnt		<=	'0 ;
								rx_sta		<=	RX_FU_WAIT ; 
							end
							else if(sync_flag) begin //检测两包连续的sync到来，丢弃第一包sync报文，转而检测第二包sync报文
								rx_sta		<=	RX_SYNC_DATA ;
								rx_cnt		<=	4'h1 ;
								sync_flag	<=	1'b0 ;
							end 
							correctionField[63:48]	<=	s_axis_tdata[15:0] ;
						end
						4'h3 :	begin 
								correctionField[47:0]	<=	s_axis_tdata[63:16] ;
						end
						4'h4 : ;
						4'h5 :	begin 
							if(s_axis_tdata[31:16] != sequenceID) begin //检测follow与sync非同一组，跳出等待下一包
								rx_cnt					<=	'0 ;
								rx_sta					<=	s_axis_tlast ? RX_FOLLOWUP : RX_FU_WAIT ;
							end
						end
						4'h6 :	send_time[95:32]		<=	s_axis_tdata ;
						4'h7 :	send_time[31:0]			<=	{s_axis_tdata[63:48],16'h0} ;
						4'h8 : begin 
							offset_tvalid	<=	1'b1 ;
							offset_dat		<=	s_axis_tdata[31:0] ;
						end
						default : ;
					endcase
				end
			end
			RX_FU_WAIT :   begin 
				rx_cnt	<=	0 ;
				rx_sta	<=	(s_axis_tvalid & s_axis_tlast) ? RX_FOLLOWUP : RX_FU_WAIT ; //等待当前帧结束跳回RX_FOLLOWUP状态，继续等待follow帧
			end
			RX_DONE	: begin
				rx_sta			<=	RX_IDLE ;
				sync_calc_en	<=	1'b1 ;
				if(local_rtc[47:0] < arrive_time[47:0]) begin 
					deal_time	<=	local_rtc[47:0] + ONE_SEC - arrive_time[47:0] + 32'h19999A ;
				end
				else 
					deal_time	<=	local_rtc[47:0] -	arrive_time[47:0] + 32'h19999A ;
			end
			RX_CLCR :  rx_sta	<=	(s_axis_tvalid & s_axis_tlast) ? RX_IDLE : RX_CLCR ;
			default : ;
		endcase
	end
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		sync_tvalid		<=	'0 ;
		sync_ns			<=	'0 ;
		sync_sec		<=	'0 ;
	end 
	else if(sync_calc_en & (port_state_r != 4'h6)) begin 
		sync_tvalid		<=	1'b1 ;
		if((send_time[47:0] + deal_time + delay_time_r + correctionField[47:0]) >= ONE_SEC) begin 
			sync_sec	<=	send_time[95:48] + 1'b1 ;
			sync_ns		<=	send_time[47:0] + deal_time + delay_time_r + correctionField[47:0] - ONE_SEC ;
		end
		else begin 
			sync_sec	<=	send_time[95:48] ;
			sync_ns		<=	send_time[47:0] + deal_time + delay_time_r + correctionField[47:0] ;
		end
	end
	else
		sync_tvalid		<=	1'b0 ;
end

`ifndef SIM_ENA
generate
	if(DEBUG_EN) begin 
sync_ack_ila u_sync_ack_ila (
	.clk(i_clk), // input wire clk


	.probe0(receive_start_en_r[2]), // input wire [0:0]  probe0  
	.probe1(master_en		), // input wire [0:0]  probe1 
	.probe2(domainNumber	), // input wire [7:0]  probe2 
	.probe3(local_rtc		), // input wire [95:0]  probe3 
	.probe4(ptp_rtc			), // input wire [95:0]  probe4 
	.probe5(delay_time		), // input wire [47:0]  probe5 
	.probe6(s_axis_tkeep), // input wire [7:0]  probe6 
	.probe7(s_axis_tdata), // input wire [63:0]  probe7 
	.probe8(sync_tvalid	), // input wire [0:0]  probe8 
	.probe9(sync_sec	), // input wire [47:0]  probe9 
	.probe10(sync_ns				), // input wire [47:0]  probe10 
	.probe11(0	), // input wire [1:0]  probe11 
	.probe12(0	), // input wire [47:0]  probe12 
	.probe13(0	), // input wire [47:0]  probe13 
	.probe14(rx_sta	), // input wire [3:0]  probe14 
	.probe15(rx_cnt	), // input wire [3:0]  probe15 
	.probe16(sync_calc_en	), // input wire [0:0]  probe16 
	.probe17(arrive_time		), // input wire [95:0]  probe17 
	.probe18(send_time		), // input wire [95:0]  probe18 
	.probe19(correctionField	), // input wire [63:0]  probe19 
	.probe20(sequenceID		), // input wire [15:0]  probe20 
	.probe21(deal_time		), // input wire [47:0]  probe21 
	.probe22(delay_time_r	), // input wire [47:0]  probe22 
	.probe23(domainNumber_r	), // input wire [7:0]  probe23 
	.probe24(ptp_rtc_lock	), // input wire [95:0]  probe24 
	.probe25(sync_flag	), // input wire [0:0]  probe25 
	.probe26(follow_flag	) // input wire [0:0]  probe26
);


	end
endgenerate

`endif

endmodule