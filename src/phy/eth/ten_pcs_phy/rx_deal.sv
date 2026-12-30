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
module rx_deal (
	input				i_clk			,
	input				i_rstn			,

	input				vlan_rx_en		,
	input				rtag_rx_en		,
	input				crc_rx_en		,
	output	logic[7:0]	pri_rx_flag		,

	input				s_axis_tvalid	,
	input	[7:0]		s_axis_tkeep	,
	input	[63:0]		s_axis_tdata	,
	input				s_axis_tlast	,
	
	output	logic		m_axis_tvalid	,
	output	logic[7:0]	m_axis_tkeep	,
	output	logic		m_axis_tuser	,
	output	logic[63:0]	m_axis_tdata	,
	output	logic		m_axis_tlast	
);

logic	[63:0]			axis_tdata		;
logic	[7:0]			axis_tkeep		;
logic					axis_tlast		;
logic	[3:0]			rx_sta			;
logic	[3:0]			crc_sta			;
logic					rtag_flag		;
logic					vlan_flag		;
logic					crc_rx_en_r		;
logic					vlan_rx_en_r	;
logic					rtag_rx_en_r	;
logic	[2:0]			be				;
logic	[31:0]			crc				;
logic	[31:0]			ncrc			;
logic	[31:0]			actual_crc		;
logic					crc_err			;

logic	[7:0]			net_axis_tkeep	;
logic	[63:0]			net_axis_tdata	;
logic					net_axis_tlast	;

logic					net0_axis_tvalid;
logic	[7:0]			net0_axis_tkeep	;
logic	[63:0]			net0_axis_tdata	;
logic					net0_axis_tlast	;

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		crc_sta			<=	0 ;
		actual_crc		<=	0 ;
		net_axis_tdata	<=	'0 ;
		net_axis_tkeep	<=	'0 ;
		net_axis_tlast	<=	'0 ;
		net0_axis_tvalid	<=	'0 ;
		net0_axis_tdata	<=	'0 ;
		net0_axis_tkeep	<=	'0 ;
		net0_axis_tlast	<=	'0 ;
		crc_rx_en_r		<=	'1 ;
		crc				<=	'0 ;
 	end
	else begin 
		net0_axis_tvalid	<=	1'b0 ;
		net0_axis_tlast	<=	1'b0 ;
		case(crc_sta)
			0 : begin 
				if(s_axis_tvalid) begin 
					crc_sta			<=	1 ;
					crc_rx_en_r		<=	crc_rx_en ;
					net_axis_tdata	<=	s_axis_tdata ;
					net_axis_tkeep	<=	s_axis_tkeep ;
					net_axis_tlast	<=	s_axis_tlast ;
				end
			end
			1 : begin 
				if(s_axis_tvalid) begin
					crc_sta			<=	2 ;
					net0_axis_tvalid<=	1'b1 ;
					net0_axis_tdata	<=	net_axis_tdata ;
					net0_axis_tkeep	<=	net_axis_tkeep ;
					net_axis_tdata	<=	s_axis_tdata ;
					net_axis_tkeep	<=	s_axis_tkeep ;
					net_axis_tlast	<=	s_axis_tlast ;
					if(s_axis_tlast) begin 
						crc <= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),32'hffffffff,3'b000) ;
						case(s_axis_tkeep)
							8'h80 : begin 
								crc_sta			<=	0 ;
								actual_crc		<=	{net_axis_tdata[23:0],s_axis_tdata[63:56]} ;
								crc				<= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),32'hffffffff,3'b101) ;
								net0_axis_tdata	<=	net_axis_tdata[63:24] ;
								net0_axis_tkeep	<=	net_axis_tkeep[7:3] ;
								net0_axis_tlast	<=	1'b1 ;
							end
							8'hC0 : begin 
								crc_sta			<=	0 ;
								actual_crc		<=	{net_axis_tdata[15:0],s_axis_tdata[63:48]} ;
								crc				<= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),32'hffffffff,3'b110) ;
								net0_axis_tdata	<=	net_axis_tdata[63:24] ;
								net0_axis_tkeep	<=	net_axis_tkeep[7:3] ;
								net0_axis_tlast	<=	1'b1 ;
							end
							8'hE0 : begin 
								crc_sta			<=	0 ;
								actual_crc		<=	{net_axis_tdata[7:0],s_axis_tdata[63:40]} ;
								crc 			<= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),32'hffffffff,3'b111) ;
								net0_axis_tdata	<=	net_axis_tdata[63:24] ;
								net0_axis_tkeep	<=	net_axis_tkeep[7:3] ;
								net0_axis_tlast	<=	1'b1 ;
							end
							8'hF0 : begin 
								crc_sta			<=	0 ;
								actual_crc		<=	{s_axis_tdata[63:32]} ;
								net0_axis_tdata	<=	net_axis_tdata[63:24] ;
								net0_axis_tkeep	<=	net_axis_tkeep[7:3] ;
								net0_axis_tlast	<=	1'b1 ;
							end
							8'hF8 : begin 
								crc_sta		<=	3 ;
								actual_crc	<=	{s_axis_tdata[56:24]} ;
							end
							8'hFC : begin 
								crc_sta		<=	3 ;
								actual_crc	<=	{s_axis_tdata[48:16]} ;
							end
							8'hFE : begin 
								crc_sta		<=	3 ;
								actual_crc	<=	{s_axis_tdata[48:8]} ;
							end
							8'hFF : begin 
								crc_sta		<=	3 ;
								actual_crc	<=	{s_axis_tdata[32:0]} ;
							end
							default : ;
						endcase
					end 
					else begin 
						crc <= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),32'hffffffff,3'b000) ;
					end
				end
			end
			2 : begin 
				if(s_axis_tvalid) begin
					crc_sta			<=	2 ;
					net0_axis_tvalid	<=	1'b1 ;
					net0_axis_tdata	<=	net_axis_tdata ;
					net0_axis_tkeep	<=	net_axis_tkeep ;
					net_axis_tdata	<=	s_axis_tdata ;
					net_axis_tkeep	<=	s_axis_tkeep ;
					net_axis_tlast	<=	s_axis_tlast ;
					if(s_axis_tlast) begin 
						crc <= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),crc,3'b000) ;
						case(s_axis_tkeep)
							8'h80 : begin 
								crc_sta			<=	crc_rx_en_r ? 3 : 0 ;
								actual_crc		<=	{net_axis_tdata[23:0],s_axis_tdata[63:56]} ;
								crc				<= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),crc,3'b101) ;
								net0_axis_tdata	<=	crc_rx_en_r ? net_axis_tdata : {net_axis_tdata[63:24],24'h0} ;
								net0_axis_tkeep	<=	crc_rx_en_r ? net_axis_tkeep : {net_axis_tkeep[7:3],3'b0} ;
								net0_axis_tlast	<=	crc_rx_en_r ? 1'b0 : 1'b1 ;
							end
							8'hC0 : begin 
								crc_sta			<=	crc_rx_en_r ? 3 : 0 ;
								actual_crc		<=	{net_axis_tdata[15:0],s_axis_tdata[63:48]} ;
								crc				<= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),crc,3'b110) ;
								net0_axis_tdata	<=	crc_rx_en_r ? net_axis_tdata : {net_axis_tdata[63:16],16'h0} ;
								net0_axis_tkeep	<=	crc_rx_en_r ? net_axis_tkeep : {net_axis_tkeep[7:2],2'h0} ;
								net0_axis_tlast	<=	crc_rx_en_r ? 1'b0 : 1'b1 ;
							end
							8'hE0 : begin 
								crc_sta			<=	crc_rx_en_r ? 3 : 0 ;
								actual_crc		<=	{net_axis_tdata[7:0],s_axis_tdata[63:40]} ;
								crc 			<= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),crc,3'b111) ;
								net0_axis_tdata	<=	crc_rx_en_r ? net_axis_tdata : {net_axis_tdata[63:8],8'h0 };
								net0_axis_tkeep	<=	crc_rx_en_r ? net_axis_tkeep : {net_axis_tkeep[7:1],1'b0} ;
								net0_axis_tlast	<=	crc_rx_en_r ? 1'b0 : 1'b1 ;
							end
							8'hF0 : begin 
								crc_sta			<=	crc_rx_en_r ? 3 : 0 ;
								actual_crc		<=	{s_axis_tdata[63:32]} ;
								net0_axis_tdata	<=	crc_rx_en_r ? net_axis_tdata : net_axis_tdata ;
								net0_axis_tkeep	<=	crc_rx_en_r ? net_axis_tkeep : net_axis_tkeep;
								net0_axis_tlast	<=	crc_rx_en_r ? 1'b0 : 1'b1 ;
							end
							8'hF8 : begin 
								crc_sta		<=	3 ;
								actual_crc	<=	{s_axis_tdata[56:24]} ;
							end
							8'hFC : begin 
								crc_sta		<=	3 ;
								actual_crc	<=	{s_axis_tdata[48:16]} ;
							end
							8'hFE : begin 
								crc_sta		<=	3 ;
								actual_crc	<=	{s_axis_tdata[40:8]} ;
							end
							8'hFF : begin 
								crc_sta		<=	3 ;
								actual_crc	<=	{s_axis_tdata[32:0]} ;
							end
							default : ;
						endcase
					end 
					else begin 
						crc <= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),crc,3'b000) ;
					end
				end
			end
			3 : begin 
				crc_sta		<=	0 ;
				case(net_axis_tkeep)
					8'hF8 : begin 
						net0_axis_tvalid	<=	1'b1 ;
						net0_axis_tlast		<=	1'b1 ;
						net0_axis_tdata		<=	crc_rx_en_r ? net_axis_tdata : {net_axis_tdata[63:56],56'h0};
						net0_axis_tkeep		<=	crc_rx_en_r ? net_axis_tkeep : {net_axis_tkeep[7],7'h0} ;
						crc 				<= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),crc,3'b001) ;
					end
					8'hFC : begin 
						net0_axis_tvalid	<=	1'b1 ;
						net0_axis_tlast		<=	1'b1 ;
						net0_axis_tdata		<=	crc_rx_en_r ? net_axis_tdata : {net_axis_tdata[63:48],48'h0};
						net0_axis_tkeep		<=	crc_rx_en_r ? net_axis_tkeep : {net_axis_tkeep[7:6],6'h0} ;
						crc 				<= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),crc,3'b010) ;
					end
					8'hFE : begin 
						net0_axis_tvalid	<=	1'b1 ;
						net0_axis_tlast		<=	1'b1 ;
						net0_axis_tdata		<=	crc_rx_en_r ? net_axis_tdata : {net_axis_tdata[63:40],40'h0};
						net0_axis_tkeep		<=	crc_rx_en_r ? net_axis_tkeep : {net_axis_tkeep[7:5],5'h0} ;
						crc 				<= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),crc,3'b011) ;
					end
					8'hFF : begin 
						net0_axis_tvalid	<=	1'b1 ;
						net0_axis_tlast		<=	1'b1 ;
						net0_axis_tdata		<=	crc_rx_en_r ? net_axis_tdata : {net_axis_tdata[63:32],32'h0};
						net0_axis_tkeep		<=	crc_rx_en_r ? net_axis_tkeep : {net_axis_tkeep[7:4],4'h0} ;
						crc <= next_crc32_data64_be(reverse_8Byte_8b(net_axis_tdata),crc,3'b100) ;
					end
					default : begin 
						net0_axis_tvalid	<=	1'b1 ;
						net0_axis_tlast		<=	1'b1 ;
						net0_axis_tdata		<=	net_axis_tdata	;
						net0_axis_tkeep		<=	net_axis_tkeep	;
					end
				endcase
			end 
			default : ;
		endcase
	end
end


always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		rx_sta			<=	0 ;
		m_axis_tdata	<=	'0 ;
		m_axis_tkeep	<=	'0 ;
		m_axis_tlast	<=	'0 ;
		m_axis_tvalid	<=	'0 ;
		rtag_flag		<=	1'b0 ;
		vlan_flag		<=	1'b0 ;
		axis_tkeep		<=	'0 ;
		axis_tdata		<=	'0 ;
		axis_tlast		<=	'0 ;
		pri_rx_flag		<=	'0 ;
		vlan_rx_en_r	<=	'0 ;
		rtag_rx_en_r	<=	'0 ;
	end 
	else begin 
		m_axis_tvalid	<=	1'b0 ;
		m_axis_tlast	<=	1'b0 ;
		pri_rx_flag		<=	'0 ;
		case(rx_sta)
			0 : begin 
				rtag_flag			<=	1'b0 ;
				vlan_flag			<=	1'b0 ;
				axis_tkeep			<=	'0 ;
				axis_tdata			<=	'0 ;
				axis_tlast			<=	'0 ;
				if(net0_axis_tvalid) begin 
					vlan_rx_en_r	<=	vlan_rx_en ;
					rtag_rx_en_r	<=	rtag_rx_en ;
					m_axis_tdata	<=	net0_axis_tdata	; 
					m_axis_tkeep	<=	net0_axis_tkeep	;
					m_axis_tlast	<=	net0_axis_tlast	;
					m_axis_tvalid	<=	net0_axis_tvalid	;
					rx_sta			<=	net0_axis_tlast ? 0 : 1 ;
				end
			end 
			1 : begin 
				if(net0_axis_tvalid) begin 
					if(net0_axis_tdata[31:16] == 16'h8100) 
						pri_rx_flag[net0_axis_tdata[15:13]]	<=	1'b1 ;
					if((vlan_rx_en_r == 0) & (net0_axis_tdata[31:16] == 16'h8100)) begin 
						m_axis_tkeep	<=	{net0_axis_tkeep[7:4],4'h0} ;
						m_axis_tdata	<=	{net0_axis_tdata[63:32],32'h0} ;
						vlan_flag		<=	1'b1 ;
						if(net0_axis_tlast) begin 
							m_axis_tvalid	<=	1'b1 ;
							m_axis_tlast	<=	net0_axis_tlast ;
						end
					end
					else if((rtag_rx_en_r==0) & (net0_axis_tdata[31:16] == 16'hF1C1)) begin 
						m_axis_tkeep	<=	{net0_axis_tkeep[7:4],4'h0} ;
						m_axis_tdata	<=	{net0_axis_tdata[63:32],32'h0} ;
						rtag_flag		<=	1 ;
						if(net0_axis_tlast) begin 
							m_axis_tvalid	<=	1'b1 ;
							m_axis_tlast	<=	net0_axis_tlast ;
						end
					end
					else begin 
						m_axis_tdata	<=	net0_axis_tdata	; 
						m_axis_tkeep	<=	net0_axis_tkeep	;
						m_axis_tlast	<=	net0_axis_tlast	;
						m_axis_tvalid	<=	net0_axis_tvalid	;
					end
					rx_sta			<=	net0_axis_tlast ? 0 : 2 ;
				end
			end
			2 : begin 
				if(net0_axis_tvalid) begin 
					if(rtag_flag) begin 
						axis_tkeep		<=	{net0_axis_tkeep[1:0],6'h0 } ;
						axis_tdata		<=	{net0_axis_tdata[15:0],48'h0} ;
						axis_tlast		<=	net0_axis_tlast ;
						m_axis_tdata	<=	{m_axis_tdata[63:32],net0_axis_tdata[47:16]} ;
						m_axis_tkeep	<=	{m_axis_tkeep[7:4],net0_axis_tkeep[6:2]} ;
						m_axis_tvalid	<=	1'b1 ;
						m_axis_tlast	<=	net0_axis_tlast ;
						rx_sta			<=	net0_axis_tlast ? 0 : 3 ;
					end
					else if((rtag_rx_en_r==0) & (net0_axis_tdata[63:48] == 16'hF1C1)) begin 
						if(vlan_flag) begin
							axis_tkeep 		<= {m_axis_tkeep[7:4],net0_axis_tkeep[1:0],2'b0} ;
							axis_tdata 		<= {m_axis_tdata[63:32],net0_axis_tdata[15:0],16'h0};
							m_axis_tkeep 	<= {m_axis_tkeep[7:4],net0_axis_tkeep[1:0],2'b0} ;
							m_axis_tdata 	<= {m_axis_tdata[63:32],net0_axis_tdata[15:0],16'h0};
							if(net0_axis_tlast) begin 
								m_axis_tvalid	<=	1'b1 ;
								m_axis_tlast	<=	net0_axis_tlast ;
							end
							rx_sta			<=	net0_axis_tlast ? 0 : 4 ;
						end
						else begin 
							axis_tdata		<=	{net0_axis_tdata[15:0],48'h0};
							axis_tkeep		<= 	{net0_axis_tkeep[1:0],6'h0};
							m_axis_tdata	<=	{net0_axis_tdata[15:0],48'h0};
							m_axis_tkeep	<= 	{net0_axis_tkeep[1:0],6'h0};
							if(net0_axis_tlast) begin 
								m_axis_tvalid	<=	1'b1 ;
								m_axis_tlast	<=	net0_axis_tlast ;
							end
							rx_sta		<=	net0_axis_tlast ? 0 : 3 ;
						end
					end 
					else if(vlan_flag) begin 
						axis_tkeep		<=	{net0_axis_tkeep[3:0],4'h0} ;
						axis_tdata		<=	{net0_axis_tdata[31:0],32'h0} ;
						axis_tlast		<=	net0_axis_tlast ;
						m_axis_tkeep	<=	{m_axis_tkeep[7:4],net0_axis_tkeep[7:4]} ;
						m_axis_tdata	<=	{m_axis_tdata[63:32],net0_axis_tdata[63:32]} ;
						m_axis_tvalid	<=	net0_axis_tvalid	;
						if(net0_axis_tkeep[3:0] == 0) begin 
							m_axis_tlast	<=	1'b1 ;
							rx_sta			<=	0 ;
						end
						rx_sta			<=	5 ;
					end
					else begin 
						m_axis_tdata	<=	net0_axis_tdata	; 
						m_axis_tkeep	<=	net0_axis_tkeep	;
						m_axis_tlast	<=	net0_axis_tlast	;
						m_axis_tvalid	<=	net0_axis_tvalid	;
						rx_sta			<=	net0_axis_tlast ? 0 : 6 ;
					end
				end
			end
			3 : begin 
				if(axis_tlast) begin 
					m_axis_tdata	<=	axis_tdata ;
					m_axis_tkeep	<= 	axis_tkeep ;
					m_axis_tlast	<=	axis_tlast ;
					m_axis_tvalid	<=	1'b1 ;
					rx_sta			<=	0 ;
				end
				else if(net0_axis_tvalid) begin 
					axis_tkeep		<=	{net0_axis_tkeep[1:0],6'h0 } ;
					axis_tdata		<=	{net0_axis_tdata[15:0],48'h0} ;
					axis_tlast		<=	net0_axis_tlast ;
					m_axis_tdata	<=	{axis_tdata[63:48],net0_axis_tdata[63:16]} ;
					m_axis_tkeep	<=	{axis_tkeep[7:6],net0_axis_tkeep[7:2]} ;
					m_axis_tvalid	<=	1'b1 ;
					if(net0_axis_tkeep[1:0] == 0) begin
						m_axis_tlast<=net0_axis_tlast ;
						rx_sta		<=	net0_axis_tlast ? 0 : 3 ;
					end
				end
			end
			4 : begin 
				if(axis_tlast) begin 
					m_axis_tdata	<=	axis_tdata ;
					m_axis_tkeep	<= 	axis_tkeep ;
					m_axis_tlast	<=	axis_tlast ;
					m_axis_tvalid	<=	1'b1 ;
					rx_sta			<=	0 ;
				end
				else if(net0_axis_tvalid) begin 
					axis_tkeep		<=	{net0_axis_tkeep[5:0],2'h0 } ;
					axis_tdata		<=	{net0_axis_tdata[47:0],16'h0} ;
					axis_tlast		<=	net0_axis_tlast ;
					m_axis_tdata	<=	{axis_tdata[63:16],net0_axis_tdata[63:48]} ;
					m_axis_tkeep	<=	{axis_tkeep[7:2],net0_axis_tkeep[7:6]} ;
					m_axis_tvalid	<=	1'b1 ;
					if(net0_axis_tkeep[5:0] == 0) begin
						m_axis_tlast<=net0_axis_tlast ;
						rx_sta		<=	net0_axis_tlast ? 0 : 4 ;
					end
				end
			end
			5 : begin 
				if(axis_tlast) begin 
					m_axis_tdata	<=	axis_tdata ;
					m_axis_tkeep	<= 	axis_tkeep ;
					m_axis_tlast	<=	axis_tlast ;
					m_axis_tvalid	<=	1'b1 ;
					rx_sta			<=	0 ;
				end
				else if(net0_axis_tvalid) begin 
					axis_tkeep		<=	{net0_axis_tkeep[3:0],4'h0} ;
					axis_tdata		<=	{net0_axis_tdata[31:0],32'h0} ;
					axis_tlast		<=	net0_axis_tlast ;
					m_axis_tkeep	<=	{axis_tkeep[7:4],net0_axis_tkeep[7:4]} ;
					m_axis_tdata	<=	{axis_tdata[63:32],net0_axis_tdata[63:32]} ;
					m_axis_tvalid	<=	1'b1	;
					if(net0_axis_tkeep[3:0] == 0) begin
						m_axis_tlast<=net0_axis_tlast ;
						rx_sta		<=	net0_axis_tlast ? 0 : 5 ;
					end
				end
			end
			6 : begin 
				m_axis_tdata	<=	net0_axis_tdata	; 
				m_axis_tkeep	<=	net0_axis_tkeep	;
				m_axis_tlast	<=	net0_axis_tlast	;
				m_axis_tvalid	<=	net0_axis_tvalid	;
				rx_sta			<=	net0_axis_tlast ? 0 : 6 ;
			end
			default : ;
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

assign crc_err = m_axis_tlast ? (ncrc != actual_crc) : 0 ;
// `ifndef SIM_MOD
assign m_axis_tuser = ~crc_err ;
// `else 
// assign m_axis_tuser = 1 ;
// `endif 

generate
	if(0) begin 
ila_0 u_ila_0 (
	.clk(i_clk), // input wire clk
	.probe0({
vlan_rx_en		,
rtag_rx_en		,
s_axis_tvalid	,
s_axis_tkeep	,
s_axis_tlast	,
m_axis_tvalid	,
m_axis_tkeep	,
m_axis_tlast	,
rx_sta	,
crc_sta	,
rtag_flag,
vlan_flag,
net_axis_tkeep	,
net_axis_tlast	,
net0_axis_tvalid,
net0_axis_tkeep	,
net0_axis_tlast	
	}) // input wire [255:0] probe0
);
	end
endgenerate
endmodule
