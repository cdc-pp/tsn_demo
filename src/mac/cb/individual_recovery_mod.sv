`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/03/05 15:36:00
// Design Name: 
// Module Name: individual_recovery_mod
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
module individual_recovery_mod#(
	parameter 						DW		= 128				,
	parameter 						UW		= 32				,
	parameter 						KW		= DW/8				,
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk						,
	input 							sys_rst						,
	input 							cnt_rst						,

	input							indiv_recovery_en			,
	input							cfg_eth_mod					,
	input			[31:0]			cfg_timeout_ms_1g			,
	input			[31:0]			cfg_timeout_ms_10g			,
	output	logic	[63:0]			mac0_indiv_rx_count			,
	output	logic	[63:0]			mac0_indiv_dis_count		,
	output	logic	[63:0]			mac0_indiv_stream_dis_count	,
	output	logic	[63:0]			mac1_indiv_rx_count			,
	output	logic	[63:0]			mac1_indiv_dis_count		,
	output	logic	[63:0]			mac1_indiv_stream_dis_count	,

	mac_user_intf.sink				s_axis_intf					,
	mac_user_intf.source			m_axis_intf
);

localparam DLY = 2;
mac_user_intf#(.DW(256),.UW(ETH_INFO_BW))	axis_intf[DLY-1:0]();
eth_info								frm_info		;
eth_info								frm_info_dly	;
eth_info								frm_info_dly1	;
logic									axis_sof		;
logic			[DLY-1:0]				axis_sof_dly	;

logic			[63:0]					cfg_timeout		;
logic			[63:0]					time_cnt		;

logic			[PORT-1:0]				time_en			;
logic			[PORT-1:0]				tx_able			;
logic 			[PORT-1:0]				ram_chn_wren	;
logic 			[PORT-1:0][RSTRM_DW-1:0]ram_chn_waddr  	;
logic 			[PORT-1:0][16:0]		ram_chn_wdata	;
logic 			[PORT-1:0][RSTRM_DW-1:0]ram_chn_raddr	;
logic 			[PORT-1:0][16:0]		ram_chn_rdata	;
logic 			[PORT-1:0][63:0]		ram_rdata_time	;
logic 			[PORT-1:0][16:0]		ram_chn_rdata_lock	;
assign s_axis_intf.tready 	= m_axis_intf.tready;
assign frm_info				= s_axis_intf.tuser;

generate for(genvar ii = 0; ii < PORT; ii = ii + 1)begin 
	assign ram_chn_raddr[ii] = frm_info.stream_id; 
end 
endgenerate
`ifdef SIM_MOD
always @(posedge sys_clk , posedge sys_rst) begin
	if(sys_rst) 								  
		cfg_timeout	<= 64'd3125;//20us	
	else if(cfg_eth_mod)
		cfg_timeout	<= cfg_timeout_ms_1g * 64'd3125;
	else 
		cfg_timeout	<= cfg_timeout_ms_10g * 64'd3125;
end
`else 
always @(posedge sys_clk , posedge sys_rst) begin
	if(sys_rst) 								  
		cfg_timeout	<= MS_COUNT_10;//10ms	
	else if(cfg_eth_mod)
		cfg_timeout	<= cfg_timeout_ms_1g * MS_COUNT;
	else 
		cfg_timeout	<= cfg_timeout_ms_10g * MS_COUNT;
end 
`endif

//时间戳
always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst)
		time_cnt	<= 64'd0;
	else
		time_cnt	<= time_cnt	+ 1'b1;
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
		axis_sof	<= 1'b1;
	else if(s_axis_intf.tvalid)
		axis_sof	<= s_axis_intf.tlast;
end

//与axis_intf.tvalid[0]同步
assign frm_info_dly = axis_intf[0].tuser;
generate for(genvar ii = 0; ii < PORT; ii = ii + 1)begin 

	assign time_en[ii] 				= (time_cnt >= ram_rdata_time[ii] + cfg_timeout || ram_rdata_time[ii] == 64'd0) ? 1'b1 : 1'b0; //超时
	assign ram_chn_rdata_lock[ii] 	= ram_chn_wren[ii] ? ram_chn_wdata[ii] : ram_chn_rdata[ii]; //处于连续写的情况，ram中的值还未更新，应使用上次缓存的值,即seq_din

	always @(posedge sys_clk or posedge sys_rst)begin
		if(sys_rst) begin 
			tx_able[ii]		<= 1'b0;
			ram_chn_wren	[ii] <= 1'b0;
			ram_chn_waddr	[ii] <= {RSTRM_DW{1'b0}};
			ram_chn_wdata	[ii] <= 17'b0;
		end 
		else if(axis_sof_dly[0] & axis_intf[0].tvalid && frm_info_dly.port == ii) begin //帧起始位 ,相同port
			if(~indiv_recovery_en) begin //独立模式未打开
				ram_chn_wren[ii]	<= 1'b0;
				if(frm_info_dly.cb_en == 1'b1 && frm_info_dly.stream_en == 1'b0)  //不在流表的CB帧
					tx_able[ii]			<= 1'b0;
				else  
					tx_able[ii]			<= 1'b1;
			end 
			else begin //独立模式打开
				if(frm_info_dly.cb_en == 1'b0)	begin	//非CB帧
					tx_able[ii]			<= 1'b1;
					ram_chn_wren[ii]	<= 1'b0;
				end
				else begin 								//CB ֡
					ram_chn_waddr	[ii] <= frm_info_dly.stream_id;
					ram_chn_wdata	[ii] <= {1'b1,frm_info_dly.cb_cnt};
					if(frm_info_dly.stream_en == 1'b1) begin //流使能，已经识别到此条流ID
						if(time_en[ii] == 1'b1 || (ram_chn_rdata_lock[ii][15:0] != frm_info_dly.cb_cnt || ram_chn_rdata_lock[ii][16] == 1'b0)) begin //超时 || 帧sequence不同 || 复位后的初始帧
							tx_able[ii]			<= 1'b1;
							ram_chn_wren[ii]	<= 1'b1;
						end 
						else begin
							tx_able[ii]			<= 1'b0;
							ram_chn_wren[ii]	<= 1'b0;
						end 
					end 
					else begin 
						tx_able[ii]				<= 1'b0;
						ram_chn_wren[ii]		<= 1'b0;
					end
				end
			end 
		end 
		else if(axis_sof_dly[0] & axis_intf[0].tvalid && frm_info_dly.port != ii) begin //帧起始位 ,不同port 
			tx_able[ii]			<= 1'b0; 
			ram_chn_wren[ii]	<= 1'b0;
		end 		
		else begin 
			tx_able[ii]			<= tx_able[ii];
			ram_chn_wren[ii]	<= 1'b0;
		end 
	end 
end 
endgenerate

//与tx_able相关，即与axis_intf.tvalid[1]同步
assign  frm_info_dly1		= axis_intf[DLY-1].tuser;
assign 	m_axis_intf.tvalid	= (|tx_able) ? axis_intf[DLY-1].tvalid	: 1'b0;	
assign 	m_axis_intf.tdata	= (|tx_able) ? axis_intf[DLY-1].tdata	: {DW{1'b0}};
assign 	m_axis_intf.tkeep	= (|tx_able) ? axis_intf[DLY-1].tkeep	: {KW{1'b0}};
assign 	m_axis_intf.tuser	= (|tx_able) ? axis_intf[DLY-1].tuser	: {UW{1'b0}};
assign 	m_axis_intf.tlast	= (|tx_able) ? axis_intf[DLY-1].tlast	: 1'b0;

//延拍
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
		axis_sof_dly	<= {DLY{1'b0}};
	else if(s_axis_intf.tvalid)
		axis_sof_dly	<= {axis_sof_dly[0+:(DLY-1)], axis_sof};
end 

always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)begin
		axis_intf[0].tready		<= 1'b0;
		axis_intf[0].tvalid		<= 1'b0;
		axis_intf[0].tdata		<= '0;
		axis_intf[0].tkeep		<= '0;
		axis_intf[0].tuser		<= '0;
		axis_intf[0].tlast		<= 1'b0;
	end 
	else begin
		axis_intf[0].tvalid		<= s_axis_intf.tvalid ;
		axis_intf[0].tdata		<= s_axis_intf.tdata  ;
		axis_intf[0].tkeep		<= s_axis_intf.tkeep  ;
		axis_intf[0].tuser		<= s_axis_intf.tuser  ;
		axis_intf[0].tlast		<= s_axis_intf.tlast  ;
	end
end 

generate for(genvar ii = 1; ii < DLY; ii = ii + 1) begin
	always @(posedge sys_clk or posedge sys_rst)begin
		if(sys_rst)begin
			axis_intf[ii].tready<= 1'b0;
			axis_intf[ii].tvalid<= 1'b0;
			axis_intf[ii].tdata	<= '0;
			axis_intf[ii].tkeep	<= '0;
			axis_intf[ii].tuser	<= '0;
			axis_intf[ii].tlast	<= 1'b0;
		end 
		else begin
			axis_intf[ii].tvalid<= axis_intf[ii-1].tvalid ;
			axis_intf[ii].tdata	<= axis_intf[ii-1].tdata  ;
			axis_intf[ii].tkeep	<= axis_intf[ii-1].tkeep  ;
			axis_intf[ii].tuser	<= axis_intf[ii-1].tuser  ;
			axis_intf[ii].tlast	<= axis_intf[ii-1].tlast  ;
		end
	end 
end 
endgenerate


generate for(genvar ii = 0; ii < PORT; ii = ii + 1) begin
	ram_ctrl_mod #(
		.WWIDTH                 (17		                ),
		.RWIDTH                 (17		                ),
		.DEPTH                  (RSTRM	                ),
		.READ_LATENCY_B         (1                      )
	)u_ram_seq_cnt_chn(
		.rst                    (sys_rst                ),
		.clka                   (sys_clk                ),
		.wea                    (ram_chn_wren	[ii]	),
		.addra                  (ram_chn_waddr  [ii]    ),
		.dina                   (ram_chn_wdata	[ii]	),

		.clkb                   (sys_clk				),
		.addrb                  (ram_chn_raddr	[ii]    ),
		.doutb                  (ram_chn_rdata	[ii]	)
	);
	
	ram_ctrl_mod #(
		.WWIDTH                 (64		                ),
		.RWIDTH                 (64		                ),
		.DEPTH                  (RSTRM					),
		.READ_LATENCY_B         (1                      )
	)u_ram_time_ctrl_mod(
		.rst                    (sys_rst                ),
		.clka                   (sys_clk                ),
		.wea                    (ram_chn_wren	[ii]	),
		.addra                  (ram_chn_waddr	[ii]	),
		.dina                   (time_cnt				),

		.clkb                   (sys_clk                ),
		.addrb                  (ram_chn_raddr	[ii]	),
		.doutb                  (ram_rdata_time	[ii]	)
	);	
	
	
end 
endgenerate

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac0_indiv_rx_count <= 64'b0;
	else if(cnt_rst)
		mac0_indiv_rx_count <= 64'b0;
	else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (tx_able[0] == 1'b1) & frm_info_dly1.port == 1'b0)
		mac0_indiv_rx_count <= mac0_indiv_rx_count + 64'd1;
	else
		mac0_indiv_rx_count <= mac0_indiv_rx_count;
end


always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac0_indiv_dis_count <= 64'b0;
	else if(cnt_rst)
		mac0_indiv_dis_count <= 64'b0;
	else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (tx_able[0] == 1'b0) & frm_info_dly1.port == 1'b0)
		mac0_indiv_dis_count <= mac0_indiv_dis_count + 64'd1;
	else
		mac0_indiv_dis_count <= mac0_indiv_dis_count;
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac0_indiv_stream_dis_count <= 64'b0;
	else if(cnt_rst)
		mac0_indiv_stream_dis_count <= 64'b0;
	else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (tx_able[0] == 1'b0) & frm_info_dly1.port == 1'b0 & frm_info_dly.cb_en == 1'b1 && frm_info_dly.stream_en == 1'b0)
		mac0_indiv_stream_dis_count <= mac0_indiv_stream_dis_count + 64'd1;
	else
		mac0_indiv_stream_dis_count <= mac0_indiv_stream_dis_count;
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac1_indiv_rx_count <= 64'b0;
	else if(cnt_rst)
		mac1_indiv_rx_count <= 64'b0;
	else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (tx_able[1] == 1'b1) & frm_info_dly1.port == 1'b1)
		mac1_indiv_rx_count <= mac1_indiv_rx_count + 64'd1;
	else
		mac1_indiv_rx_count <= mac1_indiv_rx_count;
end


always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac1_indiv_dis_count <= 64'b0;
	else if(cnt_rst)
		mac1_indiv_dis_count <= 64'b0;
	else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (tx_able[1] == 1'b0) & frm_info_dly1.port == 1'b1)
		mac1_indiv_dis_count <= mac1_indiv_dis_count + 64'd1;
	else
		mac1_indiv_dis_count <= mac1_indiv_dis_count;
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac1_indiv_stream_dis_count <= 64'b0;
	else if(cnt_rst)
		mac1_indiv_stream_dis_count <= 64'b0;
	else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (tx_able[1] == 1'b0) & frm_info_dly1.port == 1'b1& frm_info_dly.cb_en == 1'b1 && frm_info_dly.stream_en == 1'b0)
		mac1_indiv_stream_dis_count <= mac1_indiv_stream_dis_count + 64'd1;
	else
		mac1_indiv_stream_dis_count <= mac1_indiv_stream_dis_count;
end

endmodule
