`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/12/12 10:20:00
// Design Name:
// Module Name: cfg_speed_ctrl_mod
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

module cfg_speed_ctrl_mod#(
    parameter                       CHNL    	= 256   ,
    parameter                       CHNL_DW 	= 8     ,
    parameter                       SUBCHNL 	= 256   ,
    parameter                       SUBCHNL_DW 	= 8     ,
    parameter                       ILA_ENA 	= 0
)(
    input                           sys_clk         	,
    input                           sys_rst         	,

    input                           cfg_en          	,
    input           [CHNL_DW-1:0]   cfg_chnl        	,
    input           [63:0]          cfg_txspeed     	,

    input           [CHNL_DW-1:0]   data_tx_chnl    	,
    input                           data_tx_chnl_vld	,
    input           [15:0]          data_tx_keep	   	,
    input                           data_tx_last    	,

	output logic	[63:0]			time_cnt			,
	output logic					next_time_wren		,
	output logic	[CHNL_DW-1:0]   next_time_waddr	    ,
	output logic	[63:0]			next_time
);

logic           [63:0]              rd_txspeed          ;
logic			[CHNL_DW-1:0]   	data_tx_chnl_lock	;
logic                               data_tx_chnl_vld_d1 ;
logic                               data_tx_chnl_vld_d2 ;
logic           [CHNL_DW-1:0]       data_tx_chnl_d1     ;
logic           [CHNL_DW-1:0]       data_tx_chnl_d2     ;
logic                               data_tx_last_d1     ;
logic                               data_tx_last_d2     ;
logic                               data_tx_sof   		;

logic           [CHNL_DW-1:0]       next_time_raddr     ;
logic           [63:0]              rd_next_time        ;
logic           [63:0]              frm_start_time      ;
logic           [63:0]              gap		            ;
logic           [63:0]              start_time_lock		;
logic           [63:0]              fram_gap            ;

//时间轴
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        time_cnt    <= 64'd0;
    else
        time_cnt    <= time_cnt + 1'b1;
end

//通道锁定，读ram通道
assign next_time_raddr = data_tx_chnl_vld ? data_tx_chnl : data_tx_chnl_lock;
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)  
		data_tx_chnl_lock	<= {CHNL_DW{1'b0}}; 
	else if(data_tx_chnl_vld)
		data_tx_chnl_lock	<= data_tx_chnl;
	else 
		data_tx_chnl_lock	<= data_tx_chnl_lock;
end 

//延两拍，与ram读出的速率和预定的帧起始时间对齐
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)  begin
        data_tx_chnl_d1     <= {CHNL_DW{1'b0}};
        data_tx_chnl_d2     <= {CHNL_DW{1'b0}};
        data_tx_chnl_vld_d1 <= 1'b0;
        data_tx_chnl_vld_d2 <= 1'b0;
        data_tx_last_d1     <= 1'b0;
        data_tx_last_d2     <= 1'b0;
    end
    else begin
        data_tx_chnl_d1     <= data_tx_chnl;
        data_tx_chnl_d2     <= data_tx_chnl_d1;
        data_tx_chnl_vld_d1 <= data_tx_chnl_vld;
        data_tx_chnl_vld_d2 <= data_tx_chnl_vld_d1;
        data_tx_last_d1     <= data_tx_last;
        data_tx_last_d2     <= data_tx_last_d1;
    end
end

//帧头标识
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        data_tx_sof   <= 1'b1;
    else if(data_tx_chnl_vld_d2)
        data_tx_sof   <= data_tx_last_d2;
    else
        data_tx_sof   <= data_tx_sof;
end

//更新写入ram的写使能与通道号
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst) begin
        next_time_wren  <= 1'b0;
        next_time_waddr <= {CHNL_DW{1'b0}};
    end
    else begin
        next_time_wren  <= data_tx_chnl_vld_d2 & data_tx_last_d2;
        next_time_waddr <= data_tx_chnl_d2;
    end
end

//锁定帧起始时间
assign frm_start_time = (data_tx_chnl_vld_d2 & data_tx_sof) ? time_cnt : start_time_lock;
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)  
		start_time_lock	<= 64'd0; 
	else if(data_tx_chnl_vld_d2 & data_tx_sof)
		start_time_lock	<= time_cnt;
	else 
		start_time_lock	<= start_time_lock;
end 

//计算当前帧需要延迟的间隔
assign fram_gap = (gap + rd_txspeed) >> 12;
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        gap	<= 64'd0;
    else if(data_tx_chnl_vld_d2 & data_tx_last_d2)//֡β
		gap	<= gap;
    else if(data_tx_chnl_vld_d2 & data_tx_sof)//֡ͷ
        gap	<= rd_txspeed;
    else if(data_tx_chnl_vld_d2)  //帧中
        gap	<= gap + rd_txspeed;
end

//根据ram的预定的帧起始时间rd_next_time、计算的当前间隔fram_gap与帧起始时间frm_start_time，
//更新写入ram的下次帧起始时间
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        next_time    <= 64'd0;
    else if(data_tx_chnl_vld_d2 & data_tx_last_d2) begin  //֡β
		if(frm_start_time >= rd_next_time) begin 
			if((fram_gap >= frm_start_time - rd_next_time) && rd_next_time != 64'd0)
				next_time	<= fram_gap + time_cnt - (frm_start_time - rd_next_time);
			else if(({fram_gap,1'b0} >=  frm_start_time - rd_next_time) && rd_next_time != 64'd0)
				next_time	<= time_cnt;
			else
				next_time	<= fram_gap + time_cnt;
		end
		else
			next_time	<= fram_gap + time_cnt + (rd_next_time - frm_start_time);
    end
end

ram_ctrl_mod #(
    .WWIDTH                 (64                         ),
    .RWIDTH                 (64                         ),
    .DEPTH                  (CHNL                       ),
    .READ_LATENCY_B         (2                          )
)u_ram_cfg_txspeed(
    .rst                    (sys_rst                    ),
    .clka                   (sys_clk                    ),
    .wea                    (cfg_en                     ),
    .addra                  (cfg_chnl                   ),
    .dina                   (cfg_txspeed                ),

    .clkb                   (sys_clk                    ),
    .addrb                  (next_time_raddr            ),
    .doutb                  (rd_txspeed                 )
);

ram_ctrl_mod #(
    .WWIDTH                 (64                         ),
    .RWIDTH                 (64                         ),
    .DEPTH                  (CHNL                       ),
    .READ_LATENCY_B         (2                          )
)u_ram_next_txtime(
    .rst                    (sys_rst                    ),
    .clka                   (sys_clk                    ),
    .wea                    (next_time_wren             ),
    .addra                  (next_time_waddr            ),
    .dina                   (next_time					),

    .clkb                   (sys_clk                    ),
    .addrb                  (next_time_raddr            ),
    .doutb                  (rd_next_time				)
);

endmodule
