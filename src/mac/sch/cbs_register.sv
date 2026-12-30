`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/11/20 15:40:21
// Design Name: 
// Module Name: cbs_register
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


module cbs_register (
	//pcie register	
	input											i_sys_clk			,
	input											i_rstn				,	
			
	input											i_pcie_w_en			,
	input			[11:0]							i_pcie_w_addr		,
	input			[31:0]							i_pcie_w_data		,
	input											i_pcie_r_en			,
	input			[11:0]							i_pcie_r_addr		,
	output	reg		[31:0]							o_pcie_r_data		,
	output	reg										o_pcie_r_valid		,

	input			[127:0]							i_axis_tkeep		,
	input			[7:0]							i_axis_tvalid		,
	input			[7:0]							i_axis_tlast		,
	input			[7:0]							o_axis_tready		,
	input			[31:0]							Q7_time_out_cnt		,
	
	input											i_eth_mod			,
	output	reg		[7:0]							o_cbs_en			,//CBS使能
	output	reg		[8:0]							o_gate_num			,//门控数量
	output	reg		[31:0]							o_gate_time			,//时隙 保留
	output	reg		[31:0]							o_guard_band_time	,//门控保护�??
	output	reg		[31:0]							o_gate_cycle_time	,//�?�?时间
	output	reg		[31:0]							o_frame_time		,//帧间隔时�??
	output	reg										o_cfg_done			,//时间单位
	output	reg										o_gate_worken		,
	output	reg		[79:0]							o_base_rtc			,
	input			[7:0]							swt_raddr			,
	output			[31:0]							swt_rdata			,
	output	reg		[31:0]							gate_zero_data		,

	input			[7:0]							sendslope_info_raddr,
	output			[31:0]							sendslope_info_rdata,
	output	reg		[7:0][31:0]						sendslope_default	,

	output	reg		[7:0][31:0]						o_idleslope			,//空闲�??
	output	reg		[7:0][31:0]						o_hicredit			,//信用�?计�?大�??
	output	reg		[7:0][31:0]						o_locredit			 //信用�?计�?小�??
);


localparam	one_sec	=	32'd156_250_000	;

logic				ccl_ram_wren				;
logic	[7:0]		ccl_ram_waddr				;
logic	[31:0]		ccl_ram_wdata				;
logic	[31:0]		ccl_ram_rdata0				;
logic	[31:0]		ccl_ram_rdata1				;

logic	[3:0]		cbs_chn_sel					;

reg		[31:0]		tx_byte_rate[7:0]			;
reg		[31:0]		tx_byte_rate_cnt[7:0]		;
reg		[63:0]		tx_byte_cnt[7:0]			;
reg		[31:0]		one_sec_cnt					;
reg					one_sec_pulse				;
reg					statistics_clc_en			;
wire	[31:0]		swt_rdata1 					;
reg		[3:0]		pcie_r_en_r					;

always @(posedge i_sys_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		one_sec_cnt	<= 0 ;
		one_sec_pulse <= 0 ;
	end 
	else begin 
		one_sec_cnt	<= (one_sec_cnt == (one_sec-1)) ? 0 : one_sec_cnt + 1'b1 ;
		one_sec_pulse <= (one_sec_cnt == (one_sec-1)) ;
	end
end 
generate
genvar i;
for(i=0;i<8;i=i+1) begin 
	always @(posedge i_sys_clk)
		tx_byte_rate[i] <= one_sec_pulse ? tx_byte_rate_cnt[i] : tx_byte_rate[i] ;
	always @(posedge i_sys_clk) begin 
		if(one_sec_pulse) 
			tx_byte_rate_cnt[i] <= (i_axis_tvalid[i]&o_axis_tready[i] ) ? keep_cnt(i_axis_tkeep[i*16+:16]) : 0 ;
		else
			tx_byte_rate_cnt[i] <= (i_axis_tvalid[i]&o_axis_tready[i] ) ? tx_byte_rate_cnt[i] + keep_cnt(i_axis_tkeep[i*16+:16]) : tx_byte_rate_cnt[i] ;
	end
	always @(posedge i_sys_clk , negedge i_rstn) begin 
		if(i_rstn == 0)
			tx_byte_cnt[i] <= 64'h0 ;
		else if(statistics_clc_en)
			tx_byte_cnt[i] <= 64'h0 ;
		else if(i_axis_tlast[i] & i_axis_tvalid[i] & o_axis_tready[i])
			tx_byte_cnt[i] <= tx_byte_cnt[i] + 1'b1 ;
	end
end
endgenerate
reg	[6:0]		cfg_done		;
always @(posedge i_sys_clk , negedge i_rstn) begin //配置完成，延时n拍，将ram的地�??切换成门控�?�取地�?
	if(i_rstn == 0) begin 
		o_cfg_done <= 1 ;
		cfg_done <= 6'h3f ;
	end
	else if(i_pcie_w_en && (i_pcie_w_addr == 12'h000))  begin 
		cfg_done[0] <= i_pcie_w_data[0] ;
	end 
	else begin
		cfg_done <= {cfg_done[5:0],cfg_done[0]} ;
		o_cfg_done <= cfg_done[6] ;
	end
end
always @(posedge i_sys_clk or negedge i_rstn) begin
    if(!i_rstn) begin
		o_cbs_en			<= 'd0;
		o_gate_num          <= 'd0;
		o_gate_time			<= 'd0;
		o_guard_band_time	<= 'd1280;
		o_gate_cycle_time	<= 'd10;
		o_frame_time		<=	32'd2;
		o_gate_worken		<=	'0 ;
		o_base_rtc			<=	80'h5F5_E100 ;
		cbs_chn_sel			<= '0 ;
	end else if(i_pcie_w_en ) begin 
		case(i_pcie_w_addr) 
			12'h004 : o_cbs_en 			<= i_pcie_w_data[7:0]; 
			12'h008 : o_gate_num		<= i_pcie_w_data; 
			12'h00C : o_guard_band_time	<= i_pcie_w_data; 
			12'h010 : o_gate_cycle_time	<= i_pcie_w_data; 
			12'h014 : o_frame_time		<= (i_pcie_w_data < 32'd2)? 32'd2 : i_pcie_w_data; 
			12'h018 : o_gate_worken		<= i_pcie_w_data[0] ;
			12'h020 : o_base_rtc[31:0]	<= i_pcie_w_data;
			12'h024 : o_base_rtc[63:32]	<= i_pcie_w_data;
			12'h028 : o_base_rtc[79:64] <= i_pcie_w_data[15:0] ;
			
			12'h12c : begin
				cbs_chn_sel		<=	i_pcie_w_data[3:0] ;
			end
			default:;
		endcase 
	end 
end 
//绌洪棽鐜?	


always @(posedge i_sys_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		for(int i=0;i<8;i++) begin 
			o_idleslope[i]			<=	'0 ;
			o_hicredit[i]			<=	'0 ;
			o_locredit[i]			<=	'0 ;
			sendslope_default[i]	<=	'0 ;
		end
	end
	else if(i_pcie_w_en) begin 
		case(i_pcie_w_addr)
			12'h100 : o_idleslope[cbs_chn_sel]			<=	i_pcie_w_data ;
			12'h104 : o_hicredit[cbs_chn_sel]			<=	i_pcie_w_data ;
			12'h108 : o_locredit[cbs_chn_sel]			<=	i_pcie_w_data ;
			12'h10c : sendslope_default[cbs_chn_sel]	<=	i_pcie_w_data ;	
		default : ;
		endcase
	end
end
//************************** cbs config list ***********************************//	

always @(posedge i_sys_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		ccl_ram_wren	<=	'0 ;
		ccl_ram_wdata	<=	'0 ;
		ccl_ram_waddr	<=	'0 ;
	end 
	else if(i_pcie_w_en & (i_pcie_w_addr[11:8] == 1)) begin 
		ccl_ram_wren		<=	1'b1 ;
		ccl_ram_wdata		<=	i_pcie_w_data ;
		ccl_ram_waddr[7:4]	<=	cbs_chn_sel ;
		ccl_ram_waddr[3:0]	<=	i_pcie_w_addr[5:2] ;
	end
	else begin 
		ccl_ram_wren		<=	'0 ;
		ccl_ram_waddr[7:4]	<=	cbs_chn_sel ;
		ccl_ram_waddr[3:0]	<=	i_pcie_r_addr[5:2] ;
	end
end


tdpram_ctrl_mod #(
    .WWIDTH                             (32                        ),
    .RWIDTH                             (32                        ),
    .READ_LATENCY_A                     (1                         ),
    .READ_LATENCY_B                     (1                         ),
    .DEPTH                              (256                       ) 
) u_switch_ram_cbs (
    .clka                               (i_sys_clk                 ),
    .rsta                               (~i_rstn                   ),
    .wea                                (ccl_ram_wren              ),
    .addra                              (ccl_ram_waddr             ),
    .dina                               (ccl_ram_wdata             ),
    .douta                              (ccl_ram_rdata0            ),

    .clkb                               (i_sys_clk                 ),
    .rstb                               (~i_rstn                   ),
    .web                                ('0                        ),
    .addrb                              (sendslope_info_raddr      ),
    .dinb                               (32'h0                     ),
    .doutb                              (sendslope_info_rdata      ) 
);

always @(posedge i_sys_clk) begin 
	if(i_pcie_w_en & (i_pcie_w_addr == 12'hC00))
		statistics_clc_en <= i_pcie_w_data[0] ;
	else 
		statistics_clc_en <= 0 ;
end
//************************** pcie config list ***********************************//	
reg									swt_wrn							;
reg			[9:0]					swt_waddr						;
reg			[31:0]					swt_wdata						;
reg			[7:0]					ram_raddr						;

always@(posedge i_sys_clk or negedge i_rstn) begin 
	if(!i_rstn) begin 
		swt_wrn <= 1'd0;	
		swt_waddr <= 10'd0;
		swt_wdata <= 32'd0;
	end 
	else if(cfg_done[0] == 1) begin 
		swt_wrn <= 1'd0;	
		swt_waddr <= 10'd0;
		swt_wdata <= 32'd0;
	end
	else if(i_pcie_w_en == 1'b1 && (i_pcie_w_addr >= {12'h200} && i_pcie_w_addr <= {12'h5FC})) begin//门控列表最大个�?256
		swt_wrn <= 1'd1;	
		swt_waddr <= (i_pcie_w_addr[11:2] - 12'h80);
		swt_wdata <= i_pcie_w_data;
	end 
	else begin 
		swt_wrn <= 1'd0;
	end 
end 
always @(posedge i_sys_clk , negedge i_rstn) begin 
	if(i_rstn == 0) 
		ram_raddr <= 0 ;
	else if(i_pcie_r_en && (i_pcie_r_addr >= {12'h200} && i_pcie_r_addr <= {12'h5FC}))
		ram_raddr <= (i_pcie_r_addr[11:2] - 12'h80) ;
end
always @(posedge i_sys_clk , negedge i_rstn) begin 
	if(i_rstn == 0)
		gate_zero_data	<=	32'h0 ;
	else if(swt_wrn & (swt_waddr[7:0] == 0))
		gate_zero_data	<=	swt_wdata ;
end

sdpram_ctrl_mod #(
	.WWIDTH		(32						),
	.RWIDTH		(32						),
	.DEPTH		(256					)
) switch_ram_sch 	(
	.rst 		(~i_rstn				),
	.clka		(i_sys_clk				),
	.wea 		(swt_wrn				),
	.addra		(swt_waddr[7:0]			),
	.dina		(swt_wdata				),

	.clkb		(i_sys_clk				),
	.addrb		(swt_raddr				),
	.doutb		(swt_rdata				)
);

sdpram_ctrl_mod #(
	.WWIDTH		(32						),
	.RWIDTH		(32						),
	.DEPTH		(256					)
) switch_ram_reg (
	.rst 		(~i_rstn				),
	.clka		(i_sys_clk				),
	.wea 		(swt_wrn				),
	.addra		(swt_waddr[7:0]			),
	.dina		(swt_wdata				),

	.clkb		(i_sys_clk				),
	.addrb		(ram_raddr				),
	.doutb		(swt_rdata1				)
);


//******************** READ MANAGER ************************//
reg 			[11:0]				rd_addr						;
always @(posedge i_sys_clk or negedge i_rstn) begin
    if(!i_rstn)
		rd_addr <= 'd0;
	else if(i_pcie_r_en)
		rd_addr <= i_pcie_r_addr ;
end 

always @(posedge i_sys_clk) begin 
	if(rd_addr >= {12'h200} && rd_addr <= {12'h5FC})
		o_pcie_r_data	<= swt_rdata1 ;
	// else if(i_pcie_r_en) begin
	else if(pcie_r_en_r[1]) begin
		case(rd_addr)
			12'h000 : o_pcie_r_data <= o_cfg_done			; 
			12'h004 : o_pcie_r_data <= o_cbs_en 			; 
			12'h008 : o_pcie_r_data <= o_gate_num			; 
			12'h00C : o_pcie_r_data <= o_guard_band_time	; 
			12'h010 : o_pcie_r_data <= o_gate_cycle_time	; 
			12'h014 : o_pcie_r_data <= o_frame_time			; 
			12'h018 : o_pcie_r_data	<= o_gate_worken		;

			12'h020 : o_pcie_r_data <= o_base_rtc[31:0]		;
			12'h024 : o_pcie_r_data <= o_base_rtc[63:32]	;
			12'h028 : o_pcie_r_data <= {16'h0,o_base_rtc[79:64]}	;

			12'h100 ,
			12'h104 ,
			12'h108 ,
			12'h10c ,
			12'h110 ,
			12'h114 ,
			12'h118 ,
			12'h11c ,
			12'h120 ,
			12'h124 ,
			12'h128 : o_pcie_r_data	<= ccl_ram_rdata0 ;
			12'h12c : o_pcie_r_data	<= cbs_chn_sel ;
			
			12'hC04 : o_pcie_r_data <= tx_byte_rate[0]		;
			12'hC08 : o_pcie_r_data <= tx_byte_rate[1]		;
			12'hC0C : o_pcie_r_data <= tx_byte_rate[2]		;
			12'hC10 : o_pcie_r_data <= tx_byte_rate[3]		;
			12'hC14 : o_pcie_r_data <= tx_byte_rate[4]		;
			12'hC18 : o_pcie_r_data <= tx_byte_rate[5]		;
			12'hC1C : o_pcie_r_data <= tx_byte_rate[6]		;
			12'hC20 : o_pcie_r_data <= tx_byte_rate[7]		;
			
			12'hC24 : o_pcie_r_data <= tx_byte_cnt[0][31:0]	;
			12'hC28 : o_pcie_r_data <= tx_byte_cnt[0][63:32]	;
			12'hC2C : o_pcie_r_data <= tx_byte_cnt[1][31:0]	;
			12'hC30 : o_pcie_r_data <= tx_byte_cnt[1][63:32]	;
			12'hC34 : o_pcie_r_data <= tx_byte_cnt[2][31:0]	;
			12'hC38 : o_pcie_r_data <= tx_byte_cnt[2][63:32]	;
			12'hC3C : o_pcie_r_data <= tx_byte_cnt[3][31:0]	;
			12'hC40 : o_pcie_r_data <= tx_byte_cnt[3][63:32]	;
			12'hC44 : o_pcie_r_data <= tx_byte_cnt[4][31:0]	;
			12'hC48 : o_pcie_r_data <= tx_byte_cnt[4][63:32]	;
			12'hC4C : o_pcie_r_data <= tx_byte_cnt[5][31:0]	;
			12'hC50 : o_pcie_r_data <= tx_byte_cnt[5][63:32]	;
			12'hC54 : o_pcie_r_data <= tx_byte_cnt[6][31:0]	;
			12'hC58 : o_pcie_r_data <= tx_byte_cnt[6][63:32]	;
			12'hC5C : o_pcie_r_data <= tx_byte_cnt[7][31:0]	;
			12'hC60 : o_pcie_r_data <= tx_byte_cnt[7][63:32]	;
			12'hC64 : o_pcie_r_data <= Q7_time_out_cnt		;
			default : o_pcie_r_data <= 0 ;  
		endcase
	end
end



always @(posedge i_sys_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin
		o_pcie_r_valid	<= 0 ;
		pcie_r_en_r		<= 0 ;
	end
	else begin 
		pcie_r_en_r[0]	<= i_pcie_r_en ;
		pcie_r_en_r[1]	<= pcie_r_en_r[0] ;
		pcie_r_en_r[2]	<= pcie_r_en_r[1] ;
		pcie_r_en_r[3]	<= pcie_r_en_r[2] ;
		// o_pcie_r_valid	<=	pcie_r_en_r[3] ;
		o_pcie_r_valid	<=	pcie_r_en_r[1] ;
	end
end


function [4:0] keep_cnt ;
	input [15:0] keep ;
	begin 
		keep_cnt = keep[0] + keep[1] + keep[2] + keep[3] + keep[4] + keep[5] + keep[6] + keep[7] 
				+ keep[8] + keep[9] + keep[10] + keep[11] + keep[12] + keep[13] + keep[14] + keep[15] ;
	end
endfunction

`ifndef SIM_MOD
generate
if(0)begin


end
endgenerate
`endif
	
endmodule









