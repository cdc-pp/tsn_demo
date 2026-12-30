`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/09/17 10:29:42
// Design Name: 
// Module Name: fram_adjust_mod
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


module fram_adjust_mod#(
	parameter						ILA_ENA = 0			,
	parameter						DA_DW	= 128		,
	parameter						KE_DW	= 16		,
	parameter						USR_DW	= 16		,
	parameter						DLY		= 2
)(                                  
	input							sys_clk				,
	input							sys_rst				,

	input 							uoe_count_clr		,
	output	logic	[63:0]			uoe_dis_count		,

	output 	logic					s_axis_tready		,
	input 							s_axis_tvalid		,
	input 			[DA_DW-1:0]		s_axis_tdata		,
	input 			[KE_DW-1:0]		s_axis_tkeep		,
	input 			[USR_DW-1:0]	s_axis_tuser		,
	input 							s_axis_tlast		,

	input 							m_axis_tready		,
	output 	logic					m_axis_tvalid		,
	output 	logic	[DA_DW-1:0]		m_axis_tdata		,
	output 	logic	[KE_DW-1:0]		m_axis_tkeep		,
	output 	logic	[USR_DW-1:0]	m_axis_tuser		,
	output 	logic					m_axis_tlast
);
typedef enum bit[2:0] {ST_IDLE, ST_DATA, ST_DIS, ST_END} STATE;
STATE							tx_sta				;
logic			[31:0]			delay_cnt			;

assign s_axis_tready 	= (tx_sta == ST_DATA || tx_sta == ST_DIS) ? 1'b1 : 1'b0;
assign m_axis_tvalid  	= (tx_sta == ST_DATA) ? s_axis_tvalid	: 1'b0;
assign m_axis_tdata 	= (tx_sta == ST_DATA) ? s_axis_tdata	: {DA_DW{1'b0}};
assign m_axis_tkeep 	= (tx_sta == ST_DATA) ? s_axis_tkeep	: {KE_DW{1'b0}};
assign m_axis_tuser 	= (tx_sta == ST_DATA) ? s_axis_tuser	: {USR_DW{1'b0}};
assign m_axis_tlast 	= (tx_sta == ST_DATA) ? s_axis_tlast	: 1'b0;

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst) begin 
		delay_cnt	<= 32'd0;
		tx_sta		<= ST_IDLE;
	end 
	else begin 
		case(tx_sta)
			ST_IDLE:begin 
				delay_cnt	<= 32'd1;
				if(s_axis_tvalid & m_axis_tready) 					
					tx_sta	<= ST_DATA;
				else if(s_axis_tvalid)
					tx_sta	<= ST_DIS;
				else  
					tx_sta	<= ST_IDLE; 
			end
			ST_DATA:begin 
				if(s_axis_tready & s_axis_tvalid & s_axis_tlast)  
					tx_sta	<= (DLY > 1) ? ST_END : ST_IDLE; 
				else  
					tx_sta	<= ST_DATA;
			end 
			ST_DIS:begin 
				if(s_axis_tready & s_axis_tvalid & s_axis_tlast)  
					tx_sta	<= (DLY > 1) ? ST_END : ST_IDLE; 
				else  
					tx_sta	<= ST_DIS;
			end 
			ST_END :begin 
				delay_cnt	<= delay_cnt + 32'd1;
				if(delay_cnt + 1 >= DLY)
					tx_sta <= ST_IDLE; 
				else 
					tx_sta <= ST_END; 
			end 
		endcase
	end 
end 

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
        uoe_dis_count <= 64'b0;
    else begin
        if(uoe_count_clr)
            uoe_dis_count <= 64'b0;
        else if(s_axis_tready && s_axis_tvalid && s_axis_tlast && tx_sta == ST_DIS)
            uoe_dis_count <= uoe_dis_count + 1;
        else 
            uoe_dis_count <= uoe_dis_count;
    end
end

`ifndef SIM_MOD
	generate
		if(0)begin
			ila_fram_adjust_mod u_ila_fram_adjust_mod(
				.clk	(sys_clk				),	
				.probe0	({
							s_axis_tready		,
							s_axis_tvalid		,
							s_axis_tdata		,
							s_axis_tkeep		,
							s_axis_tuser		,
							s_axis_tlast		,
							delay_cnt			,
							tx_sta
						})
	
			);
		end
	endgenerate
`endif
endmodule
