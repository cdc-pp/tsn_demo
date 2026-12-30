`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2022/07/12 20:22:28
// Design Name: 
// Module Name: sfifo_ctrl_mod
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


module sfifo_ctrl_mod #(
parameter	READ_MODE = "fwft",
parameter   FIFO_MEMORY_TYPE = "block", // block auto distributed
parameter	WRITE_DATA_WIDTH = 32,
parameter	READ_DATA_WIDTH = 32,
parameter 	FIFO_WRITE_DEPTH = 2048,
parameter 	PROG_FULL_THRESH = 1024,
parameter 	PROG_EMPTY_THRESH = 10,
localparam 	FIFO_READ_DEPTH = FIFO_WRITE_DEPTH*WRITE_DATA_WIDTH/READ_DATA_WIDTH,
localparam 	WR_DATA_COUNT_WIDTH = $clog2(FIFO_WRITE_DEPTH)+1,
localparam 	RD_DATA_COUNT_WIDTH = $clog2(FIFO_READ_DEPTH)+1
)(
input 									rst,
input 									clk,
input [(WRITE_DATA_WIDTH-1):0]			din,
input 									wr_en,
input 									rd_en,
output [(READ_DATA_WIDTH-1):0]			dout,
output 									full,
output 									almost_full,
output 									empty,
output 									almost_empty,
output 									prog_empty,
output 									prog_full,
output[(RD_DATA_COUNT_WIDTH-1):0]		rd_data_count,
output[(WR_DATA_COUNT_WIDTH-1):0]		wr_data_count,
output									wr_rst_busy,
output									rd_rst_busy
);

reg						sys_rst_dly0;
reg						sys_rst_dly1;

localparam FIFO_READ_LATENCY = (READ_MODE == "fwft")? 0 : 1;
localparam PROG_FULL_THRESH_I = (PROG_FULL_THRESH > FIFO_WRITE_DEPTH)? (FIFO_WRITE_DEPTH - 2) : PROG_FULL_THRESH;

always @(posedge clk)begin
	sys_rst_dly0 <= rst;
	sys_rst_dly1 <= sys_rst_dly0;
end
	
xpm_fifo_sync #(
	.DOUT_RESET_VALUE				("0"							), 
	.ECC_MODE						("no_ecc"						), 
    .FIFO_MEMORY_TYPE               (FIFO_MEMORY_TYPE               ),
	.FIFO_READ_LATENCY				(FIFO_READ_LATENCY				), 
	.FIFO_WRITE_DEPTH				(FIFO_WRITE_DEPTH				), 
	.FULL_RESET_VALUE				(0								), 
	.PROG_EMPTY_THRESH				(PROG_EMPTY_THRESH				), 
	.PROG_FULL_THRESH				(PROG_FULL_THRESH_I				), 
	.RD_DATA_COUNT_WIDTH			(RD_DATA_COUNT_WIDTH			), 
	.READ_DATA_WIDTH				(READ_DATA_WIDTH				), 
	.READ_MODE						(READ_MODE						), 
	.USE_ADV_FEATURES				("0707"							), 
	.WAKEUP_TIME					(0								), 
	.WRITE_DATA_WIDTH				(WRITE_DATA_WIDTH				), 
	.WR_DATA_COUNT_WIDTH			(WR_DATA_COUNT_WIDTH			)  
)xpm_fifo_sync_inst (
	.almost_empty					(almost_empty					),   
	.almost_full					(almost_full					),     
	.data_valid						(),       
	.dbiterr						(),             
	.dout							(dout							),                   
	.empty							(empty							),                 
	.full							(full							),                   
	.overflow						(),          
	.prog_empty						(prog_empty						),       
	.prog_full						(prog_full						),        
	.rd_data_count					(rd_data_count					), 
	.rd_rst_busy					(rd_rst_busy					),     
	.sbiterr						(),            
	.underflow						(),         
	.wr_ack							(),               
	.wr_data_count					(wr_data_count					),
	.wr_rst_busy					(wr_rst_busy					),     
	.din							(din							),                    
	.injectdbiterr					(1'b0							), 
	.injectsbiterr					(1'b0							), 
	.rd_en							(rd_en							),                 
	.rst							(sys_rst_dly1					),            
	.sleep							(1'b0							),                 
	.wr_clk							(clk							),               
	.wr_en							(wr_en							)                  
   );

   // End of xpm_fifo_sync_inst instantiation
				
				
endmodule
