`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/06/30 17:05:39
// Design Name: 
// Module Name: rtag_delect_mod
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
module rtag_delect_mod#(
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk				,
	input 							sys_rst				,

	mac_user_intf.sink				s_axis_intf			,
	mac_user_intf.source			m_axis_intf
);

typedef	enum bit[1:0]	{ST_IDLE, ST_RTAG , ST_OS} STATE;
STATE								st					;
logic			[1:0]				step				;
logic			[207:0]				data_buf			;
logic			[25:0]				keep_buf			;

logic								dertag_axis_tready	;
logic								dertag_axis_tvalid	;
logic			[255:0]				dertag_axis_tdata	;
logic			[31:0]				dertag_axis_tkeep	;
logic			[ETH_INFO_BW-1:0]	dertag_axis_tuser	;
logic								dertag_axis_tlast	;

assign s_axis_intf.tready	= (((st == ST_RTAG && step < 2'd1) || st == ST_OS || st == ST_IDLE) && dertag_axis_tready);
assign dertag_axis_tready	= m_axis_intf.tready;
assign m_axis_intf.tvalid	= dertag_axis_tvalid;	
assign m_axis_intf.tdata	= dertag_axis_tdata;	
assign m_axis_intf.tkeep	= dertag_axis_tkeep;	
assign m_axis_intf.tuser	= dertag_axis_tuser;	
assign m_axis_intf.tlast	= dertag_axis_tlast;	

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)begin
		data_buf			<= 208'd0;	
		keep_buf			<= 26'd0;	
		step				<= 2'd0;	
		dertag_axis_tvalid	<= 1'b0;
		dertag_axis_tdata	<= 256'd0;
		dertag_axis_tkeep	<= 32'd0;
		dertag_axis_tuser	<= {ETH_INFO_BW{1'b0}};
		dertag_axis_tlast	<= 1'b0;	
		st					<= ST_IDLE;
	end 
	else begin 
		case(st)
			ST_IDLE:begin 
				dertag_axis_tvalid	<= 1'b0;
				step 				<= 2'd0;

				if(s_axis_intf.tvalid && s_axis_intf.tready && s_axis_intf.tdata[127:112] == 16'hF1C1) begin 
					data_buf			<= {s_axis_intf.tdata[255:128],s_axis_intf.tdata[79:0]};
					keep_buf			<= {s_axis_intf.tkeep[31:16],s_axis_intf.tkeep[9:0]};	
					dertag_axis_tvalid	<= s_axis_intf.tlast;
					dertag_axis_tdata	<= {s_axis_intf.tdata[255:128],s_axis_intf.tdata[79:0],48'd0};
					dertag_axis_tkeep	<= {s_axis_intf.tkeep[31:16],s_axis_intf.tkeep[9:0],6'b0};
					dertag_axis_tlast	<= s_axis_intf.tlast;
					dertag_axis_tuser	<= s_axis_intf.tuser;
					st					<= s_axis_intf.tlast ? ST_IDLE : ST_RTAG; 
				end 
				else if(s_axis_intf.tvalid && s_axis_intf.tready ) begin
					dertag_axis_tvalid	<= s_axis_intf.tvalid;
					dertag_axis_tdata	<= s_axis_intf.tdata;
					dertag_axis_tkeep	<= s_axis_intf.tkeep;
					dertag_axis_tuser	<= s_axis_intf.tuser;
					dertag_axis_tlast	<= s_axis_intf.tlast;
					st					<= s_axis_intf.tlast ? ST_IDLE : ST_OS; 
				end 
				else  
					st				<= ST_IDLE;
			end 
			ST_RTAG:begin 
				case(step) 
					2'd0:begin //去掉rtag
						dertag_axis_tkeep	<= {keep_buf[25:0],s_axis_intf.tkeep[31:26]};
						dertag_axis_tdata	<= {data_buf[207:0],s_axis_intf.tdata[255:208]};
						dertag_axis_tuser	<= s_axis_intf.tuser;
						if( s_axis_intf.tvalid & s_axis_intf.tready  )begin
							data_buf			<= s_axis_intf.tdata[207:0];
							keep_buf			<= s_axis_intf.tkeep[25:0];											
							dertag_axis_tvalid	<= 1'b1;
							dertag_axis_tlast 	<= (s_axis_intf.tkeep[25:0] == 26'd0) && s_axis_intf.tlast;
							if(s_axis_intf.tlast)begin
								st 				<= (s_axis_intf.tkeep[25:0] == 26'd0)? ST_IDLE : ST_RTAG;
								step 			<= (s_axis_intf.tkeep[25:0] == 26'd0)? 2'd0 : 2'd1;
							end
							else begin
								step 			<= 2'd0;
								st 				<= ST_RTAG;
							end
						end
						else begin
							dertag_axis_tvalid	<= 1'b0;
							dertag_axis_tlast 	<= 1'b0;
							step 				<= 2'd0;							
							st 					<= ST_RTAG;
						end 						
					end 
					2'd1:begin 
						dertag_axis_tkeep		<= {keep_buf[25:0],6'b0};
						dertag_axis_tdata		<= {data_buf[207:0],48'b0};
						dertag_axis_tvalid		<= (|keep_buf[25:0]);
						dertag_axis_tuser		<= dertag_axis_tuser;						
						dertag_axis_tlast		<= (|keep_buf[25:0]);
						step					<= 2'd0;
						st						<= ST_IDLE;
					end 
				endcase
			end
			ST_OS : begin 
				st								<= (s_axis_intf.tvalid & s_axis_intf.tready  & s_axis_intf.tlast) ? ST_IDLE : ST_OS ;
				dertag_axis_tkeep				<= s_axis_intf.tkeep;
				dertag_axis_tdata				<= s_axis_intf.tdata;
				dertag_axis_tlast				<= s_axis_intf.tlast;
				dertag_axis_tuser				<= s_axis_intf.tuser;
				dertag_axis_tvalid				<= s_axis_intf.tvalid & s_axis_intf.tready  ;
			end
			default : begin 
				data_buf			<= 208'd0;
				keep_buf			<= 26'd0;
				step				<= 2'd0;
				dertag_axis_tvalid	<= 1'b0;
				dertag_axis_tdata	<= 256'd0;
				dertag_axis_tkeep	<= 32'd0;
				dertag_axis_tuser	<= {ETH_INFO_BW{1'b0}};
				dertag_axis_tlast	<= 1'b0;
				st					<= ST_IDLE;
			end 
		endcase
	end 
end 

endmodule
