`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/05/13 15:36:00
// Design Name: 
// Module Name: stream_id_inquire_mod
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

import pci_pkg::*;
import eth_pkg::*;
import oc_crc_func::*;
module stream_id_inquire_mod#(
	parameter 						DW		= 256		,
	parameter 						UW		= 16		,
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk				,
	input 							sys_rst				,
	input 							i_rxlist_rst		,

	input			[HASH_CNT-1:0]	stream_ram_wren		,
	input			[HASH_DW-1:0]	stream_ram_waddr	,
	input			[31:0]			stream_ram_wdata	,
	output	logic	[HASH_CNT-1:0][31:0]stream_ram_rdata_cfg,

	mac_user_intf.sink				s_axis_intf			,
	mac_user_intf.source			m_axis_intf
);

localparam DLY = 3;
localparam KW  = DW/8;

mac_user_intf#(.DW(DW),.UW(ETH_INFO_BW))	s_axis_intf_dly[(DLY-1):0]();
eth_info							frm_info		;
eth_info							frm_info_dly0	;
eth_info							frm_info_dly1	;

logic			[31:0]				src				;
logic			[5:0]				dscp			;
logic			[9:0]				hash_crc9_d48	;

logic			[31:0]				src_dly			;
logic			[5:0]				dscp_dly		;
logic			[15:0]				hash_crc16		;
logic								s_axis_sof_dly	;
logic								s_axis_sof_dly1	;
logic			[DLY-1:0]			sof_pipe		;
logic			            		stream_enable	;
logic								stream_en		;
logic			[15:0]				stream_id		;

logic			[HASH_DW-1:0]		stream_ram_raddr;
logic			[HASH_CNT-1:0][31:0]stream_ram_rdata;

initial begin 
	stream_ram_rdata_cfg = 0;
end 

assign s_axis_intf.tready	= m_axis_intf.tready;

//与s_axis_intf同步
assign frm_info			= s_axis_intf.tuser;
assign src 				= frm_info.src_ip;
assign dscp 			= frm_info.dscp;
assign hash_crc9_d48	= hash_crc10_d48({10'b11_1111_1111,dscp,src},10'h3FF);
assign stream_ram_raddr	= hash_crc9_d48;

//与s_axis_intf_dly[0]同步
assign frm_info_dly0    = s_axis_intf_dly[0].tuser;
assign src_dly 			= frm_info_dly0.src_ip;
assign dscp_dly 		= frm_info_dly0.dscp;
assign hash_crc16		= hash_crc16_d48({10'b11_1111_1111,dscp_dly,src_dly},16'hFFFF);

always @(posedge sys_clk)begin
	s_axis_sof_dly1		<= s_axis_sof_dly;
end
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst) begin
		s_axis_sof_dly	<= 1'b1;
	end else if( s_axis_intf.tvalid) begin
		s_axis_sof_dly	<= s_axis_intf.tlast;
	end else begin
		s_axis_sof_dly	<= s_axis_sof_dly;
	end
end

// SOF标志与数据延迟流水保持一致，用于DLY=3时stream_en/stream_id对齐输出首拍
always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)
		sof_pipe[0] <= 1'b0;
	else
		sof_pipe[0] <= s_axis_intf.tvalid & s_axis_sof_dly;
end
generate
for(genvar si = 1; si < DLY; si = si + 1) begin : g_sof_pipe
	always @(posedge sys_clk or posedge sys_rst) begin
		if(sys_rst)
			sof_pipe[si] <= 1'b0;
		else
			sof_pipe[si] <= s_axis_intf_dly[si-1].tvalid & sof_pipe[si-1];
	end
end
endgenerate

assign stream_en 			= stream_enable;
assign frm_info_dly1		= s_axis_intf_dly[2].tuser;
assign m_axis_intf.tvalid	= s_axis_intf_dly[2].tvalid;
assign m_axis_intf.tdata	= s_axis_intf_dly[2].tdata;
assign m_axis_intf.tkeep    = s_axis_intf_dly[2].tkeep;
assign m_axis_intf.tuser    = {stream_id[RSTRM_DW-1:0],stream_en,s_axis_intf_dly[2].tuser[ETH_INFO_BW-RSTRM_DW-1-1:0]};
assign m_axis_intf.tlast    = s_axis_intf_dly[2].tlast;

//数据流延拍
always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)begin
		s_axis_intf_dly[0].tready	<= 1'b0 ;
		s_axis_intf_dly[0].tvalid	<= 1'b0 ;
		s_axis_intf_dly[0].tdata	<= '0;
		s_axis_intf_dly[0].tkeep	<= '0;
		s_axis_intf_dly[0].tuser	<= '0;
		s_axis_intf_dly[0].tlast	<= 1'b0;
	end 
	else if(s_axis_intf.tvalid)begin 
		s_axis_intf_dly[0].tvalid	<= s_axis_intf.tvalid	;
		s_axis_intf_dly[0].tdata	<= s_axis_intf.tdata	;
		s_axis_intf_dly[0].tkeep	<= s_axis_intf.tkeep	;
		s_axis_intf_dly[0].tuser	<= s_axis_intf.tuser	;
		s_axis_intf_dly[0].tlast	<= s_axis_intf.tlast	;
	end
	else begin 
		s_axis_intf_dly[0].tvalid	<= 1'b0 ;
		s_axis_intf_dly[0].tdata	<= s_axis_intf.tdata	;
		s_axis_intf_dly[0].tkeep	<= s_axis_intf.tkeep	;
		s_axis_intf_dly[0].tuser	<= s_axis_intf.tuser	;
		s_axis_intf_dly[0].tlast	<= s_axis_intf.tlast	;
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
			s_axis_intf_dly[ii].tlast	<= 1'b0;
		end 
		else if(s_axis_intf_dly[ii-1].tvalid)begin  
			s_axis_intf_dly[ii].tvalid	<= s_axis_intf_dly[ii-1].tvalid	;
			s_axis_intf_dly[ii].tdata	<= s_axis_intf_dly[ii-1].tdata	;
			s_axis_intf_dly[ii].tkeep	<= s_axis_intf_dly[ii-1].tkeep	;
			s_axis_intf_dly[ii].tuser	<= s_axis_intf_dly[ii-1].tuser	;
			s_axis_intf_dly[ii].tlast	<= s_axis_intf_dly[ii-1].tlast	;
		end
		else begin
			s_axis_intf_dly[ii].tvalid	<= 1'b0 ;
			s_axis_intf_dly[ii].tdata	<= s_axis_intf_dly[ii-1].tdata	;
			s_axis_intf_dly[ii].tkeep	<= s_axis_intf_dly[ii-1].tkeep	;
			s_axis_intf_dly[ii].tuser	<= s_axis_intf_dly[ii-1].tuser	;
			s_axis_intf_dly[ii].tlast	<= s_axis_intf_dly[ii-1].tlast	;
		
		end 
	end
end 
endgenerate


//---------------------------------------------------------------------------------------
// stream id 查表                                                                                    
//---------------------------------------------------------------------------------------
logic  					flow_lkup_en;
logic [15:0]  			flow_lkup_id;
logic [RSTRM_DW-1:0] 	flow_id;
logic [1:0]				pri;

assign pri = pri_sel(frm_info.dscp);
// `ifndef SIM_MOD
//assign flow_lkup_en = s_axis_sof_dly & s_axis_intf.tvalid && frm_info.cb_en && frm_info.vlan_en;
assign flow_lkup_en = s_axis_sof_dly & s_axis_intf.tvalid;
assign flow_lkup_id = {3'd0,frm_info.dst_ip[2:0],frm_info.src_ip[12:8],frm_info.src_ip[2:0],pri};

// `else //仿真用的回环测试
// assign flow_lkup_en = s_axis_sof_dly & s_axis_intf.tvalid && frm_info.cb_en && frm_info.vlan_en;
// assign flow_lkup_id = {3'd0,frm_info.src_ip[2:0],frm_info.dst_ip[12:8],frm_info.dst_ip[2:0],pri};

// `endif

//与s_axis_intf_dly[2]同步
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst) begin
		stream_enable	<= 'd0;
		stream_id		<= 16'd0;
//	end else if(s_axis_sof_dly1 & s_axis_intf_dly[0].tvalid && frm_info_dly0.cb_en && frm_info_dly0.vlan_en) begin
	end else if(sof_pipe[DLY-2]) begin
		// stream_enable	<= frm_info_dly0.pri == PRI_Q5 ? 'd1 : 'd0;
		stream_enable	<= 'd1;
		stream_id		<= flow_id;
	end else begin
		stream_enable	<= 'd0;
	end
end


// rx_lkup_id # (
//     .AW                                 ($clog2(TXLIST_DP)         ),//8192
//     .FLOW_NUM                           (TXLIST_DP                 ) //8192
// ) rxlist (
//     .i_sys_clk                          (sys_clk                   ),
//     .i_sys_rst                          (sys_rst                   ),
//     .i_txlist_rst                       (i_rxlist_rst              ),
//     .i_lkup_en                          (flow_lkup_en              ),
//     .i_lkup_id                          (flow_lkup_id              ),
//     .o_flow_id_valid                    (                          ),
//     .o_flow_id                          (flow_id                   ) 
//   );
always@(posedge sys_clk) begin
	flow_id <= flow_lkup_en ? flow_lkup_id : flow_id;
end

function logic [1:0] pri_sel;
    input [2:0] pri;
    begin 
        case (pri)
            'd3: pri_sel = 'd0;
            'd5: pri_sel = 'd1;
            'd6: pri_sel = 'd2;
            'd7: pri_sel = 'd3;
            default: pri_sel = 'd0;
        endcase
    end 
    
endfunction

endmodule
/*
module stream_id_inquire_mod#(
	parameter 						DW		= 256		,
	parameter 						UW		= 16		,
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk				,
	input 							sys_rst				,
	input 							i_rxlist_rst		,

	input			[HASH_CNT-1:0]	stream_ram_wren		,
	input			[HASH_DW-1:0]	stream_ram_waddr	,
	input			[31:0]			stream_ram_wdata	,
	output	logic	[HASH_CNT-1:0][31:0]stream_ram_rdata_cfg,

	mac_user_intf.sink				s_axis_intf			,
	mac_user_intf.source			m_axis_intf
);

localparam DLY = 3;
localparam KW  = DW/8;

mac_user_intf#(.DW(DW),.UW(ETH_INFO_BW))	s_axis_intf_dly[(DLY-1):0]();
eth_info							frm_info		;
eth_info							frm_info_dly0	;
eth_info							frm_info_dly1	;

logic			[31:0]				src				;
logic			[5:0]				dscp			;
logic			[9:0]				hash_crc9_d48	;

logic			[31:0]				src_dly			;
logic			[5:0]				dscp_dly		;
logic			[15:0]				hash_crc16		;
logic								s_axis_sof_dly	;
logic								s_axis_sof_dly1	;
logic			            		stream_enable	;
logic								stream_en		;
logic			[15:0]				stream_id		;

logic			[HASH_DW-1:0]		stream_ram_raddr;
logic			[HASH_CNT-1:0][31:0]stream_ram_rdata;

initial begin 
	stream_ram_rdata_cfg = 0;
end 

assign s_axis_intf.tready	= m_axis_intf.tready;

//与s_axis_intf同步
assign frm_info			= s_axis_intf.tuser;
assign src 				= frm_info.src_ip;
assign dscp 			= frm_info.dscp;
assign hash_crc9_d48	= hash_crc10_d48({10'b11_1111_1111,dscp,src},10'h3FF);
assign stream_ram_raddr	= hash_crc9_d48;

//与s_axis_intf_dly[0]同步
assign frm_info_dly0    = s_axis_intf_dly[0].tuser;
assign src_dly 			= frm_info_dly0.src_ip;
assign dscp_dly 		= frm_info_dly0.dscp;
assign hash_crc16		= hash_crc16_d48({10'b11_1111_1111,dscp_dly,src_dly},16'hFFFF);

always @(posedge sys_clk)begin
	s_axis_sof_dly1		<= s_axis_sof_dly;
end 
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst) begin 
		s_axis_sof_dly	<= 1'b1;
	end else if( s_axis_intf_dly[0].tvalid) begin 
		s_axis_sof_dly	<= s_axis_intf_dly[0].tlast;
	end else begin  
		s_axis_sof_dly	<= s_axis_sof_dly;
	end 
end 

assign stream_en 			= stream_enable;
assign frm_info_dly1		= s_axis_intf_dly[1].tuser;
assign m_axis_intf.tvalid	= s_axis_intf_dly[2].tvalid;
assign m_axis_intf.tdata	= s_axis_intf_dly[2].tdata;
assign m_axis_intf.tkeep    = s_axis_intf_dly[2].tkeep;
assign m_axis_intf.tuser    = {stream_id[RSTRM_DW-1:0],stream_en,s_axis_intf_dly[2].tuser[ETH_INFO_BW-RSTRM_DW-1-1:0]};
assign m_axis_intf.tlast    = s_axis_intf_dly[2].tlast;

//数据流延拍
always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)begin
		s_axis_intf_dly[0].tready	<= 1'b0 ;
		s_axis_intf_dly[0].tvalid	<= 1'b0 ;
		s_axis_intf_dly[0].tdata	<= '0;
		s_axis_intf_dly[0].tkeep	<= '0;
		s_axis_intf_dly[0].tuser	<= '0;
		s_axis_intf_dly[0].tlast	<= 1'b0;
	end 
	else if(s_axis_intf.tvalid)begin 
		s_axis_intf_dly[0].tvalid	<= s_axis_intf.tvalid	;
		s_axis_intf_dly[0].tdata	<= s_axis_intf.tdata	;
		s_axis_intf_dly[0].tkeep	<= s_axis_intf.tkeep	;
		s_axis_intf_dly[0].tuser	<= s_axis_intf.tuser	;
		s_axis_intf_dly[0].tlast	<= s_axis_intf.tlast	;
	end
	else begin 
		s_axis_intf_dly[0].tvalid	<= 1'b0 ;
		s_axis_intf_dly[0].tdata	<= s_axis_intf.tdata	;
		s_axis_intf_dly[0].tkeep	<= s_axis_intf.tkeep	;
		s_axis_intf_dly[0].tuser	<= s_axis_intf.tuser	;
		s_axis_intf_dly[0].tlast	<= s_axis_intf.tlast	;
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
			s_axis_intf_dly[ii].tlast	<= 1'b0;
		end 
		else if(s_axis_intf_dly[ii-1].tvalid)begin  
			s_axis_intf_dly[ii].tvalid	<= s_axis_intf_dly[ii-1].tvalid	;
			s_axis_intf_dly[ii].tdata	<= s_axis_intf_dly[ii-1].tdata	;
			s_axis_intf_dly[ii].tkeep	<= s_axis_intf_dly[ii-1].tkeep	;
			s_axis_intf_dly[ii].tuser	<= s_axis_intf_dly[ii-1].tuser	;
			s_axis_intf_dly[ii].tlast	<= s_axis_intf_dly[ii-1].tlast	;
		end
		else begin
			s_axis_intf_dly[ii].tvalid	<= 1'b0 ;
			s_axis_intf_dly[ii].tdata	<= s_axis_intf_dly[ii-1].tdata	;
			s_axis_intf_dly[ii].tkeep	<= s_axis_intf_dly[ii-1].tkeep	;
			s_axis_intf_dly[ii].tuser	<= s_axis_intf_dly[ii-1].tuser	;
			s_axis_intf_dly[ii].tlast	<= s_axis_intf_dly[ii-1].tlast	;
		
		end 
	end
end 
endgenerate


//---------------------------------------------------------------------------------------
// stream id 查表                                                                                    
//---------------------------------------------------------------------------------------
logic  					flow_lkup_en;
logic [15:0]  			flow_lkup_id;
logic [RSTRM_DW-1:0] 	flow_id;
logic [1:0]				pri;

assign pri = pri_sel(frm_info_dly0.pri);

assign flow_lkup_en = s_axis_sof_dly & s_axis_intf_dly[0].tvalid && frm_info_dly0.cb_en && frm_info_dly0.vlan_en;
assign flow_lkup_id = {3'd0,frm_info_dly0.dst_ip[2:0],frm_info_dly0.src_ip[12:8],frm_info_dly0.src_ip[2:0],pri};

//与s_axis_intf_dly[2]同步
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst) begin
		stream_enable	<= 'd0;
		stream_id		<= 16'd0;
	end else if(s_axis_sof_dly1 & s_axis_intf_dly[1].tvalid && frm_info_dly1.cb_en && frm_info_dly1.vlan_en) begin 
		stream_enable	<= frm_info_dly1.pri == PRI_Q5 ? 'd1 : 'd0;
		stream_id		<= flow_id;
	end else begin 
		stream_enable	<= 'd0;
	end 
end 

rx_lkup_id # (
    .AW                                 ($clog2(TXLIST_DP)         ),
    .FLOW_NUM                           (512                       ) 
) rxlist (
    .i_sys_clk                          (sys_clk                   ),
    .i_sys_rst                          (sys_rst                   ),
    .i_txlist_rst                       (i_rxlist_rst              ),
    .i_lkup_en                          (flow_lkup_en              ),
    .i_lkup_id                          (flow_lkup_id              ),
    .o_lkup_ready                       (                          ),
    .o_flow_id_valid                    (                          ),
    .o_flow_id                          (flow_id                   ) 
  );

function logic [1:0] pri_sel;
    input [2:0] pri;
    begin 
        case (pri)
            'd3: pri_sel = 'd0;
            'd5: pri_sel = 'd1;
            'd6: pri_sel = 'd2;
            'd7: pri_sel = 'd3;
            default: pri_sel = 'd0;
        endcase
    end 
    
endfunction


// generate for(genvar ii = 0; ii < HASH_CNT;ii = ii + 1) begin 

// tdpram_ctrl_mod #(
// 	.WWIDTH                 (32                         ),
// 	.RWIDTH                 (32                         ),
// 	.DEPTH                  (HASH_DEPTH					)
// )u_stream_buf_mod(
// 	.clka                   (sys_clk                    ),
// 	.rsta                   (sys_rst                    ),
// 	.wea                    (stream_ram_wren[ii]		),
// 	.addra                  (stream_ram_waddr[HASH_DW-1:0]),
// 	.dina                   (stream_ram_wdata			),
// 	.douta                  (stream_ram_rdata_cfg[ii]	),

// 	.clkb                   (sys_clk                    ),
// 	.rstb                   (sys_rst                    ),
// 	.web                    (1'b0                       ),
// 	.addrb                  (stream_ram_raddr[HASH_DW-1:0]),
// 	.dinb                   (32'b0                      ),
// 	.doutb                  (stream_ram_rdata[ii]		)
// );
// end 
// endgenerate

endmodule
*/
