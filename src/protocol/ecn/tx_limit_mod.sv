`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/12/12 10:20:00
// Design Name:
// Module Name: tx_limit_mod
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

module tx_limit_mod#(
    parameter                       SUBCHNL 	= 256   ,
    parameter                       SUBCHNL_DW 	= 8     ,
    parameter                       ILA_ENA 	= 0
)(
    input                           sys_clk         	,
    input                           sys_rst         	,

    input                           cfg_en          	,  
    input           [SUBCHNL_DW-1:0]cfg_chnl        	,
	input                           cfg_stop        	,
    input           [63:0]          cfg_txspeed     	,

	input 			[63:0]			time_cnt			,
	input 							next_time_wren		,
	input			[SUBCHNL_DW-1:0]next_time_waddr	    ,
	input 			[63:0]			next_time           ,

    output  logic   [SUBCHNL-1:0]      sch_queue_tready	,
    output  logic   [SUBCHNL-1:0]      sch_queue_unspeed
);

logic                               next_time_wren_d1   ;
logic                               next_time_wren_d2   ;
logic                               next_time_wren_d3   ;

logic                               next_time_rden      ;
logic           [SUBCHNL_DW-1:0]	next_time_raddr     ;
logic           [SUBCHNL_DW-1:0]	rd_cnt              ;
logic           [63:0]              rd_next_time        ;

logic                               next_time_rden_d1   ;
logic                               next_time_rden_d2   ;
logic           [SUBCHNL_DW-1:0]	next_time_raddr_d1  ;
logic           [SUBCHNL_DW-1:0]	next_time_raddr_d2  ;

logic           		          	tx_data_en          ;
logic           [SUBCHNL_DW-1:0]	tx_data_chnl        ;
logic           [SUBCHNL_DW:0]		tx_data             ;
logic           [SUBCHNL-1:0]		next_time_vld      	;

logic           [SUBCHNL-1:0]      	tx_stop             ;
logic           [SUBCHNL-1:0]      	tx_en             	;
logic           [SUBCHNL-1:0]      	tx_unspeed_lock     ;
logic           [SUBCHNL-1:0][SUBCHNL_DW:0]cfg_tx_cnt         ;//ram采用轮询的方式，报文最小3个vld，因此循环一轮最长时间为CHNL*3/4


ram_ctrl_mod #(
	.WWIDTH                 (64                         ),
	.RWIDTH                 (64                         ),
	.DEPTH                  (SUBCHNL                    ),
	.READ_LATENCY_B         (2                          )
)u_ram_next_txtime(
	.rst                    (sys_rst                    ),
	.clka                   (sys_clk                    ),
	.wea                    (next_time_wren		        ),
	.addra                  (next_time_waddr			),
	.dina                   (next_time					),

	.clkb                   (sys_clk                    ),
	.addrb                  (next_time_raddr			),
	.doutb                  (rd_next_time		 		)
);
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst) begin
        next_time_wren_d1   <= 1'b0;
        next_time_wren_d2   <= 1'b0;
        next_time_wren_d3   <= 1'b0;
    end
    else begin
        next_time_wren_d1   <= next_time_wren       ;
        next_time_wren_d2   <= next_time_wren_d1    ;
        next_time_wren_d3   <= next_time_wren_d2    ;
    end
end


always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        next_time_rden  <= 1'b0;
    else
        next_time_rden  <= 1'b1;
end

always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst) begin
        next_time_raddr <= {SUBCHNL_DW{1'b0}};
        rd_cnt          <= {SUBCHNL_DW{1'b0}};
    end
    else if(next_time_wren) begin
        next_time_raddr <= next_time_waddr;
        rd_cnt          <= rd_cnt == next_time_waddr ? rd_cnt + 1'b1 : rd_cnt;
    end
    else begin
        next_time_raddr <= rd_cnt;
        rd_cnt          <= rd_cnt + 1'b1;
    end
end

always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst) begin
        next_time_rden_d1   <= 1'b0;
        next_time_rden_d2   <= 1'b0;
        next_time_raddr_d1  <= {SUBCHNL_DW{1'b0}};
        next_time_raddr_d2  <= {SUBCHNL_DW{1'b0}};
    end
    else begin
        next_time_rden_d1   <= next_time_rden       ;
        next_time_rden_d2   <= next_time_rden_d1    ;
        next_time_raddr_d1  <= next_time_raddr      ;
        next_time_raddr_d2  <= next_time_raddr_d1   ;
    end
end

//写使能根据通道切换
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst) begin 
        tx_data_en		<= 1'b0;
        tx_data_chnl	<= {SUBCHNL_DW{1'b0}};
	end 
    else if(next_time_rden_d2) begin
        tx_data_en   	<= next_time_rden_d2;
        tx_data_chnl	<= next_time_raddr_d2;
    end
end

//根据读的时间戳与时间间隔得出tx_data，不间断更新每个通道的cfg_tx_cnt
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst) begin
        tx_data         <= {(SUBCHNL_DW+1){1'b1}};
    end
    else if(next_time_wren_d3 & next_time_rden_d2) begin
		if(time_cnt <= rd_next_time) begin 
			if(rd_next_time - time_cnt > SUBCHNL )
				tx_data <= {(SUBCHNL_DW+1){1'b1}};
			else if(rd_next_time - time_cnt == 0)
				tx_data <= {{SUBCHNL_DW{1'b0}},1'b1};
			else 
				tx_data <= rd_next_time - time_cnt;
		end		
		else begin 
			tx_data <= {{SUBCHNL_DW{1'b0}},1'b1};
		end 
    end
    else if(next_time_rden_d2) begin
        if(next_time_vld[next_time_raddr_d2]) begin
			if(time_cnt < rd_next_time) begin 
				if(rd_next_time - time_cnt > SUBCHNL )
					tx_data <= {(SUBCHNL_DW+1){1'b1}};
				else if(rd_next_time - time_cnt == 0)
					tx_data <= {{SUBCHNL_DW{1'b0}},1'b1};
				else 
					tx_data <= rd_next_time - time_cnt;
			end
			else if(rd_next_time == 64'd0) 
				tx_data <= {(SUBCHNL_DW+1){1'b0}}; 	
			else 
				tx_data <= {{SUBCHNL_DW{1'b0}},1'b1};
        end
        else begin 
			if(time_cnt < rd_next_time) begin 
				if(rd_next_time - time_cnt > SUBCHNL )
					tx_data <= {(SUBCHNL_DW+1){1'b1}};
				else if(rd_next_time - time_cnt == 0)
					tx_data <= {{SUBCHNL_DW{1'b0}},1'b1};
				else 
					tx_data <= rd_next_time - time_cnt;
			end	
			else 
				tx_data <= {(SUBCHNL_DW+1){1'b0}}; 
		end 
    end
end

//ram的间隔与时间有效
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        next_time_vld  <= {SUBCHNL{1'b0}};
    else if(next_time_rden_d2) begin
        if(next_time_vld[next_time_raddr_d2]) begin
			if(time_cnt <= rd_next_time) begin
				if(rd_next_time - time_cnt < SUBCHNL ) 
					next_time_vld[next_time_raddr_d2]  <= 1'b0;
				else
					next_time_vld[next_time_raddr_d2]  <= 1'b1;
			end 
        end
    end
end


//发送停止信号配置
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        tx_stop             <= {SUBCHNL{1'b0}};
    else if(cfg_en)
        tx_stop[cfg_chnl]   <= cfg_stop;
end

//发送不限速信号配置
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        tx_unspeed_lock         <= {SUBCHNL{1'b0}};
    else if(cfg_en) begin
        if(cfg_txspeed)
            tx_unspeed_lock[cfg_chnl]<= 1'b0;
        else
            tx_unspeed_lock[cfg_chnl]<= 1'b1;
    end
end

assign sch_queue_tready 	= (~tx_stop) & tx_en;
assign sch_queue_unspeed 	= (~tx_stop) & tx_unspeed_lock;

generate for(genvar ii = 0; ii < SUBCHNL; ii = ii + 1)begin

	assign tx_en[ii] = cfg_tx_cnt[ii] == 0 ? 1'b1 : 1'b0;
	
    //根据寄存器限制发送速率
    always @(posedge sys_clk , posedge sys_rst) begin
        if(sys_rst)
            cfg_tx_cnt[ii]  <=  {(SUBCHNL_DW+1){1'b1}};
        else if(tx_data_en && tx_data_chnl == ii)
            cfg_tx_cnt[ii]  <=  tx_data;
        else
            cfg_tx_cnt[ii]  <=  (cfg_tx_cnt[ii] == 0) ? 0 : cfg_tx_cnt[ii] - 1;
    end
end
endgenerate


endmodule
