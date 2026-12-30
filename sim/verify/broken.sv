`timescale 1ns / 1ps
////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2026/03/05 09:28:00
// Design Name:
// Module Name: vector_recovery_mod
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
////////////////////////////////////////////////////////////////////////////////
// `define AI_REVIEW

`ifndef AI_REVIEW

import eth_pkg::*;
module vr_broken#(
	parameter 						DW		= 128			,
	parameter 						UW		= 32			,
	parameter 						KW		= DW/8			,
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk					,
	input 							sys_rst					,
	input							cnt_rst					,

	input							vector_recovery_en		,
	input							cfg_eth_mod				,
	input			[31:0]			cfg_timeout_ms_1g		,
	input			[31:0]			cfg_timeout_ms_10g		,
	input			[15:0]			cfg_recov_seqnum		,
	input							cfg_seqnumout_disen		,

	input							latent_error_en			,
	input			[31:0]			latent_error_period		,
	input			[31:0]			latent_error_reset_period,
	input			[15:0]			latent_error_thresh 	,
	output	logic	[63:0]			latend_error_difference	,

	output	logic	[63:0]			vector_rx_cb_count		,
	output	logic	[63:0]			vector_rx_cb_dis_count	,
	output	logic	[63:0]			vector_rx_nocb_count	,
	output	logic	[63:0]			vector_rx_nocb_dis_count,

	mac_user_intf.sink				s_axis_intf				,
	mac_user_intf.source			m_axis_intf
);

// [时序优化] DLY 由 2 改为 3：决策模块拆为两级流水后，tx_able 输出相对原设计多 1 拍延迟；
// 同步增加 1 级帧缓冲，使 tx_able 与 axis_intf[DLY-1].tvalid 相位对齐，保证帧门控（m_axis_intf.tvalid/tdata）正确。
localparam 	DLY 	= 3;
localparam	SEQ_DW	= 16'd16;
localparam	MAX_SEQ	= 17'd65536;

mac_user_intf#(.DW(256),.UW(ETH_INFO_BW))	axis_intf[DLY-1:0]()	;
eth_info						frm_info				;
eth_info						frm_info_dly			;
eth_info						frm_info_dly1			;
logic			[5:0]			cfg_recov_seqnum_lock	;
logic							axis_sof				;
logic			[DLY-1:0]		axis_sof_dly			;
logic			[63:0]			cfg_timeout				;
logic			[63:0]			time_cnt				;
logic							tx_able					;
logic							ram_wren				;
logic			[RSTRM_DW-1:0]	ram_waddr				;
logic			[79:0]			ram_wdata				;
logic			[RSTRM_DW-1:0]	ram_raddr				;
logic			[79:0]			ram_rdata				;
logic			[63:0]			ram_rdata_time			;

logic			[63:0]			latent_error_period_lock		;
logic			[63:0]			latent_error_reset_period_lock	;
logic			[63:0]			period_time_cnt			;
logic			[63:0]			reset_period_time_cnt	;
logic			[63:0]			latent_error_cnt		;

logic			[79:0]			seq_lock				;
// [时序优化-流水拆分] 第一级到第二级的中间锁存寄存器：
// 第一级在帧起始时刻锁存判决所需的样本（seq_lock、tx_en、frm_info_dly 相关字段），
// 第二级基于样本完成判决，把原单级过深的组合逻辑（动态位访问 + 大位移位）拆为两段，缩短组合路径、满足时序。
logic							dec_valid				; // 帧起始标志：第一级已锁存样本，第二级据此判决
logic			[79:0]			snap_seq_lock			; // 锁存当前帧的 seq_lock
logic							snap_tx_en			; // 锁存当前帧的 tx_en
logic			[15:0]			snap_cb_cnt			; // 锁存当前帧的 cb_cnt
logic							snap_cb_en			; // 锁存当前帧的 cb_en
logic							snap_stream_en		; // 锁存当前帧的 stream_en
logic							snap_recovery_en		; // 锁存 vector_recovery_en
assign frm_info		= s_axis_intf.tuser;
assign ram_raddr	= frm_info.stream_id;
assign tx_en 		= (time_cnt >= ram_rdata_time + cfg_timeout || ram_rdata_time == 64'd0) ? 1'b1 : 1'b0;
assign s_axis_intf.tready = m_axis_intf.tready;
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
		cfg_recov_seqnum_lock	<= 6'd63;
	else if(cfg_recov_seqnum < 16'd64 && cfg_recov_seqnum >= 16'd0)
		cfg_recov_seqnum_lock	<= cfg_recov_seqnum;
	else
		cfg_recov_seqnum_lock	<= cfg_recov_seqnum_lock;
end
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
assign frm_info_dly		= axis_intf[0].tuser;

assign seq_lock			= (ram_wren & ram_waddr == frm_info_dly.stream_id && frm_info_dly.stream_en) ? ram_wdata : ram_rdata;
//处于连续写的情况，ram中的值还未更新，应使用上次缓存的值,即ram_wdata

// [时序优化-流水拆分-第一级]
// 原单级判决逻辑中，seq_lock 的 64 位动态位访问 + cfg_recov_seqnum_lock 内外的多次比较 + 64 位大位移位全部落在同一拍，组合路径过深。
// 第一级仅承担“样本锁存”：在帧起始时刻记录 frm_info_dly 各字段、当前 seq_lock、tx_en，并锁存帧写地址 ram_waddr；
// 真正的判断下沉到第二级完成，使组合路径被拆为两段，缓解时序压力。
// 注：此级不产生 tx_able/ram_wren/ram_wdata，仅设置 dec_valid 标志，由第二级据此样本输出判决结果。
always @(posedge sys_clk)begin
    if(sys_rst) begin
		dec_valid         <= 1'b0;
		ram_waddr         <= {RSTRM_DW{1'd0}};
		snap_seq_lock     <= {80'd0};
		snap_tx_en        <= 1'b0;
		snap_cb_cnt       <= {16'd0};
		snap_cb_en        <= 1'b0;
		snap_stream_en    <= 1'b0;
		snap_recovery_en  <= 1'b0;
	end
	else if(axis_sof_dly[0] & axis_intf[0].tvalid) begin
		// 帧起始：锁存样本
		dec_valid         <= 1'b1;
		ram_waddr         <= frm_info_dly.stream_id;
		snap_seq_lock     <= seq_lock;
		snap_tx_en        <= tx_en;
		snap_cb_cnt       <= frm_info_dly.cb_cnt;
		snap_cb_en        <= frm_info_dly.cb_en;
		snap_stream_en    <= frm_info_dly.stream_en;
		snap_recovery_en  <= vector_recovery_en;
	end else begin
		dec_valid         <= 1'b0;
		ram_waddr         <= ram_waddr;
		snap_seq_lock     <= snap_seq_lock;
		snap_tx_en        <= snap_tx_en;
		snap_cb_cnt       <= snap_cb_cnt;
		snap_cb_en        <= snap_cb_en;
		snap_stream_en    <= snap_stream_en;
		snap_recovery_en  <= snap_recovery_en;
	end
end

// [时序优化-流水拆分-第二级]
// 基于第一级锁存的样本完成判断，输出 tx_able/ram_wren/ram_wdata。
// 与原设计判断逻辑完全等价（分支顺序、条件、移位均保持一致）；
// 因组合路径已被第一级拆分，本级的时序裕度更宽松。
// 非帧起始周期（dec_valid 为 0）保持上一拍输出，与原设计 else 保持路径一致。
always @(posedge sys_clk)begin
    if(sys_rst) begin
		tx_able		<= 1'b0;
		ram_wren	<= 1'b0;
		ram_wdata	<= 80'd0;
	end
	else if(dec_valid) begin
		if(~snap_recovery_en) begin 						// 序列恢复算法关闭
			tx_able		<= 1'b1;
			ram_wren	<= 1'b0;
			ram_wdata	<= 80'd0;
		end
		else if(snap_cb_en == 1'b0 || snap_stream_en == 1'b0) begin // 非余度帧或不在流表的帧
			tx_able		<= 1'b1;
			ram_wren	<= 1'b0;
			ram_wdata	<= 80'd0;
		end
		else if(snap_tx_en) begin 							// 余度帧，但是超时使能打开
			tx_able		<= 1'b1;
			ram_wren	<= 1'b1;
			ram_wdata	<= {64'd1,snap_cb_cnt};
		end
		else if(snap_cb_cnt <= snap_seq_lock[15:0]) begin // 余度帧，当前seq_cnt <= ram中的seq_cnt
			if(snap_seq_lock[15:0] - snap_cb_cnt <= cfg_recov_seqnum_lock) begin	 				// 差值在cfg_recov_seqnum_lock内
				if(snap_seq_lock[snap_seq_lock[15:0] - snap_cb_cnt + SEQ_DW] == 1'b0) begin				// 历史窗口内没有通过该帧，使能，通过
					tx_able				<= 1'b1;
					ram_wren			<= 1'b1;
			        ram_wdata			<= snap_seq_lock;
			        ram_wdata[snap_seq_lock[15:0] - snap_cb_cnt + 16]<= 1'b1;
				end
				else begin 							// 历史窗口已经通过该帧，不使能，不通过
					tx_able				<= 1'b0;
					ram_wren			<= 1'b0;
				end
			end
			else if(MAX_SEQ - snap_seq_lock[15:0] + snap_cb_cnt <= cfg_recov_seqnum_lock) begin		// 差值在cfg_recov_seqnum_lock内，直接左移
					tx_able				<= 1'b1;
					ram_wren			<= 1'b1;
					ram_wdata[15:0]		<= snap_cb_cnt;
					ram_wdata[79:16] 	<= snap_seq_lock[79:16] << (MAX_SEQ - snap_seq_lock[15:0] + snap_cb_cnt);
					ram_wdata[16] 		<= 1'b1;
			end
			else begin 								// 差值在cfg_recov_seqnum_lock外
				if(cfg_seqnumout_disen) begin 		// 差值在cfg_recov_seqnum_lock外丢帧使能开启
					tx_able				<= 1'b0;
					ram_wren			<= 1'b0;
	        end
				else begin 							// 差值在cfg_recov_seqnum_lock外丢帧使能关闭
					if((snap_seq_lock[15:0] - snap_cb_cnt) >= (MAX_SEQ - snap_seq_lock[15:0] + snap_cb_cnt)) begin	// 找临近的做窗口偏移
						tx_able				<= 1'b1;
						ram_wren			<= 1'b1;
						ram_wdata[15:0]		<= snap_cb_cnt;
						ram_wdata[79:16] 	<= snap_seq_lock[79:16] << (snap_seq_lock[15:0] - snap_cb_cnt);
						ram_wdata[16] 		<= 1'b1;
					end
					else begin
						tx_able				<= 1'b1;
						ram_wren			<= 1'b1;
						ram_wdata[15:0]		<= snap_cb_cnt;
						ram_wdata[79:16] 	<= snap_seq_lock[79:16] << (MAX_SEQ - snap_seq_lock[15:0] + snap_cb_cnt);
						ram_wdata[16] 		<= 1'b1;
					end
				end
			end
		end
		else begin		// 余度帧，当前seq_cnt > ram中的seq_cnt
			if(snap_cb_cnt - snap_seq_lock[15:0] <= cfg_recov_seqnum_lock) begin	 				// 差值在cfg_recov_seqnum_lock内，直接左移
					tx_able				<= 1'b1;
					ram_wren			<= 1'b1;
					ram_wdata[15:0]		<= snap_cb_cnt;
					ram_wdata[79:16] 	<= snap_seq_lock[79:16] << (snap_cb_cnt - snap_seq_lock[15:0]);
					ram_wdata[16] 		<= 1'b1;
			end
			else if(MAX_SEQ - snap_cb_cnt + snap_seq_lock[15:0]<= cfg_recov_seqnum_lock) begin	// 差值在cfg_recov_seqnum_lock内
				if(snap_seq_lock[MAX_SEQ - snap_cb_cnt + snap_seq_lock[15:0] + SEQ_DW] == 1'b0) begin	// 历史窗口内没有通过该帧，使能，通过
					tx_able				<= 1'b1;
					ram_wren			<= 1'b1;
			        ram_wdata			<= snap_seq_lock;
			        ram_wdata[MAX_SEQ - snap_cb_cnt + snap_seq_lock[15:0] + SEQ_DW]<= 1'b1;
				end
				else begin						// 历史窗口已经通过该帧，不使能，不通过
					tx_able				<= 1'b0;
					ram_wren			<= 1'b0;
				end
			end
			else begin							// 差值在cfg_recov_seqnum_lock外
				if(cfg_seqnumout_disen) begin	// 差值在cfg_recov_seqnum_lock外丢帧使能开启
					tx_able				<= 1'b0;
					ram_wren			<= 1'b0;
	        end
				else begin						// 差值在cfg_recov_seqnum_lock外丢帧使能关闭
					if((snap_cb_cnt - snap_seq_lock[15:0]) > (MAX_SEQ - snap_cb_cnt + snap_seq_lock[15:0])) begin	// 找临近的做窗口偏移
						tx_able				<= 1'b1;
						ram_wren			<= 1'b1;
						ram_wdata[15:0]		<= snap_cb_cnt;
						ram_wdata[79:16] 	<= snap_seq_lock[79:16] << (snap_cb_cnt - snap_seq_lock[15:0]);
						ram_wdata[16] 		<= 1'b1;
					end
					else begin
						tx_able				<= 1'b1;
						ram_wren			<= 1'b1;
						ram_wdata[15:0]		<= snap_cb_cnt;
						ram_wdata[79:16] 	<= snap_seq_lock[79:16] << (MAX_SEQ - snap_cb_cnt + snap_seq_lock[15:0]);
						ram_wdata[16] 		<= 1'b1;
					end
				end
			end
		end
	end
	else begin
		tx_able		<= tx_able;
		ram_wren	<= 1'b0;
		ram_wdata	<= ram_wdata;
	end
end

//与tx_able相关，即与axis_intf.tvalid[1]同步
assign  frm_info_dly1		= axis_intf[DLY-1].tuser;
assign 	m_axis_intf.tvalid	= (tx_able) ? axis_intf[DLY-1].tvalid		: 1'b0;
assign 	m_axis_intf.tdata	= (tx_able) ? axis_intf[DLY-1].tdata	    : {DW{1'b0}};
assign 	m_axis_intf.tkeep	= (tx_able) ? axis_intf[DLY-1].tkeep	    : {KW{1'b0}};
// assign 	m_axis_intf.tuser	= (tx_able) ? axis_intf[DLY-1].tuser	[0]	: {UW{1'b0}};
//保留dscp stream_id 和 端口号
assign 	m_axis_intf.tuser	= (tx_able) ? {axis_intf[DLY-1].tuser[ETH_INFO_BW-1:ETH_INFO_BW-RSTRM_DW],axis_intf[DLY-1].tuser[128:123],axis_intf[DLY-1].tuser[0]} : {UW{1'b0}};
assign 	m_axis_intf.tlast	= (tx_able) ? axis_intf[DLY-1].tlast		: 1'b0;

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

ram_ctrl_mod #(
    .WWIDTH                 (80		                   	),
    .RWIDTH                 (80		                   	),
    .DEPTH                  (RSTRM						),
    .READ_LATENCY_B         (1                          )
)u_ram_seq_cnt_ctrl_mod(
    .rst                    (sys_rst                    ),
    .clka                   (sys_clk                    ),
    .wea                    (ram_wren	             	),
    .addra                  (ram_waddr            		),
    .dina                   (ram_wdata					),

    .clkb                   (sys_clk                    ),
    .addrb                  (ram_raddr	            	),
    .doutb                  (ram_rdata					)
);

ram_ctrl_mod #(
    .WWIDTH                 (64		                   	),
    .RWIDTH                 (64		               	),
    .DEPTH                  (RSTRM						),
    .READ_LATENCY_B         (1                          )
)u_ram_time_ctrl_mod(
    .rst                    (sys_rst                    ),
    .clka                   (sys_clk                    ),
    .wea                    (ram_wren	             	),
    .addra                  (ram_waddr            		),
    .dina                   (time_cnt					),

    .clkb                   (sys_clk                    ),
    .addrb                  (ram_raddr	            	),
    .doutb                  (ram_rdata_time				)
);

//----------------------------------------------------------------------------------------------------------------------
always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		latent_error_period_lock		<= S_COUNT;
	else
		latent_error_period_lock		<= latent_error_period * MS_COUNT;
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		latent_error_reset_period_lock	<= S_COUNT;
	else
		latent_error_reset_period_lock	<= latent_error_reset_period_lock * MS_COUNT;
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		period_time_cnt	<= 64'd0;
	else if((latent_error_en == 1'b0) || (period_time_cnt >= latent_error_period_lock - 1'b1))
		period_time_cnt	<= 64'd0;
	else
		period_time_cnt	<= period_time_cnt + 1'b1;
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		reset_period_time_cnt	<= 64'd0;
	else if((latent_error_en == 1'b0) || (reset_period_time_cnt >= latent_error_reset_period_lock - 1'b1))
		reset_period_time_cnt	<= 64'd0;
	else
		reset_period_time_cnt	<= reset_period_time_cnt + 1'b1;
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		latent_error_cnt	<= 64'd0;
	else if(vector_rx_cb_count >= vector_rx_cb_dis_count + latent_error_thresh)
		latent_error_cnt	<= vector_rx_cb_count - vector_rx_cb_dis_count;
	else
		latent_error_cnt	<= vector_rx_cb_dis_count - vector_rx_cb_count;
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		latend_error_difference	<= 64'd0;
	else if(latent_error_en) begin
		if(reset_period_time_cnt >= latent_error_reset_period_lock - 1'b1)
			latend_error_difference	<= 64'd0;
		else if((period_time_cnt >= latent_error_period_lock - 1'b1) && latent_error_cnt)
			latend_error_difference <= latend_error_difference + 1'b1;
		else
			latend_error_difference <= latend_error_difference;
	end
	else
		latend_error_difference	<= 64'd0;
end

 //----------------------------------------------------------------------------------------------------------------------
always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		vector_rx_cb_count <= 64'b0;
	else if(cnt_rst)
		vector_rx_cb_count <= 64'b0;
	else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (|tx_able == 1'b1) & frm_info_dly1.cb_en)
		vector_rx_cb_count <= vector_rx_cb_count + 64'd1;
	else
		vector_rx_cb_count <= vector_rx_cb_count;
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		vector_rx_cb_dis_count <= 64'b0;
	else if(cnt_rst)
		vector_rx_cb_dis_count <= 64'b0;
	else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (|tx_able == 1'b0) & frm_info_dly1.cb_en)
		vector_rx_cb_dis_count <= vector_rx_cb_dis_count + 64'd1;
	else
		vector_rx_cb_dis_count <= vector_rx_cb_dis_count;
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		vector_rx_nocb_count <= 64'b0;
	else if(cnt_rst)
		vector_rx_nocb_count <= 64'b0;
	else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (|tx_able == 1'b1) & (~frm_info_dly1.cb_en))
		vector_rx_nocb_count <= vector_rx_nocb_count + 64'd1;
	else
		vector_rx_nocb_count <= vector_rx_nocb_count;
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		vector_rx_nocb_dis_count <= 64'b0;
	else if(cnt_rst)
		vector_rx_nocb_dis_count <= 64'b0;
	else if(axis_intf[DLY-1].tvalid & axis_intf[DLY-1].tlast & (|tx_able == 1'b0) & (~frm_info_dly1.cb_en))
		vector_rx_nocb_dis_count <= vector_rx_nocb_dis_count + 64'd1;
	else
		vector_rx_nocb_dis_count <= vector_rx_nocb_dis_count;
end

endmodule


`else




`endif