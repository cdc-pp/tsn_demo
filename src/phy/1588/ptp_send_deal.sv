`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2024/01/14 19:27:55
// Design Name: 
// Module Name: ptp_send_deal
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

import utils_func::*;
import oc_crc_func::*;
module ptp_send_deal (
	input				i_clk			,
	input				i_rstn			,

	input				s_axis_tvalid	,
	input	[7:0]		s_axis_tkeep	,
	input	[63:0]		s_axis_tdata	,
	input				s_axis_tlast	,
	output	logic		s_axis_tready	,
	
	output	logic		m_axis_tvalid	,
	output	logic[7:0]	m_axis_tkeep	,
	output	logic[63:0]	m_axis_tdata	,
	output	logic		m_axis_tlast	,
	output	logic		m_axis_tuser	,
	input				fifo_axis_pfull	
);

typedef enum bit[4:0] { 
	ST_IDLE		=	5'b00001 , 
	ST_CALC		=	5'b00010 , 
	ST_READ		=	5'b00100 , 
	ST_CRC		=	5'b01000 , 
	ST_EXTRA	=	5'b10000 
} ST_STATE ;
ST_STATE				sta				;
logic		[2:0]		re_cnt			;
logic		[31:0]		crc				;
logic		[31:0]		ncrc			;

logic		[63:0]		axis_tdata		;
logic		[7:0]		axis_tkeep		;
logic					axis_tlast		;
logic					axis_tuser		;
logic					frist_flag		;

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		sta				<=	ST_IDLE ;
		axis_tkeep		<=	'0 ;
		axis_tlast		<=	'0 ;
		m_axis_tvalid	<=	1'b0 ;
		m_axis_tlast	<=	1'b0 ;
		s_axis_tready	<=	1'b0 ;
		frist_flag		<=	1'b0 ;
		m_axis_tuser	<=	1'b0 ;
	end
	else begin 
		m_axis_tvalid	<=	1'b0 ;
		m_axis_tlast	<=	1'b0 ;
		s_axis_tready	<=	1'b0 ;
		m_axis_tuser	<=	1'b0 ;
		case(sta)
			ST_IDLE : begin 
				frist_flag			<=	1'b1 ;
				if(s_axis_tvalid & (fifo_axis_pfull == 0)) begin 
					re_cnt			<= 1 ;
					s_axis_tready	<= 1'b1 ;
					sta				<= ST_CALC ;
					axis_tdata		<= s_axis_tdata << 8;
					axis_tkeep		<= s_axis_tkeep << 1 ;
					axis_tlast		<= s_axis_tlast ;
					m_axis_tdata	<= {m_axis_tdata,s_axis_tdata[63:56]} ;
					m_axis_tkeep	<= {m_axis_tkeep,s_axis_tkeep[7]} ;
					crc				<= nextCRC32_D8(reverse_8b(s_axis_tdata[63:56]),32'hFFFF_FFFF) ;
				end
			end
			ST_CALC : begin 
				re_cnt				<= re_cnt + 1 ;
				axis_tdata			<= axis_tdata << 8 ;
				axis_tkeep			<= axis_tkeep << 1 ;
				m_axis_tdata		<= {m_axis_tdata,axis_tdata[63:56]} ;
				m_axis_tkeep		<= {m_axis_tkeep,axis_tkeep[7]} ;
				m_axis_tvalid		<= (re_cnt==7) ;
				m_axis_tuser		<= (re_cnt==7) & (frist_flag) ;
				frist_flag			<= (re_cnt==7) ? '0 : frist_flag ;
				crc					<= nextCRC32_D8(reverse_8b(axis_tdata[63:56]),crc) ;
				if(axis_tkeep[6] == 0 & axis_tlast) begin 
					sta				<= ST_CRC ;
					axis_tkeep		<= 8'hF0 ;
				end
				else if(axis_tkeep[6] == 0) begin 
					s_axis_tready	<= 1'b1 ;
					axis_tdata		<= s_axis_tdata ;
					axis_tkeep		<= s_axis_tkeep ;
					axis_tlast		<= s_axis_tlast ;
				end
			end
			ST_CRC  : begin 
				re_cnt				<= re_cnt + 1 ;
				axis_tdata			<= {ncrc[23:0],40'h0};
				axis_tkeep			<= axis_tkeep << 1 ;
				m_axis_tvalid		<= (re_cnt==7) ;
				m_axis_tdata		<= {m_axis_tdata,ncrc[31:24]} ;
				m_axis_tkeep		<= {m_axis_tkeep,axis_tkeep[7]} ;
				sta					<= ST_EXTRA ;
			end
			ST_EXTRA : begin
				re_cnt				<= re_cnt + 1 ;
				axis_tdata			<= axis_tdata << 8 ;
				axis_tkeep			<= axis_tkeep << 1 ;
				m_axis_tvalid		<= (re_cnt==7) ;
				m_axis_tdata		<= {m_axis_tdata,axis_tdata[63:56]} ;
				m_axis_tkeep		<= {m_axis_tkeep,axis_tkeep[7]} ;
				sta					<= ((re_cnt == 7) & (axis_tkeep[6] == 0)) ? ST_IDLE : ST_EXTRA ;
				m_axis_tlast		<= ((re_cnt == 7) & (axis_tkeep[6] == 0)) ;
			end
		endcase
	end
end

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

endmodule
