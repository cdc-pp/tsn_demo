`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/12/03 17:00:02
// Design Name: 
// Module Name: pri_ctrl_mod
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
module pri_ctrl_mod#(
	parameter 								CHNL	= 8			,
	parameter 								DW		= 128		,
	parameter 								KW		= DW/8		,
	parameter 								ILA_ENA	= 0
)(
	input									sys_clk				,
	input									sys_rst				,

//接收报文 
	output 	logic							s_axis_tready		,
	input 	 								s_axis_tvalid		,
	input 	 		[DW-1:0]				s_axis_tdata		,
	input 	 		[KW-1:0]				s_axis_tkeep		,
	input 	 		pri_info				s_axis_tuser		,
	input 	 								s_axis_tlast		,
//发送报文
	input 			[CHNL-1:0]				m_axis_tready		,
	output 	logic	[CHNL-1:0]				m_axis_tvalid		,
	output 	logic	[CHNL-1:0][DW-1:0]		m_axis_tdata		,
	output 	logic	[CHNL-1:0][KW-1:0]		m_axis_tkeep		,
	output	pctrl_info[CHNL-1:0]			m_axis_tuser		,
	output 	logic	[CHNL-1:0]				m_axis_tlast		,
	
	output	logic	[CHNL-1:0]				sch_tx_en	
);

typedef	enum bit[2:0]	{ST_IDLE, ST_TRANS} STATE;
STATE								st					;
logic								dfifo_rvld			;
logic			[7:0]				chnl_sel			;

logic			[3:0]				addr				;

logic 	 							axis_tvalid_r		;
logic 	 		[DW-1:0]			axis_tdata_r		;
logic 	 		[KW-1:0]			axis_tkeep_r		;
pri_info							axis_tuser_r		;
logic 	 							axis_tlast_r		;

logic 	 							axis_tvalid_2r		;
logic 	 		[DW-1:0]			axis_tdata_2r		;
logic 	 		[KW-1:0]			axis_tkeep_2r		;
pri_info							axis_tuser_2r		;
logic 	 							axis_tlast_2r		;

logic								dfifo_rden			;
logic			[DW-1:0]			dfifo_tdata			;
logic			[KW-1:0]			dfifo_tkeep			;
logic								dfifo_tlast			;
pctrl_info							dfifo_tuser			;
logic								dfifo_pfull			;
logic								dfifo_full			;
logic								dfifo_empty			;

logic 			[CHNL-1:0]			sch_fifo_pfull		;
logic 			[CHNL-1:0]			sch_fifo_pfull2		;

logic			[CHNL-1:0] 			chnl_tvalid			;
logic			[CHNL-1:0]			chnl_tready			;
logic			[CHNL-1:0][DW-1:0]	chnl_tdata			;
logic			[CHNL-1:0][KW-1:0]	chnl_tkeep			;
pctrl_info		[CHNL-1:0]			chnl_tuser			;
logic			[CHNL-1:0]			chnl_tlast			;

pctrl_info                              pctrl_info_data;
assign s_axis_tready 	= (~dfifo_pfull);
assign dfifo_rvld 		= dfifo_rden;																		
assign dfifo_rden 		= (st == ST_TRANS  && chnl_tready[chnl_sel])  && (dfifo_empty==1'b0);

assign pctrl_info_data.port_inf   = axis_tuser_2r.port_inf;
assign pctrl_info_data.pri        = axis_tuser_2r.pri     ;
assign pctrl_info_data.addr       = addr;

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst) begin 
		axis_tvalid_r	<=	1'b0 ;
		axis_tvalid_2r	<=	1'b0 ;
		addr			<=	4'h0 ;
	end 
	else begin 
		addr			<=	s_axis_tlast ? keep2addr(s_axis_tkeep) : addr ;
		axis_tvalid_r	<=	s_axis_tvalid	;
		axis_tdata_r	<=	s_axis_tdata	;
		axis_tkeep_r	<=	s_axis_tkeep	;
		axis_tuser_r	<=	s_axis_tuser	;
		axis_tlast_r	<=	s_axis_tlast	;
		axis_tvalid_2r	<=	axis_tvalid_r	;
		axis_tdata_2r	<=	axis_tdata_r	;
		axis_tkeep_2r	<=	axis_tkeep_r	;
		axis_tuser_2r	<=	axis_tuser_r	;
		axis_tlast_2r	<=	axis_tlast_r	;
	end
end

always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)begin
		st 					<= ST_IDLE;
		chnl_sel			<= 8'd0;	
		chnl_tvalid			<= {CHNL{1'b0}};
		chnl_tlast          <= {CHNL{1'b0}};
		for(integer ii=0;ii<CHNL;ii=ii+1)begin 
			chnl_tdata[ii]	<= {DW{1'b0}};		
			chnl_tkeep[ii]	<= {KW{1'b0}};
			chnl_tuser[ii]	<= {PCTL_INFO_BW{1'b0}};
		end
	end
	else begin 
		case(st)
			ST_IDLE:begin				
				chnl_tvalid		<= {CHNL{1'd0}};
				chnl_tlast		<= {CHNL{1'd0}};

				if(dfifo_empty == 1'b0) begin
					chnl_sel	<= dfifo_tuser.pri;
					st 			<= sch_fifo_pfull[dfifo_tuser.pri] ? ST_IDLE : ST_TRANS;
				end
				else 
					st 			<= ST_IDLE;
			end 
			ST_TRANS:begin 
				chnl_tvalid	[chnl_sel]	<= dfifo_rvld;
				chnl_tdata	[chnl_sel]	<= dfifo_tdata;
				chnl_tkeep	[chnl_sel]	<= dfifo_tkeep;	
				chnl_tuser	[chnl_sel]	<= dfifo_tuser;		
				chnl_tlast	[chnl_sel]	<= dfifo_tlast;
				st	<= (dfifo_tlast & dfifo_rvld)? ST_IDLE : ST_TRANS;			
			end 
		endcase
	end 
end 


sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (PCTL_INFO_BW+1+KW+DW			),
    .READ_DATA_WIDTH            (PCTL_INFO_BW+1+KW+DW			),
    .FIFO_WRITE_DEPTH           (512							),
    .PROG_FULL_THRESH           (210                            )
)u_user_tx0_fifo_mod(
    .rst                        (sys_rst                        ),
    .clk	                    (sys_clk                        ),
    .din                        ({pctrl_info_data,axis_tlast_2r,axis_tkeep_2r,axis_tdata_2r}),
    .wr_en                      (axis_tvalid_2r /*& s_axis_tready*/),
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
// `ifndef SIM_MOD
generate 
	for(genvar i=0;i<CHNL;i++) begin
		axis_fifo_mod u_axis_fifo_mod (
			.wr_rst_busy				(							), 
			.rd_rst_busy				(							), 
			.s_aclk						(sys_clk					), 
			.s_aresetn					(~sys_rst					), 
			.s_axis_tready				(							),
			.s_axis_tdata				(chnl_tdata[i]				),
			.s_axis_tkeep				(chnl_tkeep[i]				),
			.s_axis_tuser				(chnl_tuser[i]				),
			.s_axis_tlast				(chnl_tlast[i]				),
			.s_axis_tvalid				(chnl_tvalid[i]				),
			.m_axis_tready				(m_axis_tready[i]			),
			.m_axis_tdata				(m_axis_tdata[i]			),
			.m_axis_tkeep				(m_axis_tkeep[i]			),
			.m_axis_tuser				(m_axis_tuser[i]			),
			.m_axis_tlast				(m_axis_tlast[i]			),
			.m_axis_tvalid				(m_axis_tvalid[i]			),
			.axis_prog_full				(sch_fifo_pfull[i]			), 
			.axis_prog_empty			(sch_fifo_pfull2[i]			)  
		);
	end
endgenerate

// `else
// xpm_pack_fifo # (
//     .FIFO_TYPE                          ("sync"                    ),
//     .WIDTH                              (64                        ),
//     .DEPTH                              (4096                      ),
//     .UW                                 (PCTL_INFO_BW              ),
//     .PROG_FULL                          (3850                      ),
//     .PROG_EMPTY                         (1600                      ),
//     .FIFO_MEMORY_TYPE                   ("block"                   ) 
//   )
//   xpm_pack_fifo_inst (
//     .s_axis_aclk                        (sys_clk                   ),
//     .s_axis_aresetn                     (~sys_rst                  ),
//     .s_axis_tvalid                      (chnl_tvalid[i]             ),
//     .s_axis_tuser                       (chnl_tuser[i]              ),
//     .s_axis_tlast                       (chnl_tlast[i]              ),
//     .s_axis_tready                      (              ),
//     .s_axis_tdata                       (chnl_tdata[i]              ),
//     .m_axis_aclk                        (m_axis_aclk               ),
//     .m_axis_tvalid                      (m_axis_tvalid             ),
//     .m_axis_tuser                       (m_axis_tuser              ),
//     .m_axis_tlast                       (m_axis_tlast              ),
//     .m_axis_tready                      (m_axis_tready             ),
//     .m_axis_tdata                       (m_axis_tdata              ),

//     .prog_full                          (prog_full                 ),
//     .prog_empty                         (prog_empty                ) 
//   );

// `endif


assign sch_tx_en 	= sch_fifo_pfull2 ;
assign chnl_tready 	= ~sch_fifo_pfull;

function bit[3:0] keep2addr(bit [7:0] keep);
	case (keep)
		8'hFF : keep2addr = 3;
		8'hFE : keep2addr = 4;
		8'hFC : keep2addr = 5;
		8'hF8 : keep2addr = 6;
		8'hF0 : keep2addr = 7;
		8'hE0 : keep2addr = 8;
		8'hC0 : keep2addr = 9;
		8'h80 : keep2addr = 10;
		default : keep2addr = 3 ;
	endcase
endfunction

endmodule
