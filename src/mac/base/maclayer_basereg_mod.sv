`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/25 11:31:36
// Design Name: 
// Module Name: maclayer_basereg_mod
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

import eth_pkg::*;
module maclayer_basereg_mod#(
	parameter						ILA_ENA 	= 0	
)(	
	input							sys_clk					,
	input							sys_rst					,
	input							eth_mod					,
	input			[1:0]			net_phy_link			,
	output  logic	[1:0]			eth_dis					,
	output	logic	[4:0]			sel_pulse				,
	output	logic					cnt_rst					,

	input  			          		lb_mac_wren				,
	input  			[15:0]    		lb_mac_waddr			,
	input  			[31:0]    		lb_mac_wdata			,
	input  			          		lb_mac_rden				,
	input  			[15:0]    		lb_mac_raddr			,
	output  logic	[31:0]    		lb_mac_rdata			,
	output  logic   				lb_mac_rvld				,

	output	logic	[1:0]			cfg_rxen				,
	output	logic	[1:0]			cfg_txen				,
	output	logic	[47:0]			local_mac_porta			,
	output	logic	[47:0]			local_mac_portb			,
	output	logic	[47:0]			local_mac_porta_mask	,
	output	logic	[47:0]			local_mac_portb_mask	,
	output	logic	[47:0]			mult_mac				,
	output	logic	[47:0]			mult_mac_mask			,	
	output	logic	[15:0]			cfg_max_lenth			,	
	output	logic					dscp_pri_flag			,	
	
	input			[11:0]			net_vlan_id_chnl		,
	output  logic	[11:0]			net_vlan_id				,
	output	logic					indiv_recovery_en		,
	output	logic					vector_recovery_en		,	
	output  logic	[31:0]			cfg_timeout_ms_1g		,
	output  logic	[31:0]			cfg_timeout_ms_10g		,
	output  logic	[15:0]			cfg_recov_seqnum		,
	output  logic	 				cfg_seqnumout_disen		,

	output	logic	[HASH_CNT-1:0]	stream_ram_wren			,
	output	logic	[HASH_DW-1:0]	stream_ram_waddr		,
	output	logic	[31:0]			stream_ram_wdata		,
	input			[HASH_CNT-1:0][31:0]stream_ram_rdata_cfg,

	output	logic					latent_error_en			,
	output	logic	[31:0]			latent_error_period		,
	output	logic	[31:0]			latent_error_reset_period,
	output	logic	[15:0]			latent_error_thresh 	,
	input			[63:0]			latend_error_difference	,

	input			[7:0][63:0]		vlan_pritx_count		,
	input			[7:0][63:0]		vlande_pritx_count		,
	input			[63:0]			redund_tx_count			,
	input			[63:0]			redund_rx_count			,
	input			[63:0]			mac0_tx_cnt				,
	input			[63:0]			mac0_rx_cnt				,
	input			[63:0]			mac0_rx_dis_cnt			,
	input			[63:0]			mac0_rx_crcerr_cnt		,
	input			[63:0]			mac0_rx_macerr_cnt		,
	input			[63:0]			mac0_rx_maxlenerr_cnt	,
	input			[63:0]			mac1_tx_cnt				,
	input			[63:0]			mac1_rx_cnt				,
	input			[63:0]			mac1_rx_dis_cnt			,
	input			[63:0]			mac1_rx_crcerr_cnt		,
	input			[63:0]			mac1_rx_macerr_cnt		,
	input			[63:0]			mac1_rx_maxlenerr_cnt	,

	input 			[63:0]			mac0_cb_fram_cnt		,
	input 			[63:0]			mac0_nocb_fram_cnt		,
	input 			[63:0]			mac1_cb_fram_cnt		,
	input 			[63:0]			mac1_nocb_fram_cnt		,

	input 			[63:0]			mac0_indiv_rx_count		,
	input 			[63:0]			mac0_indiv_dis_count	,
	input 			[63:0]			mac0_indiv_stream_dis_count	,
	input 			[63:0]			mac1_indiv_rx_count		,
	input 			[63:0]			mac1_indiv_dis_count	,
	input 			[63:0]			mac1_indiv_stream_dis_count	,
	
	input			[63:0]			vector_rx_cb_count		,
	input			[63:0]			vector_rx_cb_dis_count	,
	input			[63:0]			vector_rx_nocb_count	,
	input			[63:0]			vector_rx_nocb_dis_count
);

logic			[31:0]			mac_test_reg			;
logic							cfg_chnl_wren			;
logic							info_wrflag_cfg			;
logic			[15:0]			cfg_chnl_addr			;
logic			[11:0]			cfg_chnl_write_vlan_id	;
logic			[11:0]			cfg_chnl_read_vlan_id	;
logic			[31:0]			stream_hash				;
logic							stream_ram_wflag		;

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        mac_test_reg   			<= 32'h5555_5555;
		eth_dis					<= 2'b0;
        sel_pulse				<= 5'h0 ;
		cnt_rst					<= 1'b0;
        cfg_chnl_wren			<= 1'b0 ;
        info_wrflag_cfg			<= 1'b0 ;
        cfg_chnl_addr			<= 16'b0 ;
        cfg_chnl_write_vlan_id	<= 12'b0 ;
		indiv_recovery_en		<= 1'b1;
		vector_recovery_en	    <= 1'b1;
        cfg_timeout_ms_1g		<= 32'd10;
        cfg_timeout_ms_10g		<= 32'd10;
        cfg_recov_seqnum		<= 16'd7;
		local_mac_porta			<= 48'd0;
		local_mac_portb         <= 48'd0;
		mult_mac				<= 48'd0;
		mult_mac_mask           <= 48'd0;
		cfg_max_lenth           <= 16'd200;
		dscp_pri_flag           <= 1'b0;
		cfg_seqnumout_disen		<= 1'd0;
		cfg_rxen				<= 2'b11;
		cfg_txen				<= 2'b11;
		
		latent_error_en				<= 1'b0;
		latent_error_period			<= 32'd2_000;
		latent_error_reset_period	<=32'd30_000;
		latent_error_thresh 		<= 16'd100;

		local_mac_porta_mask 		<= 'd0;
		local_mac_portb_mask 		<= 'd0;
    end
    else begin
        cfg_chnl_wren 	<= 1'b0;
        if(lb_mac_wren)begin
            case(lb_mac_waddr[15:0])
                16'h0000 : begin mac_test_reg 			<= lb_mac_wdata; end
                16'h0008 : begin eth_dis 				<= lb_mac_wdata[1:0]; end
                16'h000C : begin sel_pulse		 		<= lb_mac_wdata[4:0]; end
                16'h0010 : begin local_mac_porta[31:0]  <= lb_mac_wdata[31:0]; end
                16'h0014 : begin local_mac_porta[47:32] <= lb_mac_wdata[15:0]; end
                16'h0018 : begin local_mac_portb[31:0]  <= lb_mac_wdata[31:0]; end
                16'h001C : begin local_mac_portb[47:32] <= lb_mac_wdata[15:0]; end	 
				16'h0020 : begin cfg_max_lenth			<= lb_mac_wdata[15:0]; end 
				16'h0024 : begin dscp_pri_flag			<= lb_mac_wdata[0]; end 
				16'h0028 : begin cfg_rxen				<= lb_mac_wdata[1:0]; end 
				16'h0030 : begin cnt_rst				<= lb_mac_wdata[0];end
                16'h0034 : begin mult_mac[31:0]  		<= lb_mac_wdata[31:0]; end
                16'h0038 : begin mult_mac[47:32] 		<= lb_mac_wdata[15:0]; end
                16'h003C : begin mult_mac_mask[31:0]  	<= lb_mac_wdata[31:0]; end
                16'h0040 : begin mult_mac_mask[47:32] 	<= lb_mac_wdata[15:0]; end	 
				16'h0044 : begin cfg_txen				<= lb_mac_wdata[1:0]; end 

				16'h0048 : begin net_vlan_id <= lb_mac_wdata[11:0];  end 

                16'h0050 : begin indiv_recovery_en	 	<= lb_mac_wdata[0]; end
                16'h0054 : begin vector_recovery_en	 	<= lb_mac_wdata[0]; end
                16'h0060 : begin cfg_timeout_ms_1g	 	<= lb_mac_wdata[31:0]; end
                16'h0064 : begin cfg_timeout_ms_10g	 	<= lb_mac_wdata[31:0]; end
                16'h0068 : begin cfg_recov_seqnum		<= lb_mac_wdata[15:0]; end
                16'h006C : begin cfg_seqnumout_disen	<= lb_mac_wdata[0]; end
                16'h0070 : begin latent_error_en			<= lb_mac_wdata[0]; end
                16'h0074 : begin latent_error_period		<= lb_mac_wdata[31:0]; end
                16'h0078 : begin latent_error_reset_period	<= lb_mac_wdata[31:0]; end
                16'h007C : begin latent_error_thresh		<= lb_mac_wdata[15:0]; end

				16'h0100 : begin local_mac_porta_mask[31:0] <= lb_mac_wdata[31:0]; end//�����˿�A MAC����
                16'h0104 : begin local_mac_porta_mask[47:32]<= lb_mac_wdata[15:0]; end

                16'h0108 : begin local_mac_portb_mask[31:0] <= lb_mac_wdata[31:0]; end//�����˿�B MAC����
                16'h010C : begin local_mac_portb_mask[47:32]<= lb_mac_wdata[15:0]; end
            endcase
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
		stream_ram_wflag		<= 1'b0;
		stream_ram_wren			<= {HASH_CNT{1'b0}};
		stream_ram_waddr		<= {HASH_DW{1'b0}};
		stream_ram_wdata		<= 32'd0;
		stream_hash				<= 32'd0;
    end
    else begin
		stream_ram_wren			<= {4{4'b0}};
        if(lb_mac_wren)begin
            case(lb_mac_waddr[15:0])
                16'h0100: begin stream_ram_wdata		<= lb_mac_wdata;stream_ram_wflag <= 1'b1;end
                16'h010C: begin 
								stream_ram_wren			<= stream_ram_wflag ? lb_mac_wdata[20+:HASH_CNT] : {HASH_CNT{1'b0}};
								stream_ram_waddr		<= lb_mac_wdata[HASH_DW-1:0];
								stream_hash				<= lb_mac_wdata;
								stream_ram_wflag		<= 1'b0;
						   end
				default	: begin 
								stream_ram_wren			<= 4'b0;
								stream_ram_waddr		<= stream_ram_waddr;
								stream_ram_wdata		<= stream_ram_wdata;
								stream_hash				<= stream_hash;
								stream_ram_wflag		<= 1'b0;
						  end 
            endcase
        end
		else begin 
			stream_ram_wren			<= {HASH_CNT{1'b0}};
			stream_ram_waddr		<= stream_ram_waddr;
			stream_ram_wdata		<= stream_ram_wdata;
			stream_hash				<= stream_hash;		
		end 
    end
end


always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)
		lb_mac_rvld	<= 1'B0;
	else 
		lb_mac_rvld	<= lb_mac_rden;
end 

always @(posedge sys_clk or posedge sys_rst)begin
	if(sys_rst)
		lb_mac_rdata <= 32'b0;
	else begin
		if(lb_mac_rden==1'b1)begin
			if(lb_mac_raddr[15:12] == 4'd0) begin 
				case(lb_mac_raddr[11:0])
					16'h000 : begin lb_mac_rdata <= ~mac_test_reg; end
					16'h004 : begin lb_mac_rdata <= {30'd0,net_phy_link}	; end
					16'h008 : begin lb_mac_rdata <= {30'd0,eth_dis}	; end
					16'h00C : begin lb_mac_rdata <= {27'd0,sel_pulse} ; end		
					16'h0010: begin lb_mac_rdata <= local_mac_porta[31:0]; end
					16'h0014: begin lb_mac_rdata <= {16'b0,local_mac_porta[47:32]}; end
					16'h0018: begin lb_mac_rdata <= local_mac_portb[31:0]; end
					16'h001C: begin lb_mac_rdata <= {16'b0,local_mac_portb[47:32]}; end
					16'h0020: begin lb_mac_rdata <= {16'b0,cfg_max_lenth} ; end	
					16'h0024: begin lb_mac_rdata <= {31'b0,dscp_pri_flag} ; end	
					16'h0028: begin lb_mac_rdata <= {30'b0,cfg_rxen} ; end	
					16'h002C: begin lb_mac_rdata <= {31'b0,eth_mod} ; end	
					16'h0030: begin lb_mac_rdata <= {31'b0,cnt_rst};end
					16'h0034: begin lb_mac_rdata <= mult_mac[31:0]; end
					16'h0038: begin lb_mac_rdata <= {16'b0,mult_mac[47:32]}; end
					16'h003C: begin lb_mac_rdata <= mult_mac_mask[31:0]; end
					16'h0040: begin lb_mac_rdata <= {16'b0,mult_mac_mask[47:32]}; end
					16'h0044: begin lb_mac_rdata <= {30'b0,cfg_txen} ; end	

					16'h0048: begin lb_mac_rdata <= {16'b0,net_vlan_id}; end  	

					16'h0050: begin lb_mac_rdata <= {31'b0,indiv_recovery_en};end
					16'h0054: begin lb_mac_rdata <= {31'b0,vector_recovery_en};end					
					16'h0060: begin lb_mac_rdata <= cfg_timeout_ms_1g; end 				
					16'h0064: begin lb_mac_rdata <= cfg_timeout_ms_10g; end 				
					16'h0068: begin lb_mac_rdata <= {16'b0,cfg_recov_seqnum}; end 	
					16'h006C: begin lb_mac_rdata <= {31'b0,cfg_seqnumout_disen}; end 	

					16'h0070: begin  lb_mac_rdata <= {31'b0,latent_error_en}	; end
					16'h0074: begin  lb_mac_rdata <= latent_error_period		; end
					16'h0078: begin  lb_mac_rdata <= latent_error_reset_period	; end
					16'h007C: begin  lb_mac_rdata <= {16'd0,latent_error_thresh}; end
					16'h0080: begin  lb_mac_rdata <= latend_error_difference[31:0]; end
					16'h0084: begin  lb_mac_rdata <= latend_error_difference[63:32]; end

					16'h0100: begin lb_mac_rdata <= local_mac_porta_mask[31:0];end
					16'h0104: begin lb_mac_rdata <= {16'd0,local_mac_porta_mask[47:32]}; end 
					16'h0108: begin lb_mac_rdata <= local_mac_portb_mask[31:0];end
					16'h010C: begin lb_mac_rdata <= {16'd0,local_mac_portb_mask[47:32]}; end 
					
					default	: begin lb_mac_rdata <= 32'hD2D2D2D2; end
				endcase
			end 
			else if(lb_mac_raddr[15:12] == 4'd2)begin 
				case(lb_mac_raddr[11:0])
					12'h000 : begin lb_mac_rdata <= vlan_pritx_count[0][31:0]	; end
					12'h004 : begin lb_mac_rdata <= vlan_pritx_count[0][63:32]	; end
					12'h008 : begin lb_mac_rdata <= vlan_pritx_count[1][31:0]	; end
					12'h00C : begin lb_mac_rdata <= vlan_pritx_count[1][63:32]	; end
					12'h010 : begin lb_mac_rdata <= vlan_pritx_count[2][31:0]	; end
					12'h014 : begin lb_mac_rdata <= vlan_pritx_count[2][63:32]	; end
					12'h018 : begin lb_mac_rdata <= vlan_pritx_count[3][31:0]	; end
					12'h01C : begin lb_mac_rdata <= vlan_pritx_count[3][63:32]	; end
					12'h020 : begin lb_mac_rdata <= vlan_pritx_count[4][31:0]	; end
					12'h024 : begin lb_mac_rdata <= vlan_pritx_count[4][63:32]	; end
					12'h028 : begin lb_mac_rdata <= vlan_pritx_count[5][31:0]	; end
					12'h02C : begin lb_mac_rdata <= vlan_pritx_count[5][63:32]	; end
					12'h030 : begin lb_mac_rdata <= vlan_pritx_count[6][31:0]	; end
					12'h034 : begin lb_mac_rdata <= vlan_pritx_count[6][63:32]	; end
					12'h038 : begin lb_mac_rdata <= vlan_pritx_count[7][31:0]	; end
					12'h03C : begin lb_mac_rdata <= vlan_pritx_count[7][63:32]	; end
					
					12'h050 : begin lb_mac_rdata <= vlande_pritx_count[0][31:0]	; end
					12'h054 : begin lb_mac_rdata <= vlande_pritx_count[0][63:32]; end
					12'h058 : begin lb_mac_rdata <= vlande_pritx_count[1][31:0]	; end
					12'h05C : begin lb_mac_rdata <= vlande_pritx_count[1][63:32]; end
					12'h060 : begin lb_mac_rdata <= vlande_pritx_count[2][31:0]	; end
					12'h064 : begin lb_mac_rdata <= vlande_pritx_count[2][63:32]; end
					12'h068 : begin lb_mac_rdata <= vlande_pritx_count[3][31:0]	; end
					12'h06C : begin lb_mac_rdata <= vlande_pritx_count[3][63:32]; end
					12'h070 : begin lb_mac_rdata <= vlande_pritx_count[4][31:0]	; end
					12'h074 : begin lb_mac_rdata <= vlande_pritx_count[4][63:32]; end
					12'h078 : begin lb_mac_rdata <= vlande_pritx_count[5][31:0]	; end
					12'h07C : begin lb_mac_rdata <= vlande_pritx_count[5][63:32]; end
					12'h080 : begin lb_mac_rdata <= vlande_pritx_count[6][31:0]	; end
					12'h084 : begin lb_mac_rdata <= vlande_pritx_count[6][63:32]; end
					12'h088 : begin lb_mac_rdata <= vlande_pritx_count[7][31:0]	; end
					12'h08C : begin lb_mac_rdata <= vlande_pritx_count[7][63:32]; end
					
					12'h0A0 : begin lb_mac_rdata <= redund_tx_count[31:0]		; end
					12'h0A4 : begin lb_mac_rdata <= redund_tx_count[63:32]		; end
					12'h0A8 : begin lb_mac_rdata <= redund_rx_count[31:0]		; end
					12'h0AC : begin lb_mac_rdata <= redund_rx_count[63:32]		; end
					
					12'h0B0 : begin lb_mac_rdata <= mac0_tx_cnt[31:0]			; end
					12'h0B4 : begin lb_mac_rdata <= mac0_tx_cnt[63:32]			; end
					12'h0B8 : begin lb_mac_rdata <= mac0_rx_cnt[31:0]			; end
					12'h0BC : begin lb_mac_rdata <= mac0_rx_cnt[63:32]			; end	
					12'h0C0 : begin lb_mac_rdata <= mac1_tx_cnt[31:0]			; end
					12'h0C4 : begin lb_mac_rdata <= mac1_tx_cnt[63:32]			; end			
					12'h0C8 : begin lb_mac_rdata <= mac1_rx_cnt[31:0]			; end
					12'h0CC : begin lb_mac_rdata <= mac1_rx_cnt[63:32]			; end
					12'h0D0 : begin lb_mac_rdata <= mac0_rx_crcerr_cnt[31:0]	; end	
					12'h0D4 : begin lb_mac_rdata <= mac0_rx_crcerr_cnt[63:32]	; end	
					12'h0D8 : begin lb_mac_rdata <= mac1_rx_crcerr_cnt[31:0]	; end	
					12'h0DC : begin lb_mac_rdata <= mac1_rx_crcerr_cnt[63:32]	; end					
					12'h0E0 : begin lb_mac_rdata <= mac0_rx_dis_cnt[31:0]		; end	
					12'h0E4 : begin lb_mac_rdata <= mac0_rx_dis_cnt[63:32]		; end	
					12'h0E8 : begin lb_mac_rdata <= mac1_rx_dis_cnt[31:0]		; end	
					12'h0EC : begin lb_mac_rdata <= mac1_rx_dis_cnt[63:32]		; end
					12'h0F0 : begin lb_mac_rdata <= mac0_rx_macerr_cnt[31:0]	; end	
					12'h0F4 : begin lb_mac_rdata <= mac0_rx_macerr_cnt[63:32]	; end	
					12'h0F8 : begin lb_mac_rdata <= mac1_rx_macerr_cnt[31:0]	; end	
					12'h0FC : begin lb_mac_rdata <= mac1_rx_macerr_cnt[63:32]	; end	

					12'h100 : begin lb_mac_rdata <= mac0_cb_fram_cnt[31:0]		; end 	
					12'h104 : begin lb_mac_rdata <= mac0_cb_fram_cnt[63:32]	    ; end 
					12'h108 : begin lb_mac_rdata <= mac0_nocb_fram_cnt[31:0]	; end 
					12'h10C : begin lb_mac_rdata <= mac0_nocb_fram_cnt[63:32]	; end 
					12'h110 : begin lb_mac_rdata <= mac1_cb_fram_cnt[31:0]	    ; end 
					12'h114 : begin lb_mac_rdata <= mac1_cb_fram_cnt[63:32]	    ; end 
					12'h118 : begin lb_mac_rdata <= mac1_nocb_fram_cnt[31:0]	; end 
					12'h11C : begin lb_mac_rdata <= mac1_nocb_fram_cnt[63:32]	; end 

					12'h120 : begin lb_mac_rdata <= mac0_indiv_rx_count[31:0]	; end 	
					12'h124 : begin lb_mac_rdata <= mac0_indiv_rx_count[63:32]	; end 
					12'h128 : begin lb_mac_rdata <= mac0_indiv_dis_count[31:0]	; end 
					12'h12C : begin lb_mac_rdata <= mac0_indiv_dis_count[63:32]	; end 
					12'h130 : begin lb_mac_rdata <= mac1_indiv_rx_count[31:0]	; end 
					12'h134 : begin lb_mac_rdata <= mac1_indiv_rx_count[63:32]	; end 
					12'h138 : begin lb_mac_rdata <= mac1_indiv_dis_count[31:0]	; end 
					12'h13C : begin lb_mac_rdata <= mac1_indiv_dis_count[63:32]	; end 

					12'h140 : begin lb_mac_rdata <= vector_rx_cb_count[31:0]	; end 	
					12'h144 : begin lb_mac_rdata <= vector_rx_cb_count[63:32]	; end 
					12'h148 : begin lb_mac_rdata <= vector_rx_cb_dis_count[31:0]	; end 
					12'h14C : begin lb_mac_rdata <= vector_rx_cb_dis_count[63:32]	; end 
					12'h150 : begin lb_mac_rdata <= vector_rx_nocb_count[31:0]		; end 
					12'h154 : begin lb_mac_rdata <= vector_rx_nocb_count[63:32]		; end 
					12'h158 : begin lb_mac_rdata <= vector_rx_nocb_dis_count[31:0]	; end 
					12'h15C : begin lb_mac_rdata <= vector_rx_nocb_dis_count[63:32]	; end 
					
					12'h160 : begin lb_mac_rdata <= mac0_indiv_stream_dis_count[31:0]	; end 
					12'h164 : begin lb_mac_rdata <= mac0_indiv_stream_dis_count[63:32]	; end 
					12'h168 : begin lb_mac_rdata <= mac1_indiv_stream_dis_count[31:0]	; end 
					12'h16C : begin lb_mac_rdata <= mac1_indiv_stream_dis_count[63:32]	; end 
										
					12'h170 : begin lb_mac_rdata <= mac0_rx_maxlenerr_cnt[31:0]		; end	
					12'h174 : begin lb_mac_rdata <= mac0_rx_maxlenerr_cnt[63:32]	; end	
					12'h178 : begin lb_mac_rdata <= mac1_rx_maxlenerr_cnt[31:0]		; end	
					12'h17C : begin lb_mac_rdata <= mac1_rx_maxlenerr_cnt[63:32]	; end	
					default	 : begin lb_mac_rdata <= 32'hD1D1D1D1; end
				endcase
			end 
			else
				lb_mac_rdata <= 32'hD5D5D5D5;	
		end
		else 
			lb_mac_rdata <= 32'b0;
	end
end
 
function[7:0] ret_ones_loc;
input[63:0]     d;
integer         ii;
begin
    for( ii=63; ii>=0; ii=ii-1 )begin
        if(d[ii])
            ret_ones_loc = (ii);
    end
end
endfunction

endmodule
