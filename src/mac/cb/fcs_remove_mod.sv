`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/09/28 16:03:34
// Design Name: 
// Module Name: fcs_remove_mod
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

import oc_crc_func::*;
import utils_func::*;
module fcs_remove_mod#(
	parameter						UW	= 8
)(
	input							sys_clk			,
	input							sys_rst			,

	mac_user_intf.sink				s_axis_intf		,
	mac_user_intf.source			m_axis_intf
);


localparam DLY = 2;
mac_user_intf#(.DW(64),.UW(UW))	s_axis_intf_dly[(DLY-1):0]();
typedef	enum bit[2:0]	{ST_IDLE, ST_TRANS, ST_END} STATE;
STATE							st				;

assign s_axis_intf.tready = (st == ST_IDLE || ST_TRANS) ? m_axis_intf.tready : 1'b0;

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
		m_axis_intf.tvalid	<= 1'b0 ;
		m_axis_intf.tdata	<= 64'd0;
		m_axis_intf.tkeep	<= 8'd0;
		m_axis_intf.tuser	<= {UW{1'b0}};
		m_axis_intf.tlast	<= 1'b0;	
		st					<= ST_IDLE;
	end 
	else begin 
		case(st)
			ST_IDLE: begin 
				m_axis_intf.tvalid	<= 1'b0;
				if(s_axis_intf.tvalid) 
					st			<= ST_TRANS;
				else  
					st			<= ST_IDLE;
			end 
			ST_TRANS:begin 
				if(s_axis_intf.tvalid) begin 
					if(s_axis_intf.tlast)begin //֡β
						m_axis_intf.tvalid	<= 1'b1;
						m_axis_intf.tuser	<= s_axis_intf_dly[0].tuser;
						case(s_axis_intf.tkeep)
							8'h80 : begin 
								m_axis_intf.tdata	<= {s_axis_intf_dly[0].tdata[63:24],24'h0} ;
								m_axis_intf.tkeep	<= {s_axis_intf_dly[0].tkeep[7:3],3'b0} ;
								m_axis_intf.tlast	<= 1'b1 ;
								st					<= ST_IDLE;
							end
							8'hC0 : begin 
								m_axis_intf.tdata	<= {s_axis_intf_dly[0].tdata[63:16],16'h0} ;
								m_axis_intf.tkeep	<= {s_axis_intf_dly[0].tkeep[7:2],2'h0} ;
								m_axis_intf.tlast	<= 1'b1 ;
								st					<= ST_IDLE;
							end
							8'hE0 : begin 
								m_axis_intf.tdata	<= {s_axis_intf_dly[0].tdata[63:8],8'h0};
								m_axis_intf.tkeep	<= {s_axis_intf_dly[0].tkeep[7:1],1'b0};
								m_axis_intf.tlast	<= 1'b1 ;
								st					<= ST_IDLE;
							end
							8'hF0 : begin 
								m_axis_intf.tdata	<= s_axis_intf_dly[0].tdata;
								m_axis_intf.tkeep	<= s_axis_intf_dly[0].tkeep;
								m_axis_intf.tlast	<= 1'b1 ;
								st					<= ST_IDLE;
							end	
							default:begin 
								m_axis_intf.tdata	<= s_axis_intf_dly[0].tdata;
								m_axis_intf.tkeep	<= s_axis_intf_dly[0].tkeep;
								m_axis_intf.tlast	<= 1'b0;
								st					<= ST_END;								
							end 
						endcase 
					end 
					else begin 
						m_axis_intf.tvalid	<= 1'b1;
						m_axis_intf.tdata	<= s_axis_intf_dly[0].tdata;
						m_axis_intf.tkeep	<= s_axis_intf_dly[0].tkeep;
						m_axis_intf.tuser	<= s_axis_intf_dly[0].tuser;
						m_axis_intf.tlast	<= 1'b0;
						st					<= ST_TRANS;
					
					end 
				end 	
				else  begin 
					m_axis_intf.tvalid	<= 1'b0;
					st					<= ST_TRANS;
				end 
			end 
			ST_END:begin 
				m_axis_intf.tuser	<= s_axis_intf_dly[0].tuser;
				st					<= ST_IDLE;

				case(s_axis_intf_dly[0].tkeep)
					8'hF8 : begin 
						m_axis_intf.tvalid	<= 1'b1;
						m_axis_intf.tdata	<= {s_axis_intf_dly[0].tdata[63:56],56'h0};
						m_axis_intf.tkeep	<= {s_axis_intf_dly[0].tkeep[7],7'h0} ;
						m_axis_intf.tlast	<= 1'b1 ;
					end
					8'hFC : begin 
						m_axis_intf.tvalid	<= 1'b1;
						m_axis_intf.tdata	<= {s_axis_intf_dly[0].tdata[63:48],48'h0};
						m_axis_intf.tkeep	<= {s_axis_intf_dly[0].tkeep[7:6],6'h0} ;
						m_axis_intf.tlast	<= 1'b1 ;
					end
					8'hFE : begin 
						m_axis_intf.tvalid	<= 1'b1;
						m_axis_intf.tdata	<= {s_axis_intf_dly[0].tdata[63:40],40'h0};
						m_axis_intf.tkeep	<= {s_axis_intf_dly[0].tkeep[7:5],5'h0} ;
						m_axis_intf.tlast	<= 1'b1 ;
					end
					8'hFF : begin 
						m_axis_intf.tvalid	<= 1'b1;
						m_axis_intf.tdata	<= {s_axis_intf_dly[0].tdata[63:32],32'h0};
						m_axis_intf.tkeep	<= {s_axis_intf_dly[0].tkeep[7:4],4'h0} ;
						m_axis_intf.tlast	<= 1'b1 ;
					end
					default : begin 
						m_axis_intf.tvalid	<= 1'b0;
						m_axis_intf.tdata	<= 64'd0;
						m_axis_intf.tkeep	<= 8'd0;
						m_axis_intf.tuser	<= {UW{1'b0}};
						m_axis_intf.tlast	<= 1'b0;
					end
				endcase	
			end 
			default:begin 
				m_axis_intf.tvalid	<= 1'b0;
				st					<= ST_IDLE;
			end 
		endcase
	end 
end 

//数据流延拍
always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)begin
		s_axis_intf_dly[0].tready	<= 1'b0 ;
		s_axis_intf_dly[0].tvalid	<= 1'b0 ;
		s_axis_intf_dly[0].tdata	<= '0;
		s_axis_intf_dly[0].tkeep	<= '0;
		s_axis_intf_dly[0].tuser	<= '0;
		s_axis_intf_dly[0].tlast	<= 1'b1;
	end 
	else if(s_axis_intf.tvalid)begin 
		s_axis_intf_dly[0].tready	<= s_axis_intf.tready	;
		s_axis_intf_dly[0].tvalid	<= s_axis_intf.tvalid	;
		s_axis_intf_dly[0].tdata	<= s_axis_intf.tdata	;
		s_axis_intf_dly[0].tkeep	<= s_axis_intf.tkeep	;
		s_axis_intf_dly[0].tuser	<= s_axis_intf.tuser	;
		s_axis_intf_dly[0].tlast	<= s_axis_intf.tlast	;
	end
	else begin 
		s_axis_intf_dly[0].tready	<= 1'b0 ;
		s_axis_intf_dly[0].tvalid	<= 1'b0 ;
	end 
end

generate for(genvar ii = 1; ii < DLY; ii = ii + 1) begin 
	always @(posedge sys_clk or posedge sys_rst)begin
		if(sys_rst)begin
			s_axis_intf_dly[ii].tready	<= 1'b0 ;
			s_axis_intf_dly[ii].tvalid	<= 1'b0 ;
			s_axis_intf_dly[ii].tdata	<= '0;
			s_axis_intf_dly[ii].tkeep	<= '0;
			s_axis_intf_dly[ii].tuser	<= '0;
			s_axis_intf_dly[ii].tlast	<= 1'b1;
		end 
		else if(s_axis_intf_dly[ii-1].tvalid)begin  
			s_axis_intf_dly[ii].tready	<= s_axis_intf_dly[ii-1].tready	;
			s_axis_intf_dly[ii].tvalid	<= s_axis_intf_dly[ii-1].tvalid	;
			s_axis_intf_dly[ii].tdata	<= s_axis_intf_dly[ii-1].tdata	;
			s_axis_intf_dly[ii].tkeep	<= s_axis_intf_dly[ii-1].tkeep	;
			s_axis_intf_dly[ii].tuser	<= s_axis_intf_dly[ii-1].tuser	;
			s_axis_intf_dly[ii].tlast	<= s_axis_intf_dly[ii-1].tlast	;
		end
		else begin
			s_axis_intf_dly[ii].tready	<= 1'b0 ;
			s_axis_intf_dly[ii].tvalid	<= 1'b0 ;
		end 
	end
end 
endgenerate

endmodule
