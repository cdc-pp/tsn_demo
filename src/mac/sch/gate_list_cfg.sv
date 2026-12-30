`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/11/10 15:59:42
// Design Name: 
// Module Name: gate_list_cfg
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


module gate_list_cfg (
	input								i_sys_clk						,
	input								i_rstn							,
	
	input								gate_worken						,
	input								gptp_lock						,
	input		[79:0]					gptp_rtc						,
	input		[79:0]					base_rtc						,
	
	input								i_cfg_done						,//配置完成信号
	input		[31:0]					i_guard_band_time				,//门控的保护时间缓冲带
	input		[31:0]					i_gate_cycle_time				,//门控的循环时间
	input		[31:0]					i_gate_time						,//门控持续时间
	input		[8:0]					i_game_num						,//门控数量
	
	output reg	[8:0]					swt_raddr						,
	input		[31:0]					swt_rdata						,
	input		[31:0]					gate_zero_data					,//门控零数值
	output	reg	[7:0]					o_switch						, //门控�??�??	
	output	reg	[7:0]					o_switch_cbs
    );


typedef enum bit[2:0] { ST_IDLE , ST_WAIT , ST_CALC } ST_STATE		;
typedef enum bit[1:0] { GE_IDLE , GE_GATE , GE_GUARD } GATE_STATE 	;
ST_STATE							st_sta							;
GATE_STATE							gate_state 						;
wire 		[31:0]					gate_continue_time				;//持续时间
reg									gptp_lock_r						;
reg			[79:0]					gptp_rtc_r						;
reg			[79:0]					next_gap_gband_time				;
reg			[79:0]					next_gap_time					;
reg			[79:0]					next_start_time					;
reg			[79:0]					last_start_time					;
reg									gate_start_en					;

always @(posedge i_sys_clk) begin 
	gptp_lock_r		<=	gptp_lock ;
	gptp_rtc_r		<=	gptp_rtc ;
end


always @(posedge i_sys_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		st_sta				<=	ST_IDLE ;
		next_start_time		<=	80'h0 ;
		last_start_time		<=	80'h0 ;
		gate_start_en		<=	'0 ;
	end
	else if(i_cfg_done == 0) begin 
		st_sta				<=	ST_IDLE ;
		next_start_time		<=	80'h0 ;
		last_start_time		<=	80'h0 ;
		gate_start_en		<=	'0 ;
	end
	else begin 
		gate_start_en		<=	'0 ;
		case(st_sta)
			ST_IDLE : begin 
				st_sta			<=	ST_CALC ;
				next_start_time	<=	base_rtc ;
				last_start_time	<=	base_rtc ;
			end
			ST_CALC : begin 
				if(gptp_lock == 0);
				else if( gptp_rtc >= next_start_time ) begin 
					gate_start_en				<=	1'b1 ;
					last_start_time				<=	next_start_time ;
					if((next_start_time[31:0] + i_gate_cycle_time) >= 32'h3B9A_CA00) begin 
						next_start_time[31:0]	<=	next_start_time[31:0] + i_gate_cycle_time - 32'h3B9A_CA00 ;
						next_start_time[79:32]	<=	next_start_time[79:32] + 1 ;
					end
					else 
						next_start_time			<=	next_start_time + i_gate_cycle_time ;
				end
			end
			default : ;
		endcase
	end
end

//************************* cycle time state *************************************//

always @(posedge i_sys_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin
		gate_state			<= GE_IDLE ;
		o_switch			<= '0 ;
		o_switch_cbs		<= '0 ;
		swt_raddr			<= '0 ;
	end
	else if((i_cfg_done == 0) || (gptp_lock_r == 0) || (gate_worken == 0)) begin 
		o_switch			<=	8'hFF ;
		o_switch_cbs		<=	8'hFF ;
		gate_state			<=	GE_IDLE ;
	end
	else begin 
		case(gate_state)
			GE_IDLE : begin 
				if(i_game_num == 0) begin 
					o_switch	<=	8'hFF ;
					o_switch_cbs<=	8'hFF ;
				end
				else begin
					if(gate_start_en) begin 
						swt_raddr			<=	8'h01 ;
						gate_state			<=	GE_GATE ;
						o_switch			<=	gate_zero_data[7:0] ;
						o_switch_cbs		<=	gate_zero_data[7:0] ;
					end
				end
				if((last_start_time[31:0] + gate_zero_data[31:8]) >= 32'h3B9A_CA00) begin 
					next_gap_time[31:0]		<=	last_start_time[31:0] + gate_zero_data[31:8] - 32'h3B9A_CA00 ;
					next_gap_time[79:32]	<=	last_start_time[79:32] + 1 ;
				end
				else begin 
					next_gap_time			<=	last_start_time + gate_zero_data[31:8] ;
				end
				if((last_start_time[31:0] + gate_zero_data[31:8] - i_guard_band_time) >= 32'h3B9A_CA00) begin 
					next_gap_gband_time[31:0]	<=	last_start_time[31:0] + gate_zero_data[31:8] - i_guard_band_time - 32'h3B9A_CA00 ;
					next_gap_gband_time[79:32]	<=	last_start_time[79:32] + 1 ;
				end
				else begin 
					next_gap_gband_time		<=	last_start_time + gate_zero_data[31:8] - i_guard_band_time ;
				end
			end
			GE_GATE : begin 
				if( gptp_rtc_r >=  next_gap_gband_time) begin  //检测到门控抵达保护带，进入ST_GUARD状态，并拉低o_switch,读取下一级门控
					gate_state	<=	(swt_raddr >= i_game_num) ? GE_IDLE : GE_GUARD ;
					o_switch_cbs<=	(swt_raddr >= i_game_num) ? 8'h00 : o_switch_cbs ;
					o_switch	<=	8'h00 ;
				end
				if(gate_start_en) begin //新门控开启，强制进入下一次循环，出现该情况时可能出现其他门控数据抢占门控0时间
					swt_raddr	<= 8'h01 ; //读取门控0门控
					gate_state	<= GE_GATE ;
					o_switch	<= gate_zero_data[7:0] ;
					o_switch_cbs<= gate_zero_data[7:0] ;
					if((last_start_time[31:0] + gate_zero_data[31:8]) >= 32'h3B9A_CA00) begin 
						next_gap_time[31:0]		<=	last_start_time[31:0] + gate_zero_data[31:8] - 32'h3B9A_CA00 ;
						next_gap_time[79:32]	<=	last_start_time[79:32] + 1 ;
					end
					else begin 
						next_gap_time			<=	last_start_time + gate_zero_data[31:8] ;
					end
					if((last_start_time[31:0] + gate_zero_data[31:8] - i_guard_band_time) >= 32'h3B9A_CA00) begin 
						next_gap_gband_time[31:0]	<=	last_start_time[31:0] + gate_zero_data[31:8] - i_guard_band_time - 32'h3B9A_CA00 ;
						next_gap_gband_time[79:32]	<=	last_start_time[79:32] + 1 ;
					end
					else begin 
						next_gap_gband_time		<=	last_start_time + gate_zero_data[31:8] - i_guard_band_time ;
					end
				end
			end
			GE_GUARD : begin  //进入保护带范围，不对外发生switch使能
				if(gate_start_en) begin //新门控开启，强制进入下一次循环，出现该情况时可能出现其他门控数据抢占门控0时间
					swt_raddr	<= 8'h01 ; //读取门控0门控
					gate_state	<= GE_GATE ;
					o_switch	<= gate_zero_data[7:0] ;
					o_switch_cbs<= gate_zero_data[7:0] ;
					if((last_start_time[31:0] + gate_zero_data[31:8]) >= 32'h3B9A_CA00) begin 
						next_gap_time[31:0]		<=	last_start_time[31:0] + gate_zero_data[31:8] - 32'h3B9A_CA00 ;
						next_gap_time[79:32]	<=	last_start_time[79:32] + 1 ;
					end
					else begin 
						next_gap_time			<=	last_start_time + gate_zero_data[31:8] ;
					end
					if((last_start_time[31:0] + gate_zero_data[31:8] - i_guard_band_time) >= 32'h3B9A_CA00) begin 
						next_gap_gband_time[31:0]	<=	last_start_time[31:0] + gate_zero_data[31:8] - i_guard_band_time - 32'h3B9A_CA00 ;
						next_gap_gband_time[79:32]	<=	last_start_time[79:32] + 1 ;
					end
					else begin 
						next_gap_gband_time		<=	last_start_time + gate_zero_data[31:8] - i_guard_band_time ;
					end
				end
				else if(gptp_rtc_r >= next_gap_time) begin 
					gate_state					<= GE_GATE ;
					o_switch					<= swt_rdata[7:0] ;
					o_switch_cbs				<= swt_rdata[7:0] ;
					swt_raddr					<= swt_raddr + 1 ;
					if((next_gap_time[31:0] + gate_continue_time) >= 32'h3B9A_CA00) begin 
						next_gap_time[31:0]		<=	next_gap_time[31:0] + gate_continue_time - 32'h3B9A_CA00 ;
						next_gap_time[79:32]	<=	next_gap_time[79:32] + 1 ;
					end
					else begin 
						next_gap_time			<=	next_gap_time  +  gate_continue_time ;
					end
					if((next_gap_time[31:0] + gate_continue_time - i_guard_band_time) >= 32'h3B9A_CA00) begin 
						next_gap_gband_time[31:0]	<=	next_gap_time[31:0] + gate_continue_time - i_guard_band_time - 32'h3B9A_CA00  ;
						next_gap_gband_time[79:32]	<=	next_gap_time[79:32] + 1 ;
					end
					else begin 
						next_gap_gband_time		<=	next_gap_time  +  gate_continue_time - i_guard_band_time ;
					end
				end
			end
			default : ;
		endcase
	end
end

assign gate_continue_time = swt_rdata[31:8] ;

endmodule
