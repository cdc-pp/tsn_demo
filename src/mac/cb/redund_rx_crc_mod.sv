`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/24 15:31:06
// Design Name: 
// Module Name: redund_rx_crc_mod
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


module redund_rx_crc_mod#(
	parameter						UW		= 1				,
	parameter 						ILA_ENA	= 0
)(
	input 							sys_clk					,
	input 							sys_rst					,
	input 							cnt_rst					,
	
	input							dmac_filter_en			,
	input							crcerr_filter_en		,
	input							maxlenth_filter_en		,
	input							cfg_rxen				,
	input			[15:0]			max_lenth				,
	
	input			[47:0]			local_mac_port			,
	input			[47:0]			local_mac_port_mask		,
	input			[47:0]			mult_mac				,
	input			[47:0]			mult_mac_mask			,
	input 							net_phy_link			,

	output 	logic	[63:0]			mac_rx_cnt				,
	output 	logic	[63:0]			mac_rx_dis_cnt			,
	output 	logic	[63:0]			mac_rx_crcerr_cnt		,
	output 	logic	[63:0]			mac_rx_macerr_cnt		,
	output 	logic	[63:0]			mac_rx_maxlenerr_cnt	,
	
	output 	logic					s_axis_tready			,
	input 							s_axis_tvalid			,
	input 			[63:0]			s_axis_tdata			,
	input 			[7:0]			s_axis_tkeep			,
	input 			[UW-1:0]		s_axis_tuser			,
	input 							s_axis_tlast			,
	
	input 							m_axis_tready			,
	output 	logic					m_axis_tvalid			,
	output 	logic	[63:0]			m_axis_tdata			,
	output 	logic	[7:0]			m_axis_tkeep			,
	output 	logic	[UW-1:0]		m_axis_tuser			,
	output 	logic					m_axis_tlast
);	

// localparam MULTCAST = 25'b0000_0001_0000_0000_0101_1110_0;//24'h01005e + 1bit 0
localparam BROADCAST = 48'hFFFF_FFFF_FFFF;

typedef	enum bit[2:0]	{ST_IDLE, ST_TRANS , ST_DIS, ST_END} STATE;
logic			[47:0]			lock_mac_lock		;
logic			[47:0]			lock_mac_mask_lock  ;
logic			[47:0]			mult_mac_lock		;
logic			[47:0]			mult_mac_mask_lock  ;
logic							s_axis_tsof			;
logic							local_mac_en		;
logic							mult_mac_en			;
logic			[15:0]			rx_cnt				;
logic			[73:0]			mac_dfifo_wdata		;
logic							mac_dfifo_wren	    ;
logic							mac_dfifo_rden		;
logic			[73:0]			mac_dfifo_rdata     ;
logic							mac_dfifo_empty     ;
logic							mac_dfifo_pfull     ;

//bit[UW+2:3]s_axis_tuser   
//bit[2]:	0-max_lenth  		1-frame valid
//bit[1]:	0-dmac_filter 		1-frame valid 
//bit[0]: 	0-nolink or crcerr	1-frame valid
logic			[UW+2:0]		mac_sfifo_wdata	    ;
logic							mac_sfifo_wren	    ;
logic							mac_sfifo_rden		;
logic			[UW+2:0]		mac_sfifo_rdata     ;
logic							mac_sfifo_empty     ;
logic							mac_sfifo_pfull     ;
logic			[UW+2:0]		mac_sfifo_rdata_lock;

STATE							rx_st				;
STATE							tx_st				;

assign s_axis_tready	= 1'b1;
assign mult_mac_en		= ((mult_mac & mult_mac_mask_lock) == (s_axis_tdata[63:16] & mult_mac_mask_lock));
assign local_mac_en 	= ((local_mac_port & lock_mac_mask_lock) == (s_axis_tdata[63:16] & lock_mac_mask_lock));
always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst) begin 
		lock_mac_lock	    <= 48'd0;			
        lock_mac_mask_lock  <= 48'd0;
		mult_mac_lock		<= 48'd0;			
        mult_mac_mask_lock  <= 48'd0;
	end 
	else begin 
		lock_mac_lock	    <= local_mac_port;			
        lock_mac_mask_lock  <= local_mac_port_mask;
		mult_mac_lock		<= mult_mac;					
        mult_mac_mask_lock  <= mult_mac_mask; 	
	end 
end 

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)
		s_axis_tsof	<= 1'b1;
	else if(s_axis_tvalid & s_axis_tready & s_axis_tlast)
		s_axis_tsof	<= 1'b1;
	else if(s_axis_tvalid & s_axis_tready)
		s_axis_tsof	<= 1'b0;
	else 
		s_axis_tsof	<= s_axis_tsof;
end 


always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)  
		rx_cnt	<= 16'd0;
	else if(rx_st == ST_IDLE)
		rx_cnt	<= 16'd1;
	else if(s_axis_tvalid & s_axis_tready & s_axis_tlast)
		rx_cnt	<= 16'd0;
	else if(s_axis_tvalid & s_axis_tready)
		rx_cnt	<= rx_cnt + 1'b1;
end 

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
		mac_dfifo_wdata	<= 74'd0;
	    mac_dfifo_wren	<= 1'b0;
		mac_sfifo_wdata	<= {(UW+3){1'b0}};
		mac_sfifo_wren	<= 1'b0;
		rx_st			<= ST_IDLE;
    end
    else begin
		case(rx_st)
			ST_IDLE:begin
				if( s_axis_tvalid && s_axis_tsof == 1'b1 && net_phy_link == 1'b1 && mac_dfifo_pfull == 0 && cfg_rxen == 1'b1)	begin	
					mac_dfifo_wdata			<= {s_axis_tsof,s_axis_tlast,s_axis_tkeep,s_axis_tdata};
					mac_dfifo_wren			<= 1'b1;
					mac_sfifo_wdata[0]		<= (s_axis_tlast == 1'b0)? 1'b0 : s_axis_tuser[0];
					// mac_sfifo_wdata[1]		<= (s_axis_tdata[63:16] == BROADCAST || mult_mac_en) ? 1'b1 :(s_axis_tdata[63:16] == local_mac_port ? 1'b1 : 1'b0);
					mac_sfifo_wdata[1]		<= (s_axis_tdata[63:16] == BROADCAST || mult_mac_en) ? 1'b1 :(local_mac_en ? 1'b1 : 1'b0);
					mac_sfifo_wdata[2]		<= (max_lenth == 16'd1)  ? 1'b0 : 1'b1;
					mac_sfifo_wdata[UW+2:3] <= s_axis_tuser;
					mac_sfifo_wren			<= (s_axis_tlast == 1'b0)? 1'b0 : 1'b1;
					rx_st					<= (s_axis_tlast == 1'b0)? ST_TRANS : ST_IDLE;
				end 	
				else  begin 
					mac_dfifo_wdata		<= 74'd0;
					mac_dfifo_wren		<= 1'b0;
					mac_sfifo_wdata		<= {(UW+3){1'b0}};
					mac_sfifo_wren		<= 1'b0;
					rx_st				<= ST_IDLE;
				end 
			end 
			ST_TRANS:begin
				if(s_axis_tvalid && s_axis_tlast == 1'b1 && net_phy_link == 1'b1) begin 
					mac_dfifo_wdata		<= {s_axis_tsof,s_axis_tlast,s_axis_tkeep,s_axis_tdata};
					mac_dfifo_wren		<= 1'b1;
					mac_sfifo_wdata[0]	<= s_axis_tuser;
					mac_sfifo_wren		<= 1'b1;
					rx_st				<= ST_IDLE;
				end 
				else if(net_phy_link == 1'b0)begin 
					mac_dfifo_wdata		<= {1'b0,1'b1,8'b0,64'd0};
					mac_dfifo_wren		<= 1'b1;
					mac_sfifo_wdata[0]	<= 1'b0;
					mac_sfifo_wren		<= 1'b1;
					rx_st				<= ST_IDLE;				
				end
				else if(rx_cnt >= max_lenth) begin 
					mac_dfifo_wdata		<= {1'b0,1'b1,8'b0,64'd0};
					mac_dfifo_wren		<= 1'b1;
					mac_sfifo_wdata[2]	<= 1'b0;
					mac_sfifo_wren		<= 1'b1;
					rx_st				<= ST_IDLE;	
				end 
				else begin 
					mac_dfifo_wdata		<= {s_axis_tsof,s_axis_tlast,s_axis_tkeep,s_axis_tdata};
					mac_dfifo_wren		<= s_axis_tvalid;
					mac_sfifo_wdata[0]	<= 1'b0;
					mac_sfifo_wren		<= 1'b0;
					rx_st				<= ST_TRANS;
				end 
			end
			default:begin rx_st	<= ST_IDLE;end 
        endcase
    end
end	


always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
		mac_sfifo_rden		<= 1'b0;
		mac_sfifo_rdata_lock<={(UW+3){1'b0}};
		tx_st				<= ST_IDLE;
    end
    else begin
		case(tx_st)
			ST_IDLE:begin
				if(mac_sfifo_empty == 1'b0)begin 
					mac_sfifo_rden		<= 1'b1;
					mac_sfifo_rdata_lock<= mac_sfifo_rdata;
					case({maxlenth_filter_en,dmac_filter_en,crcerr_filter_en})
						3'b000:begin tx_st <= ST_TRANS;												end 				//no filter en 
						3'b001:begin tx_st <= (mac_sfifo_rdata[0]   == 1'b1)  ? ST_TRANS : ST_DIS;	end 				//crcerr_filter_en
						3'b010:begin tx_st <= (mac_sfifo_rdata[1]   == 1'b1)  ? ST_TRANS : ST_DIS;	end 				//dmac_filter_en
						3'b011:begin tx_st <= (mac_sfifo_rdata[1:0] == 2'b11) ? ST_TRANS : ST_DIS;	end 				//dmac_filter_en  and  crcerr_filter_en
						3'b100:begin tx_st <= (mac_sfifo_rdata[2]   == 1'b1)  ? ST_TRANS : ST_DIS;	end 				//maxlenth_filter_en
						3'b101:begin tx_st <= (mac_sfifo_rdata[2] & mac_sfifo_rdata[0] == 1'b1) ? ST_TRANS : ST_DIS;end //maxlenth_filter_en and crcerr_filter_en
						3'b110:begin tx_st <= (mac_sfifo_rdata[2:1] == 2'b11) ? ST_TRANS : ST_DIS;	end 			 	//maxlenth_filter_en and dmac_filter_en
						3'b111:begin tx_st <= (mac_sfifo_rdata[2:0] == 3'b111)? ST_TRANS : ST_DIS;	end 				//maxlenth_filter_en and dmac_filter_en and crcerr_filter_en
					endcase
				end 
				else begin 
					mac_sfifo_rden		<= 1'b0;
					mac_sfifo_rdata_lock<= {(UW+3){1'b0}};
					tx_st				<= ST_IDLE;
				end
			end 
			ST_TRANS:begin
				mac_sfifo_rden		<= 1'b0;
				if(mac_dfifo_rden && mac_dfifo_rdata[72])  
					tx_st			<= ST_END;
				else 	
					tx_st			<= ST_TRANS;
			end 
			ST_DIS:begin
				mac_sfifo_rden		<= 1'b0;
				if(mac_dfifo_rden && mac_dfifo_rdata[72])  
					tx_st			<= ST_END;
				else 	
					tx_st			<= ST_DIS;
			end
			ST_END:begin 
				tx_st	<= ST_IDLE;		
			end 
			default:begin 
				mac_sfifo_rden		<= 1'b0;
				mac_sfifo_rdata_lock<={(UW+3){1'b0}};
				tx_st				<= ST_IDLE;
			end 	
        endcase
    end
end	

assign mac_dfifo_rden 	= ((tx_st == ST_TRANS && m_axis_tready) || tx_st == ST_DIS) ? 1'b1 : 1'b0;
assign m_axis_tvalid	= (tx_st == ST_TRANS) ? mac_dfifo_rden : 1'b0;	
assign m_axis_tdata	    = mac_dfifo_rdata[63:0];
assign m_axis_tkeep	    = mac_dfifo_rdata[71:64];
assign m_axis_tuser	    = (UW <= 1) ? mac_sfifo_rdata_lock[UW] : {mac_sfifo_rdata_lock[UW+2:3], mac_sfifo_rdata_lock[UW]};//UW bit -  crcerr
assign m_axis_tlast     = mac_dfifo_rdata[72];

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (74                           	),
    .READ_DATA_WIDTH            (74                           	),
    .FIFO_WRITE_DEPTH           (512                            ),
    .PROG_FULL_THRESH           (256                            )
)u_user_ch0_rx_dfifo_mod(
    .rst                        (sys_rst                        ),
    .clk                     	(sys_clk                        ),
    .din                        (mac_dfifo_wdata				),
    .wr_en                      (mac_dfifo_wren					),
    .rd_en                      (mac_dfifo_rden					),
    .dout                       (mac_dfifo_rdata				),
    .full                       (								),
    .almost_full                (								),
    .empty                      (mac_dfifo_empty				),
    .almost_empty               (								),
    .prog_full                  (mac_dfifo_pfull			    ),
    .rd_data_count              (								),
    .wr_data_count              (								),
    .wr_rst_busy                (								),
    .rd_rst_busy                (								)
);

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (UW+3                        	),
    .READ_DATA_WIDTH            (UW+3                        	),
    .FIFO_WRITE_DEPTH           (512                            ),
    .PROG_FULL_THRESH           (256                            )
)u_user_ch0_rx_sfifo_mod(
    .rst                        (sys_rst                        ),
    .clk                     	(sys_clk                        ),
    .din                        (mac_sfifo_wdata				),
    .wr_en                      (mac_sfifo_wren					),
    .rd_en                      (mac_sfifo_rden					),
    .dout                       (mac_sfifo_rdata				),
    .full                       (								),
    .almost_full                (								),
    .empty                      (mac_sfifo_empty				),
    .almost_empty               (								),
    .prog_full                  (mac_sfifo_pfull			    ),
    .rd_data_count              (								),
    .wr_data_count              (								),
    .wr_rst_busy                (								),
    .rd_rst_busy                (								)
);

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac_rx_dis_cnt <= 64'b0;
	else if(cnt_rst)
		mac_rx_dis_cnt <= 64'b0;
	else begin
		if(s_axis_tvalid && s_axis_tsof == 1'b1 && net_phy_link == 1'b1 && mac_dfifo_pfull == 1 && rx_st == ST_IDLE)
			mac_rx_dis_cnt <= mac_rx_dis_cnt + 64'd1;
		else
			mac_rx_dis_cnt <= mac_rx_dis_cnt;
	end
end


always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac_rx_crcerr_cnt <= 64'b0;
	else if(cnt_rst)
		mac_rx_crcerr_cnt <= 64'b0;
	else begin
		if(mac_dfifo_rden && mac_dfifo_rdata[72] && tx_st == ST_DIS && mac_sfifo_rdata_lock[0] == 1'b0)
			mac_rx_crcerr_cnt <= mac_rx_crcerr_cnt + 64'd1;
		else
			mac_rx_crcerr_cnt <= mac_rx_crcerr_cnt;
	end
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac_rx_macerr_cnt <= 64'b0;
	else if(cnt_rst)
		mac_rx_macerr_cnt <= 64'b0;
	else begin
		if(mac_dfifo_rden && mac_dfifo_rdata[72] && tx_st == ST_DIS && mac_sfifo_rdata_lock[1] == 1'b0)
			mac_rx_macerr_cnt <= mac_rx_macerr_cnt + 64'd1;
		else
			mac_rx_macerr_cnt <= mac_rx_macerr_cnt;
	end
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac_rx_maxlenerr_cnt <= 64'b0;
	else if(cnt_rst)
		mac_rx_maxlenerr_cnt <= 64'b0;
	else begin
		if(mac_dfifo_rden && mac_dfifo_rdata[72] && tx_st == ST_DIS && mac_sfifo_rdata_lock[2] == 1'b0)
			mac_rx_maxlenerr_cnt <= mac_rx_maxlenerr_cnt + 64'd1;
		else
			mac_rx_maxlenerr_cnt <= mac_rx_maxlenerr_cnt;
	end
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		mac_rx_cnt <= 64'b0;
	else if(cnt_rst)
		mac_rx_cnt <= 64'b0;
	else begin
		if(mac_dfifo_rden && mac_dfifo_rdata[72] && tx_st == ST_TRANS)
			mac_rx_cnt <= mac_rx_cnt + 64'd1;
		else
			mac_rx_cnt <= mac_rx_cnt;
	end
end



endmodule