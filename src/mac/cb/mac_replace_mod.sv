`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/05/12 14:13:12
// Design Name: 
// Module Name: mac_replace_mod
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
module mac_replace_mod#(
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk				,
	input 							sys_rst				,
	
	input			[1:0]			port				,
	input			[47:0]			local_mac			,
	input			[47:0]			local_mac_port_mask	,

	mac_user_intf.sink				s_axis_intf			,
	mac_user_intf.source			m_axis_intf	
);

rep_info							frm_rep_info	;
logic			[15:0]				lenth			;
logic			[63:0]				tdata_dly		;

assign frm_rep_info			= s_axis_intf.tuser;
assign s_axis_intf.tready 	= m_axis_intf.tready;
assign m_axis_intf.tvalid	= s_axis_intf.tvalid;
assign m_axis_intf.tkeep    = s_axis_intf.tkeep;
assign m_axis_intf.tuser    = s_axis_intf.tuser;
assign m_axis_intf.tlast    = s_axis_intf.tlast;

always @(*)begin
	if(lenth == 16'd0) begin 
		if({frm_rep_info.port_inf.port1_en,frm_rep_info.port_inf.port0_en} == 2'b11) //余度模式
			m_axis_intf.tdata	= s_axis_intf.tdata[63:0];
		else//独立模式
			m_axis_intf.tdata	= s_axis_intf.tdata[63:0];
			// m_axis_intf.tdata	= {s_axis_intf.tdata[63:16],local_mac[47:32]};
	end 
	else if(lenth == 16'd1) begin 
		if({frm_rep_info.port_inf.port1_en,frm_rep_info.port_inf.port0_en} == 2'b11) //余度模式
			m_axis_intf.tdata	= {s_axis_intf.tdata[63:50],port,s_axis_intf.tdata[47:0]};
		else//独立模式
			m_axis_intf.tdata	= {s_axis_intf.tdata[63:50],port,s_axis_intf.tdata[47:0]};
			// m_axis_intf.tdata	= {local_mac[31:0],s_axis_intf.tdata[31:0]};
	end 
	else 
		m_axis_intf.tdata	= s_axis_intf.tdata;
end 


always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)
		lenth	<= 16'd0;
	else if(m_axis_intf.tvalid & m_axis_intf.tlast)
		lenth	<= 16'd0;
	else if(m_axis_intf.tvalid)
		lenth	<= lenth + 16'd1;
	else 
		lenth	<= lenth;
end

//数据延拍
always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)
		tdata_dly	<= 64'b0 ; 
	else if(s_axis_intf.tvalid) 
		tdata_dly	<= s_axis_intf.tdata;
	else 
		tdata_dly	<= tdata_dly;
end

endmodule
