`timescale 1ns / 100ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 		UESTCOC
// Engineer: 		Deam
// 
// Create Date:     2022�?9�?20�?  10:49:04  
// Design Name:     
// Module Name:     xpm_fifo_gen 
// Project Name: 
// Target Devices: 
// Tool versions: 
// Description: 
//
// Dependencies: 
/*
xpm_fifo_gen #(
	.FIFO_TYPE			(),//"async", // "sync" or "async"
	.W_WIDTH 			(),//32	,
	.R_WIDTH 			(),//32	,
	.DEPTH	 			(),//512,
	.READ_MODE 			(),//"std", // "std" or "fwft";
	.FIFO_MEMORY_TYPE	("auto"	), //"auto", "block", "distributed", or "ultra"(sync);
	.READ_LATENCY       (),//modle dly
	.PROG_FULL			(),//DEPTH/4*3,
	.PROG_EMPTY			() //DEPTH/4,
)u_xpm_fifo_gen(		
	.i_reset_n 			(),//input					
	.i_wr_clk           (),//input					
	.i_wr_en            (),//input					
	.i_din              (),//input	[WIDTH-1:0]		
	.i_rd_clk           (),//input					
	.i_rd_en            (),//input					
	.o_dout 		    (),//output	[WIDTH-1:0]		
	.o_full             (),//output					
	.o_empty            (),//output					
	.o_prog_full        (),//output					
	.o_prog_empty       (),//output					
	.o_al_empty         (),//output					
	.o_al_full          (),//output					
	.o_rd_count         () //output	[RD_WIDTH-1:0]	
);
*/
// Revision: 
// Revision 0.01 - File Created
// Additional Comments: 
//
//////////////////////////////////////////////////////////////////////////////////
module xpm_fifo_gen #(
	parameter				FIFO_TYPE	= "async", // "sync" or "async"
	parameter				W_WIDTH	 	= 32,
	parameter				R_WIDTH	 	= 32,
	parameter				DEPTH	 	= 512,
	parameter				READ_MODE 	= "std", // "std" or "fwft";
	parameter				PROG_FULL	= DEPTH/4*3,
	parameter				PROG_EMPTY	= DEPTH/4,
	parameter				FIFO_MEMORY_TYPE = "auto", // "auto", "block", "distributed", or "ultra";
	parameter				READ_LATENCY = 2, // 2 获得更好的性能
	localparam				WD_WIDTH	= calc_width(DEPTH+1),
	localparam				RD_WIDTH	= calc_width((DEPTH*W_WIDTH)/R_WIDTH)
)(		
	input					i_reset_n,

	input					i_wr_clk,
	input					i_wr_en,
	input	[W_WIDTH-1:0]	i_din,
	
	input					i_rd_clk,
	input					i_rd_en,
	output	[R_WIDTH-1:0]	o_dout,	
	
	output					o_full,
	output					o_empty,
	output					o_prog_full,
	output					o_prog_empty,
	output					o_al_empty,
	output					o_al_full,
	output  [WD_WIDTH-1:0]	o_wr_count,
	output	[RD_WIDTH-1:0]	o_rd_count
);

generate 
	if(FIFO_TYPE == "sync") begin
	reg  [RD_WIDTH-1:0] rd_count;
//####################################################
xpm_fifo_sync # (
	.FIFO_MEMORY_TYPE          	(FIFO_MEMORY_TYPE),	//string; "auto", "block", "distributed", or "ultra";
	.ECC_MODE                  	("no_ecc"		),	//string; "no_ecc" or "en_ecc";
	.FIFO_WRITE_DEPTH          	(DEPTH			),	//positive integer
	.WRITE_DATA_WIDTH          	(W_WIDTH		),	//positive integer
	.READ_DATA_WIDTH           	(R_WIDTH		),	//positive integer
	.WR_DATA_COUNT_WIDTH       	(WD_WIDTH		),	//positive integer
	.RD_DATA_COUNT_WIDTH       	(RD_WIDTH		),	//positive integer
	.PROG_FULL_THRESH          	(PROG_FULL		),	//positive integer
	.PROG_EMPTY_THRESH         	(PROG_EMPTY		),	//positive integer
	.USE_ADV_FEATURES          	("0707"			),	//string; "0000" to "1F1F"; 
	.READ_MODE                 	(READ_MODE		),	//string; "std" or "fwft";
	.FIFO_READ_LATENCY         	(READ_LATENCY	),	//positive integer;
	.DOUT_RESET_VALUE          	("0"			),	//string
	.FULL_RESET_VALUE          	(0				),	//positive integer; 0 or 1
	.WAKEUP_TIME               	(0				)	//positive integer; 0 or 2;
) u_xpm_fifo_sync (	
	.sleep            			(1'b0			),
	.rst              			(~i_reset_n		),
	.wr_clk           			(i_wr_clk		),
	.wr_en            			(i_wr_en		),
	.din              			(i_din			),
	.full             			(o_full			),
	.overflow         			(				),
	.prog_full        			(o_prog_full	),
	.wr_data_count    			(o_wr_count     ),
	.almost_full      			(o_al_full		),
	.wr_ack           			(				),
	.wr_rst_busy      			(				),
	.rd_en            			(i_rd_en		),
	.dout             			(o_dout			),
	.empty            			(o_empty		),
	.prog_empty       			(o_prog_empty	),
	.rd_data_count    			(o_rd_count     ),
	.almost_empty     			(o_al_empty		),
	.data_valid       			(				),
	.underflow        			(				),
	.rd_rst_busy      			(				),
	.injectsbiterr    			(1'b0			),
	.injectdbiterr    			(1'b0			),
	.sbiterr          			(				),
	.dbiterr          			(				)
);

// 原语给出的 rd_data_count 是寄存值（滞后 1 拍）
// IP 额外加的组合逻辑，得到"实时/更精确"的 count
// assign o_rd_count = rd_count + (i_wr_en && !o_full) - (i_rd_en && !o_empty);


//####################################################
end
else if(FIFO_TYPE == "async") begin
//####################################################
xpm_fifo_async # (
	.FIFO_MEMORY_TYPE          	(FIFO_MEMORY_TYPE),	//string; "auto", "block", "distributed", or "ultra";
	.ECC_MODE                  	("no_ecc"		),	//string; "no_ecc" or "en_ecc";
	.FIFO_WRITE_DEPTH          	(DEPTH			),	//positive integer
	.WRITE_DATA_WIDTH          	(W_WIDTH		),	//positive integer
	.READ_DATA_WIDTH           	(R_WIDTH		),	//positive integer
	.WR_DATA_COUNT_WIDTH       	(WD_WIDTH		),	//positive integer
	.RD_DATA_COUNT_WIDTH       	(RD_WIDTH		),	//positive integer
	.PROG_FULL_THRESH          	(PROG_FULL		),	//positive integer
	.PROG_EMPTY_THRESH         	(PROG_EMPTY		),	//positive integer
	.USE_ADV_FEATURES          	("0707"			),	//string; "0000" to "1F1F"; 
	.READ_MODE                 	(READ_MODE		),	//string; "std" or "fwft";
	.FIFO_READ_LATENCY         	(READ_LATENCY	),	//positive integer;
	.DOUT_RESET_VALUE          	("0"			),	//string
	.FULL_RESET_VALUE          	(0				),	//positive integer; 0 or 1
	.RELATED_CLOCKS          	(0				),	//positive integer; 0 or 1
	.CDC_SYNC_STAGES           	(2				),
	.WAKEUP_TIME               	(0				)                 //positive integer; 0 or 2;
) u_xpm_fifo_async (	
	.sleep            			(1'b0			),
	.rst              			(~i_reset_n		),
	.wr_clk           			(i_wr_clk		),
	.rd_clk           			(i_rd_clk		),
	.wr_en            			(i_wr_en		),
	.din              			(i_din			),
	.full             			(o_full			),
	.overflow         			(				),
	.prog_full        			(o_prog_full	),
	.wr_data_count    			(o_wr_count     ),
	.almost_full      			(o_al_full		),
	.wr_ack           			(				),
	.wr_rst_busy      			(				),
	.rd_en            			(i_rd_en		),
	.dout             			(o_dout			),
	.empty            			(o_empty		),
	.prog_empty       			(o_prog_empty	),
	.rd_data_count    			(o_rd_count		),
	.almost_empty     			(o_al_empty		),
	.data_valid       			(				),
	.underflow        			(				),
	.rd_rst_busy      			(				),
	.injectsbiterr    			(1'b0			),
	.injectdbiterr    			(1'b0			),
	.sbiterr          			(				),
	.dbiterr          			(				)
);

//####################################################
end
else begin
	always @( posedge i_wr_clk) 
		$display("fifo type err");

end
//####################################################

endgenerate


function integer calc_width(input integer i0);
	begin
		calc_width = 0;
		
		while(i0>0) begin
			i0 = i0 >> 1;
			calc_width = calc_width + 1;
		end
		calc_width = calc_width - 1;
	end
endfunction

endmodule
