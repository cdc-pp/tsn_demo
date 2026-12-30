`timescale 1ns / 1ps

module tx_control(
input wire					clk				,
input wire					res_n			,
input	[7:0]				s_axis_tkeep	,
input	[63:0]				s_axis_tdata	,
input						s_axis_tvalid	,
input						s_axis_tlast	,
output	reg					s_axis_tready	,	
output	reg					send_start_en	,
output	reg[63:0]			xgmii_txd		,
output	reg[7:0]			xgmii_txc		
);
localparam	tx_idle	=	0	;
localparam	tx_data =	1	;
localparam	tx_done	=	2	;
localparam	tx_wait	=	3	;
reg		[2:0]		tx_sta 	;
reg		[7:0]		s_axis_tkeep_dly 	;



// generate
// 	if(0) begin 
// phy_tx_ila u_phy_tx_ila (
// 	.clk(clk), // input wire clk
// 	.probe0(s_axis_tkeep	), // input wire [7:0]  probe0  
// 	.probe1(s_axis_tdata	), // input wire [63:0]  probe1 
// 	.probe2(s_axis_tvalid	), // input wire [0:0]  probe2 
// 	.probe3(s_axis_tlast	), // input wire [0:0]  probe3 
// 	.probe4(s_axis_tready	), // input wire [0:0]  probe4 
// 	.probe5(xgmii_txd), // input wire [63:0]  probe5 
// 	.probe6(xgmii_txc), // input wire [7:0]  probe6 
// 	.probe7(tx_sta), // input wire [3:0]  probe7 
// 	.probe8(s_axis_tkeep_dly) // input wire [7:0]  probe8
// );
// 	end
// endgenerate
always @(posedge clk) begin 
	s_axis_tkeep_dly <= s_axis_tkeep ;
end
always @(posedge clk , negedge res_n) begin 
	if(res_n == 0) begin 
		tx_sta <= tx_idle ;
		xgmii_txd <= {8{8'h07}} ;
		xgmii_txc <= 8'hff ;
		s_axis_tready <= 0 ;
		send_start_en<= 0 ;
	end 
	else begin 
		send_start_en<= 0 ;
		case(tx_sta)
			tx_idle : begin 
				xgmii_txd <= {8{8'h07}} ;
				xgmii_txc <= 8'hff ;
				if(s_axis_tvalid) begin 
					tx_sta <= tx_data ;
					s_axis_tready <= 1 ;
					xgmii_txc <= 8'h01 ;
					xgmii_txd <= 64'hd5_55_55_55_55_55_55_fb ;
					send_start_en <= (s_axis_tdata[47:0] == 48'h0E0000C28001) ;
				end 
			end
			tx_data : begin 
				if(s_axis_tvalid && s_axis_tready && s_axis_tlast) begin 
					tx_sta <= tx_done ;
					s_axis_tready <= 0 ;
					xgmii_txc <= ~s_axis_tkeep ;
					case(s_axis_tkeep)
						8'h00 :  ;
						8'h01 : xgmii_txd <= {56'h07_07_07_07_07_07_fd , s_axis_tdata[7:0]} ;
						8'h03 : xgmii_txd <= {48'h07_07_07_07_07_fd , s_axis_tdata[15:0]} ;
						8'h07 : xgmii_txd <= {40'h07_07_07_07_fd , s_axis_tdata[23:0]} ;
						8'h0f : xgmii_txd <= {32'h07_07_07_fd , s_axis_tdata[31:0]} ;
						8'h1f : xgmii_txd <= {24'h07_07_fd , s_axis_tdata[39:0]} ;
						8'h3f : xgmii_txd <= {16'h07_fd , s_axis_tdata[47:0]} ;
						8'h7f : xgmii_txd <= { 8'hfd , s_axis_tdata[55:0]} ;
						8'hff : xgmii_txd <= s_axis_tdata ;
					endcase
				end
				else if(s_axis_tvalid && s_axis_tready) begin 
					xgmii_txc <= ~s_axis_tkeep ;
					xgmii_txd <= s_axis_tdata ;
				end 
				else begin 
					xgmii_txc <= 8'hff ;
				end
			end
			tx_done : begin 
				tx_sta <= s_axis_tkeep_dly[3] ? tx_wait : tx_idle ;
				xgmii_txc <= 8'hff ;
				case(s_axis_tkeep_dly)
					8'hff : xgmii_txd <= {{7{8'h07}},8'hfd} ;
					default: xgmii_txd <= {{8{8'h07}}} ;
				endcase
			end
			tx_wait : begin 
				tx_sta <= tx_idle ;
				xgmii_txc <= 8'hff ;
				xgmii_txd <= {{8{8'h07}}} ;
			end
			default:;
		endcase
	end
end



//synthesis translate_off
reg		[31:0]			rx_cnt ;
always @(posedge clk , negedge res_n) begin
	if (res_n == 0) begin
		rx_cnt <= 0 ;
	end
	else if(s_axis_tvalid &s_axis_tlast& s_axis_tready) begin 
		rx_cnt	<=	rx_cnt + 1 ;
	end
end

//synthesis translate_on


endmodule



