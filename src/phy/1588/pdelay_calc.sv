`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/06 11:04:24
// Design Name: 
// Module Name: delay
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

module pdelay_calc #(
	parameter			DEBUG_EN	=		0
)(
    input				i_clk				,
    input    			i_rstn				,

	input 				delay_en			,
	input [47:0]		time_t3t2			,
	input [47:0]		time_t4t1			,

	input [31:0]		weighting_factor_p	, //默认0x0F07_D5FD
	input [31:0]		weighting_factor_n	, //默认0x00F8_2A03
	input [15:0]		weighting_num		, //16次

	output	reg			delay_done_o	,
	output	reg[47:0]	delay_o	
);

typedef enum bit[3:0] { INT_IDLE , INT_ADD , ST0_WAIT , ST0_MULT , ST0_ADD_NOW , ST0_ADD_AVG , ST1_WAIT , ST1_MULT_AVG , ST1_MULT_NOW , ST1_MULT_ADD } DELAY_STATE ;

DELAY_STATE				sta				;

logic	[15:0]			count			;
logic					add_sub			;
logic	[3:0]			calc_wait_cnt	;
logic	[47:0]			sub_out			;
logic	[47:0]			add_a			;
logic	[47:0]			add_b			;
logic	[47:0]			mult_a			;
logic	[31:0]			mult_b			;
logic	[79:0]			mult_p			;
logic	[47:0]			delay_avg		;


always @(posedge i_clk , negedge i_rstn) begin
	if(i_rstn == 0) begin 
		sta				<=	INT_IDLE ;
		count			<=	'0 ;
		delay_done_o	<=	1'b0 ;
		add_a			<=	'0 ;
		add_b			<=	'0 ;
		mult_a			<=	'0 ;
		mult_b			<=	'0 ;
		delay_avg		<=	'0 ;
		add_sub			<=	'0 ;
		delay_o			<=	'0 ;
		calc_wait_cnt	<=	'0 ;
	end
	else begin 
		delay_done_o	<=	1'b0 ;
		case(sta)
			INT_IDLE : begin
				delay_o				<=	'0 ;
				count				<=	'0 ;
				if(delay_en) begin 
					sta				<=	INT_ADD ;
					calc_wait_cnt	<=	'0 ;
					add_a			<=	time_t4t1 ;
					add_b			<=	time_t3t2 ;
					add_sub			<=	0 ;
				end
			end
			INT_ADD : begin 
				calc_wait_cnt		<=	calc_wait_cnt + 1 ;
				if(calc_wait_cnt[2]) begin 
					count			<=	count + 1 ;
					sta				<=	ST0_WAIT ;
					delay_done_o	<=	1'b1 ;
					delay_o			<=	{1'b0,sub_out[47:1]} ;
				end
			end
			ST0_WAIT		: begin
				calc_wait_cnt		<=	'0 ;
				if(delay_en) begin 
					sta				<=	ST0_MULT ;
					mult_a			<=	delay_o ;
					case(count)
						4'h1 		: mult_b	<=	1 ;
						4'h2,4'h3	: mult_b	<=	3 ;
						4'h4,4'h5	,
						4'h6,4'h7	: mult_b	<=	7 ;
						4'h8,4'h9	,
						4'hA,4'hB	,
						4'hc,4'hd	,
						4'he,4'hf	: mult_b	<=	15 ;
						default 	: ;
					endcase
				end
			end
			ST0_MULT		: begin
				calc_wait_cnt		<=	calc_wait_cnt + 1 ;
				if(calc_wait_cnt == 4'hF) begin
					calc_wait_cnt	<=	'0 ;
					add_a			<=	time_t4t1 ;
					add_b			<=	time_t3t2 ;
					add_sub			<=	'0 ;
					delay_avg		<=	mult_p[47:0] ;
					sta				<=	ST0_ADD_NOW ;
				end
			end
			ST0_ADD_NOW		: begin
				calc_wait_cnt		<=	calc_wait_cnt + 1 ;
				if(calc_wait_cnt[2]) begin 
					calc_wait_cnt	<=	'0 ;
					sta				<=	ST0_ADD_AVG ;
					add_a			<=	delay_avg ;
					add_b			<=	{1'b0,sub_out[47:1]} ;
					add_sub			<=	1 ;
				end
			end
			ST0_ADD_AVG		: begin
				calc_wait_cnt		<=	calc_wait_cnt + 1 ;
				if(calc_wait_cnt[2]) begin 
					calc_wait_cnt	<=	'0 ;
					count			<=	count + 1 ;
					delay_done_o	<=	1'b1 ;
					case(count)
						4'h1 		: delay_o	<=	{1'b0,sub_out[47:1]} ;
						4'h2,4'h3	: delay_o	<=	{2'b0,sub_out[47:2]} ;
						4'h4,4'h5	,
						4'h6,4'h7	: delay_o	<=	{3'b0,sub_out[47:3]} ;
						4'h8,4'h9	,
						4'hA,4'hB	,
						4'hc,4'hd	,
						4'he,4'hf	: delay_o	<=	{4'b0,sub_out[47:4]} ;
						default : ;
					endcase
					if(count == (weighting_num-1))
						sta			<=	ST1_WAIT ;
					else 
						sta			<=	ST0_WAIT ;
				end
			end
			ST1_WAIT		: begin
				calc_wait_cnt	<=	'0 ;
				if(delay_en) begin 
					sta			<=	ST1_MULT_AVG ;
					mult_a		<=	delay_o ;
					mult_b		<=	weighting_factor_p ;
					add_a		<=	time_t4t1 ;
					add_b		<=	time_t3t2 ;
					add_sub		<=	'0 ;
				end
			end
			ST1_MULT_AVG	: begin
				calc_wait_cnt	<=	calc_wait_cnt + 1 ;
				if(calc_wait_cnt==4'hf) begin 
					sta			<=	ST1_MULT_NOW ;
					add_a		<=	mult_p[75:28] ;
					add_sub		<=	1 ;
					mult_a		<=	{1'b0,sub_out[47:1]} ;
					mult_b		<=	weighting_factor_n ;
				end
			end 
			ST1_MULT_NOW	: begin
				calc_wait_cnt	<=	calc_wait_cnt + 1 ;
				if(calc_wait_cnt==4'hf) begin 
					sta			<=	ST1_MULT_ADD ;
					add_b		<=	mult_p[75:28] ;
				end
			end 
			ST1_MULT_ADD	: begin
				calc_wait_cnt	<=	calc_wait_cnt + 1 ;
				if(calc_wait_cnt[2]) begin 
					calc_wait_cnt<=	'0 ;
					delay_done_o<=	1'b1 ;
					delay_o		<=	sub_out ;
					sta			<=	ST1_WAIT ;
				end
			end
		endcase
	end
end

ADDSUB_MACRO #(
	.DEVICE					("7SERIES"					),	// Target Device: "7SERIES" 
	.LATENCY				(2							),	// Desired clock cycle latency, 0-2
	.WIDTH					(48							)	// Input / output bus width, 1-48
) ADDSUB_MACRO_inst 		(
	.CARRYOUT				(							),	// 1-bit carry-out output signal
	.RESULT					(sub_out					),	// Add/sub result output, width defined by WIDTH parameter
	.A						(add_a						),	// Input A bus, width defined by WIDTH parameter
	.ADD_SUB				(add_sub					),	// 1-bit add/sub input, high selects add, low selects subtract
	.B						(add_b						),	// Input B bus, width defined by WIDTH parameter
	.CARRYIN				(0							),	// 1-bit carry-in input
	.CE						(1							),	// 1-bit clock enable input
	.CLK					(i_clk						),	// 1-bit clock input
	.RST					(~i_rstn					)	// 1-bit active high synchronous reset
);

mult_32x48 u_mult_32x48 (
	.CLK					(i_clk						),	// input wire CLK
	.A						(mult_a						),	// input wire [47 : 0] A
	.B						(mult_b						),	// input wire [31 : 0] B
	.P						(mult_p						)	// output wire [79 : 0] P
);
`ifndef SIM_ENA
generate
	if(0) begin 
pdelay_calc_ila u_pdelay_calc_ila (
	.clk(i_clk), // input wire clk


	.probe0(delay_en), // input wire [0:0]  probe0  
	.probe1(time_t3t2), // input wire [47:0]  probe1 
	.probe2(time_t4t1), // input wire [47:0]  probe2 
	.probe3(delay_done_o), // input wire [0:0]  probe3 
	.probe4(delay_o	), // input wire [47:0]  probe4 
	.probe5(sta), // input wire [3:0]  probe5 
	.probe6(count), // input wire [15:0]  probe6 
	.probe7(add_sub), // input wire [0:0]  probe7 
	.probe8(calc_wait_cnt), // input wire [3:0]  probe8 
	.probe9 (sub_out), // input wire [47:0]  probe9 
	.probe10(add_a), // input wire [47:0]  probe10 
	.probe11(add_b), // input wire [47:0]  probe11 
	.probe12(mult_a), // input wire [47:0]  probe12 
	.probe13(mult_b), // input wire [31:0]  probe13 
	.probe14(mult_p), // input wire [79:0]  probe14 
	.probe15(delay_avg) // input wire [47:0]  probe15
);
	end
endgenerate
`endif
endmodule