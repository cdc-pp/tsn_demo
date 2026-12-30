`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/06/27 17:15:14
// Design Name: 
// Module Name: frame_elimination_mod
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
module frame_elimination_mod#(
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk					,
	input 							sys_rst					,
	input 							cnt_rst					,

	output	logic	[63:0]			cb_rx_count				,

	mac_user_intf.sink				s_axis_intf_c0			,
	mac_user_intf.sink				s_axis_intf_c1			,
	mac_user_intf.source			m_axis_intf
);

typedef	enum bit[2:0]	{ST_IDLE, ST_TRANS0, ST_TRANS1, ST_END} STATE;
logic							set_chnl			;
logic							s_axis_tsof_c0		;
logic							s_axis_tsof_c1		;
STATE							st					;

assign s_axis_intf_c0.tready = (set_chnl == 1'b0 && st != ST_END) ? m_axis_intf.tready : 1'b0;
assign s_axis_intf_c1.tready = (set_chnl == 1'b1 && st != ST_END) ? m_axis_intf.tready : 1'b0;

assign m_axis_intf.tvalid 	= (set_chnl == 1'b0) ? (s_axis_intf_c0.tvalid & s_axis_intf_c0.tready): (s_axis_intf_c1.tvalid & s_axis_intf_c1.tready);	
assign m_axis_intf.tdata	= (set_chnl == 1'b0) ? s_axis_intf_c0.tdata	: s_axis_intf_c1.tdata	;	  
assign m_axis_intf.tkeep	= (set_chnl == 1'b0) ? s_axis_intf_c0.tkeep	: s_axis_intf_c1.tkeep	;	 
assign m_axis_intf.tuser	= (set_chnl == 1'b0) ? s_axis_intf_c0.tuser	: s_axis_intf_c1.tuser	;	 
assign m_axis_intf.tlast  	= (set_chnl == 1'b0) ? s_axis_intf_c0.tlast	: s_axis_intf_c1.tlast	;	 

//确保cb切换时是完整帧
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
		s_axis_tsof_c0	<= 1'b1;
	else if(s_axis_intf_c0.tvalid & s_axis_intf_c0.tready & s_axis_intf_c0.tlast)
		s_axis_tsof_c0	<= 1'b1;
	else if(s_axis_intf_c0.tvalid & s_axis_intf_c0.tready)
		s_axis_tsof_c0	<= 1'b0;
	else 
		s_axis_tsof_c0	<= s_axis_tsof_c0;
end 

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
		s_axis_tsof_c1	<= 1'b1;
	else if(s_axis_intf_c1.tvalid & s_axis_intf_c1.tready & s_axis_intf_c1.tlast)
		s_axis_tsof_c1	<= 1'b1;
	else if(s_axis_intf_c1.tvalid & s_axis_intf_c1.tready)
		s_axis_tsof_c1	<= 1'b0;
	else 
		s_axis_tsof_c1	<= s_axis_tsof_c1;
end 

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
		set_chnl	<= 1'b0;
		st			<= ST_IDLE;
    end
    else begin
		case(st)
			ST_IDLE:begin
				if( s_axis_intf_c0.tvalid && s_axis_tsof_c0 == 1'b1 && set_chnl == 0 && m_axis_intf.tready == 1'b1)//选择物理通道0				
					st			<= ST_TRANS0;
				else if(s_axis_intf_c1.tvalid && s_axis_tsof_c1 == 1'b1 && set_chnl == 1 && m_axis_intf.tready == 1'b1)//选择物理通道1	
					st			<= ST_TRANS1;
				else begin
					set_chnl	<= ~set_chnl;
					st			<= ST_IDLE;
				end 				
			end
			ST_TRANS0:begin
				if(s_axis_intf_c0.tlast & s_axis_intf_c0.tvalid & s_axis_intf_c0.tready)  
					st		<= ST_END;
				else  
					st		<= ST_TRANS0;
			end 
			ST_TRANS1:begin
				if(s_axis_intf_c1.tlast & s_axis_intf_c1.tvalid & s_axis_intf_c1.tready)  
					st		<= ST_END;
				else  
					st		<= ST_TRANS1;
			end
			ST_END:begin 
				set_chnl	<= ~set_chnl;
				st			<= ST_IDLE;
			end 
        endcase
    end
end	

//_______________________________________________________rx_count_________________________________________________
always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		cb_rx_count <= 64'b0;
	else if(cnt_rst)
		cb_rx_count <= 64'b0;
	else begin
		if( m_axis_intf.tvalid & m_axis_intf.tlast)
			cb_rx_count <= cb_rx_count + 64'd1;
		else
			cb_rx_count <= cb_rx_count;
	end
end

endmodule
