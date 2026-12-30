`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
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
//////////////////////////////////////////////////////////////////////////////////
// `define AI_REVIEW

`ifndef AI_REVIEW

import eth_pkg::*;
module vr_orig#(
	parameter 						DW		= 128			,
	parameter 						UW		= 32			,
	parameter 						KW		= DW/8			,
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk					,
	input 							sys_rst					,
	input 							cnt_rst					,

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
assign frm_info		= s_axis_intf.tuser;
// assign ram_raddr	= frm_info.stream_id;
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
//ʱ���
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

//����
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
		axis_sof_dly	<= {DLY{1'b0}};
	else if(s_axis_intf.tvalid)
		axis_sof_dly	<= {axis_sof_dly[0+:(DLY-1)], axis_sof};
end 

//��axis_intf.tvalid[0]ͬ��
assign frm_info_dly		= axis_intf[0].tuser;

assign seq_lock			= (ram_wren & ram_waddr == frm_info_dly.stream_id && frm_info_dly.stream_en) ? ram_wdata : ram_rdata;	
//��������д�������ram�е�ֵ��δ���£�Ӧʹ���ϴλ����ֵ,��ram_wdata

initial begin
    ram_raddr = 0;
end

always @(posedge sys_clk)begin
    ram_raddr <= s_axis_intf.tvalid && axis_sof ? frm_info.stream_id : ram_raddr;
end 


always @(posedge sys_clk)begin
    if(sys_rst) begin 
		tx_able		<= 1'b0;
		ram_wren	<= 1'b0;
		ram_waddr	<= {RSTRM_DW{1'd0}};
		ram_wdata	<= 80'd0;
	end 
	else if(axis_sof_dly[0] & axis_intf[0].tvalid) begin	
		ram_waddr	<= frm_info_dly.stream_id;
		if(~vector_recovery_en) begin 						//���лָ��㷨�ر�
			tx_able		<= 1'b1;
			ram_wren	<= 1'b0;
			ram_wdata	<= 80'd0;
		end 
		else if(frm_info_dly.cb_en == 1'b0 || frm_info_dly.stream_en == 1'b0) begin //�����֡����������֡
			tx_able		<= 1'b1;
			ram_wren	<= 1'b0;
			ram_wdata	<= 80'd0;
		end 
		else if(tx_en) begin 							//���֡�����ǳ�ʱʹ�ܴ�
			tx_able		<= 1'b1;
			ram_wren	<= 1'b1;
			ram_wdata	<= {64'd1,frm_info_dly.cb_cnt};
		end	
		else if(frm_info_dly.cb_cnt <= seq_lock[15:0]) begin //���֡����ǰseq_cnt <= ram�е�seq_cnt
			if(seq_lock[15:0] - frm_info_dly.cb_cnt <= cfg_recov_seqnum_lock) begin	 				//��ֵ��cfg_recov_seqnum_lock��
				if(seq_lock[seq_lock[15:0] - frm_info_dly.cb_cnt + SEQ_DW] == 1'b0) begin				//��ʷ������û��ͨ����֡��ʹ�ܣ�ͨ��
					tx_able				<= 1'b1;
					ram_wren			<= 1'b1;
			        ram_wdata			<= seq_lock;
			        ram_wdata[seq_lock[15:0] - frm_info_dly.cb_cnt + 16]<= 1'b1; 
				end
				else begin 							//��ʷ�����Ѿ�ͨ����֡����ʹ�ܣ���ͨ��
					tx_able				<= 1'b0;
					ram_wren			<= 1'b0;
				end 
			end 
			else if(MAX_SEQ - seq_lock[15:0] + frm_info_dly.cb_cnt <= cfg_recov_seqnum_lock) begin		//��ֵ��cfg_recov_seqnum_lock�ڣ�ֱ������
					tx_able				<= 1'b1;
					ram_wren			<= 1'b1;
					ram_wdata[15:0]		<= frm_info_dly.cb_cnt;
					ram_wdata[79:16] 	<= seq_lock[79:16] << (MAX_SEQ - seq_lock[15:0] + frm_info_dly.cb_cnt); 
					ram_wdata[16] 		<= 1'b1;
			end 
			else begin 								//��ֵ��cfg_recov_seqnum_lock��
				if(cfg_seqnumout_disen) begin 		//��ֵ��cfg_recov_seqnum_lock�ⶪ֡ʹ�ܿ���
					tx_able				<= 1'b0;
					ram_wren			<= 1'b0;
		        end 
				else begin 							//��ֵ��cfg_recov_seqnum_lock�ⶪ֡ʹ�ܹر�
					if((seq_lock[15:0] - frm_info_dly.cb_cnt) >= (MAX_SEQ - seq_lock[15:0] + frm_info_dly.cb_cnt)) begin	//���ٽ���������ƫ��
						tx_able				<= 1'b1;
						ram_wren			<= 1'b1;
						ram_wdata[15:0]		<= frm_info_dly.cb_cnt;
						ram_wdata[79:16] 	<= seq_lock[79:16] << (seq_lock[15:0] - frm_info_dly.cb_cnt); 
						ram_wdata[16] 		<= 1'b1;
					end 
					else begin
						tx_able				<= 1'b1;
						ram_wren			<= 1'b1;
						ram_wdata[15:0]		<= frm_info_dly.cb_cnt;
						ram_wdata[79:16] 	<= seq_lock[79:16] << (MAX_SEQ - seq_lock[15:0] + frm_info_dly.cb_cnt); 
						ram_wdata[16] 		<= 1'b1;
					end		
				end 
			end 
		end 
		else begin		//���֡����ǰseq_cnt > ram�е�seq_cnt 
			if(frm_info_dly.cb_cnt - seq_lock[15:0] <= cfg_recov_seqnum_lock) begin	 				//��ֵ��cfg_recov_seqnum_lock�ڣ�ֱ������
					tx_able				<= 1'b1;
					ram_wren			<= 1'b1;
					ram_wdata[15:0]		<= frm_info_dly.cb_cnt;
					ram_wdata[79:16] 	<= seq_lock[79:16] << (frm_info_dly.cb_cnt - seq_lock[15:0]); 
					ram_wdata[16] 		<= 1'b1;				
			end 
			else if(MAX_SEQ - frm_info_dly.cb_cnt + seq_lock[15:0]<= cfg_recov_seqnum_lock) begin	//��ֵ��cfg_recov_seqnum_lock��
				if(seq_lock[MAX_SEQ - frm_info_dly.cb_cnt + seq_lock[15:0] + SEQ_DW] == 1'b0) begin	//��ʷ������û��ͨ����֡��ʹ�ܣ�ͨ��
					tx_able				<= 1'b1;
					ram_wren			<= 1'b1;
			        ram_wdata			<= seq_lock;
			        ram_wdata[MAX_SEQ - frm_info_dly.cb_cnt + seq_lock[15:0] + SEQ_DW]<= 1'b1; 
				end 
				else begin						//��ʷ�����Ѿ�ͨ����֡����ʹ�ܣ���ͨ��
					tx_able				<= 1'b0;
					ram_wren			<= 1'b0;
				end 
			end 
			else begin							//��ֵ��cfg_recov_seqnum_lock��
				if(cfg_seqnumout_disen) begin	//��ֵ��cfg_recov_seqnum_lock�ⶪ֡ʹ�ܿ���
					tx_able				<= 1'b0;
					ram_wren			<= 1'b0;
		        end 
				else begin						//��ֵ��cfg_recov_seqnum_lock�ⶪ֡ʹ�ܹر�
					if((frm_info_dly.cb_cnt - seq_lock[15:0]) > (MAX_SEQ - frm_info_dly.cb_cnt + seq_lock[15:0])) begin	//���ٽ���������ƫ��
						tx_able				<= 1'b1;
						ram_wren			<= 1'b1;
						ram_wdata[15:0]		<= frm_info_dly.cb_cnt;
						ram_wdata[79:16] 	<= seq_lock[79:16] << (frm_info_dly.cb_cnt - seq_lock[15:0]); 
						ram_wdata[16] 		<= 1'b1;
					end 
					else begin
						tx_able				<= 1'b1;
						ram_wren			<= 1'b1;
						ram_wdata[15:0]		<= frm_info_dly.cb_cnt;
						ram_wdata[79:16] 	<= seq_lock[79:16] << (MAX_SEQ - frm_info_dly.cb_cnt + seq_lock[15:0]); 
						ram_wdata[16] 		<= 1'b1;
					end		
				end
			end 
		end 
	end 
	else begin 
		tx_able		<= tx_able;
		ram_wren	<= 1'b0;
		ram_waddr	<= ram_waddr;
		ram_wdata	<= ram_wdata;
	end 
end 

//��tx_able��أ�����axis_intf.tvalid[1]ͬ��
assign  frm_info_dly1		= axis_intf[DLY-1].tuser;
assign 	m_axis_intf.tvalid	= (tx_able) ? axis_intf[DLY-1].tvalid		: 1'b0;	
assign 	m_axis_intf.tdata	= (tx_able) ? axis_intf[DLY-1].tdata	    : {DW{1'b0}};
assign 	m_axis_intf.tkeep	= (tx_able) ? axis_intf[DLY-1].tkeep	    : {KW{1'b0}};
// assign 	m_axis_intf.tuser	= (tx_able) ? axis_intf[DLY-1].tuser	[0]	: {UW{1'b0}};
//����dscp stream_id �� �˿ں�
assign 	m_axis_intf.tuser	= (tx_able) ? {axis_intf[DLY-1].tuser[ETH_INFO_BW-1:ETH_INFO_BW-RSTRM_DW],axis_intf[DLY-1].tuser[128:123],axis_intf[DLY-1].tuser[0]} : {UW{1'b0}};
assign 	m_axis_intf.tlast	= (tx_able) ? axis_intf[DLY-1].tlast		: 1'b0;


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
    .RWIDTH                 (64		                   	),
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