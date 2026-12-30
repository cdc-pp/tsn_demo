`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/21 11:21:33
// Design Name: 
// Module Name: sync_data_storage_wrapper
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


module sync_data_storage_wrapper#(
	parameter 							CHNL			= 8		,
	parameter 							ILA_ENA			= 0		,
	parameter 							DW				= 128	,
	parameter 							KW				= DW/8	,
	parameter 							UW				= 16	,	
	parameter 							FIFO_WRITE_DEPTH= 512	,
	parameter 							PROG_FULL_THRESH= 400	,
	parameter 							PROG_EMPTY_THRESH= 10
)(
	input								sys_clk			,
	input								sys_rst			,

	output 	logic	[CHNL-1:0][15:0]	read_cnt		,					
	output 	logic	[CHNL-1:0]			prog_full		,					
	output 	logic	[CHNL-1:0]			prog_full2		,					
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
logic			[CHNL-1:0]			write_en		;
logic			[CHNL-1:0]			read_en			;

generate 
genvar ii;
for(ii = 0;ii < CHNL;ii = ii + 1) begin : data

	assign s_axis_tready[ii] = ~prog_full[ii];
	assign m_axis_tvalid[ii] = ~empty[ii];
	assign write_en[ii]	= s_axis_tvalid[ii];
	assign read_en[ii]	= m_axis_tvalid[ii] & m_axis_tready[ii];
	
	always @(posedge sys_clk or posedge sys_rst)begin
		if(sys_rst)
			read_cnt[ii] =	16'd0; 
		else begin 
			case({read_en[ii],write_en[ii]})
				2'b01	:begin read_cnt[ii] = read_cnt[ii] + 1'b1;end 
				2'b10	:begin read_cnt[ii] = (read_cnt[ii]) ? (read_cnt[ii] - 1'b1) :16'd0;end 
				default	:begin read_cnt[ii] = read_cnt[ii];end 
			endcase
		end 
	end 

	sfifo_ctrl_mod #(
		.WRITE_DATA_WIDTH           (DW+KW+UW+1                     ),
		.READ_DATA_WIDTH            (DW+KW+UW+1                     ),
		.FIFO_WRITE_DEPTH           (FIFO_WRITE_DEPTH               ),
		.PROG_FULL_THRESH           (PROG_FULL_THRESH	            ),
		.PROG_EMPTY_THRESH          (PROG_EMPTY_THRESH	            )
	)u_user_txfifo_mod(
		.rst                        (sys_rst                        ),
		.clk	                    (sys_clk                        ),
		.din                        ({s_axis_tlast[ii],s_axis_tuser[ii],s_axis_tkeep[ii],s_axis_tdata[ii]}),
		.wr_en                      (s_axis_tvalid[ii] /*& s_axis_tready[ii]*/),
		.rd_en                      (m_axis_tready[ii]		    	),
		.dout                       ({m_axis_tlast[ii],m_axis_tuser[ii],m_axis_tkeep[ii],m_axis_tdata[ii]}),
		.full                       (full[ii]						),
		.almost_full                (								),
		.empty                      (empty[ii]			            ),
		.almost_empty               (								),
		.prog_empty                 (prog_full2[ii]					),
		.prog_full                  (prog_full[ii]		            ),
		.rd_data_count              (								),
		.wr_data_count              (								),
		.wr_rst_busy                (								),
		.rd_rst_busy                (								)
	);
end 
endgenerate

endmodule
