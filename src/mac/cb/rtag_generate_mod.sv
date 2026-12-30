`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/05/11 14:11:00
// Design Name: 
// Module Name: rtag_generate_mod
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
import oc_crc_func::*;
module rtag_generate_mod#(
	parameter 						ILA_ENA		= 0
)(
	input 							sys_clk				,
	input 							sys_rst				,

	mac_user_intf.sink				s_axis_intf			,
	mac_user_intf.source			m_axis_intf	
);

mac_user_intf#(.UW(RTAG_INFO_BW))	s_axis_intf_dly()	;
rtag_info							frm_rtag_info		;
rtag_info							frm_rtag_info_dly	;
rtagadd_info						frm_rtagadd_info	;
logic								s_axis_sof_dly		;
logic			[15:0]				cb_cnt				;
logic								ram_wren			;
logic			[15:0]				ram_waddr			;
logic			[15:0]				ram_wdata			;
logic			[15:0]				ram_raddr			;
logic			[15:0]				ram_rdata			;

assign s_axis_intf.tready	= m_axis_intf.tready;


//与s_axis_intf同步
assign frm_rtag_info	= s_axis_intf.tuser;
assign ram_raddr		=  frm_rtag_info.stream_id;

//与s_axis_intf_dly[0]同步
assign frm_rtag_info_dly	= s_axis_intf_dly.tuser;
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
		s_axis_sof_dly	<= 1'b1;
	else if(s_axis_intf_dly.tvalid)
		s_axis_sof_dly	<= s_axis_intf_dly.tlast;
	else 
		s_axis_sof_dly	<= s_axis_sof_dly;
end 

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
		cb_cnt	<= 16'd0;
	else if(s_axis_sof_dly & s_axis_intf_dly.tvalid)
		cb_cnt	<= ram_rdata;
	else
		cb_cnt	<= cb_cnt;
end 		

assign ram_wren				= s_axis_sof_dly & frm_rtag_info_dly.port_inf.rtag_en & s_axis_intf_dly.tvalid;
assign ram_waddr 			= frm_rtag_info_dly.stream_id;
assign ram_wdata			= ram_wren ? (ram_rdata + 16'b1): 16'd0;

assign m_axis_intf.tvalid	= s_axis_intf_dly.tvalid;
assign m_axis_intf.tdata	= s_axis_intf_dly.tdata;
assign m_axis_intf.tkeep    = s_axis_intf_dly.tkeep;
assign m_axis_intf.tuser    = frm_rtagadd_info;
assign m_axis_intf.tlast    = s_axis_intf_dly.tlast;

always @(*)begin
	frm_rtagadd_info.port_inf	= frm_rtag_info_dly.port_inf	;
	frm_rtagadd_info.pri		= frm_rtag_info_dly.pri			;
	if(ram_wren)
		frm_rtagadd_info.seq_cnt	= ram_rdata;
	else  
		frm_rtagadd_info.seq_cnt	= cb_cnt;
end 

//数据流延拍
always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)begin
		s_axis_intf_dly.tvalid	<= 1'b0 ;
		s_axis_intf_dly.tdata	<= '0;
		s_axis_intf_dly.tkeep	<= '0;
		s_axis_intf_dly.tuser	<= '0;
		s_axis_intf_dly.tlast	<= 1'b0;
	end 
	else if(s_axis_intf.tvalid)begin 
		s_axis_intf_dly.tvalid	<= s_axis_intf.tvalid	;
		s_axis_intf_dly.tdata	<= s_axis_intf.tdata	;
		s_axis_intf_dly.tkeep	<= s_axis_intf.tkeep	;
		s_axis_intf_dly.tuser	<= s_axis_intf.tuser	;
		s_axis_intf_dly.tlast	<= s_axis_intf.tlast	;
	end
	else begin 
		s_axis_intf_dly.tvalid	<= 1'b0 ;
		s_axis_intf_dly.tdata	<= s_axis_intf.tdata	;
		s_axis_intf_dly.tkeep	<= s_axis_intf.tkeep	;
		s_axis_intf_dly.tuser	<= s_axis_intf.tuser	;
		s_axis_intf_dly.tlast	<= s_axis_intf.tlast	;
	end 
end

ram_ctrl_mod #(
	.WWIDTH                 (16                        	),
	.RWIDTH                 (16                        	),
	.DEPTH                  (TSTRM						),
	.READ_LATENCY_B         (1                          )
)u_ram_init_time(
	.rst                    (sys_rst                    ),
	.clka                   (sys_clk                    ),
	.wea                    (ram_wren	             	),
	.addra                  (ram_waddr[TSTRM_DW-1:0]	),
	.dina                   (ram_wdata					),

	.clkb                   (sys_clk                    ),
	.addrb                  (ram_raddr[TSTRM_DW-1:0]	),
	.doutb                  (ram_rdata					)
);

endmodule
