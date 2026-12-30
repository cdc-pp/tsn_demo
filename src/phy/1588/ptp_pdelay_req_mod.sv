`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_pdelay_req_mod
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
module ptp_pdelay_req_mod #(
	parameter					DEBUG_EN=	1	,
	parameter					PORT_ID	=	0
)(		
	input						i_clk			,
	input						i_rstn			,
	//
	input	[47:0]				ptp_src_mac		,
	input	[95:0]				i_local_rtc		,
	input	[95:0]				i_ptp_rtc		,
	input	[7:0]				domainNumber	,
	//
	input						receive_start_en,
	input						pdelay_send_en	,
	//
	input						send_tvaild		,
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
	output	logic[95:0]			o_local_rtc		,
	output	logic[95:0]			o_ptp_rtc 		,
	//频率比计算
	output	logic				start			,
	output	logic[95:0]			Dividend		,
	output	logic[95:0]			Divisor			,
	//
	req_if.source				req				,
	//
	output						delay_done_o	,
	output	[47:0]				delay_o	
);

typedef enum bit[3:0] {ST_IDLE , REQ_PDELAY , REQ_PDELAY_WAIT , RX_PDPRESP_WAIT , RX_PDPRESP , RX_PDFU_WAIT , RX_PDFU , RX_CLCR } ST_STATE ;
ST_STATE						st_sta				;
logic		[3:0]				rx_cnt				;
logic		[1:0]				req_cnt				;
logic		[15:0]				sequenceID			;
logic							delay_calc_req		;

logic		[95:0]				pdelay_send_time	;
logic		[95:0]				pdelay_arrive_time	;
logic		[95:0]				pdpresp_send_time	;
logic		[95:0]				pdpresp_arrive_time ;

logic		[79:0]				PortIdentity 		;
logic		[7:0]				domainNumber_r		;	
logic							pdelay_send_en_r	;

logic							delay_en			;
logic		[47:0]				time_t3t2			;
logic		[47:0]				time_t4t1			;

logic		[95:0]				local_rtc_lock		;
logic		[95:0]				local_rtc_lock_n	;

logic							receive_start_en_r	;
logic							receive_start_en_1r	;
logic							receive_start_en_2r	;

logic							s_axis_tvalid_r		;
logic							s_axis_tlast_r		;
logic							s_axis_tsof			;

assign s_axis_tsof = s_axis_tvalid & ((s_axis_tvalid_r == 0) || (s_axis_tlast_r)) ;

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		m_axis_tkeep		<=	8'b0 ;
		m_axis_tdata		<=	64'b0 ;
		m_axis_tvalid		<=	1'b0 ;
		m_axis_tlast		<=	1'b0 ;
		o_local_rtc			<=	'0;
		o_ptp_rtc			<=	'0;
		pdelay_send_en_r	<=	'0;
		domainNumber_r		<=	'0;
		receive_start_en_r	<=	'0 ;
		receive_start_en_1r	<=	'0 ;
		receive_start_en_2r	<=	'0 ;
		s_axis_tvalid_r		<=	1'b0 ;
		s_axis_tlast_r		<=	1'b0 ;
		local_rtc_lock		<=	'0 ;
		local_rtc_lock_n	<=	'0 ;
	end
	else begin 
		m_axis_tkeep		<=	s_axis_tkeep	;
		m_axis_tdata		<=	s_axis_tdata	;
		m_axis_tvalid		<=	s_axis_tvalid	;
		m_axis_tlast		<=	s_axis_tlast	;
		o_local_rtc			<=	i_local_rtc		;
		o_ptp_rtc 			<=	i_ptp_rtc		;
		receive_start_en_r	<=	receive_start_en ;
		receive_start_en_1r	<=	receive_start_en_r ;
		receive_start_en_2r	<=	receive_start_en_1r ;
		pdelay_send_en_r	<=	pdelay_send_en	;
		domainNumber_r		<=	domainNumber	;
		s_axis_tvalid_r		<=	s_axis_tvalid	;
		s_axis_tlast_r		<=	s_axis_tlast	;
		local_rtc_lock		<=	((receive_start_en_2r==0) & receive_start_en_1r) ? i_local_rtc : local_rtc_lock ;
		local_rtc_lock_n	<=	((receive_start_en_2r) & (receive_start_en_1r == 0)) ? local_rtc_lock : local_rtc_lock_n ;
	end
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		st_sta			<=	ST_IDLE ;
		sequenceID		<=	'0 ;
		req.tvalid		<=	'0 ;
		req.tlast		<=	'0 ;
		req.tdata		<=	'0 ;
		req_cnt			<=	'0 ;
		delay_calc_req	<=	'0 ;
	end 
	else if( pdelay_send_en_r ) begin //时间到达最高优先级开启发送请求 
		st_sta			<=	REQ_PDELAY ;
		rx_cnt			<=	'0 ;
		sequenceID		<=	sequenceID	+ 1'b1 ;
		req.tdata		<=	{12'h0,pdelay_req_mgType} ;
		delay_calc_req	<=	'0 ;
	end
	else begin 
		delay_calc_req	<=	'0 ;
		case(st_sta)
			ST_IDLE : ;
			REQ_PDELAY : begin 
				req.tvalid	<=	1'b1 ;
				req_cnt		<=	req.tready ? req_cnt + 1 : req_cnt ;
				case({req.tready,req_cnt})
					{1'b1,2'h0} : begin 
						req.tdata	<=	domainNumber_r ;
					end
					{1'b1,2'h1} : begin 
						req.tdata	<=	sequenceID ;
						req.tlast	<=	1'b1 ;
					end
					{1'b1,2'h2} : begin
						st_sta		<=	REQ_PDELAY_WAIT ;
						req.tvalid	<=	'0 ;
						req.tlast	<=	'0 ;
						req_cnt		<=	'0 ;
					end
				endcase
			end
			REQ_PDELAY_WAIT : begin
				if(send_tvaild) begin 
					st_sta			<=	RX_PDPRESP_WAIT ;
					pdelay_send_time<=	send_time	;
				end
			end
			RX_PDPRESP_WAIT : begin
				if(s_axis_tsof & (s_axis_tdata[63:16] == PTP_MUTL1_MAC)) begin 
					rx_cnt				<=	4'b1 ;
					st_sta				<=	RX_PDPRESP ;
					pdpresp_arrive_time	<=	local_rtc_lock_n ;
				end
			end
			RX_PDPRESP : begin 
				if(s_axis_tvalid) begin 
					rx_cnt	<=	rx_cnt + 1'b1 ;
					if(s_axis_tlast) begin 
						rx_cnt		<=	4'h0 ;
						st_sta		<=	(rx_cnt >= 7) ? RX_PDFU_WAIT : RX_PDPRESP_WAIT ; //至少需要接收到ID number才算有效
					end
					case(rx_cnt)
						4'h1 : begin 
							if(s_axis_tdata[31:0]=={PTP_ETH_type,majorSdoId,pdelay_resp_mgType,minorVersionPTP,versionPTP})
								st_sta	<=	RX_PDPRESP ;
							else if(s_axis_tdata[31:0]=={PTP_ETH_type,majorSdoId_CMLDS,pdelay_resp_mgType,minorVersionPTP,versionPTP})
								st_sta	<=	RX_PDPRESP ;
							else 
								st_sta	<=	RX_PDPRESP_WAIT ;
						end
						4'h2 : ;
						4'h3 : ;
						4'h4 : ;
						4'h5 : begin 
							if(s_axis_tdata[31:16] != sequenceID) //匹配ID号是否一致
								st_sta	<=	s_axis_tlast ? ST_IDLE : RX_CLCR ;
						end
						4'h6 : pdelay_arrive_time[95:32]	<=	s_axis_tdata ;
						4'h7 : begin 
							pdelay_arrive_time[31:0]		<=	{s_axis_tdata[63:48],16'h0} ;
							if(s_axis_tdata[47:0] != PortIdentity[79:32])
								st_sta	<=	s_axis_tlast ? ST_IDLE : RX_CLCR ;
						end
						4'h8 : begin 
							if(s_axis_tdata[63:32] != PortIdentity[31:0])
								st_sta	<=	s_axis_tlast ? ST_IDLE : RX_CLCR ;
						end
						default : ;
					endcase
				end
			end
			RX_PDFU_WAIT	:	begin 
				if(s_axis_tsof & (s_axis_tdata[63:16] == PTP_MUTL1_MAC)) begin 
					rx_cnt	<=	4'b1 ;
					st_sta	<=	RX_PDFU ;
				end
			end
			RX_PDFU : begin 
				if(s_axis_tvalid) begin 
					rx_cnt	<=	rx_cnt + 1'b1 ;
					if(s_axis_tlast) begin 
						rx_cnt		<=	4'h0 ;
						st_sta		<=	ST_IDLE ;
						delay_calc_req	<=	(rx_cnt >= 7 );
					end
					case(rx_cnt)
						4'h1 : begin 
							if(s_axis_tdata[31:0]=={PTP_ETH_type,majorSdoId,pdelay_resp_follow_mgType,minorVersionPTP,versionPTP})
								st_sta	<=	RX_PDFU ;
							else if(s_axis_tdata[31:0]=={PTP_ETH_type,majorSdoId_CMLDS,pdelay_resp_follow_mgType,minorVersionPTP,versionPTP})
								st_sta	<=	RX_PDFU ;
							else 
								st_sta	<=	RX_PDFU_WAIT ;
						end
						4'h2 : ;
						4'h3 : ;
						4'h4 : ;
						4'h5 : begin 
							if(s_axis_tdata[31:16] != sequenceID) //匹配ID号是否一致
								st_sta	<=	s_axis_tlast ? ST_IDLE : RX_CLCR ;
						end
						4'h6 : pdpresp_send_time[95:32]	<=	s_axis_tdata ;
						4'h7 : begin 
							pdpresp_send_time[31:0]		<=	{s_axis_tdata[63:48],16'h0} ;
							if(s_axis_tdata[47:0] != PortIdentity[79:32])
								st_sta	<=	s_axis_tlast ? ST_IDLE : RX_CLCR ;
						end
						4'h8 : begin 
							if(s_axis_tdata[63:32] != PortIdentity[31:0])
								st_sta	<=	s_axis_tlast ? ST_IDLE : RX_CLCR ;
						end
						default : ;
					endcase
				end
			end
			RX_CLCR			:	st_sta	<=	s_axis_tvalid & s_axis_tlast ? ST_IDLE : RX_CLCR ;
			default			: ;
		endcase
	end
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		start	<=	1'b0 ;
		Divisor	<=	96'h0 ;
		Dividend<=	96'h0 ;
	end
	else if(delay_calc_req) begin
		start		<=	1'b1 ;
		Dividend	<=	pdpresp_arrive_time ;
		Divisor		<=	pdpresp_send_time ;
	end
	else
		start	<=	1'b0 ;
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		delay_en		<=	1'b0 ;
		time_t3t2		<=	'0 ;
		time_t4t1		<=	'0 ;
	end
	else if(delay_calc_req) begin 
		delay_en		<=	1'b1 ;
		if(pdelay_arrive_time[47:0] > pdpresp_send_time[47:0])
			time_t3t2	<=	pdpresp_send_time + ONE_SEC - pdelay_arrive_time[47:0] ;
		else 
			time_t3t2	<=	pdpresp_send_time[47:0] - pdelay_arrive_time[47:0] ;
		if(pdelay_send_time[47:0] > pdpresp_arrive_time[47:0] )
			time_t4t1	<=	pdpresp_arrive_time[47:0] + ONE_SEC - pdelay_send_time[47:0] ;
		else 
			time_t4t1	<=	pdpresp_arrive_time[47:0] - pdelay_send_time[47:0] ;
	end
	else begin 
		delay_en		<=	1'b0 ;
	end
end

assign PortIdentity[79:56]	=	ptp_src_mac[47:24] ;
assign PortIdentity[55:40]	=	16'hFFFE ;
assign PortIdentity[39:16]	=	ptp_src_mac[23:0] ;
assign PortIdentity[15:0]	=	PORT_ID ;

pdelay_calc #(
	.DEBUG_EN			(DEBUG_EN			)
) u_pdelay_calc (
    .i_clk				(i_clk				),
    .i_rstn				(i_rstn				),

	.weighting_factor_p	(32'hF07_D5FD		), //默认0x0F07_D5FD
	.weighting_factor_n	(32'hF8_2A03		), //默认0x00F8_2A03
	.weighting_num		(16'd16				), //16次

	.delay_en			(delay_en			),
	.time_t3t2			(time_t3t2			),
	.time_t4t1			(time_t4t1			),

	.delay_done_o		(delay_done_o		),
	.delay_o			(delay_o			)
);

`ifndef SIM_ENA
generate
	if(0) begin 
delay_ila u_delay_ila (
	.clk		(i_clk				), // input wire clk
	.probe0		(s_axis_tkeep		), // input wire [7:0]  probe0  
	.probe1		(s_axis_tdata		), // input wire [63:0]  probe1 
	.probe2		(s_axis_tvalid		), // input wire [0:0]  probe2 
	.probe3		(s_axis_tlast		), // input wire [0:0]  probe3 
	.probe4		(st_sta				), // input wire [3:0]  probe4 
	.probe5		(rx_cnt				), // input wire [3:0]  probe5 
	.probe6		(pdelay_send_time	), // input wire [79:0]  probe6 
	.probe7		(pdelay_arrive_time	), // input wire [79:0]  probe7 
	.probe8		(pdpresp_send_time	), // input wire [79:0]  probe8 
	.probe9		(pdpresp_arrive_time), // input wire [79:0]  probe9 
	.probe10	(delay_en			), // input wire [0:0]  probe10 
	.probe11	(time_t3t2			), // input wire [47:0]  probe11 
	.probe12	(time_t4t1			), // input wire [47:0]  probe12
	.probe13	(receive_start_en	), // input wire [0:0]  probe13 
	.probe14	(local_rtc_lock		) // input wire [95:0]  probe14
);

	end
endgenerate
`endif


endmodule