`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_sync_req_mod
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
module ptp_sync_req_mod#(
	parameter					DEBUG_EN=	1
)(		
	input						i_clk			,
	input						i_rstn			,

	input	[3:0]				port_state		,
	input	[7:0]				domainNumber	,
	input	[7:0]				sync_Intervald	,
	input						sync_send_en	,
	input						master_en		,

	input						send_tvalid		,
	input	[95:0]				send_time		,

	req_if.source				req	
);

typedef enum bit[3:0] { REQ_IDLE , REQ_SYNC , REQ_SYNC_WAIT , REQ_FU  } REQ_STATE ;
REQ_STATE						req_sta			;
logic	[3:0]					req_cnt			;
logic	[15:0]					sequenceID		;
logic	[79:0]					sync_send_time	;
logic							sync_send_en_r	;
logic	[3:0]					port_state_r	;
logic	[7:0]					domainNumber_r	;
logic	[7:0]					sync_Intervald_r;

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		port_state_r	<=	4'h3 ;
		domainNumber_r	<=	'0 ;
		sync_Intervald_r<=	'0 ;
		sync_send_en_r	<=	'0 ;
	end
	else begin 
		port_state_r	<=	port_state ;
		sync_send_en_r	<=	sync_send_en ;
		domainNumber_r	<= 	domainNumber ;
		sync_Intervald_r<=	sync_Intervald ;
	end
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		req_sta		<=	REQ_IDLE ;
		sequenceID	<=	'0 ;
		req.tvalid	<=	'0 ;
		req.tdata	<=	'0 ;
		req.tlast	<=	'0 ;
		req_cnt		<=	'0 ;
		sync_send_time<=	'0 ;
	end
	else begin 
		case(req_sta)
			REQ_IDLE : begin
				if(sync_send_en_r & (port_state_r == 4'h6)) begin
					req_sta		<=	REQ_SYNC ;
					req.tdata	<=	{12'h0,sync_mgType} ;
					req.tvalid	<= 	1'b1 ;
				end
			end
			REQ_SYNC : begin 
				req_cnt			<=	req.tready ? req_cnt + 1: req_cnt ;
				case({req.tready,req_cnt})
					{1'b1,4'h0} : req.tdata	<= domainNumber_r ;
					{1'b1,4'h1} : req.tdata	<= sequenceID ;
					{1'b1,4'h2} : begin 
						req.tlast 	<= 1'b1 ;
						req.tdata	<=	sync_Intervald_r ;
					end
					{1'b1,4'h3} : begin 
						req_sta		<=	REQ_SYNC_WAIT ;
						req.tvalid	<=	1'b0 ;
						req.tlast 	<=	1'b0 ;
						req_cnt		<=	'0	;
					end
					default : ;
				endcase
			end
			REQ_SYNC_WAIT : begin 
				if(send_tvalid) begin 
					req_sta			<=	REQ_FU ;
					req.tvalid		<= 	1'b1 ;
					sync_send_time	<=	send_time[95:16] ;
					req.tdata		<=	{12'h0,follow_up_mgType} ;
				end
			end
			REQ_FU : begin 
				req_cnt			<=	req.tready ? req_cnt + 1: req_cnt ;
				case({req.tready,req_cnt})
					{1'b1,4'h0} : req.tdata	<= domainNumber_r ;
					{1'b1,4'h1} : req.tdata <= sequenceID ;
					{1'b1,4'h2} : req.tdata <= sync_Intervald_r ;
					{1'b1,4'h3} : req.tdata <= sync_send_time[79:64] ;
					{1'b1,4'h4} : req.tdata <= sync_send_time[63:48] ;
					{1'b1,4'h5} : req.tdata <= sync_send_time[47:32] ;
					{1'b1,4'h6} : req.tdata <= sync_send_time[31:16] ;
					{1'b1,4'h7} : begin 
						req.tlast	<=	1'b1 ;
						req.tdata	<=	sync_send_time[15:0]	 ;
					end
					{1'b1,4'h8} : begin 
						req_sta		<=	REQ_IDLE ;
						req.tvalid	<=	1'b0 ;
						req.tlast 	<=	1'b0 ;
						req_cnt		<=	'0 ;
						sequenceID	<=	sequenceID + 1 ;
					end
					default : ;
				endcase
			end
			default : ;
		endcase
	end
end

generate
	if(DEBUG_EN) begin 
ila_0 u_ila_0 (
	.clk(i_clk), // input wire clk
	.probe0({
	port_state	,
sync_send_en,
master_en	,
send_tvalid	,
send_time	,
req_sta			,
req_cnt			,
sequenceID		,
sync_send_time	,
sync_send_en_r	,
port_state_r	
	}) // input wire [255:0] probe0
);

	end
endgenerate

endmodule