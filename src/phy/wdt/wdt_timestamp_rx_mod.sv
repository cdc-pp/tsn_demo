`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: wdt_timestamp_mod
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

module wdt_timestamp_rx_mod (
	input							i_clk						,
	input							i_rstn 						,
	//
	input	[79:0]					ptp_time					,
	output	logic					receive_start_en			,
	//
	input	[7:0]					s_axis_tkeep				,
	input	[63:0]					s_axis_tdata				,
	input							s_axis_tvalid				,
	input							s_axis_tuser				,
	input							s_axis_tlast				,
	//
	output	logic[7:0]				m_axis_tkeep				,
	output	logic[63:0]				m_axis_tdata				,
	output 	logic					m_axis_tvalid				,
	output 	logic					m_axis_tuser				,
	output	logic					m_axis_tlast
);


typedef enum bit[3:0] { ST_IDLE , ST_TYPE , RX_WAIT , RX_TIME_H , RX_TIME_L , ST_TRAN} ST_STATE ;
ST_STATE							st_sta						;
logic		[79:0]					ptp_time_r					;

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		m_axis_tkeep	<=	'0 ;
		m_axis_tvalid	<=	'0 ;
		m_axis_tuser	<=	'0 ;
		m_axis_tlast	<=	'0 ;
	end
	else begin 
		m_axis_tkeep	<=	s_axis_tkeep ;
		m_axis_tvalid	<=	s_axis_tvalid ;
		m_axis_tuser	<=	s_axis_tuser ;
		m_axis_tlast	<=	s_axis_tlast ;
	end
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		ptp_time_r		<=	'0 ;
		m_axis_tdata	<=	'0 ;
		st_sta			<=	ST_IDLE ;
		receive_start_en<=	'1 ;
	end 
	else begin 
		m_axis_tdata	<=	s_axis_tdata ;
		case(st_sta)
			ST_IDLE : begin 
				receive_start_en<=	'1 ;
				ptp_time_r		<=	ptp_time ;
				if(s_axis_tvalid) begin 
					receive_start_en	<=	'0 ;
					st_sta		<= s_axis_tlast ? ST_IDLE : ST_TYPE ;
				end
			end
			ST_TYPE : begin
				if(s_axis_tvalid) begin
					if(s_axis_tlast)
						st_sta	<=	ST_IDLE;
					else
						st_sta	<=	ST_TRAN ;
					// else if((s_axis_tdata[31:16] != 16'h1818))
						// st_sta	<=	ST_TRAN ;
					// else begin
						// st_sta	<=	RX_WAIT ;
					// end
				end
			end
			RX_WAIT : begin 
				if(s_axis_tvalid) begin 
					st_sta		<=	s_axis_tlast ? ST_IDLE : RX_TIME_H ;
					m_axis_tdata<=	ptp_time_r[63:0] ;
				end
			end
			RX_TIME_H : begin 
				if(s_axis_tvalid) begin 
					st_sta		<=	s_axis_tlast ? ST_IDLE : RX_TIME_L ;
					m_axis_tdata<=	ptp_time_r[79:16] ;
				end
			end
			RX_TIME_L : begin
				if(s_axis_tvalid) begin 
					st_sta		<=	s_axis_tlast ? ST_IDLE : ST_TRAN ;
					m_axis_tdata[63:48]	<=	ptp_time_r[15:0] ;
				end
			end
			ST_TRAN : begin 
				st_sta	<=	s_axis_tvalid & s_axis_tlast ? ST_IDLE : ST_TRAN ;
				receive_start_en	<=	s_axis_tvalid & s_axis_tlast ;
			end
			default : ;	
		endcase
	end
end




endmodule