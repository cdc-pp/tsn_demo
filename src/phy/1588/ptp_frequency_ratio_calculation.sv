`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_frequency_ratio_calculation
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
module ptp_frequency_ratio_calculation#(
	parameter						DEBUG_ENA	=	1	,
	parameter						DOMNUM		=	3	
)(		
	input							i_clk				,
	input							i_rstn				,

	input	[DOMNUM-1:0]			offset_tvalid		, //上级时钟频率修正
	input	[DOMNUM-1:0][31:0]		offset_dat			, //上级时钟频率修正

	input	[DOMNUM-1:0]			nrfrequency_done	, //邻居时钟频率比信息
	input	[DOMNUM-1:0][55:0]		nrfrequency_ratio 	, //邻居时钟频率比信息

	output	logic[DOMNUM-1:0]		frequency_done		, //主从时钟频率比信息
	output	logic[DOMNUM-1:0][55:0]	frequency_ratio	  //主从时钟频率比信息
);

typedef enum bit[3:0] { 
	ST_IDLE ,
	ST_CALC_REQ ,
	ST_CALC_ACK ,
	ST_CALC_DON
} ST_STATE ;

typedef enum bit[2:0] { 
	C_IDLE ,
	C_ADD ,
	C_SUB ,
	C_ACK
} CALC_CTRL_STATE ;

ST_STATE				sta							;

ST_STATE	[2:0]		offset_sta					;
ST_STATE	[2:0]		rate_sta					;
CALC_CTRL_STATE			offset_calc_sta				;
ST_STATE				rate_calc_sta				;
logic	[2:0]			offset_calc_sel				;
logic	[3:0]			offset_calc_wait_cnt		;
logic	[2:0]			rate_calc_sel				;
logic	[3:0]			rate_calc_wait_cnt			;
//打拍寄存器
logic	[2:0]			offset_tvalid_r				;
logic	[2:0][31:0]		offset_dat_r				;

logic	[2:0]			offset_calc_req_mod			; // 0 ：add 1 ：sub
logic	[2:0]			offset_calc_req				;
logic	[2:0]			offset_calc_ack				;

logic	[55:0]			offset_calc_ack_dat			;
logic	[2:0][83:0]		offset_calc_dat 			; //时钟恢复计算前
logic	[2:0][55:0]		offset_act_dat 				; //时钟频率恢复结果

logic	[2:0]			rate_calc_req				;
logic	[2:0]			rate_calc_ack				;
logic	[55:0]			rate_calc_dat				;

logic	[2:0]			nrfrequency_done_r			;
logic	[2:0][55:0]		nrfrequency_ratio_r 		;


//加减法控制器

generate
	for(genvar i=0;i<DOMNUM;i++) begin 
	//打拍
		always_ff @( posedge i_clk , negedge i_rstn ) begin : delay
			if(i_rstn == 0) begin 
				nrfrequency_done_r[i]	<=	'0 ;
				nrfrequency_ratio_r[i]	<=	'0 ;
				offset_dat_r[i]		<=	'0 ;
				offset_tvalid_r[i]	<=	'0 ;
			end
			else begin 
				nrfrequency_done_r[i]	<=	nrfrequency_done[i]	;
				nrfrequency_ratio_r[i]	<=	nrfrequency_ratio[i] ;
				offset_dat_r[i]			<=	offset_dat[i] ;
				offset_tvalid_r[i]		<=	offset_tvalid[i] ;
			end
		end
	//时钟频率修正恢复
		always_ff @( posedge i_clk , negedge i_rstn ) begin : offset
			if(i_rstn == 0) begin 
				offset_calc_req[i]		<=	'0 ;
				offset_act_dat[i]		<=	56'h10_0000_0000_0000 ;
				offset_calc_req_mod[i]	<=	'0 ;
			end
			else begin 
				case(offset_sta[i])
					ST_IDLE : begin 
						if(offset_tvalid_r[i]) begin 
							offset_sta[i]			<= ST_CALC_REQ ;
							offset_calc_req[i]		<= 1'b1 ;
							offset_calc_dat[i]		<= {1'h0,offset_dat_r[i][30:0],52'h0} >> 41 ;
							offset_calc_req_mod[i]	<=	offset_dat_r[i][31] ;
						end
					end
					ST_CALC_REQ : begin 
						if(offset_calc_ack[i]) begin 
							offset_sta[i]			<= ST_IDLE ;
							offset_calc_req[i]		<= 1'b0 ;
							if((offset_calc_ack_dat[55:44] == 12'h100) || (offset_calc_ack_dat[55:44] == 12'h0FF)) begin
								offset_act_dat[i]	<= offset_calc_ack_dat ;
							end
						end
					end
					default : ;
				endcase
			end
		end
	//主从时钟频率计算
		always_ff @( posedge i_clk , negedge i_rstn ) begin 
			if(i_rstn == 0)	begin 
				rate_sta[i]			<=	ST_IDLE ;
				rate_calc_req[i]	<=	'0 ;
				frequency_done[i]	<=	'0 ;
				frequency_ratio[i]	<=	56'h10_0000_0000_0000 ;
			end
			else begin 
				frequency_done[i]	<=	'0 ;
				case(rate_sta[i])
					ST_IDLE : begin 
						if(nrfrequency_done_r[i]) begin 
							rate_calc_req[i]	<=	1 ;
							rate_sta[i]			<=	ST_CALC_REQ ;
						end
					end
					ST_CALC_REQ : begin 
						if(rate_calc_ack[i]) begin 
							rate_calc_req[i]	<=	0 ;
							rate_sta[i]			<=	ST_IDLE ;
							frequency_done[i]	<=	1'b1 ;
							frequency_ratio[i]	<=	rate_calc_dat ;
						end
					end
					default : ;
				endcase
			end
		end
	end
endgenerate


//加减法计算器使用仲裁控制


logic		[55:0]			add_b						;
logic		[55:0]			mult_a						;
logic		[55:0]			mult_b						;
logic		[111:0]			mult_p						;


always_ff @( posedge i_clk , negedge i_rstn ) begin : add_ctrl
	if(i_rstn == 0) begin
		offset_calc_sel		<=	'0 ;
		offset_calc_sta		<=	C_IDLE ;
		add_b				<=	'0 ;
		offset_calc_ack_dat	<=	'0 ;
		offset_calc_ack		<=	'0 ;
	end
	else begin 
		case(offset_calc_sta)
			C_IDLE : begin 
				for(int i=0;i<DOMNUM;i++) begin 
					if(offset_calc_req[i]) begin 
						offset_calc_sta		<=	offset_calc_req_mod[i] ? C_SUB : C_ADD ;
						offset_calc_sel		<=	'0 ;
						offset_calc_sel[i]	<=	1 ;
						add_b				<=	{4'b0,offset_calc_dat[i][51:0]} ;
					end
				end
			end
			C_ADD : begin
				offset_calc_sta			<=	C_ACK ;
				offset_calc_ack			<=	offset_calc_sel ;
				offset_calc_ack_dat		<=	{4'h1,add_b[51:0]} ;
			end
			C_SUB : begin
				offset_calc_ack_dat		<=	56'h10_0000_0000_0000 - add_b ;
				offset_calc_ack			<=	offset_calc_sel ;
				offset_calc_sta			<=	C_ACK ;
			end
			C_ACK : begin
				if((offset_calc_req & offset_calc_sel) == 0) begin 
					offset_calc_sta		<=	C_IDLE ;
					offset_calc_ack		<=	'0 ;
				end
			end
			default : ;
		endcase
	end
end

//乘法器使用仲裁控制

always_ff @( posedge i_clk , negedge i_rstn ) begin : mult_ctrl
	if(i_rstn == 0) begin 
		rate_calc_sel	<=	'0 ;
		rate_calc_ack	<=	'0 ;
		rate_calc_sta	<=	ST_IDLE ;
		mult_a			<=	'0 ;
		mult_b			<=	'0 ;
		rate_calc_dat	<=	'0 ;
		rate_calc_wait_cnt	<=	'0 ;
	end
	else begin
		case(rate_calc_sta)
			ST_IDLE : begin 
				rate_calc_wait_cnt			<=	'0 ;
				for(int i=0;i<DOMNUM;i++) begin 
					if(rate_calc_req[i]) begin 
						rate_calc_sel		<=	'0 ;
						rate_calc_sel[i]	<=	1 ;
						rate_calc_sta		<=	ST_CALC_REQ ;
						mult_a				<=	offset_act_dat[i] ;
						mult_b				<=	nrfrequency_ratio_r[i] ;
					end
				end
			end
			ST_CALC_REQ : begin 
				rate_calc_wait_cnt		<=	rate_calc_wait_cnt + 1 ;
				if(rate_calc_wait_cnt == 4'hf) begin 
					rate_calc_ack		<=	rate_calc_sel ;
					rate_calc_sta		<=	ST_CALC_ACK ;
					rate_calc_dat		<=	mult_a + mult_b - 56'h10_0000_0000_0000;//mult_p[107:52] ; //
					rate_calc_wait_cnt	<=	'0 ;
				end
			end
			ST_CALC_ACK : begin 
				if((rate_calc_req&rate_calc_sel) == 0) begin 
					rate_calc_sta		<=	ST_IDLE ;
					rate_calc_ack		<=	'0 ;
				end
			end
			default : ;
		endcase
	end
end

endmodule