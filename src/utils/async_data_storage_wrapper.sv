`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/21 11:21:33
// Design Name: 
// Module Name: async_data_storage_wrapper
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


module async_data_storage_wrapper#(
	parameter 							CHNL	= 8				,
	parameter 							ILA_ENA	= 0				,
	parameter 							DW		= 128			,
	parameter 							KW		= DW/8			,
	parameter 							UW		= 16			,
	parameter 							FIFO_WRITE_DEPTH= 512	,
	parameter 							PROG_FULL_THRESH= 400	
)(
	input								wr_clk			,
	input								rd_clk			,
	input								sys_rst			,
	
	output	logic	[CHNL-1:0]			prog_full		,
	output 	logic	[CHNL-1:0]			s_axis_tready	,				
	input 			[CHNL-1:0]			s_axis_tvalid	,				
	input 			[CHNL-1:0][DW-1:0]	s_axis_tdata	,				
	input 			[CHNL-1:0][KW-1:0]	s_axis_tkeep	,				
	input 			[CHNL-1:0][UW-1:0]	s_axis_tuser	,				
	input 			[CHNL-1:0]			s_axis_tlast	,				

	input 			[CHNL-1:0]			m_axis_tready	,				
	output 	logic	[CHNL-1:0]			m_axis_tvalid	,				
	output 	logic	[CHNL-1:0][DW-1:0]	m_axis_tdata	,				
	output 	logic	[CHNL-1:0][KW-1:0]	m_axis_tkeep	,				
	output 	logic	[CHNL-1:0][UW-1:0]	m_axis_tuser	,				
	output 	logic	[CHNL-1:0]			m_axis_tlast					
);   

logic			[CHNL-1:0]			empty			;
logic			[CHNL-1:0]			full			;

generate 
genvar ii;
for(ii = 0;ii < CHNL;ii = ii + 1) begin : data

	assign s_axis_tready[ii] = ~prog_full[ii];
	assign m_axis_tvalid[ii] = ~empty[ii];

	afifo_ctrl_mod #(
		.WRITE_DATA_WIDTH           (DW+KW+UW+1                 	),
		.READ_DATA_WIDTH            (DW+KW+UW+1                 	),
		.FIFO_WRITE_DEPTH           (FIFO_WRITE_DEPTH				),
		.PROG_FULL_THRESH           (PROG_FULL_THRESH				)
	)u_user_txfifo_mod(
		.rst                        (sys_rst                        ),
		.wr_clk	                    (wr_clk                         ),
		.rd_clk	                    (rd_clk                         ),
		.din                        ({s_axis_tlast[ii],s_axis_tuser[ii],s_axis_tkeep[ii],s_axis_tdata[ii]}),
		.wr_en                      (s_axis_tvalid[ii] /*& s_axis_tready[ii]*/),
		.rd_en                      (m_axis_tready[ii]		    	),
		.dout                       ({m_axis_tlast[ii],m_axis_tuser[ii],m_axis_tkeep[ii],m_axis_tdata[ii]}),
		.full                       (full[ii]						),
		.almost_full                (								),
		.empty                      (empty[ii]			            ),
		.almost_empty               (								),
		.prog_full                  (prog_full[ii]		            ),
		.rd_data_count              (								),
		.wr_data_count              (								),
		.wr_rst_busy                (								),
		.rd_rst_busy                (								)
	);
end 
endgenerate

endmodule
