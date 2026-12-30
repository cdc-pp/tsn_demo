`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: gptp_rtc_mod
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
module ptp_rtc_mod#(
	parameter					PORTNUM		= 2			  	
)(
	input						i_clk				,
	input						i_rstn				,
	//
	input						master_en			,
	//时钟配置
	input	 					i_init_en			,
	input	[31:0]				i_init_ns			,
	input	[47:0]				i_inti_sec			,
	//时钟频率
	input	[55:0]				frequency_ratio		,
	//
	input						sync_en				,
	input	[47:0]				sync_ns				,
	input	[47:0]				sync_sec			,
	//
	output	[95:0]				local_rtc			,
	output	[95:0]				ptp_rtc				,
	output 	[95:0]				ptp_rtc_aot			,
	//
	output 						sec_pulse
);

//本地时钟计数器
logic	[2:0]					local_cnt			;
logic	[2:0]					ptp_cnt				;
logic	[111:0]					mult_p				;
logic	[55:0]					mult_B				;
logic	[47:0]					local_sec_reg		;
logic	[47:0]					local_ns_reg		;
logic	[47:0]					ptp_sec_reg			;
logic	[83:0]					ptp_ns_reg			;
//
always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		local_ns_reg		<=	'0 ;
		local_sec_reg		<=	'0 ;
		local_cnt			<=	'0 ;
	end 
	else if(local_cnt == 4) begin 
		local_cnt			<=	0 ;
		local_ns_reg		<=	local_ns_reg + 20'h66668 ;
		if((local_ns_reg + 20'h66668) >= ONE_SEC) begin 
			local_sec_reg	<=	local_sec_reg + 1 ;
			local_ns_reg	<=	local_ns_reg - ONE_SEC + 20'h66668 ;
		end
	end
	else begin 
		local_cnt			<=	local_cnt +1 ;
		local_ns_reg		<=	local_ns_reg + 20'h66666 ;
		if((local_ns_reg + 20'h66666) >= ONE_SEC) begin 
			local_sec_reg	<=	local_sec_reg + 1 ;
			local_ns_reg	<=	local_ns_reg - ONE_SEC + 20'h66666 ;
		end
	end
end

//ptp时钟计数器

always @(posedge i_clk , negedge i_rstn) begin 
	if( i_rstn == 0 ) begin
		ptp_ns_reg	<=	'0 ;
		ptp_sec_reg	<=	'0 ;
		ptp_cnt		<=	'0 ;
	end
	else if( master_en ) begin 
		if(ptp_cnt == 4) begin 
			ptp_cnt			<=	'0 ;
			ptp_ns_reg		<=	ptp_ns_reg + {32'h66668000,24'h0} ;
			if((ptp_ns_reg + {32'h66668000,24'h0}) >= {32'h3B9ACA00,52'h0}) begin 
				ptp_sec_reg	<=	ptp_sec_reg + 1 ;
				ptp_ns_reg	<=	ptp_ns_reg - {32'h3B9ACA00,52'h0} + {32'h66668000,24'h0} ;
			end
		end
		else begin 
			ptp_cnt			<=	ptp_cnt + 1 ;
			ptp_ns_reg		<=	ptp_ns_reg + {32'h66666000,24'h0} ;
			if((ptp_ns_reg + {32'h66666000,24'h0}) >= {32'h3B9ACA00,52'h0}) begin 
				ptp_sec_reg	<=	ptp_sec_reg + 1 ;
				ptp_ns_reg	<=	ptp_ns_reg - {32'h3B9ACA00,52'h0} + {32'h66666000,24'h0} ;
			end
		end
		if(i_init_en) begin 
			ptp_ns_reg		<=	{i_init_ns,52'h0} ;
			ptp_sec_reg		<=	i_inti_sec ;
		end
	end
	else if(sync_en) begin 
		ptp_ns_reg			<=	{sync_ns,36'h0} ;
		ptp_sec_reg			<=	sync_sec ;
	end
	else if((ptp_ns_reg+mult_p[107:52])>={32'h3B9ACA00,52'h0}) begin
		ptp_sec_reg			<=	ptp_sec_reg + 1 ;
		ptp_ns_reg			<=	ptp_ns_reg + mult_p[107:52] - {32'h3B9ACA00,52'h0} ; 
	end
	else begin 
		ptp_ns_reg			<=	ptp_ns_reg + mult_p[107:52] ;
	end
end

//ptp 提前量计算

logic	[47:0]					ptp_sec_reg_aot			;
logic	[59:0]					ptp_ns_reg_aot			;
always @(posedge i_clk , negedge i_rstn) begin 
	if( i_rstn == 0) begin
		ptp_sec_reg_aot	<=	'0 ;
		ptp_ns_reg_aot	<=	'0 ;
	end
	else if(master_en) begin 
		if(ptp_cnt == 4) begin 
			ptp_sec_reg_aot		<=	ptp_sec_reg ;
			ptp_ns_reg_aot		<=	ptp_ns_reg[83:24] + 32'hCCCC_E000 ;
			if((ptp_ns_reg[83:24] + 32'hCCCC_E000) >= {32'h3B9ACA00,28'h0}) begin 
				ptp_sec_reg_aot	<=	ptp_sec_reg + 1 ;
				ptp_ns_reg_aot	<=	ptp_ns_reg[83:24] - {32'h3B9ACA00,28'h0} + 32'hCCCC_E000 ;
			end
		end
		else begin 
			ptp_sec_reg_aot		<=	ptp_sec_reg ;
			ptp_ns_reg_aot		<=	ptp_ns_reg[83:24] + 32'hCCCC_C000 ;
			if((ptp_ns_reg[83:24] + 32'hCCCC_C000) >= {32'h3B9ACA00,28'h0}) begin 
				ptp_sec_reg_aot	<=	ptp_sec_reg + 1 ;
				ptp_ns_reg_aot	<=	ptp_ns_reg[83:24] - {32'h3B9ACA00,28'h0} + 32'hCCCC_C000 ;
			end
		end
	end
	else if((ptp_ns_reg[83:24] + mult_p[107:76] + mult_p[107:76]) >= {32'h3B9ACA00,28'h0}) begin
		ptp_sec_reg_aot			<=	ptp_sec_reg + 1 ;
		ptp_ns_reg_aot			<=	ptp_ns_reg[83:24] + mult_p[107:76] + mult_p[107:76] - {32'h3B9ACA00,28'h0} ; 
	end
	else begin 
		ptp_sec_reg_aot			<=	ptp_sec_reg ;
		ptp_ns_reg_aot			<=	ptp_ns_reg[83:24] + mult_p[107:76] + mult_p[107:76] ;
	end
end

mult_56x56	u_mult_56x56 (
	.CLK					(i_clk						),  // input wire CLK
	.A						(56'h66_6666_6666_6666		),	// input wire [55 : 0] A
	.B						(mult_B						),	// input wire [55 : 0] B
	.P						(mult_p						)   // output wire [111 : 0] P
);


assign local_rtc	= {local_sec_reg,local_ns_reg} ;
assign ptp_rtc		= {ptp_sec_reg,ptp_ns_reg[83:36]} ;
assign ptp_rtc_aot	= {ptp_sec_reg_aot,ptp_ns_reg_aot[59:12]} ;
assign mult_B 		= frequency_ratio ;
assign sec_pulse	= ptp_sec_reg[0] ;

`ifndef SIM_MOD
generate
	if(0) begin 
ila_0 u_ila_0 (
	.clk(i_clk), // input wire clk
	.probe0({
	master_en,
	ptp_ns_reg ,
	frequency_ratio,
	sync_en		,
	sync_ns		
	}) // input wire [255:0] probe0
);

	end
endgenerate
`endif
endmodule