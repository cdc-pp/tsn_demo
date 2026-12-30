`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/21 13:48:41
// Design Name: 
// Module Name: arbitrate_tx_mod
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


module arbitrate_tx_mod#(
	parameter 								CHNL	= 8			,
	parameter 								DA_DW	= 128		,
	parameter 								KE_DW	= DA_DW/8	,
	parameter 								USR_DW	= 8			,
	parameter 								ILA_ENA	= 0
)(
	input									sys_clk				,
	input									sys_rst				,
	
	output	logic	[63:0]					arb_tx_count		,
//接收报文 
	output 	logic	[CHNL-1:0]				s_axis_tready		,
	input 			[CHNL-1:0]				s_axis_tvalid		,
	input 			[CHNL-1:0][DA_DW-1:0]	s_axis_tdata		,
	input 			[CHNL-1:0][KE_DW-1:0]	s_axis_tkeep		,
	input 			[CHNL-1:0][USR_DW-1:0]	s_axis_tuser		,
	input 			[CHNL-1:0]				s_axis_tlast		,
//发送报文
	input 									m_axis_tready		,
	output 	logic							m_axis_tvalid		,
	output 	logic	[DA_DW-1:0]				m_axis_tdata		,
	output 	logic	[KE_DW-1:0]				m_axis_tkeep		,
	output 	logic	[USR_DW-1:0]			m_axis_tuser		,
	output 	logic							m_axis_tlast
);

typedef	enum bit[1:0]	{ST_IDLE, ST_TRANS , ST_END} STATE;
STATE							st			;
logic			[3:0]			chnl_num	;

assign m_axis_tvalid= (st == ST_TRANS)?s_axis_tvalid[chnl_num] : 1'b0;	
assign m_axis_tdata	= (st == ST_TRANS)?s_axis_tdata [chnl_num] : {DA_DW{1'b0}};
assign m_axis_tkeep	= (st == ST_TRANS)?s_axis_tkeep [chnl_num] : {KE_DW{1'b0}};
assign m_axis_tuser	= (st == ST_TRANS)?s_axis_tuser [chnl_num] : {USR_DW{1'b0}};
assign m_axis_tlast = (st == ST_TRANS)?s_axis_tlast [chnl_num] : 1'b0;

generate for(genvar ii = 0; ii < CHNL; ii = ii + 1) begin 
	always @(*)begin 
		if(st == ST_TRANS && chnl_num == ii)  
			s_axis_tready[ii] 	= m_axis_tready;
		else 
			s_axis_tready[ii]	= 1'b0;
	end 
end 
endgenerate

always @(posedge sys_clk or posedge sys_rst) begin
	if( sys_rst )begin
		chnl_num		<= 4'b0; 
		st				<= ST_IDLE;	
	end 
	else begin 
		case(st)
			ST_IDLE:begin
				for(integer ii = 0 ;ii < CHNL;ii = ii + 1) begin 			
					if(m_axis_tready & s_axis_tvalid[ii]) begin
						chnl_num			<= ii; 
						st					<= ST_TRANS;
					end 
				end 
			end 
			ST_TRANS:begin 
				if( m_axis_tready & m_axis_tvalid &  m_axis_tlast)begin
					st 				<= ST_END;
				end
				else begin
					st 				<= ST_TRANS;
				end			
			end 
			ST_END:begin 
				chnl_num		<= 4'd0;
				st 				<= ST_IDLE;
			end 
		endcase
	end 
end 

always @( posedge sys_clk or posedge sys_rst )begin
	if( sys_rst )begin
		arb_tx_count <= 64'b0;
	end
	else begin
		if( m_axis_tready && m_axis_tvalid && m_axis_tlast)
			arb_tx_count <= arb_tx_count + 64'd1;
		else
			arb_tx_count <= arb_tx_count;
	end
end

endmodule
