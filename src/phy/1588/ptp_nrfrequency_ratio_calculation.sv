`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_nrfrequency_ratio_calculation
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
module ptp_nrfrequency_ratio_calculation#(
	parameter				DEBUG_EN=	1
)(		
	input					i_clk		,
	input					i_rstn		,

	input					calc_en			,
	input					start			,
	input	[95:0]			Dividend		,
	input	[95:0]			Divisor			,

	output	logic			frequency_done	,
	output	logic[55:0]		frequency_ratio 
);
localparam weighting_factor_p = 56'h0F07_D5FD_0000_00	;
localparam weighting_factor_n = 56'h00F8_2A03_0000_00	;
typedef enum bit[3:0] { 
	ST_IDLE				, 
	ST_WAIT				, 
	ST_DIVIDEND			, 
	ST_DIVISOR			, 
	ST_MULT_DIVIDEND	, 
	ST_MULT_DIVISOR		, 
	ST_AVG_CALC			, 
	ST_AVG_DONE			,
	ST_NEW_CALC			,
	ST_NEW_DONE
} ST_STATE ;
ST_STATE					calc_sta		;
logic		[95:0]			Dividend_0		;
logic		[95:0]			Divisor_0		;
logic		[95:0]			Dividend_N		;
logic		[95:0]			Divisor_N		;
logic		[95:0]			Dividend_N0		;
logic		[95:0]			Divisor_N0		;
logic		[47:0]			mult_A			;
logic		[79:0]			mult_P			;
logic		[3:0]			wait_cnt		;
logic						div_start		;
logic		[95:0]			div_Dividend	;
logic		[95:0]			div_Divisor		;
logic		[55:0]			div_Quotient	;
logic						div_Done		;
logic		[7:0]			init_num		;
logic		[55:0]			mult_A_56		;
logic		[55:0]			mult_B_56		;
logic		[111:0]			mult_P_112		;
logic		[55:0]			frequency_ratio_avg_weight	;
logic		[55:0]			frequency_ratio_new_weight	;

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0)	begin
		Dividend_N		<=	'0 ;
		Divisor_N		<=	'0 ;
		Dividend_N0		<=	'0 ;
		Divisor_N0		<=	'0 ;
		mult_A			<=	'0 ;
		wait_cnt		<=	'0 ;
		div_start		<=	'0 ;
		div_Dividend	<=	'0 ;
		div_Divisor		<=	'0 ;
		frequency_done	<=	'0 ;
		mult_A_56		<=	56'h0 ;
		mult_B_56		<=	56'h0 ;
		init_num		<= 	8'h0 ;
		frequency_ratio <=	56'h10_0000_0000_0000 ;
		calc_sta		<= 	ST_IDLE;
	end
	else begin 
		div_start		<=	1'b0 ;
		frequency_done	<=	1'b0 ;
		case(calc_sta)
			ST_IDLE : begin
				if(start) begin 
					calc_sta	<=	ST_WAIT ;
					Dividend_0	<=	Dividend ;
					Divisor_0	<=	Divisor ;
					init_num	<=	8'h0 ;
				end
			end
			ST_WAIT : begin 
				if(start) begin 
					wait_cnt	<=	'0 ;
					calc_sta	<=	ST_DIVIDEND ;
					Dividend_N	<=	Dividend ;	
					Divisor_N	<=	Divisor	;
					if(init_num[7]) begin 
						Dividend_0	<=	Dividend_N ;
						Divisor_0	<=	Divisor_N ;
					end
					else begin
						init_num	<=	init_num + 1 ;
					end
				end
			end
			ST_DIVIDEND : begin 
				if(Dividend_N <= Dividend_0)
					calc_sta			<=	ST_IDLE ;
				else if(Dividend_N[47:0] < Dividend_0[47:0]) begin 
					calc_sta			<=	ST_DIVISOR ;
					Dividend_N0[95:48]	<=	Dividend_N[95:48]-1-Dividend_0[95:48] ;
					Dividend_N0[47:0]	<=	Dividend_N[47:0] + 48'h3B9A_CA00_0000 - Dividend_0[47:0] ;
				end
				else begin 
					calc_sta			<=	ST_DIVISOR ;
					Dividend_N0			<=	Dividend_N - Dividend_0 ;
				end
			end
			ST_DIVISOR : begin
				if(Divisor_N <= Divisor_0)
					calc_sta			<=	ST_IDLE ;
				else if(Divisor_N[47:0] < Divisor_0[47:0]) begin 
					calc_sta			<=	ST_MULT_DIVIDEND ;
					Divisor_N0[95:48]	<=	Divisor_N[95:48]-1-Divisor_0[95:48] ;
					Divisor_N0[47:0]	<=	Divisor_N[47:0] + 48'h3B9A_CA00_0000 - Divisor_0[47:0] ;
				end
				else begin 
					calc_sta			<=	ST_MULT_DIVIDEND ;
					Divisor_N0			<=	Divisor_N - Divisor_0 ;
				end
			end
			ST_MULT_DIVIDEND : begin
				mult_A							<=	Dividend_N0[95:48] ;
				wait_cnt						<=	wait_cnt	+	1 ;
				if(wait_cnt[3:2] == 2'b11) begin 
					wait_cnt					<=	'0 ;
					calc_sta					<=	ST_MULT_DIVISOR ;
					Dividend_N0[95:16]			<=	mult_P + Dividend_N0[47:16] ;
				end
			end
			ST_MULT_DIVISOR : begin
				mult_A							<=	Divisor_N0[95:48] ;
				wait_cnt						<=	wait_cnt	+	1 ;
				if(wait_cnt[3:2] == 2'b11) begin 
					wait_cnt					<=	'0 ;
					calc_sta					<=	ST_AVG_CALC ;
					Divisor_N0[95:16]			<=	mult_P + Divisor_N0[47:16] ;
				end
			end
			ST_AVG_CALC : begin 
				calc_sta						<=	ST_AVG_DONE ;
				div_start						<=	1'b1 ;	
				div_Dividend					<=	Dividend_N0 ;
				div_Divisor						<=	Divisor_N0 ;
				mult_A_56						<=	frequency_ratio ;
				mult_B_56						<=	weighting_factor_p ;
			end
			ST_AVG_DONE : begin 
				if(div_Done && (div_Quotient[55:44]<12'h101) && (div_Quotient[55:44]>=12'h0FF)) begin 
					calc_sta					<=	init_num[7] ? ST_NEW_CALC : ST_WAIT ;
					frequency_done				<=	~init_num[7] ;
					frequency_ratio				<=	div_Quotient ;
					mult_A_56					<=	div_Quotient ;
					mult_B_56					<=	weighting_factor_n ;
					frequency_ratio_avg_weight	<=	mult_P_112[107:52] ;
				end
				else if(div_Done) begin 
					calc_sta					<=	ST_IDLE ;
				end
			end
			ST_NEW_CALC : begin
				wait_cnt						<=	wait_cnt + 1 ;
				calc_sta						<=	(wait_cnt == 4'hF) ? ST_NEW_DONE : ST_NEW_CALC ;
				frequency_ratio_new_weight		<=	mult_P_112[107:52] ;
			end
			ST_NEW_DONE : begin
				calc_sta						<=	ST_WAIT ;
				frequency_done					<=	1 'b1 ;
				frequency_ratio					<=	(frequency_ratio_avg_weight + frequency_ratio_new_weight)  ;
			end
			default : ;
		endcase
	end
end


mult_32x48 u_mult_32x48 (
	.CLK				(i_clk				),  // input wire CLK
	.A					(mult_A				),	// input wire [47 : 0] A
	.B					(32'h3B9ACA00		),	// input wire [31 : 0] B
	.P					(mult_P				)	// output wire [79 : 0] P
);

mult_56x56 u_mult_56x56 (
	.CLK				(i_clk				), // input wire CLK
	.A					(mult_A_56			), // input wire [55 : 0] A
	.B					(mult_B_56			), // input wire [55 : 0] B
	.P					(mult_P_112			)  // output wire [111 : 0] P
);

nr_96 u_nr_96 (
    .clk				(i_clk				),
    .rst_n				(i_rstn				),

	.nr_computer_ready_i(div_start			),
	.rateRatio			(32'h1000_0000		),

	.time_t2t2			( div_Dividend 		),
	.time_t1t1			( div_Divisor 		),

	.nr_computer_done_o	(div_Done			),
	.nr21				(					),
	.nr12				(div_Quotient		)
);

`ifndef SIM_ENA
generate
	if(DEBUG_EN) begin 
frequency_ratio_calculation_ila u_frequency_ratio_calculation_ila (
	.clk	(i_clk			), // input wire clk
	.probe0(start			), // input wire [0:0]  probe0  
	.probe1(frequency_ratio_avg_weight	), // input wire [95:0]  probe1 
	.probe2(frequency_ratio_new_weight	), // input wire [95:0]  probe2 
	.probe3(frequency_done	), // input wire [0:0]  probe3 
	.probe4(frequency_ratio ), // input wire [31:0]  probe4 
	.probe5 (calc_sta		), // input wire [3:0]  probe5 
	.probe6 (Dividend_0		), // input wire [95:0]  probe6 
	.probe7 (Divisor_0		), // input wire [95:0]  probe7 
	.probe8 (Dividend_N		), // input wire [95:0]  probe8 
	.probe9 (Divisor_N		), // input wire [95:0]  probe9 
	.probe10(Dividend_N0	), // input wire [95:0]  probe10 
	.probe11(Divisor_N0		), // input wire [95:0]  probe11 
	.probe12(init_num		), // input wire [47:0]  probe12 
	.probe13(mult_P			), // input wire [79:0]  probe13 
	.probe14(0	), // input wire [3:0]  probe14 
	.probe15(div_start		), // input wire [0:0]  probe15 
	.probe16(div_Dividend	), // input wire [95:0]  probe16 
	.probe17(div_Divisor	), // input wire [95:0]  probe17 
	.probe18(div_Quotient	), // input wire [31:0]  probe18 
	.probe19(div_Done		) // input wire [0:0]  probe19
);
	end
endgenerate
`endif

endmodule
