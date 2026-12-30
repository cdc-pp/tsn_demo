`timescale 1ns / 1ps

module rx_control(
input wire				clk,
input wire				res_n,
input wire [63:0]		xgmii_rxd,
input wire [7:0]		xgmii_rxc,

output 	reg				receive_start_en,
output	[63:0]			m_axis_tdata	,
output	[7:0]			m_axis_tkeep	,
output	reg				m_axis_tlast	,
output	reg				m_axis_tvalid
);
reg 					error;

localparam	rd_idle	=	0		;
localparam	rd_sop	=	1		;
localparam	rd_data	=	2		;
localparam	rd_eop	=	3		;
localparam	rd_done	=	4		;

reg		[63:0]		axis_tdata	;
reg		[7:0]		axis_tkeep	;
reg		[63:0]		rxd_dly		;
reg		[7:0]		rxc_dly		;
reg		[7:0]		rxc_dly2	;
reg		[63:0]		rx_data		;

reg		[7:0]		start_type	;
reg		[2:0]		sta			;
reg		[16:0]		data_r		;
// generate
// 	if(0) begin 
// phy_rx_ila  u_phy_rx_ila(
// 	.clk(clk), // input wire clk
// 	.probe0(xgmii_rxd), // input wire [63:0]  probe0  
// 	.probe1(xgmii_rxc), // input wire [7:0]  probe1 
// 	.probe2(axis_tdata	), // input wire [63:0]  probe2 
// 	.probe3(axis_tkeep	), // input wire [7:0]  probe3 
// 	.probe4(m_axis_tlast	), // input wire [0:0]  probe4 
// 	.probe5(m_axis_tvalid	), // input wire [0:0]  probe5 
// 	.probe6(rxd_dly	), // input wire [63:0]  probe6 
// 	.probe7(rxc_dly	), // input wire [7:0]  probe7 
// 	.probe8(rxc_dly2), // input wire [7:0]  probe8 
// 	.probe9(rx_data	), // input wire [63:0]  probe9 
// 	.probe10(start_type	), // input wire [7:0]  probe10 
// 	.probe11(sta			) // input wire [3:0]  probe11
// );
// 	end
// endgenerate
always @(posedge clk) begin 
	rxd_dly		<= xgmii_rxd ;
	rxc_dly		<= xgmii_rxc ;
	rxc_dly2	<= rxc_dly   ;
	data_r		<= m_axis_tvalid ? m_axis_tdata[15:0] : data_r ;
end

always @(posedge clk , negedge res_n) begin 
	if(res_n == 0) 
		receive_start_en	<=	1'b0 ;
	else if((xgmii_rxc == 8'h01) && (xgmii_rxd ==  64'hd5_55_55_55_55_55_55_fb))
		receive_start_en	<=	1'b1 ;
	else if((xgmii_rxc == 8'h1F) && (xgmii_rxd == 64'h55_55_55_fb_07_07_07_07)) 
		receive_start_en	<=	1'b1 ;
	else 
		receive_start_en	<=	1'b0 ;
end

always @(posedge clk , negedge res_n) begin 
	if(res_n == 0) begin 
		sta 			<= rd_idle ;
		rx_data 		<= 0 ;
		start_type 		<= 0 ;
		axis_tdata  	<= 64'h0 ;
		axis_tkeep  	<= 8'h0 ;
		m_axis_tlast  	<= 0 ;
		m_axis_tvalid 	<= 0 ;
	end 
	else begin 
		m_axis_tlast  <= 0 ;
		m_axis_tvalid <= 0 ;
		case(sta)
			rd_idle : begin
				rx_data <= 0 ;
				start_type <= rxc_dly ;
				case(rxc_dly)
					8'h01 : sta <= (rxd_dly == 64'hd5_55_55_55_55_55_55_fb) ? rd_sop : rd_idle ;
					8'h1f : sta <= (rxd_dly == 64'h55_55_55_fb_07_07_07_07) ? rd_sop : rd_idle ;
					default:;
				endcase
			end
			rd_sop : begin 
				rx_data <= rxd_dly ;
				sta <= (rxc_dly == 0) ? rd_data :  rd_idle;
			end
			rd_data : begin
				axis_tkeep <= ~rxc_dly ;
				m_axis_tlast <= 0 ;
				m_axis_tvalid <= (rxc_dly == 8'hff ) ? 0 :  1;
				rx_data <= (rxc_dly == 8'hff ) ? rx_data : rxd_dly ;
				sta <= ((xgmii_rxd[eop_location(xgmii_rxc)*8+:8] == 8'hfd) && (xgmii_rxc != 0)) ? rd_eop : rd_data ;
				case(start_type)
					8'h00 : sta <= rd_idle ;
					8'h01 : axis_tdata <= rx_data ;
					8'h1f : axis_tdata <= {rxd_dly[31 : 0],rx_data[63:32]} ;
					default:;
				endcase
			end
			rd_eop : begin 
				rx_data <= rxd_dly ;
				m_axis_tvalid <= 1 ;
				m_axis_tlast <= (counter_low(rxc_dly,start_type) < 8) ;
				sta <= (counter_low(rxc_dly,start_type) < 8) ? rd_idle : rd_done ;
				case(counter_low(rxc_dly,start_type))
					5'h0 : axis_tkeep <= 8'h01 ;
					5'h1 : axis_tkeep <= 8'h03 ;
					5'h2 : axis_tkeep <= 8'h07 ; 
					5'h3 : axis_tkeep <= 8'h0F ;
					5'h4 : axis_tkeep <= 8'h1F ;
					5'h5 : axis_tkeep <= 8'h3F ;
					5'h6 : axis_tkeep <= 8'h7F ;
					5'h7 : axis_tkeep <= 8'hff ;
					default:axis_tkeep <= 8'hff ;
				endcase
				case(start_type)
					8'h00 : sta <= rd_idle ;
					8'h01 : axis_tdata <= rx_data ;
					8'h1f : axis_tdata <= {rxd_dly[31 : 0],rx_data[63:32]} ;
					default:;
				endcase
			end
			rd_done : begin 
				start_type 		<= rxc_dly ;
				case(rxc_dly)
					8'h01 : sta <= (rxd_dly == 64'hd5_55_55_55_55_55_55_fb) ? rd_sop : rd_idle ;
					8'h1f : sta <= (rxd_dly == 64'h55_55_55_fb_07_07_07_07) ? rd_sop : rd_idle ;
					default : sta <= rd_idle ;
				endcase
				axis_tkeep <= (start_type == 8'h1f) ? {4'h0,~rxc_dly2[7:4]} : ~rxc_dly2 ;
				m_axis_tvalid <= ~m_axis_tlast ;
				m_axis_tlast <= 1 ;
				case(rxc_dly2)
					8'h00 :;
					8'h80 : axis_tdata <= (start_type == 8'h1f) ? {40'h0,rx_data[55:32]} : {8'h0,rx_data[55:0]} ;
					8'hc0 : axis_tdata <= (start_type == 8'h1f) ? {48'h0,rx_data[47:32]} : {16'h0,rx_data[47:0]} ;
					8'he0 : axis_tdata <= (start_type == 8'h1f) ? {56'h0,rx_data[39:32]} : {24'h0,rx_data[39:0]} ;
					8'hf0 : axis_tdata <= {32'h0,rx_data[31:0]} ;
					8'hf8 : axis_tdata <= {40'h0,rx_data[23:0]} ;
					8'hfc : axis_tdata <= {48'h0,rx_data[15:0]} ;
					8'hfe : axis_tdata <= {56'h0,rx_data[7:0]} ;
					8'hff : axis_tdata <= rx_data ;
					default:;
				endcase
			end
		endcase
	end
end
assign m_axis_tkeep	= bit_filp(axis_tkeep) ;
assign m_axis_tdata = byte_filp(axis_tdata) ;
function [4:0] counter_low ;
	input	[7:0]		a  ;
	input	[7:0]		b  ;
	begin 
		counter_low = 16 - (a[0] + a[1] + a[2] + a[3] + a[4] + a[5] + a[6] + a[7] +
							b[0] + b[1] + b[2] + b[3] + b[4] + b[5] + b[6] + b[7] ) ;
	end
endfunction
function [3:0] eop_location ;
	input	[7:0]		c ;
	begin
		case(c)
			8'h00 : ;
			8'h80 :  eop_location = 4'h7 ;
			8'hc0 :  eop_location = 4'h6 ;
			8'he0 :  eop_location = 4'h5 ;
			8'hf0 :  eop_location = 4'h4 ;
			8'hf8 :  eop_location = 4'h3 ;
			8'hfc :  eop_location = 4'h2 ;
			8'hfe :  eop_location = 4'h1 ;
			8'hff :  eop_location = 4'h0 ;
			default:;
		endcase
	end
endfunction
function [63:0]	byte_filp;	
	input [63 : 0] k;
	begin
		byte_filp[0*8+:8] = k[(7-0)*8+:8] ;
		byte_filp[1*8+:8] = k[(7-1)*8+:8] ;
		byte_filp[2*8+:8] = k[(7-2)*8+:8] ;
		byte_filp[3*8+:8] = k[(7-3)*8+:8] ;
		byte_filp[4*8+:8] = k[(7-4)*8+:8] ;
		byte_filp[5*8+:8] = k[(7-5)*8+:8] ;
		byte_filp[6*8+:8] = k[(7-6)*8+:8] ;
		byte_filp[7*8+:8] = k[(7-7)*8+:8] ;
	end
endfunction	
function [7:0]	bit_filp;	
	input [7 : 0] j;
	begin
		bit_filp[0] = j[(7-0)] ;
		bit_filp[1] = j[(7-1)] ;
		bit_filp[2] = j[(7-2)] ;
		bit_filp[3] = j[(7-3)] ;
		bit_filp[4] = j[(7-4)] ;
		bit_filp[5] = j[(7-5)] ;
		bit_filp[6] = j[(7-6)] ;
		bit_filp[7] = j[(7-7)] ;
	end
endfunction	
endmodule


