`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/06 16:36:33
// Design Name: 
// Module Name: nr21
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// mm
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


 module nr_96 (
    input	    		clk								,
    input    			rst_n							,

	input				nr_computer_ready_i				,
	input [31:0]		rateRatio						,

	input [95:0]		time_t2t2						,
	input [95:0]		time_t1t1						,

	output	reg			nr_computer_done_o				,
	output reg[55:0]	nr21							,	
	output reg[55:0]	nr12								
);

parameter debug_ena = 1'b0			;
parameter SC2NS = 32'd10_0000_0000	;
parameter idle 	= 4'h0				;
parameter st1 	= 4'h1				;
parameter st2 	= 4'h2				;
parameter st3 	= 4'h3				;
parameter st4 	= 4'h4				;
parameter st5 	= 4'h5				;
parameter st6	= 4'h6				;

reg 	[47:0]				t1_sc_reg		;
reg 	[47:0]				rt1_sc_reg		;
			
reg 	[31:0] 				t1_ns_reg		;
reg 	[31:0] 				t2_ns_reg		;
reg 	[31:0] 				rt1_ns_reg		;
reg 	[31:0] 				rt2_ns_reg		;

reg 	[3:0]				st				;
reg 	[2:0] 				cnt				;
reg		[7:0]				cnt_div			;

reg 	[95:0]				sub_t2			;//t2的差
reg 	[95:0]				sub_t1			;//t1的差
wire	[147:0]				sub_t2_l16		;//t2左移12位
wire	[147:0]				sub_t1_l16		;//t1左移12位

reg		[295:0]				dividend_temp1	;
reg		[295:0]				dividend_temp2	;
wire	[243:0]				divisor_temp1 	;
wire	[243:0]				divisor_temp2 	;
reg							a				;
reg 	[95:0]				time_t2t2_dly	;
reg 	[95:0] 				time_t1t1_dly	;

reg		[31:0]				rateRatio_reg	;//把上一节点接受的与主节点的频率比寄存一下。
assign sub_t2_l16 = sub_t2 << 52;
assign sub_t1_l16 = sub_t1 << 52;
assign divisor_temp1 = {sub_t1,148'd0};
assign divisor_temp2 = {sub_t2,148'd0};
reg	[31:0]		av_nr_1			;
reg	[31:0]		av_nr_2			;
reg				av_lock			;
reg [31:0]		old_nr12		;

always@(posedge clk or negedge rst_n)
	if(~rst_n)begin
		t1_ns_reg		<= 32'd0;
		rt1_ns_reg		<= 32'd0;
		t1_sc_reg		<= 48'd0;
		rt1_sc_reg		<= 48'd0;
		av_lock			<= 0 ;
		sub_t1			<= 96'd0;
		sub_t2			<= 96'd0;
		time_t2t2_dly	<= 96'h0 ;
		time_t1t1_dly	<= 96'h0 ;
		dividend_temp1	<= 296'd0;
		dividend_temp2	<= 296'd0;
		nr_computer_done_o <= 1'b1;
		nr21			<= 32'd0;
		nr12			<= 32'h10000000;
		st				<= idle;
		cnt				<= 3'd0;
		cnt_div			<= 8'd0;
		rateRatio_reg	<= 32'h10000000;
		av_nr_1			<= 32'h0 ;
		av_nr_2			<= 32'h0 ;
	end
	else begin
		case(st)
			idle:begin
				cnt						<= 3'd0;
				nr12					<= nr12;
				nr21					<= nr21;
				cnt_div					<= 8'd0;
				sub_t1					<= 96'd0;
				dividend_temp1			<= 296'd0;
				dividend_temp2			<= 296'd0;
				nr_computer_done_o		<= 1'b0;
				if(nr_computer_ready_i != 0)begin
					st					<= st1;
					time_t2t2_dly		<= time_t2t2 ; 
					time_t1t1_dly		<= time_t1t1 ; 
					rateRatio_reg		<= rateRatio ; 
				end
				else begin
					st					<= idle;
					sub_t2				<= 96'd0;
					rateRatio_reg		<= 32'h10000000;
				end
			end
			st1:begin
				st						<= st2;
				sub_t2					<= time_t2t2_dly;
				sub_t1					<= time_t1t1_dly;
			end 
			st2:begin
				st						<= st3;
				dividend_temp1 			<= {148'd0,sub_t1_l16};
				dividend_temp2 			<= {148'd0,sub_t2_l16};
			end
			st3:begin
				if(cnt_div == 8'd149)begin
					nr_computer_done_o	<= 1'b0;
					st					<= st5;
					nr12				<= dividend_temp1[55:0];
					nr21				<= dividend_temp2[123:0];
					cnt_div				<= 8'd0;
				end
				else begin
					st <= st3;
					cnt_div <= cnt_div + 1'b1;
					nr_computer_done_o <= 1'b0;
					if(dividend_temp1[295:148] >= sub_t2 || dividend_temp2[295:148] >= sub_t1)begin
						dividend_temp1 <= (dividend_temp1[295:148] >= sub_t2)?{dividend_temp1-divisor_temp2,1'b1}:{dividend_temp1[294:0],1'b0};
						dividend_temp2 <= (dividend_temp2[295:148] >= sub_t1)?{dividend_temp2-divisor_temp1,1'b1}:{dividend_temp2[294:0],1'b0};
					end
					else begin
						dividend_temp1 <= {dividend_temp1[294:0],1'b0};
						dividend_temp2 <= {dividend_temp2[294:0],1'b0};
					end
				end
			end
			// st4:begin	
			// 	st <= st5;
			// 	nr12 <= (rateRatio_reg >>28)*nr12;
			// end
			st5:begin 
				st <= idle;
				nr_computer_done_o <= 1'b1;
				// nr12 <= ( nr12 + old_nr12) / 2 ;
			end
		endcase
	end	

endmodule
