`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/06/27 14:11:00
// Design Name: 
// Module Name: rtag_append_mod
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

import eth_pkg::*;
module rtag_append_mod#(
	parameter 								ILA_ENA	= 0
)(
	input 									sys_clk				,
	input 									sys_rst				,
	input 									cnt_rst				,

	output	logic	[63:0]					rtag_pritx_count	,

	output	logic							s_axis_tready		,	
	input									s_axis_tvalid		,
	input			[127:0]					s_axis_tdata		,
	input			[15:0]					s_axis_tkeep		,	
	input			[RTAGADD_INFO_BW-1:0]	s_axis_tuser		,
	input									s_axis_tlast		,

	input 									m_axis_tready		,
	output 	logic	 						m_axis_tvalid		,	
	output 	logic	[127:0]					m_axis_tdata		,
	output 	logic	[15:0]					m_axis_tkeep		,
	output 	logic	[RTAGADD_INFO_BW-1:0]	m_axis_tuser		,
	output 	logic							m_axis_tlast
);

typedef	enum bit[2:0]	{ST_IDLE, ST_RTAG , ST_OS, ST_END} STATE;
STATE							st					;
rtagadd_info					frm_txrtagadd_info	;
logic			               	dfifo_rden			;
logic			[127:0]			dfifo_tdata			;
logic			[15:0]			dfifo_tkeep			;
logic							dfifo_tlast			;
logic			[RTAGADD_INFO_BW-1:0]dfifo_tuser		;
logic			               	dfifo_empty			;
logic			               	dfifo_pfull			;
logic			               	dfifo_full			;

logic			[47:0]			data_buf			;
logic			[5:0]			keep_buf			;
logic							dfifo_rvld			;
logic			[47:0]			r_tag_info			;
logic			[15:0]			r_tag_cnt			;

logic			[1:0]			step				;
logic			 				chnl_tvalid			;
logic							chnl_tready			;
logic			[127:0]			chnl_tdata			;
logic			[15:0]			chnl_tkeep			;
logic			[RTAGADD_INFO_BW-1:0]chnl_tuser		;
logic							chnl_tlast			;

assign s_axis_tready	= (~dfifo_pfull);
assign dfifo_rvld		= (dfifo_rden & (dfifo_empty==1'b0));
assign r_tag_info		= {16'hF1C1,16'b0,r_tag_cnt};
assign dfifo_rden 		= ((((st == ST_RTAG && step < 2'd3) || st==ST_OS ) && chnl_tready))  && (dfifo_empty==1'b0);

assign chnl_tready		= m_axis_tready	;
assign m_axis_tvalid	= chnl_tvalid	;
assign m_axis_tdata	    = chnl_tdata	;
assign m_axis_tkeep	    = chnl_tkeep	;
assign m_axis_tuser	    = chnl_tuser	;
assign m_axis_tlast	    = chnl_tlast	;

assign frm_txrtagadd_info	= dfifo_tuser;

always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)
		r_tag_cnt	<= 16'd0;
	else if(st == ST_IDLE)
		r_tag_cnt	<= frm_txrtagadd_info.seq_cnt;
	else 
		r_tag_cnt	<= r_tag_cnt;
end 

always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)begin
		st 					<= ST_IDLE;
		step	 			<= 2'b0;
		data_buf		 	<= 48'd0;
		keep_buf		 	<= 6'd0;
		chnl_tvalid			<= 1'b0;
		chnl_tlast          <= 1'b0;
		chnl_tdata			<= 128'd0;
		chnl_tkeep			<= 16'd0 ;
		chnl_tuser			<= {RTAGADD_INFO_BW{1'd0}};
	end
	else begin 
		case(st)
			ST_IDLE:begin				
				chnl_tvalid	<= 1'b0;
				chnl_tlast	<= 1'b0;
				step		<= 2'b0;
				chnl_tuser	<= dfifo_tuser;
				if(dfifo_empty == 1'b0 && chnl_tready && frm_txrtagadd_info.port_inf.rtag_en == 1'b0)  //余度不使能,不加r_tag
					st 		<= ST_OS ;
				else if( dfifo_empty == 1'b0 && chnl_tready)  
					st		<= ST_RTAG;
				else 
					st 		<= ST_IDLE;
			end 
			ST_RTAG:begin 
				case(step)
					2'd0:begin 
						if( dfifo_rvld )begin	
							chnl_tdata	<= dfifo_tdata;
							chnl_tkeep	<= dfifo_tkeep;
							chnl_tuser	<= dfifo_tuser;
							chnl_tvalid	<= 1'b1;
							chnl_tlast 	<= dfifo_tlast;	
							
							if(dfifo_tlast)begin
								st 		<= ST_END;
								step 	<= 2'd0;
							end
							else begin
								st 		<= ST_RTAG;
								step 	<= 2'd1;
							end
						end
						else begin
							chnl_tvalid	<= 1'b0;
							chnl_tlast	<= 1'b0;
							step 		<= 2'd0;							
							st 			<= ST_RTAG;
						end 					
					end 				
					2'd1:begin 
						if( dfifo_rvld )begin	
							chnl_tdata	<= {r_tag_info,dfifo_tdata[127:48]};
							chnl_tkeep	<= {6'h3F,dfifo_tkeep[15:6]};	
							chnl_tuser	<= dfifo_tuser;
							data_buf	<= dfifo_tdata[47:0];
							keep_buf	<= dfifo_tkeep[5:0];
				
							chnl_tvalid	<= 1'b1;
							chnl_tlast	<= ((dfifo_tkeep[5:0] == 6'b0) && dfifo_tlast);
							
							if(dfifo_tlast)begin
								st 		<= (dfifo_tkeep[5:0] == 6'b0)? ST_END : ST_RTAG;
								step 	<= (dfifo_tkeep[5:0] == 6'b0)? 2'd0 : 2'd3;
							end
							else begin
								st 		<= ST_RTAG;
								step 	<= 2'd2;
							end
						end
						else begin
							chnl_tvalid	<= 1'b0;
							chnl_tlast	<= 1'b0;
							step 		<= 2'd1;							
							st 			<= ST_RTAG;
						end 						
					end 
					2'd2:begin
						if( dfifo_rvld )begin	
							chnl_tdata	<= {data_buf[47:0],dfifo_tdata[127:48]};
							chnl_tkeep	<= {keep_buf[5:0],dfifo_tkeep[15:6]};
							chnl_tuser	<= dfifo_tuser;
							data_buf	<= dfifo_tdata[47:0];
							keep_buf	<= dfifo_tkeep[5:0];
							
							chnl_tvalid	<= 1'b1;
							chnl_tlast	<= ((dfifo_tkeep[5:0] == 6'b0) && dfifo_tlast);	
							
							if(dfifo_tlast)begin
								st 		<= (dfifo_tkeep[5:0] == 6'b0)? ST_END : ST_RTAG;
								step 	<= (dfifo_tkeep[5:0] == 6'b0)? 2'd0 : 2'd3;
							end
							else begin
								st 		<= ST_RTAG;
								step 	<= 2'd2;
							end
						end
						else begin 
							chnl_tvalid	<= 1'b0;
							chnl_tlast	<= 1'b0;
							step 		<= 2'd2;
							st 			<= ST_RTAG;															
						end 
					end
					2'd3:begin 
						chnl_tvalid		<= (|keep_buf[5:0]);
						chnl_tdata		<= {data_buf[47:0],80'b0};						
						chnl_tkeep		<= {keep_buf[5:0],10'b0};					
						chnl_tuser		<= chnl_tuser;									
						chnl_tlast		<= (|keep_buf[5:0]);
						step			<= 2'd0;
						st				<= ST_END;
					end 
				endcase
			end 
			ST_OS:begin 
				chnl_tvalid	<= dfifo_rvld;
				chnl_tdata	<= dfifo_tdata;
				chnl_tkeep	<= dfifo_tkeep;		
				chnl_tuser	<= dfifo_tuser;		
				chnl_tlast	<= dfifo_tlast;
				st			<= (dfifo_tlast & dfifo_rvld)? ST_IDLE : ST_OS;			
			end 
			ST_END:begin  chnl_tvalid <= 1'b0; chnl_tlast	<= 1'b0;st	<= ST_IDLE; end 
			default:begin st	<= ST_IDLE; end 
		endcase
	end 
end 

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (RTAGADD_INFO_BW+1+16+128       ),
    .READ_DATA_WIDTH            (RTAGADD_INFO_BW+1+16+128       ),
    .FIFO_WRITE_DEPTH           (32								),
    .PROG_FULL_THRESH           (12								)
)u_user_tx0_fifo_mod(
    .rst                        (sys_rst                        ),
    .clk	                    (sys_clk                        ),
    .din                        ({s_axis_tuser,s_axis_tlast,s_axis_tkeep,s_axis_tdata}),
    .wr_en                      (s_axis_tvalid /*& s_axis_tready*/),
    .rd_en                      (dfifo_rden               		),
    .dout                       ({dfifo_tuser,dfifo_tlast,dfifo_tkeep,dfifo_tdata}),
    .full                       (dfifo_full						),
    .almost_full                (								),
    .empty                      (dfifo_empty              		),
    .almost_empty               (								),
    .prog_full                  (dfifo_pfull             		),
    .rd_data_count              (								),
    .wr_data_count              (								),
    .wr_rst_busy                (								),
    .rd_rst_busy                (								)
);

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		rtag_pritx_count <= 64'b0;
	else if(cnt_rst)
		rtag_pritx_count <= 64'b0;
	else begin
		if( /*chnl_tready[ii] && */chnl_tvalid && chnl_tlast)
			rtag_pritx_count <= rtag_pritx_count + 64'd1;
		else
			rtag_pritx_count <= rtag_pritx_count;
	end
end

endmodule
