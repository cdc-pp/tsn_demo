`timescale 1ns/1ps

module mult_32x48(
	input wire CLK			,
	input wire [47 : 0] A	,
	input wire [31 : 0] B	,
	output reg [79 : 0] P
);
localparam DELAY_NUM = 8 ;

logic	[79:0]		calc [DELAY_NUM];

always @(posedge CLK) begin 
	calc[0] <= A*B ;
	for(int i=1;i<DELAY_NUM;i++) 
		calc[i] <= calc[i-1] ;
	P <= calc[DELAY_NUM-1] ;
end

endmodule

