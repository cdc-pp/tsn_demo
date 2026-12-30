import eth_pkg::*;
module cb_frame_analysis_mod#(
	parameter							DW		 	= 	64	,
	parameter							UW_IN	 	= 	8	,
	parameter							UW_OUT	 	= 	8	,
	parameter							ILA_ENA 	= 	0
)(
	input								sys_clk				,
	input								sys_rst				,
	input								cnt_rst				,

	input								port				,
	output	logic	[63:0]				cb_fram_cnt			,
	output	logic	[63:0]				nocb_fram_cnt		,

	mac_user_intf.sink					s_axis_intf			,
	mac_user_intf.source				m_axis_intf
);

localparam	KW 	= DW/8;
localparam 	MAX	= (DW == 256) ? 2 :((DW == 128) ? 4 : 7);
// generate 	if(DW == 256)
				// localparam	MAX = 2;
			// else if(DW == 128) 	
				// localparam	MAX = 3; 
			// else 			
				// localparam 	MAX = 6;
// endgenerate

typedef enum bit[2:0] {ST_IDLE, ST_HEADER, ST_HEADER_TX, ST_DATA} STATE;
STATE										tx_sta			;
logic			[MAX-1:0][KW+DW+UW_IN:0]	header_data		;
eth_info									frm_info		;
logic			[3:0]						tx_cnt			;
logic			[3:0]						wait_cnt		;

always @(*) begin 
	if(tx_sta == ST_IDLE) 
		s_axis_intf.tready	= 1'b1;
	else if(tx_sta == ST_DATA)
		s_axis_intf.tready	= m_axis_intf.tready;
	else 
		s_axis_intf.tready	= 1'b0;
end 

always @(*) begin 
	if(tx_sta == ST_HEADER_TX) begin
		// m_axis_intf.tvalid	<= m_axis_intf.tready;
		m_axis_intf.tvalid	<= 1'b1;
		m_axis_intf.tdata	<= header_data[tx_cnt][0+:DW];
		m_axis_intf.tkeep	<= header_data[tx_cnt][DW+:KW];
		m_axis_intf.tuser	<= frm_info;
		m_axis_intf.tlast	<= header_data[tx_cnt][DW+KW];	
	end
	else if(tx_sta == ST_DATA) begin
		m_axis_intf.tvalid	<= s_axis_intf.tvalid & m_axis_intf.tready;	
		m_axis_intf.tdata	<= s_axis_intf.tdata;
		m_axis_intf.tkeep	<= s_axis_intf.tkeep;
		m_axis_intf.tuser	<= frm_info;
		m_axis_intf.tlast	<= s_axis_intf.tlast;
	end
	else begin 
		m_axis_intf.tvalid	<= 1'b0;
		m_axis_intf.tdata	<= {DW{1'b0}};
		m_axis_intf.tkeep	<= {KW{1'b0}};
		m_axis_intf.tuser	<= {UW_OUT{1'b0}};
		m_axis_intf.tlast	<= 1'b0;
	end 
end 

always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst) begin 
		tx_sta			<= ST_IDLE;	
		frm_info		<= {ETH_INFO_BW{1'b0}};
		wait_cnt        <= 4'd0;
		tx_cnt        <= 4'd0;
		for(integer ii = 0;ii < MAX;ii = ii + 1) begin 
			header_data[ii]	<= {(KW+DW+UW_IN+1){1'b0}};
		end
	end 
	else begin 
		case(tx_sta)
			ST_IDLE:begin 
				frm_info	<= {ETH_INFO_BW{1'b0}};
				tx_cnt		<= 4'b0;
				if(s_axis_intf.tvalid) begin
					wait_cnt				<= wait_cnt + 1'b1;
					header_data[wait_cnt]	<= {s_axis_intf.tuser,s_axis_intf.tlast,s_axis_intf.tkeep,s_axis_intf.tdata};
					if(s_axis_intf.tlast || wait_cnt == (MAX - 1))  
						tx_sta		<= ST_HEADER;
					else
						tx_sta		<= ST_IDLE;
				end 
				else 
					tx_sta			<= ST_IDLE;
			end 
			ST_HEADER:begin
				tx_sta				<= ST_HEADER_TX;
				if(DW == 256) begin 
					frm_info.dst_mac	<= header_data[0][255:208];
					frm_info.src_mac	<= header_data[0][207:160];
					if(header_data[0][159:144] == 16'h8100 && header_data[0][127:112] == 16'hF1C1)begin					
						frm_info.pri		<= header_data[0][143:141];
						frm_info.vlan_id	<= header_data[0][139:128];
						frm_info.cb_cnt		<= header_data[0][95:80];
						frm_info.dscp		<= header_data[0][55:50];
						frm_info.offset		<= header_data[0][15:0];
						frm_info.ip_pro		<= header_data[1][247:240];
						frm_info.src_ip		<= header_data[1][223:192];
						frm_info.dst_ip		<= header_data[1][191:160];
						frm_info.src_port	<= header_data[1][159:144];
						frm_info.dst_port	<= header_data[1][143:128];
						frm_info.cb_en		<= 1'b1;
						frm_info.vlan_en	<= 1'b1;
						frm_info.port		<= port;
					end
					else if(header_data[0][159:144] == 16'h8100)begin 
						frm_info.pri		<= header_data[0][143:141];
						frm_info.vlan_id	<= header_data[0][139:128];
						frm_info.cb_cnt		<= 16'd0;
						frm_info.dscp		<= header_data[0][103:98];
						frm_info.offset		<= header_data[0][63:48];
						frm_info.ip_pro		<= header_data[0][39:32];
						frm_info.src_ip		<= {header_data[0][15:0],header_data[1][255:240]};
						frm_info.dst_ip		<= header_data[1][239:208];
						frm_info.src_port	<= header_data[1][207:192];
						frm_info.dst_port	<= header_data[1][191:176];
						frm_info.cb_en		<= 1'b0;
						frm_info.vlan_en	<= 1'b1;
						frm_info.port		<= port;
					end
					else begin
						frm_info.vlan_id	<= 12'd0;
						frm_info.cb_cnt		<= 16'd0;
						frm_info.pri		<= header_data[0][135:133];
						frm_info.dscp		<= header_data[0][135:130];
						frm_info.offset		<= header_data[0][95:80];
						frm_info.ip_pro		<= header_data[0][71:64];		
						frm_info.src_ip		<= header_data[0][47:16];				
						frm_info.dst_ip		<= {header_data[0][15:0],header_data[1][255:240]};
						frm_info.src_port	<= header_data[1][239:224];
						frm_info.dst_port	<= header_data[1][223:208];
						frm_info.cb_en		<= 1'b0;
						frm_info.vlan_en	<= 1'b0;
						frm_info.port		<= port;
					end	
				end 
				else if(DW == 128) begin 
					frm_info.dst_mac	<= header_data[0][127:80];
					frm_info.src_mac	<= header_data[0][79:32];
					if(header_data[0][31:16] == 16'h8100 && header_data[1][127:112] == 16'hF1C1)begin					
						frm_info.pri		<= header_data[0][15:13];
						frm_info.vlan_id	<= header_data[0][11:0];
						frm_info.cb_cnt		<= header_data[1][95:80];
						frm_info.dscp		<= header_data[1][55:50];
						frm_info.offset		<= header_data[1][15:0];
						frm_info.ip_pro		<= header_data[2][119:112];
						frm_info.src_ip		<= header_data[2][95:64];
						frm_info.dst_ip		<= header_data[2][63:32];
						frm_info.src_port	<= header_data[2][31:16];
						frm_info.dst_port	<= header_data[2][15:0];
						frm_info.cb_en		<= 1'b1;
						frm_info.vlan_en	<= 1'b1;
						frm_info.port		<= port;
					end
					else if(header_data[0][31:16] == 16'h8100)begin 
						frm_info.pri		<= header_data[0][15:13];
						frm_info.vlan_id	<= header_data[0][11:0];
						frm_info.cb_cnt		<= 16'd0;
						frm_info.dscp		<= header_data[1][103:98];
						frm_info.offset		<= header_data[1][63:48];
						frm_info.ip_pro		<= header_data[1][39:32];
						frm_info.src_ip		<= {header_data[1][15:0],header_data[2][127:112]};
						frm_info.dst_ip		<= header_data[2][111:80];
						frm_info.src_port	<= header_data[2][79:64];
						frm_info.dst_port	<= header_data[2][63:48];
						frm_info.cb_en		<= 1'b0;
						frm_info.vlan_en	<= 1'b1;
						frm_info.port		<= port;
					end
					else begin
						frm_info.vlan_id	<= 12'd0;
						frm_info.cb_cnt		<= 16'd0;
						frm_info.pri		<= header_data[0][7:5];
						frm_info.dscp		<= header_data[0][7:2];
						frm_info.offset		<= header_data[1][95:80];
						frm_info.ip_pro		<= header_data[1][71:64];
						frm_info.src_ip		<= header_data[1][47:16];
						frm_info.dst_ip		<= {header_data[1][15:0],header_data[2][127:112]};
						frm_info.src_port	<= header_data[2][111:96];
						frm_info.dst_port	<= header_data[2][95:80];
						frm_info.cb_en		<= 1'b0;
						frm_info.vlan_en	<= 1'b0;
						frm_info.port		<= port;
					end
				end 
				else begin 
					frm_info.dst_mac	<= header_data[0][63:16];
					frm_info.src_mac	<= {header_data[0][15:0],header_data[1][63:32]};
					if(header_data[1][31:16] == 16'h8100 && header_data[2][63:48] == 16'hF1C1)begin					
						frm_info.pri		<= header_data[1][15:13];
						frm_info.vlan_id	<= header_data[1][11:0];
						frm_info.cb_cnt		<= header_data[2][32:16];
						frm_info.dscp		<= header_data[3][55:50];
						frm_info.offset		<= header_data[3][15:0];
						frm_info.ip_pro		<= header_data[4][55:48];
						frm_info.src_ip		<= header_data[4][47:16];
						frm_info.dst_ip		<= {header_data[4][15:0],header_data[5][63:48]};
						frm_info.src_port	<= header_data[5][47:32];
						frm_info.dst_port	<= header_data[5][31:16];
						frm_info.cb_en		<= 1'b1;
						frm_info.vlan_en	<= 1'b1;
						frm_info.port		<= port;
					end
					else if(header_data[1][31:16] == 16'h8100)begin 
						frm_info.pri		<= header_data[1][15:13];
						frm_info.vlan_id	<= header_data[1][11:0];
						frm_info.cb_cnt		<= 16'd0;
						frm_info.dscp		<= header_data[2][39:34];
						frm_info.offset		<= header_data[3][63:48];
						frm_info.ip_pro		<= header_data[3][39:32];
						frm_info.src_ip		<= {header_data[3][15:0],header_data[4][63:48]};
						frm_info.dst_ip		<= header_data[4][47:16];
						frm_info.src_port	<= header_data[4][15:0];
						frm_info.dst_port	<= header_data[5][63:48];
						frm_info.cb_en		<= 1'b0;
						frm_info.vlan_en	<= 1'b1;
						frm_info.port		<= port;
					end
					else begin
						frm_info.vlan_id	<= 12'd0;
						frm_info.cb_cnt		<= 16'd0;
						frm_info.pri		<= header_data[1][7:5];
						frm_info.dscp		<= header_data[1][7:2];
						frm_info.offset		<= header_data[2][31:16];
						frm_info.ip_pro		<= header_data[2][7:0];			
						frm_info.src_ip		<= header_data[3][47:16];				
						frm_info.dst_ip		<= {header_data[3][15:0],header_data[4][63:48]};
						frm_info.src_port	<= header_data[4][47:32];
						frm_info.dst_port	<= header_data[2][31:16];
						frm_info.cb_en		<= 1'b0;
						frm_info.vlan_en	<= 1'b0;
						frm_info.port		<= port;
					end
				end
			end
			ST_HEADER_TX:begin
				if(m_axis_intf.tready && m_axis_intf.tvalid) begin 
					tx_cnt		<= tx_cnt + 1'b1;
					
					if(m_axis_intf.tlast || (tx_cnt >= wait_cnt - 1)) begin 
						for(integer ii = 0;ii < MAX;ii = ii + 1) begin 
							header_data[ii]	<= {(KW+DW+UW_IN+1){1'b0}};
						end
						wait_cnt<= 4'b0;
					end 		
					if(m_axis_intf.tlast)
						tx_sta	<= ST_IDLE;
					else if(tx_cnt >= wait_cnt - 1)
						tx_sta	<= ST_DATA;
					else 
						tx_sta	<= ST_HEADER_TX;
				end
			end
			ST_DATA:begin 
				if(m_axis_intf.tready & m_axis_intf.tvalid & m_axis_intf.tlast)
					tx_sta	<= ST_IDLE;
				else 
					tx_sta	<= ST_DATA;
			end 
		endcase
	end 
end 

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		cb_fram_cnt <= 64'b0;
	else if(cnt_rst)
		cb_fram_cnt <= 64'b0;
	else begin
		if(m_axis_intf.tready & m_axis_intf.tvalid & m_axis_intf.tlast & frm_info.cb_en)
			cb_fram_cnt <= cb_fram_cnt + 64'd1;
		else
			cb_fram_cnt <= cb_fram_cnt;
	end
end

always @( posedge sys_clk or posedge sys_rst )begin
	if(sys_rst)
		nocb_fram_cnt <= 64'b0;
	else if(cnt_rst)
		nocb_fram_cnt <= 64'b0;
	else begin
		if(m_axis_intf.tready & m_axis_intf.tvalid & m_axis_intf.tlast & (~frm_info.cb_en))
			nocb_fram_cnt <= nocb_fram_cnt + 64'd1;
		else
			nocb_fram_cnt <= nocb_fram_cnt;
	end
end

endmodule