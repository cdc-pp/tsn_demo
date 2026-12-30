`timescale 1ns / 1ps

module eth_2p5g_rx_ctrl#(
	parameter 			DEBUG_ENA		=    1	
)(
input							clk				,
input							soft_rst_n		,
input							res_n			,
output	reg						receive_start_en,


input 			[15:0]			rxdata_in		,
input			[1:0]			rxcharisk_in	,
	
output	reg		[63:0]			m_axis_tdata	,
output	reg		[7:0]			m_axis_tkeep	,
output	reg						m_axis_tlast	,
output	reg						m_axis_tvalid	
);

//========================================================================\
// =========== Define Paramter and Internal signals =========== 
//========================================================================/

localparam	ETH_IDLE	=	16'hBC50		;
localparam	ETH_START	=	8'hFB			;
localparam	ETH_SOP		=	8'hD5			;

reg		[2:0]			rx_cnt				;
reg		[15:0]			data_r				;
reg		[63:0]			axis_tdata			;
reg		[7:0]			axis_tkeep			;
reg 	[15:0]			rxdata_r			;
reg 	[1:0]			rxcharisk_r 		;
reg		[31:0]			data_cnt			;
reg		[63:0]			rx_frame_cnt		;
reg		[63:0]			rx_sof_cnt			;
reg		[31:0]			rx_err_cnt			;
reg		[31:0]			rx_num_cnt			;
reg						frame_sign  		;

typedef enum bit[2:0] { RX_IDLE , RX_START , RX_DATA ,  RX_EOF0 , RX_EOF1} RX_STATE ;
RX_STATE				rx_sta		;	
RX_STATE				rx_sta_d0		;	
//========================================================================\
//**************    Main Code   **************
//========================================================================/
`ifndef SIM_ENA
generate
	if(DEBUG_ENA == 1'b1) begin 
		ila_10 ila_10 (
			.clk(clk), // input wire clk


			.probe0({
				frame_sign		,
				rx_frame_cnt	,//64
				rx_sof_cnt		,//64
				rx_num_cnt		,//32
				rx_err_cnt		,//32
				soft_rst_n		,
				data_cnt		,//32
                axis_tdata	    ,//64
				rxdata_in		,//16
				rxcharisk_in	,//2
				m_axis_tdata	,//64
				m_axis_tlast	,//1
				m_axis_tvalid	,
				rx_cnt		    ,//3
				rx_sta           //3 
				}) // input wire [255:0] probe0
		);
	end
endgenerate
`endif

always @(posedge clk) begin 
	rx_sta_d0	<= rx_sta ;
	rxdata_r	<= rxdata_in ;
	rxcharisk_r <= rxcharisk_in ;
	data_r		<= m_axis_tvalid ? m_axis_tdata[15:0] : data_r ;
end

always @(posedge clk , negedge res_n) begin 
	if(res_n == 0) begin 
		rx_sta			<=	RX_IDLE ;
		rx_cnt			<=	3'h0	;
		axis_tkeep		<=	8'h0	;
		axis_tdata		<=	64'h0	;
		m_axis_tvalid	<=	1'b0	;
		m_axis_tkeep	<=	8'h0	;
		m_axis_tdata	<=	64'h0	;
		m_axis_tlast	<=	1'b0	;
		receive_start_en<=	0 		;
	end 
	else begin 
		m_axis_tvalid	<=	1'b0	;
		m_axis_tlast	<=	1'b0	;
		case(rx_sta)
			RX_IDLE : begin 
				rx_cnt		<=	3'h0	;
				axis_tkeep	<=	8'h0	;
				axis_tdata	<=	64'h0	;
				if(rxcharisk_r[1] & (rxdata_r[15:8] == ETH_START)) begin
					receive_start_en	<=	1'b1 ;
					rx_sta	<=	RX_START	;
				end
			end
			RX_START: begin 
				if(rxcharisk_r != 0) begin 
					rx_sta	<=	RX_IDLE ;
					receive_start_en	<=	1'b0 ;
				end
				else if(((rxdata_r[15:8] != 8'h55) & (rxdata_r[15:8] != 8'hD5)) & ((rxdata_r[7:0] == 8'h55) & (rxdata_r[7:0] == 8'hD5))) begin 
					rx_sta	<=	RX_IDLE ;
					receive_start_en	<=	1'b0 ;
				end
				else if(rxdata_r == 16'hD555)
					rx_sta	<=	RX_DATA ;
				else if(rxdata_r[7:0] == 8'hD5) begin 
					rx_sta	<=	RX_DATA ;
					rx_cnt	<=	3'b1 ;
					axis_tkeep[7]		<=	1'b1 ;
					axis_tdata[63:56]	<=	rxdata_r[15:8] ;
				end 
				else
					rx_sta	<=	RX_START ;
			end
			RX_DATA : begin
				if(rxcharisk_in == 2'b11)
					rx_sta		<=	RX_EOF1 ;
				else if(rxcharisk_in == 2'b10)
					rx_sta		<=	RX_EOF0 ;
				if(rxcharisk_r == 0) begin 
					rx_cnt		<=	rx_cnt	+	2	;
					axis_tkeep	<=	{2'b11,axis_tkeep[7:2]} ;
					case(rx_cnt)
						0 : axis_tdata	<=	{rxdata_r[7:0],rxdata_r[15:8],48'h0} ;
						1 : axis_tdata	<=	{axis_tdata[63:56],rxdata_r[7:0],rxdata_r[15:8],40'h0} ;
						2 : axis_tdata	<=	{axis_tdata[63:48],rxdata_r[7:0],rxdata_r[15:8],32'h0} ;
						3 : axis_tdata	<=	{axis_tdata[63:40],rxdata_r[7:0],rxdata_r[15:8],24'h0} ;
						4 : axis_tdata	<=	{axis_tdata[63:32],rxdata_r[7:0],rxdata_r[15:8],16'h0} ;
						5 : axis_tdata	<=	{axis_tdata[63:24],rxdata_r[7:0],rxdata_r[15:8],8'h0} ;
						default : ;
					endcase
					if(rx_cnt==7)  begin
						axis_tkeep		<=	8'h80 ;
						m_axis_tvalid	<=	1'b1 ;
						axis_tdata		<=	{rxdata_r[15:8],56'h0} ;
						m_axis_tkeep	<=	({1'b1,axis_tkeep[7:1]}) ;
						m_axis_tdata	<=	({axis_tdata[63:8],rxdata_r[7:0]});
						if(rxcharisk_in==2'b11) 
							rx_sta		<=	RX_EOF1 ;
						else if(rxcharisk_in==2'b10)
							rx_sta		<=	RX_EOF0 ;
					end
					else if(rx_cnt == 6) begin 
						axis_tkeep		<=	8'h0 ;
						m_axis_tvalid	<=	1'b1 ;
						axis_tdata		<=	64'h0 ;
						m_axis_tkeep	<=	{2'b11,axis_tkeep[7:2]} ;
						m_axis_tdata	<=	{axis_tdata[63:16],rxdata_r[7:0],rxdata_r[15:8]};
						m_axis_tlast	<=	(rxcharisk_in == 2'b11) ;
						if(rxcharisk_in == 2'b11) begin 
							receive_start_en	<=	1'b0 ;
							rx_sta		<=	RX_IDLE ;
						end
						else if(rxcharisk_in==2'b10)
							rx_sta		<=	RX_EOF0 ;
					end
				end
			end
			RX_EOF0 : begin 
				receive_start_en<= 0;
				rx_sta			<=	RX_IDLE	;
				m_axis_tvalid	<=	1'b1 ;
				m_axis_tlast	<=	1'b1 ;
				m_axis_tkeep	<=	{1'b1,axis_tkeep[7:1]} ;
				case(rx_cnt)
					0 : begin 
						// m_axis_tkeep <= 8'h80 ;
						m_axis_tdata <= {rxdata_r[7:0],56'h0} ; 
					end 
					1 : begin 
						// m_axis_tkeep <= 8'hC0 ;
						m_axis_tdata <= {axis_tdata[63:56],rxdata_r[7:0],48'h0} ; 
					end 
					2 : begin 
						// m_axis_tkeep <= 8'hE0 ;
						m_axis_tdata <= {axis_tdata[63:48],rxdata_r[7:0],40'h0} ; 
					end 
					3 : begin 
						// m_axis_tkeep <= 8'hF0 ;
						m_axis_tdata <= {axis_tdata[63:40],rxdata_r[7:0],32'h0} ; 
					end 
					4 : begin 
						// m_axis_tkeep <= 8'hF8 ;
						m_axis_tdata <= {axis_tdata[63:32],rxdata_r[7:0],24'h0} ; 
					end 
					5 : begin 
						// m_axis_tkeep <= 8'hFC ;
						m_axis_tdata <= {axis_tdata[63:24],rxdata_r[7:0],16'h0} ; 
					end 
					6 : begin 
						// m_axis_tkeep <= 8'hFE ;
						m_axis_tdata <= {axis_tdata[63:16],rxdata_r[7:0],8'h0} ; 
					end 
					7 : begin 
						// m_axis_tkeep <= 8'hFF ;
						m_axis_tdata <= {axis_tdata[63:8],rxdata_r[7:0]} ; 
					end 
				endcase
			end
			RX_EOF1 : begin 
				receive_start_en<= 0;
				rx_sta			<=	RX_IDLE	;
				m_axis_tvalid	<=	1'b1 ;
				m_axis_tlast	<=	1'b1 ;
				m_axis_tkeep 	<= 	axis_tkeep ;
				m_axis_tdata 	<=	axis_tdata ; 
			end
		endcase
	end
end

//data_cnt
always @(posedge clk , negedge res_n) begin 
	if(res_n == 0) begin 
		frame_sign		<=	 1'h0			;
	end else if(rx_sta == RX_EOF0 || rx_sta == RX_EOF1) begin 
		frame_sign		<=	 1'b0 			;
	end else if(rxcharisk_in == 2'h2 && rxdata_in == 16'hfb50) begin 
		frame_sign		<=	 1'b1 			;	
	end else begin 
		frame_sign		<=	frame_sign		;
	end 
end 

always @(posedge clk , negedge res_n) begin 
	if(res_n == 0) begin 
		data_cnt		<=	32'h0						;
	end else if(frame_sign == 1'b1) begin 
		data_cnt		<=	data_cnt  +  1'b1 			;	
	end else begin 
		data_cnt		<=	32'h0						;				
	end 
end 	
	
always @(posedge clk or negedge res_n)begin 
	if(res_n == 1'b0)begin 
		rx_frame_cnt		<=		'd0					;
	end else if(soft_rst_n == 1'b0)begin 
		rx_frame_cnt		<=		'd0					;	
	end else if(m_axis_tvalid && m_axis_tlast)begin 
		rx_frame_cnt		<=	rx_frame_cnt + 1'd1		;	
	end else begin 
		rx_frame_cnt		<=	rx_frame_cnt			;		
	end 
end 

always @(posedge clk or negedge res_n)begin 
	if(res_n == 1'b0)begin 
		rx_sof_cnt		<=		'd0					;
	end else if(soft_rst_n == 1'b0)begin 
		rx_sof_cnt		<=		'd0					;	
	end else if(rx_sta_d0 == RX_START && rx_sta == RX_DATA)begin 
		rx_sof_cnt		<=	rx_sof_cnt + 1'd1		;	
	end else begin 
		rx_sof_cnt		<=	rx_sof_cnt				;		
	end 
end 

always @(posedge clk or negedge res_n)begin 
	if(res_n == 1'b0)begin 
		rx_err_cnt		<=		'd0					;
	end else if(soft_rst_n == 1'b0)begin 
		rx_err_cnt		<=		'd0					;	
	end else if(rx_sta_d0 == RX_START && rx_sta == RX_IDLE)begin 
		rx_err_cnt		<=	rx_err_cnt + 1'd1		;	
	end else begin 
		rx_err_cnt		<=	rx_err_cnt				;		
	end 
end 

always @(posedge clk or negedge res_n)begin 
	if(res_n == 1'b0)begin 
		rx_num_cnt		<=		'd0					;
	end else if(soft_rst_n == 1'b0)begin 
		rx_num_cnt		<=		'd0					;	
	end else if(m_axis_tvalid && m_axis_tlast)begin 
		rx_num_cnt		<=		'd0					;	
	end else if(m_axis_tvalid )begin 
		rx_num_cnt		<=	rx_num_cnt + 1'd1		;	
	end else begin 
		rx_num_cnt		<=	rx_num_cnt				;		
	end 
end

endmodule


