`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/06/18 15:43:10
// Design Name: 
// Module Name: ram_ctrl_mod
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


module ram_ctrl_mod#(
	parameter       CLOCKING_MODE   = "common_clock",
	parameter       RAM_STYLE       = "block",
	parameter       WWIDTH          = 32,
	parameter       RWIDTH          = 32,
	parameter       DEPTH           = 2048,
	parameter       SBYTE_WE        = 0,
	parameter       READ_LATENCY_B  = 1,
	//parameter       ADDR_WIDTH_A    = calc_width(DEPTH)+1 ,
	//parameter       ADDR_WIDTH_B    = calc_width(DEPTH*WWIDTH/RWIDTH) + 1
	parameter       ADDR_WIDTH_A    = $clog2(DEPTH) ,
	parameter       ADDR_WIDTH_B    = $clog2(DEPTH*WWIDTH/RWIDTH)
)(
	input                           rst ,
	input                           clka,
	input   [WWIDTH/8-1:0]          wea ,
	input   [ADDR_WIDTH_A-1:0]      addra,
	input   [WWIDTH-1:0]            dina,

	input                           clkb,
	input   [ADDR_WIDTH_B-1:0]      addrb,
	output  [RWIDTH-1:0]            doutb
);
typedef enum bit[1:0] { ST_IDLE , ST_WR} STATE ;
STATE							st		;
logic   [WWIDTH/8-1:0]          wren	;
logic   [ADDR_WIDTH_A-1:0]      waddr	;
logic   [WWIDTH-1:0]           	wdata	;
logic   [ADDR_WIDTH_A-1:0]      wcnt	;

assign wren 	= (st == ST_IDLE) ? {32{1'b1}} : (SBYTE_WE ? wea : {32{wea[0]}});
assign waddr 	= (st == ST_IDLE) ? wcnt : addra;
assign wdata 	= (st == ST_IDLE) ? {WWIDTH{1'b0}} : dina;

always @(posedge clka or posedge rst)begin
    if(rst) begin
		wcnt	<= {ADDR_WIDTH_A{1'b0}};
		st		<= ST_IDLE;
	end 
	else begin 
		case(st)
			ST_IDLE:begin
				wcnt	<= wcnt + 1'b1;
				if(wcnt >= DEPTH - 1)
					st		<= ST_WR;
				else 
					st		<= ST_IDLE;	
			end 
			ST_WR:begin 
				st		<= ST_WR;
			end 
		endcase
	
	end 
end 

sdpram_ctrl_mod #(
	.CLOCKING_MODE 			(CLOCKING_MODE 				),  
	.RAM_STYLE              (RAM_STYLE                  ),
	.WWIDTH                 (WWIDTH                     ),
	.RWIDTH                 (RWIDTH                     ),
	.DEPTH                  (DEPTH                      ),
	.SBYTE_WE               (SBYTE_WE                   ),
	.READ_LATENCY_B         (READ_LATENCY_B             ),
	.ADDR_WIDTH_A           (ADDR_WIDTH_A               ),
	.ADDR_WIDTH_B           (ADDR_WIDTH_B               )
)u_sdpram_ctrl_mod(
    .rst                    (rst	                    ),
    .clka                   (clka	                    ),
    .wea                    (wren						),
    .addra                  (waddr			            ),
    .dina                   (wdata						),

    .clkb                   (clkb	                    ),
    .addrb                  (addrb		            	),
    .doutb                  (doutb						)
);

endmodule
