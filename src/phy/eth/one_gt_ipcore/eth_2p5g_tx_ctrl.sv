`timescale 1ns / 1ps

module eth_2p5g_tx_ctrl#(
	parameter 						DEBUG_ENA = 1	
)(
	input wire						clk					,
	input wire						res_n				,
	input							soft_rst_n			,
	output	reg						send_start_en		,

	input			[7:0]			s_axis_tkeep		,
	input			[63:0]			s_axis_tdata		,
	input							s_axis_tvalid		,
	input							s_axis_tlast		,
	output	reg						s_axis_tready		,
	
	// input 	[35:0]				i_ch_rtc		,
	// output	reg					o_send_valid	,
	// output	reg[35:0]			o_send_time		,
	
	output 	reg		[15:0]			txdata				,
	output	reg		[1:0]			txcharisk			
);

reg		[31:0]			data_cnt			;
reg		[31:0]			rx_num_cnt			;
reg		[63:0]			rx_frame_cnt		;
reg						frame_sign  		;

typedef enum bit[3:0] { TX_IDLE , TX_START , TX_SOP , TX_DATA , TX_EOP , TX_END , TX_WAIT } TX_STATE ;
reg		[3:0]			tx_cnt ;
TX_STATE				tx_sta	;
reg		[7:0]			tkeep	;
reg		[63:0]			tdata	;
reg						tlast	;
reg						k_flag  ;

always @(posedge clk , negedge res_n) begin 
	if(res_n == 0) begin 
		send_start_en	<= '0	;
		s_axis_tready	<= '0	;
		txcharisk		<=	2'b10 ;
		txdata			<=	16'hbc50 ;
		tx_cnt			<= '0	;
		tkeep			<= '0	;
		tdata			<= '0	;
		tlast			<= '0	;
		k_flag			<= '0	;
		tx_sta			<= TX_IDLE ;
	end 
	else begin 
		s_axis_tready	<=	1'b0 ;
		case(tx_sta)
			TX_IDLE : begin 
				tx_cnt			<=	'0 ;
				txcharisk		<=	2'b10 ;
				txdata			<=	16'hbc50 ;
				k_flag			<=	1'b0 ;
				send_start_en	<=	1'b0 ;
				if(s_axis_tvalid) begin 
					k_flag		<=	k_flag ;
					tx_sta		<=	TX_START ;
					txcharisk	<=	2'b10 ;
					txdata		<=	16'hfb50 ;
				end
			end
			TX_START: begin 
				tx_cnt		<=	tx_cnt	+ 	1	;
				txcharisk	<=	2'b00 ;
				txdata		<=	16'h5555 ;
				if(k_flag & (tx_cnt == 1)) 
					tx_sta	<=	TX_SOP ;
				else if(tx_cnt == 2)
					tx_sta	<=	TX_SOP ;
			end
			TX_SOP	: begin 
				tx_sta			<=	TX_DATA ;
				send_start_en	<=	(s_axis_tdata[47:0] == 48'h0E0000C28001) ;
				s_axis_tready	<=	1'b1 ;	
				if(k_flag) begin 
					tx_cnt		<=	4'h0 ;
					tkeep		<=	s_axis_tkeep ;
					tdata		<=	s_axis_tdata ;
					tlast		<=	s_axis_tlast ;
					txdata		<=	{8'hD5,8'h55} ;
				end 
				else begin 
					tx_cnt		<=	4'h1 ;
					tkeep		<=	s_axis_tkeep>>1 ;
					tdata		<=	s_axis_tdata>>8 ;
					tlast		<=	s_axis_tlast ;
					txdata		<=	{s_axis_tdata[7:0],8'hD5} ;
				end
			end
			TX_DATA	: begin 
				tx_cnt		<=	tx_cnt	+ 	2	;
				if(tlast & ((tkeep[2] == 0)||(tkeep[3] == 0))) begin 
					tx_sta	<=	TX_EOP ;
					txdata	<=	tdata[15:0] ; 
					tdata	<=	tdata >>16 ;
					tkeep	<=	tkeep >> 2 ;
				end
				else if(tx_cnt == 7) begin 
					txdata	<=	{s_axis_tdata[7:0],tdata[7:0]} ;
					tx_cnt	<=	4'h1 ;
					tkeep	<=	s_axis_tkeep>>1 ;
					tdata	<=	s_axis_tdata>>8 ;
					tlast	<=	s_axis_tlast ;
					s_axis_tready	<=	1'b1 ;	
					if(s_axis_tlast & ((s_axis_tkeep[1]==0)||(s_axis_tkeep[2]==0)))
						tx_sta	<=	TX_EOP ;
				end 
				else if(tx_cnt == 6) begin 
					tx_cnt	<=	4'h0 ;
					txdata	<=	tdata[15:0] ;
					tkeep	<=	s_axis_tkeep ;
					tdata	<=	s_axis_tdata ;
					tlast	<=	s_axis_tlast ;
					s_axis_tready	<=	1'b1 ;	
					if(s_axis_tlast & ((s_axis_tkeep[1]==0)||(s_axis_tkeep[2]==0)))
						tx_sta	<=	TX_EOP ;
				end
				else begin 
					txdata	<=	tdata[15:0] ; 
					tdata	<=	tdata >>16 ;
					tkeep	<=	tkeep >> 2 ;
				end
			end
			TX_EOP	: begin
				tx_cnt			<=	0 ;
				tx_sta			<=	TX_END ;
				send_start_en	<=	1'b0 ;
				if(tkeep[1:0] == 2'b11) begin
					tkeep		<=	tkeep>>2 ; 
					tx_sta		<=	TX_EOP ;
					txdata		<=	tdata[15:0] ;
				end
				else if(tkeep[1:0] == 2'b01) begin 
					txcharisk	<=	2'b10 ;
					k_flag		<=	1'b0 ;
					txdata		<= {8'hFD,tdata[7:0]} ;
				end 
				else begin 
					txcharisk	<=	2'b11 ;
					txdata		<=	16'hF7Fd ;
					k_flag		<=	1'b1 ;
				end
			end
			TX_END	: begin 
				tx_sta		<=	TX_WAIT ;
				txcharisk	<=	2'b11 ;
				txdata		<=	16'hBCF7 ;
			end
			TX_WAIT : begin 
				txcharisk	<=	2'b10 ;
				txdata		<=	16'hbc50 ;
				tx_cnt		<=	tx_cnt	+	1'b1	;
				tx_sta		<=	(tx_cnt==2) ? TX_IDLE : TX_WAIT ;
			end
			default : ;
		endcase
	end
end


//data_cnt
always @(posedge clk , negedge res_n) begin 
	if(res_n == 0) begin 
		frame_sign		<=	 1'h0			;
	end else if(tx_sta == TX_END) begin 
		frame_sign		<=	 1'b0 			;
	end else if(txcharisk == 2'h2 && txdata == 16'hfb50) begin 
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
	end else if(s_axis_tvalid && s_axis_tlast && s_axis_tready)begin 
		rx_frame_cnt		<=	rx_frame_cnt + 1'd1		;	
	end else begin 
		rx_frame_cnt		<=	rx_frame_cnt			;		
	end 
end 

always @(posedge clk or negedge res_n)begin 
	if(res_n == 1'b0)begin 
		rx_num_cnt		<=		'd0					;
	end else if(soft_rst_n == 1'b0)begin 
		rx_num_cnt		<=		'd0					;	
	end else if(s_axis_tvalid && s_axis_tlast && s_axis_tready)begin 
		rx_num_cnt		<=		'd0					;	
	end else if(s_axis_tvalid && s_axis_tready)begin 		
		rx_num_cnt		<=	rx_num_cnt + 1'd1		;	
	end else begin 
		rx_num_cnt		<=	rx_num_cnt			;		
	end 
end

`ifndef SIM_ENA

generate
	if(DEBUG_ENA == 1'b1) begin 
ila_11 ila_11 (
	.clk(clk), // input wire clk


	.probe0({
			data_cnt		,
			rx_frame_cnt	,
			rx_num_cnt		,
	        frame_sign  	,
			soft_rst_n 		,
			tx_cnt 			,
			tx_sta			,
			tkeep			,
			tdata			,
			tlast			,
			s_axis_tkeep	,
			s_axis_tdata	,
			s_axis_tvalid	,
			s_axis_tlast	,
			s_axis_tready	,
			send_start_en	,
			txdata			,
			txcharisk		
		}) // input wire [255:0] probe0
);
	end
endgenerate
`endif



endmodule



