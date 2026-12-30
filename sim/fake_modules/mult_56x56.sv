`timescale 1ns/1ps

module mult_56x56(
	input wire CLK			,
	input wire [55 : 0] A	,
	input wire [55 : 0] B	,
	output reg [111 : 0] P
);
localparam DELAY_NUM = 12 ;

logic	[111:0]		calc [DELAY_NUM];

always @(posedge CLK) begin 
	calc[0] <= A*B ;
	for(int i=1;i<DELAY_NUM;i++) 
		calc[i] <= calc[i-1] ;
	P <= calc[DELAY_NUM-1] ;
end

endmodule

