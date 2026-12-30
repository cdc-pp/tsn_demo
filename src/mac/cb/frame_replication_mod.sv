`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/06/27 10:24:59
// Design Name: 
// Module Name: frame_replication_mod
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
module frame_replication_mod#(
	parameter						DW		= 64			,
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk					,
	input 							sys_rst					,
	input 							cnt_rst					,

	input			[1:0]			cfg_txen				,
	input			[1:0]			net_phy_link			,
	output	logic	[63:0]			mac0_tx_cnt				,
	output	logic	[63:0]			mac1_tx_cnt				,

	mac_user_intf.sink				s_axis_intf				,
	mac_user_intf.source			m_axis_intf_c0	        ,
	mac_user_intf.source			m_axis_intf_c1
);

typedef	enum bit[2:0]	{ST_IDLE, ST_TRANS, ST_DIS, ST_END} STATE;
logic			[1:0]			sel_port			;
STATE			                tx_st				;	
rep_info						frm_rep_info		;
logic			               	dfifo_rden			;
logic			[DW-1:0]		dfifo_tdata			;
logic			[DW/8-1:0]		dfifo_tkeep			;
logic							dfifo_tlast			;
logic			[REP_INFO_BW-1:0]dfifo_tuser		;
logic			               	dfifo_empty			;
logic			               	dfifo_pfull			;
logic			               	dfifo_full			;
logic			[1:0]			tx_able				;

assign s_axis_intf.tready	= (~dfifo_pfull);
assign tx_able				= {m_axis_intf_c1.tready,m_axis_intf_c0.tready};
assign dfifo_rden  			= ((tx_st == ST_TRANS || tx_st == ST_DIS) && dfifo_empty == 1'b0);

assign m_axis_intf_c0.tvalid= (sel_port[0] & tx_st == ST_TRANS) ? dfifo_rden : 1'b0;
assign m_axis_intf_c0.tdata	= m_axis_intf_c0.tvalid ? dfifo_tdata : {DW{1'b0}};
assign m_axis_intf_c0.tkeep	= m_axis_intf_c0.tvalid ? dfifo_tkeep : {(DW/8){1'b0}};
assign m_axis_intf_c0.tuser = m_axis_intf_c0.tvalid ? dfifo_tuser : {REP_INFO_BW{1'b0}};
assign m_axis_intf_c0.tlast	= m_axis_intf_c0.tvalid ? dfifo_tlast : 1'b0;

assign m_axis_intf_c1.tvalid= (sel_port[1] & tx_st == ST_TRANS) ? dfifo_rden : 1'b0;
assign m_axis_intf_c1.tdata	= m_axis_intf_c1.tvalid ? dfifo_tdata : {DW{1'b0}};
assign m_axis_intf_c1.tkeep	= m_axis_intf_c1.tvalid ? dfifo_tkeep : {(DW/8){1'b0}};
assign m_axis_intf_c1.tuser = m_axis_intf_c1.tvalid ? dfifo_tuser : {REP_INFO_BW{1'b0}};
assign m_axis_intf_c1.tlast	= m_axis_intf_c1.tvalid ? dfifo_tlast : 1'b0;

assign frm_rep_info		= dfifo_tuser;
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin	
		sel_port	<= 2'b0;
		tx_st		<= ST_IDLE;
    end
    else begin
		case(tx_st)
			ST_IDLE:begin
				if(dfifo_empty == 1'b0 && {frm_rep_info.port_inf.port1_en,frm_rep_info.port_inf.port0_en} == 2'b11) begin 
					sel_port	<= tx_able & net_phy_link & cfg_txen;
					tx_st		<= ST_TRANS;
					if(net_phy_link == 2'b00 || cfg_txen == 2'b00)
						tx_st	<= ST_DIS;
					else if((net_phy_link == 2'b01 && tx_able[0] && cfg_txen[0]) || (net_phy_link == 2'b10 && tx_able[1] && cfg_txen[1]) || (net_phy_link == 2'b11 && tx_able == 2'b11 && cfg_txen == 2'b11))
						tx_st	<= ST_TRANS;
					else 
						tx_st	<= ST_IDLE;	
				end 
				else if(dfifo_empty == 1'b0 && {frm_rep_info.port_inf.port1_en,frm_rep_info.port_inf.port0_en} == 2'b01) begin 
					sel_port	<= 2'b01;
					if(net_phy_link[0] == 1'b0 || cfg_txen[0] == 1'b0)
						tx_st	<= ST_DIS;
					else if(net_phy_link[0] && tx_able[0])
						tx_st	<= ST_TRANS;
					else 
						tx_st	<= ST_IDLE;				
				end 
				else if(dfifo_empty == 1'b0 && {frm_rep_info.port_inf.port1_en,frm_rep_info.port_inf.port0_en} == 2'b10) begin 
					sel_port	<= 2'b10;
					if(net_phy_link[1] == 1'b0 || cfg_txen[1] == 1'b0)
						tx_st	<= ST_DIS;
					else if(net_phy_link[1] && tx_able[1])
						tx_st	<= ST_TRANS;
					else 
						tx_st	<= ST_IDLE;						
				end 
				else begin 
					tx_st		<= ST_IDLE;
					sel_port	<= 2'b00;
				end 
			end  	
			ST_TRANS:begin
				tx_st		<= (dfifo_tlast & dfifo_rden) ? ST_END : ST_TRANS; 					
			end 
			ST_DIS:begin
				tx_st		<= (dfifo_tlast & dfifo_rden) ? ST_END : ST_DIS; 			
			end 
			ST_END:begin 	
				tx_st		<= ST_IDLE;
			end 
        endcase
    end
end	

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (REP_INFO_BW+1+DW/8+DW			),
    .READ_DATA_WIDTH            (REP_INFO_BW+1+DW/8+DW			),
    .FIFO_WRITE_DEPTH           (512							),
    .PROG_FULL_THRESH           (256							)
)u_user_tx0_fifo_mod(
    .rst                        (sys_rst                        ),
    .clk	                    (sys_clk                        ),
    .din                        ({s_axis_intf.tuser,s_axis_intf.tlast,s_axis_intf.tkeep,s_axis_intf.tdata}),
    .wr_en                      (s_axis_intf.tvalid /*& s_axis_intf.tready*/),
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
		mac0_tx_cnt <= 64'b0;
	else if(cnt_rst)
		mac0_tx_cnt <= 64'b0;
	else begin
		if(m_axis_intf_c0.tvalid & m_axis_intf_c0.tlast)
			mac0_tx_cnt <= mac0_tx_cnt + 64'd1;
		else
			mac0_tx_cnt <= mac0_tx_cnt;
	end
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac1_tx_cnt <= 64'b0;
	else if(cnt_rst)
		mac1_tx_cnt <= 64'b0;		
	else begin
		if(m_axis_intf_c1.tvalid & m_axis_intf_c1.tlast)
			mac1_tx_cnt <= mac1_tx_cnt + 64'd1;
		else
			mac1_tx_cnt <= mac1_tx_cnt;
	end
end

endmodule
