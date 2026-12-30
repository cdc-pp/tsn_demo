`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_announce_req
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
module ptp_announce_req  (		
	input						i_clk			,
	input						i_rstn			,
	//
	input	[3:0]				port_state		,
	input	[7:0]				domainNumber	,
	//
	req_if.source				req				
);
typedef enum bit[1:0] { ST_IDLE , ST_REQ , ST_WAIT } ST_STATE ;
ST_STATE						st_sta			;

logic	[1:0]					req_cnt			;
logic	[31:0]					wait_cnt		;
logic	[15:0]					sequenceID		;		
always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin
		st_sta			<=	ST_IDLE ;
		wait_cnt		<=	'0 ;
		req.tvalid		<=	'0 ;
		req.tlast		<=	'0 ;
		req.tdata		<=	'0 ;
		req_cnt			<=	'0 ;
		sequenceID		<=	'0 ;
	end
	else begin
		case(st_sta)
			ST_IDLE : begin 
				if(port_state == 4'h6) begin
					req_cnt		<=	'0 ;
					wait_cnt	<=	'0 ;
					st_sta		<=	ST_REQ ;
					req.tdata	<=	{12'h0,announce_mgType} ;
				end
			end
			ST_REQ  : begin
				req.tvalid	<=	1'b1 ;
				req_cnt		<=	req.tready ? req_cnt + 1 : req_cnt ;
				case({req.tready,req_cnt})
					{1'b1,2'h0} : req.tdata	<= domainNumber ;
					{1'b1,2'h1} : begin 
						req.tdata	<=	sequenceID ;
						sequenceID	<=	sequenceID + 1 ;
						req.tlast	<=	1'b1 ;
					end
					{1'b1,2'h2} : begin 
						st_sta		<=	ST_WAIT ;
						req.tvalid	<=	'0 ;
						req.tlast	<=	'0 ;
						req_cnt		<=	'0 ;
					end
				endcase
			end
			ST_WAIT : begin
				wait_cnt	<=	wait_cnt + 1 ;
				if(wait_cnt >= (156249999))
					st_sta	<=	ST_IDLE ;
			end
			default : ;
		endcase
	end
end


endmodule