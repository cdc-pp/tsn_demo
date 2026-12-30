`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/08/21 15:50:00
// Design Name:
// Module Name: rtc_frame_mod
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

module rtc_frame_mod#(
    parameter                       ILA_ENA = 0
)(
	input							sys_clk				,
	input							sys_rst				,
	
	input							rtc_cfg_en			,	//1:enable
	input			[1:0]			rtc_cfg_master		,	//0:client 1:server 2:backup server
	input			[31:0]			rtc_cfg_txgap		,	//ms
	input							rtc_cfg_time_en		,	//1:rtc_cfg_time valid
	input			[63:0]			rtc_cfg_time		,	//server rtc_cfg_time
	input			[31:0]			rtc_cfg_rxtimeout	,	//ms
	output	logic	[63:0]			rtc_framrx_count	,
	output	logic	[63:0]			rtc_framtx_count	,

	output	logic	[63:0]			rtc_time			,	//us
	output	logic					rtc_frame_req		,
	input							rtc_frame_ack		,

	output	logic					s_axis_tready		,
	input							s_axis_tvalid		,
	input			[127:0]			s_axis_tdata		,
	input			[15:0]			s_axis_tkeep		,
	input			[15:0]			s_axis_tuser		,
	input							s_axis_tlast
);

localparam	NS_GAP		= 16'd8;		// NS_GAP = (1/125)*1000 = 8ns;
localparam	COUNT_1US	= 32'd1000;		// COUNT_1US = NS_GAP*125, 1us flag
localparam	COUNT_1MS	= 32'd125000;	// COUNT_1MS = 1/(1/sys_clk) /1000;

typedef	enum bit[2:0]	{ST_IDLE, ST_IP, ST_UDP, ST_RTC, ST_END} STATE;
STATE							rx_st				;
logic			[63:0]			rtc_time_dly		;
logic							rtc_cfg_time_en_dly	;
logic							rtc_cfg_time_en_pos	;

logic							us_clr				;
logic							us_pulse			;
logic			[15:0]			ns_counter			;


logic							ms_pulse			;
logic			[31:0]			ms_cnt				;
logic							send_pulse			;
logic			[31:0]			send_cnt			;

logic							rx_timeout_flag		;
logic			[31:0]			rx_time_cnt			;
logic							slave_rtc_en		;
logic			[63:0]			slave_rtc_time		;

assign rtc_cfg_time_en_pos	= (~rtc_cfg_time_en_dly) & rtc_cfg_time_en;
assign s_axis_tready		= 1'b1;
//__________________________________________________time__________________________________________________
always @(posedge sys_clk) begin
	rtc_cfg_time_en_dly	<= rtc_cfg_time_en;
	rtc_time_dly		<= rtc_time;
end 

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst) begin
        us_pulse 	<= 1'b0;
        ns_counter 	<= 16'b0;
    end 
	else if(us_clr) begin 
	    us_pulse 	<= 1'b0;
        ns_counter 	<= NS_GAP;
	end 
    else begin 
        us_pulse 	<= (ns_counter >= COUNT_1US) ;
        ns_counter 	<= (ns_counter >= COUNT_1US) ? ns_counter - COUNT_1US + NS_GAP : ns_counter + NS_GAP ;
    end
end

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst) begin 
		us_clr		<= 1'b0;
		rtc_time	<= 64'd0; 
	end 
	else if(rtc_cfg_en && rtc_cfg_time_en_pos && (rtc_cfg_master == 2'd1 || rtc_cfg_master == 2'd2)) begin //master , backup server
		us_clr		<= 1'b1;
		rtc_time	<= rtc_cfg_time;
	end 
	else if(rtc_cfg_en && slave_rtc_en && (rtc_cfg_master == 2'd0 || rtc_cfg_master == 2'd2)) begin //client , backup servers
		us_clr		<= 1'b1;
		rtc_time	<= slave_rtc_time; 
	end 
	else begin 
		us_clr		<= 1'b0;
		rtc_time 	<= us_pulse ? rtc_time + 1'b1 : rtc_time;
	end 
end

//__________________________________________________frame_tx__________________________________________________
always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst) begin 
		ms_pulse 	<= 1'b0; 
        ms_cnt 		<= 32'h0;      
    end 
    else begin 
        ms_pulse 	<= (ms_cnt == (COUNT_1MS - 1));
        ms_cnt 		<= (ms_cnt == (COUNT_1MS - 1)) ? 0 : ms_cnt + 1'b1;
    end
end

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst) begin 
        send_pulse 	<= 1'b0;
        send_cnt 	<= 32'h0;
    end 
    else if((rtc_cfg_en == 0)||(rtc_cfg_master == 2'd0)||(rtc_cfg_master == 2'd2 && rx_timeout_flag == 1'b0)) begin //rtc不使能/客户端模式/备份服务器模式接收报文未超时
        send_pulse 	<= 1'b0;
        send_cnt 	<= 32'h0;
    end
    else if(ms_pulse) begin 
        send_pulse 	<= (send_cnt >= (rtc_cfg_txgap -1));
        send_cnt 	<= (send_cnt >= (rtc_cfg_txgap -1)) ? 0 : send_cnt + 1;
    end
    else begin 
        send_pulse <= 1'b0 ;
    end
end

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst) 
		rtc_frame_req	<= 1'b0;
	else if(send_pulse)
		rtc_frame_req	<= 1'b1;
	else if(rtc_frame_ack)
		rtc_frame_req	<= 1'b0;
end
 
//__________________________________________________frame_rx__________________________________________________
always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst) 
		rx_timeout_flag	<= 1'b0;	 
	else if(rx_time_cnt >= rtc_cfg_rxtimeout) 
		rx_timeout_flag	<= 1'b1;	 
	else 
		rx_timeout_flag	<= 1'b0;
end 

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)
	    rx_time_cnt		<= 32'b0;
	else if(slave_rtc_en) 
	    rx_time_cnt		<= 32'b0;
	else if(rx_time_cnt >= rtc_cfg_rxtimeout)
		rx_time_cnt		<= rx_time_cnt;
	else  	
		rx_time_cnt		<= ms_pulse ? rx_time_cnt + ms_pulse : rx_time_cnt;
end 

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)begin 
		slave_rtc_en	<= 1'b0;
		slave_rtc_time	<= 64'b0;
		rx_st			<= ST_IDLE;
	end 
	else begin 
		case(rx_st)
			ST_IDLE:begin 
				slave_rtc_en	<= 1'b0;
				if(s_axis_tvalid && (~s_axis_tlast) && rtc_cfg_en && (rtc_cfg_master == 2'd0 || rtc_cfg_master == 2'd2)
				&& s_axis_tdata[127:80] == 48'hFFFF_FFFF_FFFF && s_axis_tdata[31:0] == 32'h88F8_4500)
					rx_st	<= ST_IP;
				else
					rx_st	<= ST_IDLE;
			end 
			ST_IP:begin 
				if(s_axis_tvalid && (~s_axis_tlast) && 
					s_axis_tdata[127:112] == 16'h002d && s_axis_tdata[95:64]== 32'h0000_2011 && s_axis_tdata[15:0] == 16'hE0E0)  
					rx_st	<= ST_UDP;
				else if(s_axis_tvalid  & (~s_axis_tlast))
					rx_st	<= ST_END;
				else if(s_axis_tvalid  & s_axis_tlast)
					rx_st	<= ST_IDLE;
				else 
					rx_st	<= ST_IP;
			end 
			ST_UDP:begin
				if(s_axis_tvalid && (~s_axis_tlast) && 
					s_axis_tdata == 128'h0000_0000_0000_0019_0000_0000_0000_0000)  
					rx_st	<= ST_RTC;
				else if(s_axis_tvalid  & (~s_axis_tlast))
					rx_st	<= ST_END;
				else if(s_axis_tvalid  & s_axis_tlast)
					rx_st	<= ST_IDLE;
				else 
					rx_st	<= ST_UDP;
			end 
			ST_RTC:begin
				if(s_axis_tvalid & s_axis_tlast)begin 
					slave_rtc_en	<= 1'b1;
					slave_rtc_time	<= s_axis_tdata[127:64];
					rx_st			<= ST_IDLE;						
				end 
				else if(s_axis_tvalid  & (~s_axis_tlast))
					rx_st	<= ST_END;
				else 
					rx_st	<= ST_RTC;
			end 
			ST_END:begin 
				if(s_axis_tvalid  & s_axis_tlast)
					rx_st	<= ST_IDLE;
				else 
					rx_st	<= ST_END;				
			end 
			default:begin 
				slave_rtc_en 	<= 1'b0;
				rx_st			<= ST_IDLE;			
			end 
		endcase
	end 
end 

//___________________________________________________________count_________________________________
always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)  
		rtc_framrx_count	<= 64'd0;
	else if(slave_rtc_en) 
		rtc_framrx_count	<= rtc_framrx_count + 64'd1;
	else 
		rtc_framrx_count	<= rtc_framrx_count;
end 

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)  
		rtc_framtx_count	<= 64'd0;
	else if(rtc_frame_ack) 
		rtc_framtx_count	<= rtc_framtx_count + 64'd1;
	else 
		rtc_framtx_count	<= rtc_framtx_count;
end 

endmodule
