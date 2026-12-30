`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_tx_req_abrit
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
module ptp_tx_req_abrit#(
	parameter					DOMAINNUM	= 1				
)(
	input						i_clk						,
	input						i_rstn 						,

	input						send_start_en				,
	input	[95:0]				i_local_rtc					,
	input	[95:0]				i_ptp_rtc					,

	input	[DOMAINNUM-1:0]		sync_req_tvalid				,
	input	[DOMAINNUM-1:0][15:0]sync_req_tdata				,
	input	[DOMAINNUM-1:0]		sync_req_tlast				,
	output	logic[DOMAINNUM-1:0]sync_req_tready				,

	req_if.sink 				ann_req						,

	req_if.sink					pdelay_req					,
	req_if.sink					pdelay_ack					,

	req_if.source				tx_req						,
	
	output	logic				pdelay_ack_tx_tvalid		,
	output	logic[95:0]			pdelay_ack_tx_time			,

	output	logic				pdelay_req_tx_tvalid		,
	output	logic[95:0]			pdelay_req_tx_time			,

	output	logic[DOMAINNUM-1:0]sync_tx_tvalid				,
	output	logic[DOMAINNUM-1:0][95:0]	sync_tx_time
);

typedef enum bit[3:0] { TX_IDLE ,TX_ANN_REQ , TX_PDELAY_REQ , TX_PDELAY_REQ_WAIT , TX_PDELAY_ACK , TX_PDELAY_ACK_WAIT , TX_SYNC , TX_SYNC_WAIT } TX_STATE ;
TX_STATE						tx_sta						;
logic	[3:0]					sel_cnt						;

logic	[2:0]					send_start_en_r 			;
logic							send_start_en_f 			;
logic	[95:0]					local_rtc					;
logic	[95:0]					ptp_rtc						;
always @(posedge i_clk )begin
	local_rtc			<=	i_local_rtc		;
	ptp_rtc				<=	i_ptp_rtc		;
	send_start_en_r[0]	<=	send_start_en 	;
	send_start_en_r[1]	<=	send_start_en_r[0] 	;
	send_start_en_r[2]	<=	send_start_en_r[1] 	;
	send_start_en_f		<=	((send_start_en_r[2]==0) & send_start_en_r[1]) ;
end


always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		tx_sta					<=	TX_IDLE ;
		tx_req.tvalid			<=	'0 ;
		tx_req.tdata			<=	'0 ;
		tx_req.tlast			<=	'0 ;
		pdelay_ack_tx_tvalid	<=	'0 ;
		pdelay_req_tx_tvalid	<=	'0 ;
		sync_tx_tvalid			<=	'0 ;
		pdelay_req.tready		<=	'0 ;
		ann_req.tready			<=	'0 ;
		pdelay_ack.tready		<=	'0 ;
		sync_req_tready			<=	'0 ;
		sel_cnt					<=	'0 ;
		pdelay_req_tx_time		<=	'0 ;
		pdelay_ack_tx_time		<=	'0 ;
		sync_tx_time			<=	{DOMAINNUM{96'd0}};
	end
	else begin 
		case(tx_sta)
			TX_IDLE : begin 
				tx_req.tvalid		<=	'0 ;
				pdelay_ack_tx_tvalid<=	'0 ;
				pdelay_req_tx_tvalid<=	'0 ;
				sync_tx_tvalid		<=	'0 ;
				if(ann_req.tvalid) begin 
					tx_sta			<=	TX_ANN_REQ ;
					ann_req.tready	<=	1'b1 ;
				end
				else if(pdelay_req.tvalid) begin 
					tx_sta			<=	TX_PDELAY_REQ ;
					pdelay_req.tready	<=	1'b1 ;
				end
				else if(pdelay_ack.tvalid) begin 
					tx_sta			<=	TX_PDELAY_ACK ;
					pdelay_ack.tready	<=	1'b1 ;
				end
				for(int i=0;i<DOMAINNUM;i++) begin 
					if(sync_req_tvalid[i]) begin 
						sel_cnt		<=	i ;
						tx_sta		<=	TX_SYNC ;
						sync_req_tready		<=	'0 ;
						sync_req_tready[i]	<=	1'b1 ;
					end
				end
			end
			TX_ANN_REQ : begin 
				tx_req.tvalid	<=	ann_req.tvalid ;
				tx_req.tdata	<=	ann_req.tdata ;
				tx_req.tlast	<=	ann_req.tlast ;	
				tx_sta			<=	ann_req.tlast ? TX_PDELAY_REQ_WAIT : TX_ANN_REQ ;
				ann_req.tready	<=	~ann_req.tlast ;
			end
			TX_PDELAY_REQ : begin 
				tx_req.tvalid	<=	pdelay_req.tvalid ;
				tx_req.tdata	<=	pdelay_req.tdata ;
				tx_req.tlast	<=	pdelay_req.tlast ;	
				tx_sta			<=	pdelay_req.tlast ? TX_PDELAY_REQ_WAIT : TX_PDELAY_REQ ;
				pdelay_req.tready	<=	~pdelay_req.tlast ;
			end
			TX_PDELAY_REQ_WAIT : begin
				tx_req.tvalid	<=	'0 ;
				tx_req.tlast	<=	'0 ;	
				if(send_start_en_f) begin 
					tx_sta					<=	TX_IDLE ;
					pdelay_req_tx_tvalid	<=	1'b1 ;
					pdelay_req_tx_time		<=	local_rtc ;
				end
			end
			TX_PDELAY_ACK : begin 
				tx_req.tvalid	<=	pdelay_ack.tvalid ;
				tx_req.tdata	<=	pdelay_ack.tdata ;
				tx_req.tlast	<=	pdelay_ack.tlast ;	
				tx_sta			<=	pdelay_ack.tlast ? TX_PDELAY_ACK_WAIT : TX_PDELAY_ACK ;
				pdelay_ack.tready	<=	~pdelay_ack.tlast ;
			end
			TX_PDELAY_ACK_WAIT : begin
				tx_req.tvalid	<=	'0 ;
				tx_req.tlast	<=	'0 ;	
				if(send_start_en_f) begin 
					tx_sta					<=	TX_IDLE ;
					pdelay_ack_tx_tvalid	<=	1'b1 ;
					pdelay_ack_tx_time		<=	local_rtc ;
				end
			end
			TX_SYNC : begin 
				tx_req.tvalid	<=	sync_req_tvalid[sel_cnt] ;
				tx_req.tdata	<=	sync_req_tdata[sel_cnt] ;
				tx_req.tlast	<=	sync_req_tlast[sel_cnt] ;
				tx_sta			<=	sync_req_tlast[sel_cnt] ? TX_SYNC_WAIT : TX_SYNC ;
				sync_req_tready[sel_cnt]	<=	~sync_req_tlast[sel_cnt] ;
			end
			TX_SYNC_WAIT : begin
				tx_req.tvalid	<=	'0 ;
				tx_req.tlast	<=	'0 ;	
				if(send_start_en_f) begin 
					tx_sta					<=	TX_IDLE ;
					sync_tx_tvalid[sel_cnt]	<=	1'b1 ;
					sync_tx_time[sel_cnt]	<=	ptp_rtc ;
				end
			end
			default : ;
		endcase
	end
end





endmodule