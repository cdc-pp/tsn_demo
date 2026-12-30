`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_pdelay_ack_mod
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
module ptp_pdelay_ack_mod (		
	input						i_clk			,
	input						i_rstn			,
	//
	input						device_work_en	,
	input						receive_start_en,
	input	[47:0]				ptp_src_mac		,
	input	[95:0]				i_local_rtc		,
	input	[95:0]				i_ptp_rtc 		,
	input	[7:0]				domainNumber	,
	//
	input						send_tvalid		,
	input	[95:0]				send_time		,
	//
	input	[7:0]				s_axis_tkeep	,
	input	[63:0]				s_axis_tdata	,
	input						s_axis_tvalid	,
	input						s_axis_tlast	,
	//
	output	logic[7:0]			m_axis_tkeep	,
	output	logic[63:0]			m_axis_tdata	,
	output	logic				m_axis_tvalid	,
	output	logic				m_axis_tlast	,
	//
	output 	logic				rcv_start_en_r	,
	output	logic[95:0]			o_local_rtc		,
	output	logic[95:0]			o_ptp_rtc 		,
	//
	req_if.source				req
);

typedef enum bit[3:0] { RX_IDLE , DAT_ANALYSIS , PRESP_REQ , PRESP_REQ_WAIT , PRESP_FU_REQ , RX_CLCR } ST_STATE ;
ST_STATE						st_sta					;
logic		[3:0]				rx_cnt					;
logic		[3:0]				req_cnt					;
//数据解析信息
logic		[47:0]				src_mac					;
logic		[95:0]				pdelay_arrive_time		;
logic		[95:0]				pdelay_presp_send_time	;
logic		[15:0]				requsetportID			;
logic		[79:0]				requesting_PortIdentity	;
logic		[95:0]				local_rtc_lock			;
logic		[95:0]				local_rtc_lock_n		;
logic		[7:0]				domainNumber_r			;
logic							device_work_en_r		;
logic							receive_start_en_r		;
logic							receive_start_en_1r		;
logic							receive_start_en_2r		;

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		m_axis_tvalid		<=	1'b0 ;
		m_axis_tkeep		<=	8'b0 ;
		m_axis_tlast		<=	1'b0 ;
		o_local_rtc			<=	'0 ;
		o_ptp_rtc 			<=	'0 ;
		rcv_start_en_r		<=	'0 ;
		receive_start_en_r	<=	'0 ;
		receive_start_en_1r	<=	'0 ;
		receive_start_en_2r	<=	'0 ;
		device_work_en_r	<=	'0 ;
		domainNumber_r		<=	'0 ;
		local_rtc_lock		<=	'0 ;
		local_rtc_lock_n	<=	'0 ;
	end
	else begin 
		rcv_start_en_r		<=	receive_start_en;
		m_axis_tkeep		<=	s_axis_tkeep	;
		m_axis_tdata		<=	s_axis_tdata	;
		m_axis_tvalid		<=	s_axis_tvalid	;
		m_axis_tlast		<=	s_axis_tlast	;
		receive_start_en_r	<=	receive_start_en ;
		receive_start_en_1r	<=	receive_start_en_r ;
		receive_start_en_2r	<=	receive_start_en_1r ;
		o_local_rtc			<=	i_local_rtc		;
		o_ptp_rtc 			<=	i_ptp_rtc		;
		device_work_en_r	<=	device_work_en	;
		domainNumber_r		<=	domainNumber	;
		local_rtc_lock		<=	((receive_start_en_2r==0) & receive_start_en_1r) ? i_local_rtc : local_rtc_lock ;
		local_rtc_lock_n	<=	((receive_start_en_1r==0) & receive_start_en_2r) ? local_rtc_lock : local_rtc_lock_n ;
	end
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		req.tvalid				<=	'0 ;
		req.tdata				<=	'0 ;
		req.tlast				<=	'0 ;
		st_sta					<=	RX_IDLE ;
		req_cnt					<=	'0 ;
		rx_cnt					<=	'0 ;
		pdelay_arrive_time		<= '0;
		requesting_PortIdentity	<= '0;
		requsetportID			<= '0;
		pdelay_presp_send_time	<= '0;
	end
	else begin
		case(st_sta)
			RX_IDLE 		: begin
				rx_cnt		<=	'0 ;
				if(s_axis_tvalid) begin 
					pdelay_arrive_time	<=	local_rtc_lock_n ;
					if((s_axis_tdata[63:16] != ptp_src_mac) && (s_axis_tdata[63:16] != PTP_MUTL1_MAC) )
						st_sta			<=	RX_CLCR ;
					else begin 
						src_mac[47:32]	<=	s_axis_tdata[15:0] ;
						st_sta			<=	device_work_en_r ?  DAT_ANALYSIS : RX_CLCR;
					end
				end
			end
			DAT_ANALYSIS 	: begin
				if(s_axis_tvalid) begin 
					rx_cnt	<=	rx_cnt + 1 ;
					if(s_axis_tlast) begin 
						rx_cnt		<=	4'h0 ;
						st_sta		<=	(rx_cnt >3) ? PRESP_REQ : RX_IDLE ; //至少需要接收到ID number才算有效
					end
					case(rx_cnt)
						4'h0 : begin 
							src_mac[31:0]	<=	s_axis_tdata[63:32] ;
							if((s_axis_tdata[31:16] != PTP_ETH_type)||(s_axis_tdata[11:8] != pdelay_req_mgType))
								st_sta		<=	RX_CLCR ;
						end
						4'h1 : ;
						4'h2 : ;
						4'h3 : requesting_PortIdentity[79:32]	<=	s_axis_tdata[47:0] ;
						4'h4 : begin 
							requsetportID						<=	s_axis_tdata[31:16] ;
							requesting_PortIdentity[31:0]		<=	s_axis_tdata[63:32] ;
						end
						default : ;
					endcase
				end
			end
			PRESP_REQ 		: begin
				req.tvalid		<=	1'b1 ;
				if(req.tready)
					req_cnt		<= req_cnt + 1 ;
				case({req.tready,req_cnt})
					{1'b0,4'h0} : req.tdata		<=	{12'h0,pdelay_resp_mgType} 		;
					{1'b1,4'h0} : req.tdata		<=	domainNumber_r					;
					{1'b1,4'h1} : req.tdata		<=	requsetportID					;
					{1'b1,4'h2} : req.tdata		<=	pdelay_arrive_time[95:80]		;
					{1'b1,4'h3} : req.tdata		<=	pdelay_arrive_time[79:64]		;
					{1'b1,4'h4} : req.tdata		<=	pdelay_arrive_time[63:48]		;
					{1'b1,4'h5} : req.tdata		<=	pdelay_arrive_time[47:32]		;
					{1'b1,4'h6} : req.tdata		<=	pdelay_arrive_time[31:16]		;
					{1'b1,4'h7} : req.tdata		<=	requesting_PortIdentity[79:64]	;
					{1'b1,4'h8} : req.tdata		<=	requesting_PortIdentity[63:48]	;
					{1'b1,4'h9} : req.tdata		<=	requesting_PortIdentity[47:32]	;
					{1'b1,4'hA} : req.tdata		<=	requesting_PortIdentity[31:16]	;
					{1'b1,4'hB} : begin 
						req.tlast		<=	1'b1 ;
						req.tdata		<=	requesting_PortIdentity[15:0]	; 
					end
					{1'b1,4'hC} : begin
						req_cnt			<=	'0 ;
						req.tlast		<=	'0 ;
						req.tvalid		<=	'0 ;
						st_sta			<=	PRESP_REQ_WAIT ;
					end
					default : ;
				endcase
			end
			PRESP_REQ_WAIT	: begin
				if(send_tvalid) begin 
					st_sta					<=	PRESP_FU_REQ ;
					pdelay_presp_send_time	<=	send_time ;
				end
			end
			PRESP_FU_REQ 	: begin
				req.tvalid		<=	1'b1 ;
				if(req.tready)
					req_cnt		<= req_cnt + 1 ;
				case({req.tready,req_cnt})
					{1'b0,4'h0} : req.tdata		<=	{12'h0,pdelay_resp_follow_mgType}	;
					{1'b1,4'h0} : req.tdata		<=	domainNumber_r					;
					{1'b1,4'h1} : req.tdata		<=	requsetportID					;
					{1'b1,4'h2} : req.tdata		<=	pdelay_presp_send_time[95:80]	;
					{1'b1,4'h3} : req.tdata		<=	pdelay_presp_send_time[79:64]	;
					{1'b1,4'h4} : req.tdata		<=	pdelay_presp_send_time[63:48]	;
					{1'b1,4'h5} : req.tdata		<=	pdelay_presp_send_time[47:32]	;
					{1'b1,4'h6} : req.tdata		<=	pdelay_presp_send_time[31:16]	;
					{1'b1,4'h7} : req.tdata		<=	requesting_PortIdentity[79:64]	;
					{1'b1,4'h8} : req.tdata		<=	requesting_PortIdentity[63:48]	;
					{1'b1,4'h9} : req.tdata		<=	requesting_PortIdentity[47:32]	;
					{1'b1,4'hA} : req.tdata		<=	requesting_PortIdentity[31:16]	;
					{1'b1,4'hB} : begin 
						req.tlast		<=	1'b1 ;
						req.tdata		<=	requesting_PortIdentity[15:0]	; 
					end
					{1'b1,4'hC} : begin
						req_cnt			<=	'0 ;
						req.tlast		<=	'0 ;
						req.tvalid		<=	'0 ;
						st_sta		<=	RX_IDLE ;
					end
					default : ;
				endcase
			end
			RX_CLCR			: st_sta <= s_axis_tvalid & s_axis_tlast ? RX_IDLE : RX_CLCR ;
			default : ;
		endcase
	end
end

endmodule