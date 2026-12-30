`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_tx_deal_8byte_mod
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
module ptp_tx_deal_8byte_mod#(
	parameter						PORT_ID		= 0				,
	localparam						BYTE_WIDE	= 8			
)(
	input							i_clk						,
	input							i_rstn 						,
	//
	input	[7:0]					sync_Intervald				,
	input	[47:0]					ptp_src_mac					,
	//
	req_if.sink						req							,
	//
	output	logic[BYTE_WIDE-1:0]	m_axis_tkeep				,
	output	logic[BYTE_WIDE*8-1:0]	m_axis_tdata				,
	output	logic					m_axis_tuser				,
	output	logic					m_axis_tvalid				,
	output	logic					m_axis_tlast				,
	input							m_axis_tready
);
typedef enum bit[3:0] { 
	REQ_IDLE				, 
	SYNC_REQ				, 
	PDELAY_REQ				, 
	PDELAY_RESP_REQ			, 
	FOLLOW_UP_REQ			, 
	PDELAY_RESP_FOLLOW_REQ	, 
	ANNOUNCE_REQ 			, 
	REQ_DONE				, 
	REQ_ERROR
} REQ_STATE ;
typedef enum bit[3:0] { 
	TX_IDLE					, 
	PTP_HEAD				, 
	TIME_STAMP				, 
	REQ_PORID 				, 
	ANN_HEADER 				, 
	PTP_TLV 				, 
	PATH_TLV				,
	RESERVED0 				, 
	RESERVED1 				, 
	TX_DONE 
} ST_STATE ;
REQ_STATE						req_sta						;
ST_STATE						tx_sta						;
// [0] : REQ_PORID  [1] : PTP_TVL [2]  [2] RESERVED0
logic		[3:0]				state_en					; 
logic		[7:0]				tx_cnt						;
logic		[47:0]				des_mac						;
logic		[3:0]				req_cnt						;
logic							tx_req						;
logic		[79:0]				time_stamp					;
logic		[79:0]				requesting_PortIdentity		;
logic		[47:0]				ptp_src_mac_r				;
logic 							req_tvalid_r				;
logic 							req_tlast_r					;
logic 		[15:0]				req_tdata_r					;
logic		[79:0]				PortIdentity				;
logic		[7:0]				sync_Intervald_r			;
logic		[7:0]				domainNumber				;
PTP_HEADER						header						;
TLV_DAT							tlv_dat						;
ANNOUNCE_HEADER					ance_header					;

logic	[BYTE_WIDE-1:0]			net_axis_tkeep				;
logic	[BYTE_WIDE*8-1:0]		net_axis_tdata				;
logic							net_axis_tvalid				;
logic							net_axis_tlast				;
logic							net_axis_tready				;

logic	[BYTE_WIDE-1:0]			wfifo_axis_tkeep			;
logic	[BYTE_WIDE*8-1:0]		wfifo_axis_tdata			;
logic							wfifo_axis_tvalid			;
logic							wfifo_axis_tlast			;
logic							wfifo_axis_tuser			;
logic							wfifo_axis_tready			;

logic							axis_prog_full				;

always @(posedge i_clk) begin
	ptp_src_mac_r	<=	ptp_src_mac		;
	req_tvalid_r	<=	req.tvalid		;
	req_tlast_r		<=	req.tlast		;
	req_tdata_r		<=	req.tdata		;
	sync_Intervald_r<=	sync_Intervald	;
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		tx_req					<=	'0 ;
		req_sta					<=	REQ_IDLE ;
		time_stamp				<=	'0 ;
		des_mac					<=	'0 ;
		state_en				<=	'0 ;
		requesting_PortIdentity	<=	'0 ;
		req_cnt					<=	'0 ;
		tlv_dat					<= tlv_init();
		ance_header				<= ann_init();
	end
	else begin 
		tx_req	<=	1'b0 ;
		case(req_sta)
			REQ_IDLE : begin 
				req_cnt			<=	'0 ;
				if(req_tvalid_r ) begin 
					case(req_tdata_r[3:0])
						sync_mgType					:	begin 
							state_en<=	4'b0000 ;
							req_sta	<=	SYNC_REQ ;
							des_mac	<=	PTP_MUTL0_MAC ;
							header	<=	PTP_header_init(SYNC) ;
						end
						pdelay_req_mgType			:	begin 
							state_en<=	4'b1000 ;
							req_sta	<=	PDELAY_REQ ;
							des_mac	<=	PTP_MUTL1_MAC ;
							header	<=	PTP_header_init(PD_REQ) ;
						end	
						pdelay_resp_mgType			:	begin 
							state_en<=	4'b0001 ;
							req_sta	<=	PDELAY_RESP_REQ ;
							des_mac	<=	PTP_MUTL1_MAC ;
							header	<=	PTP_header_init(PD_RESP) ;
						end	
						follow_up_mgType			:	begin 
							state_en<=	4'b0010 ;
							req_sta	<=	FOLLOW_UP_REQ ;
							des_mac	<=	PTP_MUTL0_MAC ;
							header	<=	PTP_header_init(SYNC_F) ;
						end
						pdelay_resp_follow_mgType	:	begin
							state_en<=	4'b0001 ;
							req_sta	<=	PDELAY_RESP_FOLLOW_REQ ;
							des_mac	<=	PTP_MUTL1_MAC ;
							header	<=	PTP_header_init(PD_RESPF) ;
						end	
						announce_mgType : begin
							state_en<=	4'b0100 ;
							req_sta	<=	ANNOUNCE_REQ ;
							des_mac	<=	PTP_MUTL0_MAC ;
							header	<=	PTP_header_init(ANNOUNCE) ;
						end
						default : begin 
							req_sta	<=	REQ_ERROR ;
						end
					endcase
				end
			end
			SYNC_REQ : begin 
				time_stamp			<=	'0	; //双步模式可不填
				if(req_tvalid_r) begin 
					req_cnt	<=	req_cnt + 1 ;
					case(req_cnt)
						4'h0 : header.p_domainNumber<=	req_tdata_r ;
						4'h1 : header.p_sequenceId	<=	req_tdata_r  ;
						4'h2 : begin 
							req_sta				<=	req_tlast_r ? REQ_DONE : REQ_ERROR ;
							header.p_logMessageInterval	<=	req_tdata_r  ;
						end
						default : ;
					endcase
				end
			end
			PDELAY_REQ : begin 
				time_stamp			<=	'0	; //延时请求可不填
				if(req_tvalid_r) begin 
					req_cnt	<=	req_cnt + 1 ;
					case(req_cnt)
						4'h0 : header.p_domainNumber<=	req_tdata_r ;
						4'h1 : begin 
							req_sta				<=	req_tlast_r ? REQ_DONE : REQ_ERROR ;
							header.p_sequenceId	<=	req_tdata_r  ;
						end
						default : ;
					endcase
					header.p_logMessageInterval	<= 8'h7f ;
				end
			end
			PDELAY_RESP_REQ : begin 
				if(req_tvalid_r) begin 
					req_cnt	<=	req_cnt + 1 ;
					case(req_cnt)
						4'h0 : header.p_domainNumber<=	req_tdata_r ;
						4'h1 : header.p_sequenceId	<=	req_tdata_r ;
						4'h2 : time_stamp[79:64]	<=	req_tdata_r ;
						4'h3 : time_stamp[63:48]	<=	req_tdata_r ;
						4'h4 : time_stamp[47:32]	<=	req_tdata_r ;
						4'h5 : time_stamp[31:16]	<=	req_tdata_r ;
						4'h6 : time_stamp[15:0]		<=	req_tdata_r ;
						4'h7 : requesting_PortIdentity[79:64]	<=	req_tdata_r ;
						4'h8 : requesting_PortIdentity[63:48]	<=	req_tdata_r ;
						4'h9 : requesting_PortIdentity[47:32]	<=	req_tdata_r ;
						4'hA : requesting_PortIdentity[31:16]	<=	req_tdata_r ;
						4'hB : begin
							req_sta		<=	req_tlast_r ? REQ_DONE : REQ_ERROR ;
							requesting_PortIdentity[15:0]	<=	req_tdata_r ;
						end
						default : ;
					endcase
					header.p_logMessageInterval	<= 8'h7f ;
				end
			end
			FOLLOW_UP_REQ : begin 
				if(req_tvalid_r) begin 
					req_cnt	<=	req_cnt + 1 ;
					case(req_cnt)
						4'h0 : header.p_domainNumber<=	req_tdata_r ;
						4'h1 : header.p_sequenceId	<=	req_tdata_r ;
						4'h2 : header.p_logMessageInterval	<= req_tdata_r ;
						4'h3 : time_stamp[79:64]	<=	req_tdata_r ;
						4'h4 : time_stamp[63:48]	<=	req_tdata_r ;
						4'h5 : time_stamp[47:32]	<=	req_tdata_r ;
						4'h6 : time_stamp[31:16]	<=	req_tdata_r ;
						4'h7 : begin 
							req_sta					<=	req_tlast_r ? REQ_DONE : REQ_ERROR ;
							time_stamp[15:0]		<=	req_tdata_r ;
						end
						default : ;
					endcase
				end
				header.p_logMessageInterval 		<= sync_Intervald_r ;
			end
			PDELAY_RESP_FOLLOW_REQ : begin 
				if(req_tvalid_r) begin 
					req_cnt	<=	req_cnt + 1 ;
					case(req_cnt)
						4'h0 : header.p_domainNumber<=	req_tdata_r ;
						4'h1 : header.p_sequenceId	<=	req_tdata_r ;
						4'h2 : time_stamp[79:64]	<=	req_tdata_r ;
						4'h3 : time_stamp[63:48]	<=	req_tdata_r ;
						4'h4 : time_stamp[47:32]	<=	req_tdata_r ;
						4'h5 : time_stamp[31:16]	<=	req_tdata_r ;
						4'h6 : time_stamp[15:0]		<=	req_tdata_r ;
						4'h7 : requesting_PortIdentity[79:64]	<=	req_tdata_r ;
						4'h8 : requesting_PortIdentity[63:48]	<=	req_tdata_r ;
						4'h9 : requesting_PortIdentity[47:32]	<=	req_tdata_r ;
						4'hA : requesting_PortIdentity[31:16]	<=	req_tdata_r ;
						4'hB : begin 
							req_sta		<=	req_tlast_r ? REQ_DONE : REQ_ERROR ;
							requesting_PortIdentity[15:0]	<=	req_tdata_r ;
						end
						default : ;
					endcase
					header.p_logMessageInterval	<= 8'h7f ;
				end
			end
			ANNOUNCE_REQ : begin
				time_stamp			<=	'0	;
				if(req_tvalid_r) begin 
					req_cnt	<=	req_cnt + 1 ;
					case(req_cnt)
						4'h0 : header.p_domainNumber<=	req_tdata_r ;
						4'h1 : begin 
							req_sta				<=	req_tlast_r ? REQ_DONE : REQ_ERROR ;
							header.p_sequenceId	<=	req_tdata_r  ;
						end
						default : ;
					endcase
					header.p_logMessageInterval <= 8'h00 ;
				end
				ance_header.grandmasterIdentity	<= PortIdentity[79:16] ;
			end
			REQ_DONE : begin 
				header.p_sourcePortIdentity <= PortIdentity ;
				req_sta	<=	REQ_IDLE ;
				tx_req	<=	1'b1 ;
			end
			REQ_ERROR : begin 
				req_sta	<=	req_tlast_r ? REQ_IDLE : REQ_ERROR ;
			end
			default : ;
		endcase
	end
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		tx_sta			<=	TX_IDLE ;
		tx_cnt			<=	'0 ;
		net_axis_tkeep	<=	'0 ;
		net_axis_tlast	<=	'0 ;
		net_axis_tdata	<=	'0 ;
		net_axis_tvalid	<=	'0 ;
	end
	else begin 
		case(tx_sta)
			TX_IDLE		: begin
				tx_cnt				<=	8	; 
				if(tx_req) begin 
					tx_sta			<=	PTP_HEAD ;
					net_axis_tkeep	<=	8'hFF ;
					net_axis_tdata	<=	{des_mac , ptp_src_mac_r[47:32]} ;
					net_axis_tvalid	<=	1 ;
				end
			end
			PTP_HEAD	: begin 
				tx_cnt				<=	net_axis_tready ? tx_cnt + 8 : tx_cnt ;
				case({net_axis_tready,tx_cnt})
					{1'b1,8'h08}	: net_axis_tdata	<=	{ptp_src_mac_r[31:0] , PTP_ETH_type , header[271:256]} ; 
					{1'b1,8'd16}	: net_axis_tdata	<=	header[255:192] ;
					{1'b1,8'd24}	: net_axis_tdata	<=	header[191:128] ;
					{1'b1,8'd32}	: net_axis_tdata	<=	header[127:64] ;
					{1'b1,8'd40}	: begin 
						net_axis_tdata	<=	header[63:0] ;
						tx_sta			<=	TIME_STAMP ;
					end
				endcase
			end
			TIME_STAMP	: begin 
				tx_cnt				<=	net_axis_tready ? tx_cnt + 8 : tx_cnt ;
				case({net_axis_tready,tx_cnt})
					{1'b1,8'd48}	: net_axis_tdata	<=	time_stamp[79:16] ;
					{1'b1,8'd56}	: begin
						if(state_en[0]) begin 
							tx_sta			<=	REQ_PORID ;
							net_axis_tdata	<=	{time_stamp[15:0] , requesting_PortIdentity[79:32] } ;
						end
						else if(state_en[1]) begin 
							tx_sta			<=	PTP_TLV ;
							net_axis_tdata	<=	{time_stamp[15:0] , tlv_dat[255:208]} ;
						end
						else if(state_en[2]) begin 
							tx_sta			<=	ANN_HEADER ;
							net_axis_tdata	<=	{time_stamp[15:0] , ance_header[159:112]} ;
						end
						else if(state_en[3]) begin 
							tx_sta			<=	RESERVED0 ;
							net_axis_tdata	<=	{time_stamp[15:0],48'h0} ;
						end
						else begin 
							tx_sta			<=	TX_DONE ;
							net_axis_tkeep	<=	8'hF0 ;
							net_axis_tlast	<=	1'b1 ;
							net_axis_tdata	<=	{time_stamp[15:0],48'h0} ;
						end
					end
				endcase
			end
			REQ_PORID	: begin 
				if(net_axis_tready) begin 
					tx_sta			<=	TX_DONE ;
					net_axis_tkeep	<=	8'hF0 ;
					net_axis_tlast	<=	1'b1 ;
					net_axis_tdata	<=	{requesting_PortIdentity[31:0],32'h0} ;
				end
			end
			PTP_TLV		: begin 
				tx_cnt				<=	net_axis_tready ? tx_cnt + 8 : tx_cnt ;
				case({net_axis_tready,tx_cnt})
					{1'b1,8'd64}	:	net_axis_tdata	<=	tlv_dat[207:144] ;
					{1'b1,8'd72}	:	net_axis_tdata	<=	tlv_dat[143:80] ;
					{1'b1,8'd80}	:	net_axis_tdata	<=	tlv_dat[79:16] ;
					{1'b1,8'd88}	:	begin 
						tx_sta			<=	TX_DONE ;
						net_axis_tkeep	<=	8'hC0 ;
						net_axis_tlast	<=	1'b1 ;
						net_axis_tdata	<=	{tlv_dat[15:0] , 48'h0};
					end
				endcase
			end
			ANN_HEADER : begin 
				tx_cnt		<=	net_axis_tready ? tx_cnt + 8 : tx_cnt ;
				case({net_axis_tready,tx_cnt})
					{1'b1,8'd64} : net_axis_tdata	<=	ance_header[111:48] ;
					{1'b1,8'd72} : begin 
						tx_sta			<=	PATH_TLV ;
						net_axis_tdata	<=	{ance_header[47:0],16'h0008} ;
					end
				endcase
			end
			PATH_TLV : begin
				tx_cnt		<=	net_axis_tready ? tx_cnt + 8 : tx_cnt ;
				case({net_axis_tready,tx_cnt})
					{1'b1,8'd80} : net_axis_tdata	<=	{16'h0008,PortIdentity[79:32]} ;
					{1'b1,8'd88} : begin 
						tx_sta			<=	TX_DONE ;
						net_axis_tlast	<=	1'b1 ;
						net_axis_tkeep	<=	8'hC0 ;
						net_axis_tdata	<=	{PortIdentity[31:16],48'h0} ;
					end
				endcase
			end
			RESERVED0	: begin 
				tx_cnt		<=	net_axis_tready ? tx_cnt + 8 : tx_cnt ;
				case({net_axis_tready,tx_cnt})
					{1'b1,8'd64} : begin 
						begin
							tx_sta			<=	TX_DONE ;
							net_axis_tkeep	<=	8'hF0 ;
							net_axis_tdata	<=	64'h0 ;
							net_axis_tlast	<=	1'b1 ;
						end
					end
				endcase
			end
			RESERVED1	: ;
			TX_DONE		: begin 
				if(net_axis_tready) begin 
					tx_sta			<= TX_IDLE ;
					net_axis_tvalid 	<= 1'b0 ;
					net_axis_tlast	<= 1'b0 ;
				end
			end
			default : ;
		endcase
	end
end

ptp_send_deal u_ptp_send_deal(
	.i_clk					(i_clk					),
	.i_rstn					(i_rstn					),

	.s_axis_tvalid			(net_axis_tvalid		),
	.s_axis_tkeep			(net_axis_tkeep			),
	.s_axis_tdata			(net_axis_tdata			),
	.s_axis_tlast			(net_axis_tlast			),
	.s_axis_tready			(net_axis_tready		),

	.m_axis_tvalid			(wfifo_axis_tvalid		),
	.m_axis_tkeep			(wfifo_axis_tkeep		),
	.m_axis_tdata			(wfifo_axis_tdata		),
	.m_axis_tlast			(wfifo_axis_tlast		),
	.m_axis_tuser			(wfifo_axis_tuser		),
	.fifo_axis_pfull		(axis_prog_full			)
);

sync_axis_fifo u_sync_axis_fifo (
	.wr_rst_busy			(						), // output wire wr_rst_busy
	.rd_rst_busy			(						), // output wire rd_rst_busy
	.s_aclk					(i_clk					), // input wire s_aclk
	.s_aresetn				(i_rstn					), // input wire s_aresetn
	.s_axis_tvalid			(wfifo_axis_tvalid		), // input wire s_axis_tvalid
	.s_axis_tready			(wfifo_axis_tready		), // output wire s_axis_tready
	.s_axis_tdata			(wfifo_axis_tdata		), // input wire [63 : 0] s_axis_tdata
	.s_axis_tkeep			(wfifo_axis_tkeep		), // input wire [7 : 0] s_axis_tkeep
	.s_axis_tlast			(wfifo_axis_tlast		), // input wire s_axis_tlast
	.s_axis_tuser			(wfifo_axis_tuser		),
	.m_axis_tvalid			(m_axis_tvalid			), // output wire m_axis_tvalid
	.m_axis_tready			(m_axis_tready			), // input wire m_axis_tready
	.m_axis_tdata			(m_axis_tdata			), // output wire [63 : 0] m_axis_tdata
	.m_axis_tkeep			(m_axis_tkeep			), // output wire [7 : 0] m_axis_tkeep
	.m_axis_tlast			(m_axis_tlast			), // output wire m_axis_tlast
	.m_axis_tuser			(m_axis_tuser			),
	.axis_prog_full			(axis_prog_full			)  // output wire axis_prog_full
);

assign req.tready			=	1 ;
assign PortIdentity[79:56]	=	ptp_src_mac_r[47:24] ;
assign PortIdentity[55:40]	=	16'hFFFE ;
assign PortIdentity[39:16]	=	ptp_src_mac_r[23:0] ;
assign PortIdentity[15:0]	=	PORT_ID ;


// ila_0 u_ila_0 (
	// .clk(i_clk), // input wire clk
	// .probe0({
		// req_sta			,
		// tx_sta			,
		// req_tvalid_r	,
		// req_tlast_r		,
		// req_tdata_r		,
		// sync_Intervald_r,
		// state_en		,
		// tx_cnt			,
		// des_mac			,
		// req_cnt			,
		// tx_req			,
		// m_axis_tkeep	,
		// m_axis_tdata	,
		// m_axis_tvalid	,
		// m_axis_tlast	,
		// m_axis_tready
	// }) // input wire [255:0] probe0
// );
endmodule