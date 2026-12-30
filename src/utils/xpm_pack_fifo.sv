`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: DEAM
// 
// Create Date:  2025�?3�?27�? 11:53:26
// Design Name: 
// Module Name:   D:\project\LG3103\LG3103.srcs\sources_1\new xpm_pack_fifo
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
module  xpm_pack_fifo #(
	parameter				FIFO_TYPE	= "async", // "0 sync" or "1 async"
	parameter				WIDTH	 	= 32	,
	parameter				UW   	 	= 1  	,
	parameter				KW   	 	= 1  	,
	parameter				DEPTH	 	= 512,
	parameter				PROG_FULL	= DEPTH/4*3,
	parameter				PROG_EMPTY	= DEPTH/4*3,
	parameter				FIFO_MEMORY_TYPE = "auto"  // "0 auto", "1 block", "2 distributed", or "ultra";
)(
	input					s_axis_aclk		,
	input					s_axis_aresetn	,
		
	input					s_axis_tvalid	,	
	input	[UW-1:0]    	s_axis_tuser	,	
	input					s_axis_tlast	,	
	output					s_axis_tready	,
	input	[KW-1:0]		s_axis_tkeep	,	
	input	[WIDTH-1:0]		s_axis_tdata	,	

	input					m_axis_aclk		,
	output					m_axis_tvalid	,	
	output	[UW-1:0]    	m_axis_tuser	,	
	output					m_axis_tlast	,	
	input					m_axis_tready	,	
	output	[KW-1:0]		m_axis_tkeep	,	
	output	[WIDTH-1:0]		m_axis_tdata	,	
	
	output					prog_full		,
	output					prog_empty
);  

wire fifo_empty;
wire fifo_full;
wire fifo_rden ;
wire [UW-1:0] user;
wire last;
wire [KW-1:0] keep;

xpm_fifo_gen #(
	.FIFO_TYPE			(FIFO_TYPE		),//"async", // "sync" or "async"
	.W_WIDTH			(WIDTH+2		),//32	,
	.R_WIDTH			(WIDTH+2		),//32	,
	.DEPTH	 			(DEPTH			),//512,
	.READ_MODE 			("fwft"			),//"std", // "std" or "fwft";
	.FIFO_MEMORY_TYPE	(FIFO_MEMORY_TYPE	), //"auto", "block", "distributed", or "ultra"(sync);
	.PROG_FULL			(DEPTH == 16 ? 10 : PROG_FULL	),//DEPTH/4*3, 最小配�?�?10
	.PROG_EMPTY			(DEPTH == 16 ? 10 : PROG_EMPTY  ) //DEPTH/4, 最小配�?�?10
) u_data (		
	.i_reset_n 			(s_axis_aresetn	),//input					
	.i_wr_clk           (s_axis_aclk	),//input					
	.i_wr_en            (s_axis_tready && s_axis_tvalid),//input					
	.i_din              ({s_axis_tuser,s_axis_tkeep,s_axis_tlast,s_axis_tdata}),//input	[WIDTH-1:0]		
	
	.i_rd_clk           (m_axis_aclk	),//input					
	.i_rd_en            (fifo_rden		),//input					
	.o_dout 		    ({user,keep,last,m_axis_tdata}),//output	[WIDTH-1:0]		
	.o_full             (fifo_full		),//output					
	.o_empty            (fifo_empty		),//output				
	
	.o_prog_full        (prog_full		),//output					
	.o_prog_empty       (prog_empty		),//output					
	.o_al_empty         (				),//output					
	.o_al_full          (				),//output					
	.o_rd_count         (				) //output	[RD_WIDTH-1:0]	
);

wire log_empty;

xpm_fifo_gen #(
	.FIFO_TYPE			(FIFO_TYPE		),//"async", // "sync" or "async"
	.W_WIDTH 			(1				),//32	,
	.R_WIDTH 			(1				),//32	,
	.DEPTH	 			(64				),//512,
	.READ_MODE 			("fwft"			),//"std", // "std" or "fwft";
	.FIFO_MEMORY_TYPE	("distributed"	), //"auto", "block", "distributed", or "ultra"(sync);
	.PROG_FULL			(32				),//DEPTH/4*3, 最小配�?�?10
	.PROG_EMPTY			(10				) //DEPTH/4, 最小配�?�?10
) u_log (		
	.i_reset_n 			(s_axis_aresetn	),//input					
	.i_wr_clk           (s_axis_aclk	),//input					
	.i_wr_en            (s_axis_tready && s_axis_tvalid && s_axis_tlast),//input					
	.i_din              (1'b1			),//input	[WIDTH-1:0]		
	
	.i_rd_clk           (m_axis_aclk	),//input					
	.i_rd_en            (m_axis_tlast && m_axis_tready && m_axis_tvalid		),//input					
	.o_dout 		    (				),//output	[WIDTH-1:0]		
	.o_full             (				),//output					
	.o_empty            (log_empty		),//output				
	
	.o_prog_full        (				),//output					
	.o_prog_empty       (),//output					
	.o_al_empty         (),//output					
	.o_al_full          (),//output					
	.o_rd_count         () //output	[RD_WIDTH-1:0]	
); 



assign m_axis_tvalid = ~log_empty && ~fifo_empty;
assign s_axis_tready = ~fifo_full;
assign m_axis_tuser  = user;
assign m_axis_tkeep  = keep;
// assign m_axis_tuser  = user & m_axis_tvalid;
assign m_axis_tlast  = last & m_axis_tvalid;
assign fifo_rden	 = m_axis_tready && (~log_empty) ;

endmodule

 