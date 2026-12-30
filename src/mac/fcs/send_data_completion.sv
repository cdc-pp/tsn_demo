`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2024/01/14 19:27:55
// Design Name: 
// Module Name: send_data_completion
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


module send_data_completion#(
	parameter				UW		= 16
)(
	input					i_clk			,
	input					i_rstn			,

	input					s_axis_tvalid	,
	input	[7:0]			s_axis_tkeep	,
	input	[63:0]			s_axis_tdata	,
	input	[UW-1:0]		s_axis_tuser	,
	input					s_axis_tlast	,
	output	logic			s_axis_tready	,
	
	output	logic			m_axis_tvalid	,
	output	logic[7:0]		m_axis_tkeep	,
	output	logic[63:0]		m_axis_tdata	,
	output 	logic[UW-1:0] 	m_axis_tuser	,
	output	logic			m_axis_tlast	,
	input	logic			m_axis_tready	
);

localparam	MIN_DATA_LEN	=	60		;
logic		[15:0]		rx_cnt			;	
logic 		[7:0] 		lock_last_keep	;
typedef enum bit[1:0] { RX_IDLE , RX_WAIT , RX_DATA , RX_ADD } RX_STATE ;
RX_STATE				rx_sta			;

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		rx_sta			<=	RX_IDLE ;
		rx_cnt			<=	'0 ;
		m_axis_tdata	<=	'0 ;
		m_axis_tkeep	<= 	'0 ;
		m_axis_tlast	<=	'0 ;
		m_axis_tvalid	<= 	'0 ;
		s_axis_tready	<= 	'0 ;
	end
	else begin 
		m_axis_tlast	<=	1'b0 ;
		m_axis_tvalid	<=	1'b0 ;
		m_axis_tuser	<=	s_axis_tuser ;
		case(rx_sta)
			RX_IDLE : begin 
				rx_cnt	<=	'0 ;
				s_axis_tready	<= s_axis_tready ? 1'b1 : m_axis_tready ;
				// if(s_axis_tvalid) begin 
				if(s_axis_tvalid & s_axis_tready) begin 
					rx_sta			<=	RX_DATA ;
					s_axis_tready	<=	1'b1 ;
					m_axis_tdata	<=	data_zero_fill(s_axis_tdata,s_axis_tkeep) ; 
					m_axis_tkeep	<=	s_axis_tkeep ;
					m_axis_tvalid	<=	s_axis_tvalid ;
					rx_cnt			<=	s_axis_tvalid ? rx_cnt + byte_add_count(s_axis_tkeep) : rx_cnt ;
				end
			end
			RX_DATA : begin
				s_axis_tready	<=	~(s_axis_tvalid&s_axis_tlast) ;
				m_axis_tdata	<=	data_zero_fill(s_axis_tdata,s_axis_tkeep) ; 
				m_axis_tkeep	<=	s_axis_tkeep ;
				m_axis_tvalid	<=	s_axis_tvalid ;
				rx_cnt			<=	s_axis_tvalid ? rx_cnt + byte_add_count(s_axis_tkeep) : rx_cnt ;
				if(s_axis_tvalid&s_axis_tlast) begin 
					rx_cnt		<=	rx_cnt + 16'h8 ;
					lock_last_keep	    <= s_axis_tkeep;
					if(rx_cnt == 'd56) begin 
						rx_sta			<=	RX_IDLE ;
						m_axis_tlast	<=	1'b1 ;
						m_axis_tkeep	<=	keep_zero_fill(s_axis_tkeep) ;
					end
					else if(rx_cnt < 56) begin 
						rx_sta			<=	RX_ADD ;
						m_axis_tkeep	<=	8'hFF ;
					end
					else begin 
						rx_sta			<=	RX_IDLE ;
						m_axis_tlast	<=	1'b1 ;
					end
				end
			end
			RX_ADD  : begin 
				m_axis_tdata	<=	64'h0 ;
				m_axis_tkeep	<=	8'hFF ;
				m_axis_tvalid	<=	1'b1 ;
				rx_cnt			<=	rx_cnt + 16'h8 ;
				if( rx_cnt == 'd56 ) begin 
					rx_sta			<=	RX_IDLE ;
					m_axis_tkeep	<=	8'hF0 ;
					// case (lock_last_keep)
					// 	8'hF8: m_axis_tkeep <= 8'h80;
					// 	8'hFC: m_axis_tkeep <= 8'hC0;
					// 	8'hFE: m_axis_tkeep <= 8'hE0;
					// 	8'hFF: m_axis_tkeep <= 8'hF0;
					// 	default: m_axis_tkeep <= 8'hF0;
					// endcase
					m_axis_tlast	<=	1'b1 ;
				end
			end
			default : ;
		endcase
	end
end

function [63:0]	data_zero_fill(input [63:0] data , input [7:0] keep);
	begin 
		for(int i=0;i<8;i++) 
			data_zero_fill[i*8+:8] = keep[i] ? data[i*8+:8] : 8'h0 ;
	end
endfunction

function [7:0] keep_zero_fill(input [7:0] keep );
	begin
		case(keep)
			8'h80 : keep_zero_fill = 8'hF0 ;
			8'hC0 : keep_zero_fill = 8'hF0 ;
			8'hE0 : keep_zero_fill = 8'hF0 ;
			8'hF0 : keep_zero_fill = 8'hF0 ;
			default : keep_zero_fill = keep ;
		endcase 
	end
endfunction

function [3:0] byte_add_count(input bit[7:0] keep);
	reg[3:0] cnt ;
	begin 
		cnt = 0 ;
		cnt = keep[0] + keep[1] + keep[2] + keep[3] + keep[4] + keep[5] + keep[6] + keep[7] ;
		byte_add_count = cnt ;
	end
endfunction


endmodule
