`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/19 16:20:01
// Design Name: 
// Module Name: udp_fram_analysis_mod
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
module udp_fram_analysis_mod#(
	parameter							USER_DW 	= 	8	,
	parameter							ILA_ENA 	= 	0
)(
	input								sys_clk				,
	input								sys_rst				,

	output 	logic						s_axis_tready		,
	input 								s_axis_tvalid		,
	input 			[127:0]				s_axis_tdata		,
	input 			[15:0]				s_axis_tkeep		,
	input 			[USER_DW-1:0]		s_axis_tuser		,
	input 								s_axis_tlast		,

	input 								m_axis_tready		,
	output logic						m_axis_tvalid		,
	output logic	[127:0]				m_axis_tdata		,
	output logic	[15:0]				m_axis_tkeep		,
	output logic	[USER_DW-1:0]		m_axis_tuser		,
	output logic						m_axis_tlast		,
	output udp_frame_info				udp_frinf
);

typedef enum bit[2:0] {ST_IDLE, ST_HEADER, ST_HEADER_TX, ST_DATA, ST_END} STATE;
STATE								tx_sta			;
logic			[2:0][144+USER_DW:0]header_data		;
logic								fifo_rden		;
logic								dout_tvalid		;
logic			[127:0]				dout_tdata		;
logic			[15:0]				dout_tkeep		;
logic			[USER_DW-1:0]		dout_tuser		;
logic								dout_tlast		;
logic			[11:0]				fr_cnt			;
logic			[3:0]				wait_cnt		;
logic			[3:0]				tx_cnt			;
logic								empty			;
logic								prog_full		;

assign s_axis_tready 	= ~prog_full;
assign dout_tvalid		= (~empty) & fifo_rden;

always @(*) begin 
	if(tx_sta == ST_IDLE || tx_sta == ST_HEADER) 
		fifo_rden	= ~empty;
	else if(tx_sta == ST_DATA)
		fifo_rden	= m_axis_tready;
	else 
		fifo_rden	= 1'b0;
end 

always @(*) begin 
	if(tx_sta == ST_HEADER_TX) begin
		m_axis_tvalid	<= 1'b1;
		m_axis_tdata	<= header_data[tx_cnt][0+:128];
		m_axis_tkeep	<= header_data[tx_cnt][128+:16];
		m_axis_tuser	<= header_data[tx_cnt][145+:USER_DW];
		m_axis_tlast	<= header_data[tx_cnt][144];	
	end
	else if(tx_sta == ST_DATA) begin
		m_axis_tvalid	<= dout_tvalid;
		m_axis_tdata	<= dout_tdata;
		m_axis_tkeep	<= dout_tkeep;
		m_axis_tuser	<= dout_tuser;
		m_axis_tlast	<= dout_tlast;
	end 	
	else begin 
		m_axis_tvalid	<= 1'b0;
		m_axis_tdata	<= 128'd0;
		m_axis_tkeep	<= 16'd0;
		m_axis_tuser	<= {USER_DW{1'b0}};
		m_axis_tlast	<= 1'b0;
	end 
end 

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst) begin 
		wait_cnt		<= 4'b0;
		tx_cnt			<= 4'b0;
		tx_sta			<= ST_IDLE;
		for(integer ii = 0;ii < 3;ii = ii + 1) begin 
			header_data[ii]	<= {(144+USER_DW+1){1'b0}};
		end 
	end 
	else begin 
		case(tx_sta)
			ST_IDLE:begin 
				for(integer ii = 0;ii < 3;ii = ii + 1) begin 
					header_data[ii]	<= {(144+USER_DW+1){1'b0}};	
				end 
				
				if(empty == 1'b0) begin
					header_data[0]	<= {dout_tuser,dout_tlast,dout_tkeep,dout_tdata};
					wait_cnt		<= 4'd1;
					tx_sta			<= dout_tlast ?  ST_HEADER_TX :ST_HEADER;
				end 
				else 
					tx_sta		<= ST_IDLE;
			end 
			ST_HEADER:begin
				wait_cnt		<= dout_tvalid ? (wait_cnt + 4'b1) : wait_cnt;
				header_data[wait_cnt]	<= {dout_tuser,dout_tlast,dout_tkeep,dout_tdata};

				if(dout_tvalid & wait_cnt >= 2) begin
					tx_sta				<= ST_HEADER_TX;
				end
				else if(dout_tvalid & dout_tlast) begin//总字节数小于48字节
					tx_sta				<= ST_HEADER_TX;
				end
				else begin
					tx_sta				<= ST_HEADER;
				end
			end
			ST_HEADER_TX:begin
				if(m_axis_tready && m_axis_tvalid) begin 
					tx_cnt		<= tx_cnt + 4'b1;
					if(m_axis_tlast)
						tx_sta	<= ST_END;
					else if(tx_cnt >= wait_cnt - 1)
						tx_sta	<= ST_DATA;
				end
			end
			ST_DATA:begin 
				if(m_axis_tready & m_axis_tvalid & m_axis_tlast)
					tx_sta	<= ST_END;
				else 
					tx_sta	<= ST_DATA;
			end 
			ST_END:begin 
				wait_cnt	<= 4'b0;
				tx_cnt		<= 4'b0;
				tx_sta		<= ST_IDLE;
			end 
		endcase
	end 
end 
		
sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (145+USER_DW                    ),
    .READ_DATA_WIDTH            (145+USER_DW                    ),
    .FIFO_WRITE_DEPTH           (256                            ),
    .PROG_FULL_THRESH           (128                            )
)u_user_txfifo_mod(
    .rst                        (sys_rst                        ),
    .clk          	            (sys_clk                        ),
    .din                        ({s_axis_tuser,s_axis_tlast,s_axis_tkeep,s_axis_tdata}),
    .wr_en                      (s_axis_tvalid/*	& s_axis_tready	*/),
    .rd_en                      (fifo_rden					    ),
    .dout                       ({dout_tuser,dout_tlast,dout_tkeep,dout_tdata}),
    .full                       (								),
    .almost_full                (								),
    .empty                      (empty				            ),
    .almost_empty               (								),
    .prog_full                  (prog_full			            ),
    .rd_data_count              (								),
    .wr_data_count              (								),
    .wr_rst_busy                (								),
    .rd_rst_busy                (								)
);	

//________________________________MAC_HEADER_______________________________________

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		fr_cnt		<= '0;
	else if(dout_tvalid & dout_tlast)
		fr_cnt		<= '0;
	else if(dout_tvalid)
		fr_cnt		<= fr_cnt + 1'b1;
end 

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.mac_header.d_mac		<= '0;
	else if(fr_cnt == 0 && dout_tvalid)
		udp_frinf.mac_header.d_mac		<= dout_tdata[127:80];
	else if(fr_cnt == 0)
		udp_frinf.mac_header.d_mac		<= '0;
end 

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.mac_header.s_mac	<= '0;
	else if(fr_cnt == 0  && dout_tvalid)
		udp_frinf.mac_header.s_mac	<= dout_tdata[70:32];
	else if(fr_cnt == 0)
		udp_frinf.mac_header.s_mac		<= '0;		
end 

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.mac_header.type_id	<= '0;
	else if(fr_cnt == 0 && dout_tvalid)
		udp_frinf.mac_header.type_id	<= dout_tdata[31:16];
	else if(fr_cnt == 0)
		udp_frinf.mac_header.type_id	<= '0;		
end 

//________________________________IP_HEADER_______________________________________
always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_ver	<= '0;
	else if(fr_cnt == 0 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_ver	<= dout_tdata[15:12];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_ver	<= '0;
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_ihl	<= '0;
	else if(fr_cnt == 0 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_ihl	<= dout_tdata[11:8];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_ihl	<= '0;	
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_dscp	<= '0;
	else if(fr_cnt == 0 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_dscp	<= dout_tdata[7:2];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_dscp	<= '0;	
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_ecn	<= '0;
	else if(fr_cnt == 0 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_ecn	<= dout_tdata[1:0];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_ecn	<= '0;	
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_len	<= '0;
	else if(fr_cnt == 1 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_len	<= dout_tdata[127:112];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_len	<= '0;	
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_id		<= '0;
	else if(fr_cnt == 1 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_id		<= dout_tdata[111:96];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_id	<= '0;	
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_flag	<= '0;
	else if(fr_cnt == 1 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_flag	<= dout_tdata[95:93];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_flag	<= '0;	
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_offset	<= '0;
	else if(fr_cnt == 1 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_offset	<= dout_tdata[92:80];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_offset	<= '0;	
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_ttl	<= '0;
	else if(fr_cnt == 1 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_ttl	<= dout_tdata[79:72];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_ttl	<= '0;	
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_protocol<= '0;
	else if(fr_cnt == 1 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_protocol<= dout_tdata[71:64];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_protocol<= '0;	
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_chksum	<= '0;
	else if(fr_cnt == 1 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_chksum	<= dout_tdata[63:48];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_chksum	<= '0;	
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_src_ip<= '0;
	else if(fr_cnt == 1 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_src_ip<= dout_tdata[47:16];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_src_ip<= '0;	
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.ipv4_header.ipv4_dst_ip		<= '0;
	else if(fr_cnt == 1 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_dst_ip[31:16]<= dout_tdata[15:0];
	else if(fr_cnt == 2 && dout_tvalid)
		udp_frinf.ipv4_header.ipv4_dst_ip[15:0]	<= dout_tdata[127:112];
	else if(fr_cnt == 0)
		udp_frinf.ipv4_header.ipv4_dst_ip		<= '0;	
end

//________________________________UDP_HEADER_______________________________________

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.udp_header.udp_sport	<= '0;
	else if(fr_cnt == 2 && dout_tvalid)
		udp_frinf.udp_header.udp_sport	<= dout_tdata[111:96];
	else if(fr_cnt == 0)
		udp_frinf.udp_header.udp_sport	<= '0;			
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.udp_header.udp_dport	<= '0;
	else if(fr_cnt == 2 && dout_tvalid)
		udp_frinf.udp_header.udp_dport	<= dout_tdata[95:80];
	else if(fr_cnt == 0)
		udp_frinf.udp_header.udp_dport	<= '0;			
end

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.udp_header.udp_len	<= '0;
	else if(fr_cnt == 2 && dout_tvalid)
		udp_frinf.udp_header.udp_len	<= dout_tdata[79:64];
	else if(fr_cnt == 0)
		udp_frinf.udp_header.udp_len	<= '0;			
end


always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.udp_header.udp_chksum	<= '0;
	else if(fr_cnt == 2 && dout_tvalid)
		udp_frinf.udp_header.udp_chksum	<= dout_tdata[63:48];
	else if(fr_cnt == 0)
		udp_frinf.udp_header.udp_chksum	<= '0;		
end
//___________________________________UDP_INFO_________________________________________
always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		udp_frinf.opcode	<= '0;
	else if(fr_cnt == 2 && dout_tvalid)
		udp_frinf.opcode	<= dout_tdata[47:40];
	else if(fr_cnt == 0)
		udp_frinf.opcode	<= '0;				
end

endmodule