`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: ptp_reg_ctrl_mod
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

import ptp_pkg::*;
module ptp_reg_ctrl_mod #(
	parameter					PORT_ID		= 0 			,
	parameter					DOMAINNUM	= 1				,
	localparam					BYTE_WIDE	= 8			
)(
	input						i_clk						,
	input						i_rstn 						,
	//配置
	input						lb_wren						,
	input	[15:0]				lb_waddr					,
	input 	[31:0]				lb_wdata					,

	input 						lb_rden						,
	input	[15:0]				lb_raddr					,
	output	logic[31:0]			lb_rdata					,
	output	logic				lb_rvalid					,

	output	logic[47:0]			chnA_mac					,
	output	logic[47:0]			chnB_mac					,
	
	output	logic				device_work_mod				,

	output	logic[1:0]			o_device_work_en			,
	output	logic[1:0][15:0]	o_pdelay_period				,
	output	logic[1:0][7:0]		o_delay_domainNumber		,

	output	logic[1:0]			o_domain0_master_en			,
	output	logic[1:0][7:0]		o_domain0_domain_ID			,
	output	logic[1:0][15:0]	o_domain0_sync_period		,
	output	logic[1:0][7:0]		o_domain0_sync_Intervald	,

	output	logic[1:0]			init_en						,
	output	logic[1:0][31:0]	init_ns						,
	output	logic[1:0][47:0]	init_sec					,
	input	[1:0][79:0]			ptp_rtc						,
	input	[1:0]				ptp_lock
);

logic		[31:0]				test_reg					;
logic		[1:0][79:0]			ptp_rtc_r					;
logic		[1:0][47:0]			ptp_rtc_sec_lock			;

logic		[1:0]				device_work_en				;
logic		[1:0][15:0]			pdelay_period				;
logic		[1:0][7:0]			delay_domainNumber			;

logic		[1:0]				domain0_master_en			;
logic		[1:0][7:0]			domain0_domain_ID			;
logic		[1:0][15:0]			domain0_sync_period			;
logic		[1:0][7:0]			domain0_sync_Intervald		;

logic		[1:0]				init_en_reg					;
logic		[1:0][31:0]			init_ns_reg					;
logic		[1:0][47:0]			init_sec_reg				;

assign init_en					= device_work_mod ? init_en_reg				: {init_en_reg[0]			, init_en_reg[0]		}	;
assign init_ns					= device_work_mod ? init_ns_reg				: {init_ns_reg[0]			, init_ns_reg[0]		}	;
assign init_sec					= device_work_mod ? init_sec_reg				: {init_sec_reg[0]			, init_sec_reg[0]		}	;
assign o_device_work_en			= device_work_mod ? device_work_en			: {device_work_en[0]		, device_work_en[0]		}	;
assign o_pdelay_period			= device_work_mod ? pdelay_period			: {pdelay_period[0]			, pdelay_period	[0]		}	;
assign o_delay_domainNumber		= device_work_mod ? delay_domainNumber		: {delay_domainNumber[0]	, delay_domainNumber[0]	}	;
assign o_domain0_master_en		= device_work_mod ? domain0_master_en		: {domain0_master_en[0]		, domain0_master_en[0]	}	;
assign o_domain0_domain_ID		= device_work_mod ? domain0_domain_ID		: {domain0_domain_ID[0]		, domain0_domain_ID[0]	}	;
assign o_domain0_sync_period	= device_work_mod ? domain0_sync_period		: {domain0_sync_period[0]	, domain0_sync_period[0]}	;
assign o_domain0_sync_Intervald	= device_work_mod ? domain0_sync_Intervald	: {domain0_sync_Intervald[0], domain0_sync_Intervald[0]}	;

always @(posedge i_clk) begin  
	ptp_rtc_r	<=	ptp_rtc ;
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		test_reg 				<= '0 ;
		device_work_en			<= '0 ;
		device_work_mod			<= '0 ;
		chnA_mac[47:0] 			<= 48'h00_00_02_01_01_0A ;
		chnB_mac[47:0] 			<= 48'h00_00_02_01_01_0A ;
		for(int i=0;i<2;i++) begin 
			pdelay_period[i] 			<= 'd1 ;
			domain0_master_en[i]		<= 'd0 ;
			domain0_domain_ID[i]		<= 'd0 ;
			domain0_sync_period[i] 		<= 'd0 ;
			domain0_sync_Intervald[i]	<= 8'hFF ;
			delay_domainNumber[i]		<= 'd0 ;
			init_en_reg[i]				<= '0 ;
			init_ns_reg[i] 				<= '0 ;
			init_sec_reg[i][31:0] 		<= '0 ;
			init_sec_reg[i][47:32]		<= '0 ;
		end
	end
	else if(lb_wren) begin 
		init_en_reg	<= '0 ;
		case(lb_waddr)
			16'h0000 : test_reg 				<= lb_wdata ;
			16'h0004 : device_work_en			<= lb_wdata[1:0] ;
			16'h0010 : chnA_mac[31:0] 			<= lb_wdata ;
			16'h0014 : chnA_mac[47:32] 			<= lb_wdata[15:0] ;
			16'h0018 : chnB_mac[31:0] 			<= lb_wdata ;
			16'h001C : chnB_mac[47:32] 			<= lb_wdata[15:0] ;
			16'h0020 : device_work_mod			<= lb_wdata[0] ;
			16'h0024 : {pdelay_period[1], pdelay_period[0]}				<= lb_wdata  ;
			16'h0028 : {delay_domainNumber[1], delay_domainNumber[0]}	<= lb_wdata[15:0] ;

			16'h1004 : domain0_master_en[0] 	<= lb_wdata[0] ;
			16'h1008 : domain0_domain_ID[0] 	<= lb_wdata[15:0] ;
			16'h100C : begin
				domain0_sync_period[0] 			<= lb_wdata[15:0] ;
				domain0_sync_Intervald[0]		<= lb_wdata[23:16] ;
			end
			16'h1100 : init_en_reg[0]			<= lb_wdata[0] ;
			16'h1104 : init_ns_reg[0] 			<= lb_wdata ;
			16'h1108 : init_sec_reg[0][31:0] 	<= lb_wdata ;
			16'h110C : init_sec_reg[0][47:32]	<= lb_wdata[15:0] ;
			
			16'h2004 : domain0_master_en[1] 	<= lb_wdata[0] ;
			16'h2008 : domain0_domain_ID[1] 	<= lb_wdata[7:0] ;
			16'h200C : begin
				domain0_sync_period[1] 			<= lb_wdata[15:0] ;
				domain0_sync_Intervald[1]		<= lb_wdata[23:16] ;
			end
			16'h2100 : init_en_reg[1]			<= lb_wdata[0] ;
			16'h2104 : init_ns_reg[1] 			<= lb_wdata ;
			16'h2108 : init_sec_reg[1][31:0] 	<= lb_wdata ;
			16'h210C : init_sec_reg[1][47:32]	<= lb_wdata[15:0] ;
			default  : ; 
		endcase
	end
	else begin 
		init_en_reg	<= '0 ;
	end
end

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		lb_rdata			<=	'0 ;
		lb_rvalid			<=	'0 ;
		ptp_rtc_sec_lock[0]	<=	'0 ;
		ptp_rtc_sec_lock[1]	<=	'0 ;
	end
	else if(lb_rden) begin
		lb_rvalid	<=	1'b1 ;
		case(lb_raddr)
			16'h0000 : lb_rdata <= ~test_reg ; 
			16'h0004 : lb_rdata <= device_work_en ;
			16'h0010 : lb_rdata <= chnA_mac[31:0] ;
			16'h0014 : lb_rdata <= chnA_mac[47:32] ;
			16'h0018 : lb_rdata <= chnB_mac[31:0] ;
			16'h001C : lb_rdata <= chnB_mac[47:32] ;
			16'h0020 : lb_rdata <= device_work_mod ;
			16'h0024 : lb_rdata <= {pdelay_period[1], pdelay_period[0]}	;		
			16'h0028 : lb_rdata <= {delay_domainNumber[1], delay_domainNumber[0]} ;
			16'h1004 : lb_rdata <= domain0_master_en[0] ;
			16'h1008 : lb_rdata <= domain0_domain_ID[0] ;
			16'h100C : lb_rdata <= {domain0_sync_Intervald[0],domain0_sync_period[0]} ;
			16'h1104 : lb_rdata <= init_ns_reg[0] ;
			16'h1108 : lb_rdata <= init_sec_reg[0][31:0] ;
			16'h110C : lb_rdata <= init_sec_reg[0][47:32] ;
			16'h1110 : begin 
				lb_rdata 		<= ptp_rtc_r[0][31:0] ;
				ptp_rtc_sec_lock[0]<=	ptp_rtc_r[0][79:32] ;
			end
			16'h1114 : lb_rdata <= ptp_rtc_sec_lock[0][31:0] ;
			16'h1118 : lb_rdata <= ptp_rtc_sec_lock[0][47:32] ;
			16'h111c : lb_rdata <= ptp_lock[0] ;
			16'h2004 : lb_rdata <= domain0_master_en[1] ;
			16'h2008 : lb_rdata <= domain0_domain_ID[1] ;
			16'h200C : lb_rdata <= {domain0_sync_Intervald[1],domain0_sync_period[1]} ;
			16'h2104 : lb_rdata <= init_ns_reg[1] ;
			16'h2108 : lb_rdata <= init_sec_reg[1][31:0] ;
			16'h210C : lb_rdata <= init_sec_reg[1][47:32] ;
			16'h2110 : begin 
				lb_rdata 		<= ptp_rtc_r[1][31:0] ;
				ptp_rtc_sec_lock[1]<=	ptp_rtc_r[1][79:32] ;
			end
			16'h2114 : lb_rdata <= ptp_rtc_sec_lock[1][31:0] ;
			16'h2118 : lb_rdata <= ptp_rtc_sec_lock[1][47:32] ;
			16'h211c : lb_rdata <= ptp_lock[1] ;
			default	 : lb_rdata <= 32'h0 ;
		endcase
	end
	else begin 
		lb_rvalid	<=	1'b0 ;
	end
end


endmodule
