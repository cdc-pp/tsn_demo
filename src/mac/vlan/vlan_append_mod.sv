`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/21 09:13:39
// Design Name: 
// Module Name: vlan_append_mod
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

import utils_func::*;
import eth_pkg::*;
module vlan_append_mod#(
	parameter							ILA_ENA = 0
)(
	input								wr_clk				,
	input								rd_clk				,
	input								wr_rst				,
	input								rd_rst				,
	input								cnt_rst				,

	input								dscp_pri_flag		,
	output	logic	[11:0]				net_vlan_id_chnl	,
	input			[11:0]				net_vlan_id			,
	output 	logic	[7:0][63:0]			vlan_pritx_count	,
	
	output	logic						s_axis_tready		,	
	input								s_axis_tvalid		,
	input			[127:0]				s_axis_tdata		,
	input			[15:0]				s_axis_tkeep		,	
	input			[VLAN_INFO_BW-1:0]	s_axis_tuser		,
	input								s_axis_tlast		,

	input 								m_axis_sch_tready	,
	output 	logic	 					m_axis_sch_tvalid	,	
	output 	logic	[127:0]				m_axis_sch_tdata	,
	output 	logic	[15:0]				m_axis_sch_tkeep	,
	output 	logic	[RTAG_INFO_BW-1:0]	m_axis_sch_tuser	,
	output 	logic						m_axis_sch_tlast
);

typedef	enum bit[2:0]	{ST_IDLE, ST_VLAN , ST_OS , ST_DIS} STATE;
STATE							st					;
vlan_info						frm_vlan_info_in	;
vlan_info						frm_vlan_info		;
rtag_info						frm_rtag_info		;
logic							dfifo_rden			;
logic			[127:0]			dfifo_tdata			;
logic			[15:0]			dfifo_tkeep			;
logic							dfifo_tlast			;
logic			[VLAN_INFO_BW-1:0]dfifo_tuser		;
logic							dfifo_pfull			;
logic							dfifo_full			;
logic							dfifo_empty			;

logic			[11:0]			socket_chnl			;
logic			[31:0]			data_buf			;
logic			[3:0]			keep_buf			;
logic			[3:0]			chnl_sel			;
logic							dfifo_rvld			;
logic			[31:0]			vlan_info_w			;

logic			[1:0]			step				;
logic			 				chnl_tvalid			;
logic							chnl_tready			;
logic			[127:0]			chnl_tdata			;
logic			[15:0]			chnl_tkeep			;
logic							chnl_tlast			;

assign s_axis_tready 	= (~dfifo_pfull);
assign frm_vlan_info_in	= s_axis_tuser;
assign dfifo_rvld 		= (dfifo_rden & (dfifo_empty==1'b0));
assign vlan_info_w 		= {16'h8100,chnl_sel[2:0],1'b0,net_vlan_id[11:0]};
assign frm_vlan_info	= dfifo_tuser;
																			
assign dfifo_rden 		= ( (((st == ST_VLAN && step < 2'd2) || st==ST_OS ) && chnl_tready) || st == ST_DIS )  && (dfifo_empty==1'b0);
assign net_vlan_id_chnl	= (st == ST_IDLE ) ? frm_vlan_info.dma_chnl : socket_chnl;

assign chnl_tready		= m_axis_sch_tready;
assign m_axis_sch_tvalid= chnl_tvalid;	
assign m_axis_sch_tdata	= chnl_tdata;
assign m_axis_sch_tkeep	= chnl_tkeep;
assign m_axis_sch_tuser	= frm_rtag_info;
assign m_axis_sch_tlast	= chnl_tlast;

always @(posedge rd_clk or posedge rd_rst)begin
	if(rd_rst)
		frm_rtag_info		<= {RTAG_INFO_BW{1'b0}};
	else if(st == ST_IDLE) begin 
		frm_rtag_info.port_inf	<= frm_vlan_info.port_inf	;
		frm_rtag_info.stream_id	<= frm_vlan_info.stream_id	;
		if( dfifo_empty == 1'b0 && (frm_vlan_info.dma_chnl >= TRSPARNT) && chnl_tready && (frm_vlan_info.port_inf.rtag_en | frm_vlan_info.port_inf.vlan_en))
		//按优先级信息写入不同通道,并且VLAN使能或CB使能打开,并且非透传通道
			frm_rtag_info.pri	<= dscp_pri_flag ? dfifo_tdata[7:5] : dfifo_tdata[4:2];
		else 
			frm_rtag_info.pri	<= 3'b0;
	end 
	else 
		frm_rtag_info	<= frm_rtag_info;
end 

always @(posedge rd_clk or posedge rd_rst)begin
	if(rd_rst)begin
		st 					<= ST_IDLE;
		step	 			<= 2'd0;
		socket_chnl			<= 12'd0;
		data_buf		 	<= 32'd0;
		keep_buf		 	<= 4'd0;
		chnl_sel			<= 4'd0;	
		chnl_tvalid			<= 1'd0;
		chnl_tlast          <= 1'd0;
		chnl_tdata			<= 128'd0;		
		chnl_tkeep			<= 16'd0;
	end
	else begin 
		case(st)
			ST_IDLE:begin				
				chnl_tvalid	<= 1'd0;
				chnl_tlast	<= 1'd0;
				step		<= 2'd0;
				socket_chnl	<= frm_vlan_info.dma_chnl;
				if( dfifo_empty == 1'b0 && (frm_vlan_info.dma_chnl < TRSPARNT) && chnl_tready) begin //透传通道全部走优先级0,不加vlan_tag
					chnl_sel	<= 4'd0;
					st 			<= ST_OS ;
				end
				else if( dfifo_empty == 1'b0 && (frm_vlan_info.dma_chnl >= TRSPARNT) && chnl_tready && (frm_vlan_info.port_inf.rtag_en | frm_vlan_info.port_inf.vlan_en)) begin//按优先级信息写入不同通道,并且VLAN使能或CB使能打开
					chnl_sel	<= dscp_pri_flag ? dfifo_tdata[7:5] : dfifo_tdata[4:2];
					st 			<= ST_VLAN;
				end 
				else if( dfifo_empty == 1'b0 && chnl_tready) begin 
					chnl_sel	<= 4'd0;
					st 			<= ST_OS ;
				end
				else 
					st 		<= ST_IDLE;
			end 
			ST_VLAN:begin 
				case(step) 
					2'd0:begin 
						if( dfifo_rvld )begin	
							chnl_tdata				<= {dfifo_tdata[127:32],vlan_info_w};
							chnl_tkeep				<= {dfifo_tkeep[15:4],4'hF};											
							data_buf				<= dfifo_tdata[31:0];
							keep_buf				<= dfifo_tkeep[3:0];
				
							chnl_tvalid			 	<= 1'b1;
							chnl_tlast			 	<= ((dfifo_tkeep[3:0] == 4'b0) && dfifo_tlast);
							
							if( dfifo_tlast)begin
								st 		<= (dfifo_tkeep[3:0] == 4'b0)? ST_IDLE : ST_VLAN;
								step 	<= (dfifo_tkeep[3:0] == 4'b0)? 2'd0 : 2'd2;
							end
							else begin
								st 		<= ST_VLAN;
								step 	<= 2'd1;
							end
						end
						else begin
							chnl_tvalid	<= 1'd0;
							chnl_tlast	<= 1'b0;
							step 		<= 2'd0;							
							st 			<= ST_VLAN;
						end 						
					end 
					2'd1:begin
						if( dfifo_rvld )begin	
							chnl_tdata				<= {data_buf[31:0],dfifo_tdata[127:32]};
							chnl_tkeep				<= {keep_buf[3:0],dfifo_tkeep[15:4]};					
							data_buf				<= dfifo_tdata[31:0];
							keep_buf				<= dfifo_tkeep[3:0];
							
							chnl_tvalid			 	<= 1'b1;
							chnl_tlast			 	<= ((dfifo_tkeep[3:0] == 4'b0) && dfifo_tlast);							
							if( dfifo_tlast)begin
								st 		<= (dfifo_tkeep[3:0] == 4'b0)? ST_IDLE : ST_VLAN;
								step 	<= (dfifo_tkeep[3:0] == 4'b0)? 2'd0 : 2'd2;
							end
							else begin
								st 		<= ST_VLAN;
								step 	<= 2'd1;
							end
						end
						else begin 
							chnl_tvalid	<= 1'd0;
							chnl_tlast	<= 1'b0;
							step 		<= 2'd1;
							st 			<= ST_VLAN;															
						end 
					end
					2'd2:begin 
						chnl_tvalid				<= (|keep_buf[3:0]);
						chnl_tdata				<= {data_buf[31:0],96'b0};						
						chnl_tkeep				<= {keep_buf[3:0],12'b0};									
						chnl_tlast				<= (|keep_buf[3:0]);
						step					<= 2'd0;
						st						<= ST_IDLE;
					end 
				endcase
			end 
			ST_OS:begin 
				chnl_tvalid				<= dfifo_rvld;
				chnl_tdata				<= dfifo_tdata;
				chnl_tkeep				<= dfifo_tkeep;	
				chnl_tlast				<= dfifo_tlast;
				st	<= (dfifo_tlast & dfifo_rvld)? ST_IDLE : ST_OS;			
			end 
			ST_DIS:begin 
				st	<= (dfifo_tlast & dfifo_rvld)? ST_IDLE : ST_DIS;
			end 
		endcase
	end 
end 

afifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (VLAN_INFO_BW+1+16+128			),
    .READ_DATA_WIDTH            (VLAN_INFO_BW+1+16+128			),
    .FIFO_WRITE_DEPTH           (256                            ),
    .PROG_FULL_THRESH           (128                            )
)u_user_txfifo_mod(
    .rst                        (wr_rst                         ),
    .wr_clk                     (wr_clk                        	),
    .rd_clk                     (rd_clk                        	),
    .din                        ({frm_vlan_info_in,s_axis_tlast,s_axis_tkeep,s_axis_tdata}),
    .wr_en                      (s_axis_tvalid/* & s_axis_tready*/  ),
    .rd_en                      (dfifo_rden		               	),
    .dout                       ({dfifo_tuser,dfifo_tlast,dfifo_tkeep,dfifo_tdata}),
    .full                       (dfifo_full						),
    .almost_full                (								),
    .empty                      (dfifo_empty	              	),
    .almost_empty               (								),
    .prog_full                  (dfifo_pfull	             	),
    .rd_data_count              (								),
    .wr_data_count              (								),
    .wr_rst_busy                (								),
    .rd_rst_busy                (								)
);

generate
for(genvar ii=0;ii<8;ii=ii+1)begin
	always @( posedge rd_clk or posedge rd_rst )begin
		if( rd_rst )
			vlan_pritx_count[ii] <= 64'b0;
		else if(cnt_rst)
			vlan_pritx_count[ii] <= 64'b0;
		else begin
			if( chnl_sel == ii && chnl_tvalid && chnl_tlast)
				vlan_pritx_count[ii] <= vlan_pritx_count[ii] + 64'd1;
			else
				vlan_pritx_count[ii] <= vlan_pritx_count[ii];
		end
	end
end
endgenerate

endmodule
