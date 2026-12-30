`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2024/01/14 19:27:55
// Design Name: 
// Module Name: virtual_network_card_send_deal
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
import oc_crc_func::*;
import utils_func::*;
module send_deal#(
	parameter				UW		= 16
)(
	input					i_clk			,
	input					i_rstn			,

	input					s_axis_tvalid	,
	input	[7:0]			s_axis_tkeep	,
	input	[63:0]			s_axis_tdata	,
	input	[UW-1:0]		s_axis_tuser	,
	input					s_axis_tlast	,
	
	output	logic			m_axis_tvalid	,
	output	logic[7:0]		m_axis_tkeep	,
	output	logic[63:0]		m_axis_tdata	,
	output 	logic[UW-1:0] 	m_axis_tuser	,
	output	logic			m_axis_tlast	
);

typedef enum bit[3:0]{ ST_IDLE , ST_SMAC , ST_DATA , ST_CRC , ST_DONE  }	ST_STATE;
ST_STATE				sta0			;
ST_STATE				sta1			;
logic	[31:0]			crc				;
logic	[31:0]			ncrc			;
logic	[7:0]			keep			;	
logic					axis_tvalid		;
logic	[7:0]			axis_tkeep		;
logic 	[63:0]			axis_tdata		;
logic					axis_tlast		;
logic 	[UW-1:0]		axis_tuser		;
logic	[15:0]			smac_h			;
logic	[2:0]			be				;

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		axis_tdata		<=	'0	;
		axis_tkeep		<=	'0	;
		axis_tlast		<=	'0	;
		axis_tvalid		<=	'0	;
		crc				<=	'0	;
		sta0			<=	ST_IDLE	;
	end 
	else begin 
		axis_tvalid		<=	1'b0	;
		axis_tlast		<=	1'b0	;
		axis_tuser		<=	s_axis_tuser ;
		case(sta0)
			ST_IDLE : begin 
				if(s_axis_tvalid /* & (fifo_axis_pfull==0) */) begin 
					axis_tvalid		<= 	s_axis_tvalid	;
					axis_tkeep		<=	s_axis_tkeep	;
					axis_tdata		<=	s_axis_tdata	;
					axis_tlast		<=	s_axis_tlast	;
					smac_h			<=	s_axis_tdata[15:0] ;
					sta0			<=	s_axis_tlast ? ST_CRC : ST_SMAC ;
					crc				<= next_crc32_data64_be(reverse_8Byte_8b(s_axis_tdata),32'hffffffff,be) ;
				end
			end
			ST_SMAC : begin 
				if(s_axis_tvalid) begin 
					axis_tvalid			<= 	s_axis_tvalid	;
					axis_tkeep			<=	s_axis_tkeep	;
					axis_tdata			<=	s_axis_tdata	;
					axis_tlast			<=	s_axis_tlast	;
					sta0				<=	s_axis_tlast ? ST_CRC : ST_DATA ;
					crc					<=	next_crc32_data64_be(reverse_8Byte_8b(s_axis_tdata),crc,be) ;
				end
			end
			ST_DATA : begin 
				if(s_axis_tvalid) begin 
					axis_tvalid		<= 	s_axis_tvalid	;
					axis_tkeep		<=	s_axis_tkeep	;
					axis_tdata		<=	s_axis_tdata	;
					axis_tlast		<=	s_axis_tlast	;
					sta0			<=	s_axis_tlast ? ST_CRC : ST_DATA ;
					crc				<=	next_crc32_data64_be(reverse_8Byte_8b(s_axis_tdata),crc,be) ;
				end
			end
			ST_CRC  : sta0			<=	ST_IDLE ; 
		endcase
	end
end 

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		sta1			<=	ST_IDLE	;
		m_axis_tlast	<=	1'b0	;
		m_axis_tvalid	<=	1'b0	;
		m_axis_tdata	<=	64'h0	;
		m_axis_tkeep	<=	8'h0	;
	end 
	else begin 
		m_axis_tlast	<=	1'b0	;
		m_axis_tvalid	<=	1'b0	;
		m_axis_tuser	<=	axis_tuser ;
		case(sta1)
			ST_IDLE : begin 
				if(axis_tvalid) begin 
					sta1				<=	ST_SMAC			;
					m_axis_tlast		<=	axis_tlast	;
					m_axis_tvalid		<=	axis_tvalid	;
					m_axis_tkeep		<=	axis_tkeep	;
					m_axis_tdata		<=	axis_tdata ;
					if(axis_tlast) begin 
						case(axis_tkeep)
							8'h80 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hF8 ;
								m_axis_tdata	<=	{axis_tdata[63:56],ncrc,24'h0} ;
							end
							8'hC0 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hFC ;
								m_axis_tdata	<=	{axis_tdata[63:48],ncrc,16'h0} ;
							end
							8'hE0 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hFE ;
								m_axis_tdata	<=	{axis_tdata[63:40],ncrc,8'h0} ;
							end
							8'hF0 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hFF ;
								m_axis_tdata	<=	{axis_tdata[63:32],ncrc} ;
							end
							8'hF8 : begin 
								keep			<=	8'hF8 ;
								sta1			<=	ST_CRC ;
								m_axis_tkeep	<=	8'hFF ;
								m_axis_tlast	<=	1'b0	;
								m_axis_tdata	<=	{axis_tdata[63:24],ncrc[31:8]} ;
							end
							8'hFC : begin 
								keep			<=	8'hFC ;
								sta1			<=	ST_CRC ;
								m_axis_tkeep	<=	8'hFF ;
								m_axis_tlast	<=	1'b0	;
								m_axis_tdata	<=	{axis_tdata[63:16],ncrc[31:16]} ;
							end
							8'hFE : begin 
								keep			<=	8'hFE 	;
								sta1			<=	ST_CRC 	;
								m_axis_tkeep	<=	8'hFF 	;
								m_axis_tlast	<=	1'b0	;
								m_axis_tdata	<=	{axis_tdata[63:8],ncrc[31:24]} ;
							end
							8'hFF : begin 
								keep			<=	8'hFF 	;
								m_axis_tlast	<=	1'b0	;
								sta1			<=	ST_CRC	;
							end
							default : sta1		<=	ST_IDLE	;
						endcase
					end
				end
			end 
			ST_SMAC : begin 
				if(axis_tvalid) begin 
					sta1				<=	ST_DATA				;
					m_axis_tkeep		<=	axis_tkeep			;
					m_axis_tlast		<=	axis_tlast			;
					m_axis_tvalid		<=	axis_tvalid			;
					m_axis_tdata		<=	axis_tdata			;
					if(axis_tlast) begin 
						case(axis_tkeep)
							8'h80 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hF8 ;
								m_axis_tdata	<=	{axis_tdata[63:56],ncrc,24'h0} ;
							end
							8'hC0 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hFC ;
								m_axis_tdata	<=	{axis_tdata[63:48],ncrc,16'h0} ;
							end
							8'hE0 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hFE ;
								m_axis_tdata	<=	{axis_tdata[63:40],ncrc,8'h0} ;
							end
							8'hF0 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hFF ;
								m_axis_tdata	<=	{axis_tdata[63:32],ncrc} ;
							end
							8'hF8 : begin 
								keep			<=	8'hF8 ;
								sta1			<=	ST_CRC ;
								m_axis_tkeep	<=	8'hFF ;
								m_axis_tlast	<=	1'b0	;
								m_axis_tdata	<=	{axis_tdata[63:24],ncrc[31:8]} ;
							end
							8'hFC : begin 
								keep			<=	8'hFC ;
								sta1			<=	ST_CRC ;
								m_axis_tkeep	<=	8'hFF ;
								m_axis_tlast	<=	1'b0	;
								m_axis_tdata	<=	{axis_tdata[63:16],ncrc[31:16]} ;
							end
							8'hFE : begin 
								keep			<=	8'hFE 	;
								sta1			<=	ST_CRC 	;
								m_axis_tkeep	<=	8'hFF 	;
								m_axis_tlast	<=	1'b0	;
								m_axis_tdata	<=	{axis_tdata[63:8],ncrc[31:24]} ;
							end
							8'hFF : begin 
								keep			<=	8'hFF 	;
								m_axis_tlast	<=	1'b0	;
								sta1			<=	ST_CRC	;
							end
							default : sta1		<=	ST_IDLE	;
						endcase
					end
				end 
			end
			ST_DATA : begin
				if(axis_tvalid) begin 
					m_axis_tkeep		<=	axis_tkeep			;
					m_axis_tlast		<=	axis_tlast			;
					m_axis_tvalid		<=	axis_tvalid			;
					m_axis_tdata		<=	axis_tdata			;
					if(axis_tlast) begin 
						case(axis_tkeep)
							8'h80 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hF8 ;
								m_axis_tdata	<=	{axis_tdata[63:56],ncrc,24'h0} ;
							end
							8'hC0 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hFC ;
								m_axis_tdata	<=	{axis_tdata[63:48],ncrc,16'h0} ;
							end
							8'hE0 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hFE ;
								m_axis_tdata	<=	{axis_tdata[63:40],ncrc,8'h0} ;
							end
							8'hF0 : begin 
								sta1			<=	ST_IDLE ;
								m_axis_tkeep	<=	8'hFF ;
								m_axis_tdata	<=	{axis_tdata[63:32],ncrc} ;
							end
							8'hF8 : begin 
								keep			<=	8'hF8 ;
								sta1			<=	ST_CRC ;
								m_axis_tkeep	<=	8'hFF ;
								m_axis_tlast	<=	1'b0	;
								m_axis_tdata	<=	{axis_tdata[63:24],ncrc[31:8]} ;
							end
							8'hFC : begin 
								keep			<=	8'hFC ;
								sta1			<=	ST_CRC ;
								m_axis_tkeep	<=	8'hFF ;
								m_axis_tlast	<=	1'b0	;
								m_axis_tdata	<=	{axis_tdata[63:16],ncrc[31:16]} ;
							end
							8'hFE : begin 
								keep			<=	8'hFE 	;
								sta1			<=	ST_CRC 	;
								m_axis_tkeep	<=	8'hFF 	;
								m_axis_tlast	<=	1'b0	;
								m_axis_tdata	<=	{axis_tdata[63:8],ncrc[31:24]} ;
							end
							8'hFF : begin 
								keep			<=	8'hFF 	;
								m_axis_tlast	<=	1'b0	;
								sta1			<=	ST_CRC	;
							end
							default : sta1		<=	ST_IDLE	;
						endcase
					end
				end 
			end
			ST_CRC  :	begin
				m_axis_tlast	<=	1	; 
				m_axis_tvalid	<=	1	;
				sta1			<=	ST_IDLE	;
				case(keep)
					8'hF8 : begin 
						m_axis_tkeep	<=	8'h80 ;
						m_axis_tdata	<=	{ncrc[7:0],56'h0}	;
					end
					8'hFC : begin 
						m_axis_tkeep	<=	8'hC0 ;
						m_axis_tdata	<=	{ncrc[15:0],48'h0}	;
					end
					8'hFE : begin 
						m_axis_tkeep	<=	8'hE0 ;
						m_axis_tdata	<=	{ncrc[23:0],40'h0}	;
					end
					8'hFF : begin 
						m_axis_tkeep	<=	8'hF0 ;
						m_axis_tdata	<=	{ncrc,32'h0}			;
					end
				endcase
			end
		endcase
	end
end 

always_comb begin 
	if(i_rstn == 0)
		be	= 0 ;
	else begin 
		case(s_axis_tkeep)
			8'h80 : be = 3'b001 ;
			8'hC0 : be = 3'b010 ;
			8'hE0 : be = 3'b011 ;
			8'hF0 : be = 3'b100 ;
			8'hF8 : be = 3'b101 ;
			8'hFC : be = 3'b110 ;
			8'hFE : be = 3'b111 ;
			8'hFF : be = 3'b000 ;
			default : be = 3'b000 ;
		endcase
	end
end
// assign ncrc = ~reverse_4byte(crc) 
assign ncrc = ~{	
			crc[24], crc[25],crc[26], crc[27],
			crc[28], crc[29],crc[30], crc[31],
			crc[16], crc[17],crc[18], crc[19],
			crc[20], crc[21],crc[22], crc[23],
			crc[8], crc[9],crc[10], crc[11],
			crc[12], crc[13],crc[14], crc[15],
			crc[0], crc[1],crc[2], crc[3],
			crc[4], crc[5],crc[6], crc[7]
};   
// generate
// 	if(0) begin 
// send_deal_ila u_send_deal_ila (
// 	.clk(i_clk), // input wire clk


// 	.probe0(s_axis_tvalid), // input wire [0:0]  probe0  
// 	.probe1(s_axis_tkeep), // input wire [7:0]  probe1 
// 	.probe2(s_axis_tdata), // input wire [63:0]  probe2 
// 	.probe3(s_axis_tlast), // input wire [0:0]  probe3 
// 	.probe4(s_axis_tready), // input wire [0:0]  probe4 
// 	.probe5(m_axis_tvalid), // input wire [0:0]  probe5 
// 	.probe6(m_axis_tkeep), // input wire [7:0]  probe6 
// 	.probe7(m_axis_tdata), // input wire [63:0]  probe7 
// 	.probe8(m_axis_tlast), // input wire [0:0]  probe8 
// 	.probe9(fifo_axis_pfull), // input wire [0:0]  probe9 
// 	.probe10(sta0), // input wire [3:0]  probe10 
// 	.probe11(sta1), // input wire [3:0]  probe11 
// 	.probe12(crc), // input wire [31:0]  probe12 
// 	.probe13(ncrc), // input wire [31:0]  probe13 
// 	.probe14(keep), // input wire [7:0]  probe14 
// 	.probe15(axis_tvalid), // input wire [0:0]  probe15 
// 	.probe16(axis_tkeep), // input wire [7:0]  probe16 
// 	.probe17(axis_tdata), // input wire [63:0]  probe17 
// 	.probe18(axis_tlast), // input wire [0:0]  probe18 
// 	.probe19(smac_h), // input wire [15:0]  probe19 
// 	.probe20(be) // input wire [2:0]  probe20
// );
// 	end
// endgenerate

endmodule
