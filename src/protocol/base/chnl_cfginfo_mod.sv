`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/18 14:22:13
// Design Name:
// Module Name: chnl_cfginfo_mod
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

import pcie_declares::*;
import oc_crc_func::*;
import utils_func::*;

module chnl_cfginfo_mod#(
parameter                   ILA_ENA = 0
)(
input                       sys_clk,
input                       sys_rst,

input[9:0]                  tx_info_query_addr,
output[31:0]                udp_tx_srcip,
output[15:0]                udp_tx_srcport,
output[3:0]					udp_netf_port,

input                       udp_rxpkt_query_req,
input[31:0]                 udp_rxpkt_dstip,
input[15:0]                 udp_rxpkt_dstport,
output logic[11:0]			udp_rxpkt_rchnl_num,
output logic				udp_rxpkt_rchnl_hit,

input		                cfg_port_chnl_wren,
input		[15:0]          cfg_port_chnl_addr,
input		[2:0]			cfg_port_chnl_write_pri,
input		[31:0]			cfg_port_chnl_write_txspeed,
input		[3:0]           cfg_port_chnl_write_port,
output	logic[2:0]			cfg_port_chnl_read_pri,
output  logic[31:0]			cfg_port_chnl_read_txspeed,
output  logic[3:0]			cfg_port_chnl_read_port,

input                       cfg_chnl_wren,
input	[9:0]				cfg_chnl_waddr,
input	[23:0]				cfg_hash_waddr,
input	[31:0]				cfg_chnl_write_srcip,
input	[15:0]				cfg_chnl_write_srcport,

output	logic[9:0]			cfg_chnl_raddr,
output	logic[31:0]			cfg_chnl_read_srcip,
output	logic[15:0]			cfg_chnl_read_srcport,


output  logic               ecn_cfg_en,
output  logic   [9:0]       ecn_cfg_chnl,
output  logic   [31:0]      ecn_cfg_txspeed
);

typedef enum logic[3:0]{
    ST_IDLE,
    ST_NOP0,
    ST_JUDG,
    ST_WCFG,
    ST_COLL
}state_t;

state_t                     st;
logic[9:0]                  ram_addr_port0;
logic[26:0]                 sdpram_inxram_rdata[7:0];
logic[9:0]                  sdpram_inxram_raddr;
logic[9:0]                  sdpram_inxram_waddr;
logic[9:0]                  sdpram_inxram_waddr_w;
logic[26:0]                 sdpram_inxram_wdata;
logic[26:0]                 sdpram_inxram_rdata0[7:0];
logic[7:0]                  sdpram_inxram_wren_dly;
logic                       udp_rxpkt_query_vld_dly;
logic[7:0]                  sdpram_inxram_wren;
logic						cfg_chnl_read_valid ;

logic[31:0]					cfg_read_srcip;
logic[15:0]					cfg_read_srcport;

logic[15:0]					hash_crc16_cfg;
logic[15:0]                 hash_crc9_ret_q;
logic[15:0]                 hash_crc16_ret_qd;
logic[11:0]                 udp_rxpkt_rchnl_num_d;
logic[2:0]                  hash_reqram_sel_ptr;
logic[9:0]                  cfg_chnl_waddr_d;
logic[31:0]                 cfg_chnl_write_srcip_d;
logic[15:0]                 cfg_chnl_write_srcport_d;
logic[11:0]                 cfg_chnl_hash_rinx;
logic[2:0]                  hash_coll_wsel;
logic                       tdp_ccam_wren;
logic[3:0]					cfg_tx_port;

//-------------------------------------------------------------------------------------------------------------------------------------
// 数据帧配置信息

assign ram_addr_port0           = tdp_ccam_wren ? cfg_chnl_waddr : cfg_chnl_raddr ;
assign hash_crc16_cfg			= hash_crc16_d48({cfg_chnl_write_srcip,cfg_chnl_write_srcport},16'hFFFF) ;
assign hash_crc16_ret_qd		= hash_crc16_d48({udp_rxpkt_dstip,udp_rxpkt_dstport},16'hFFFF) ;
assign hash_crc9_ret_q          = hash_crc11_d48({udp_rxpkt_dstip,udp_rxpkt_dstport},11'h7FF);
assign sdpram_inxram_raddr      = hash_crc9_ret_q ;
assign udp_rxpkt_rchnl_num		= sdpram_inxram_rdata[hash_reqram_sel_ptr][25:16] ;
assign udp_rxpkt_rchnl_hit		= (sdpram_inxram_rdata[hash_reqram_sel_ptr][15:0] == hash_crc16_ret_qd) ;
assign hash_reqram_sel_ptr      = (hash_crc16_ret_qd == sdpram_inxram_rdata[0][0 +: 16])? 3'd0 :
                                    (hash_crc16_ret_qd == sdpram_inxram_rdata[1][0 +: 16])? 3'd1 :
                                    (hash_crc16_ret_qd == sdpram_inxram_rdata[2][0 +: 16])? 3'd2 :
                                    (hash_crc16_ret_qd == sdpram_inxram_rdata[3][0 +: 16])? 3'd3 :
                                    (hash_crc16_ret_qd == sdpram_inxram_rdata[4][0 +: 16])? 3'd4 :
                                    (hash_crc16_ret_qd == sdpram_inxram_rdata[5][0 +: 16])? 3'd5 :
                                    (hash_crc16_ret_qd == sdpram_inxram_rdata[6][0 +: 16])? 3'd6 : 3'd7;

assign cfg_chnl_read_srcip		=	cfg_chnl_read_valid ? cfg_read_srcip	: '0 ;
assign cfg_chnl_read_srcport	=	cfg_chnl_read_valid ? cfg_read_srcport	: '0 ;
always @(posedge sys_clk , posedge sys_rst) begin 
	if(sys_rst) begin 
		cfg_chnl_read_valid	<=	'0 ;
		cfg_chnl_raddr		<=	'0 ;
	end
	else begin 
		if(cfg_hash_waddr[16]) begin
			cfg_chnl_raddr		<=	sdpram_inxram_rdata0[0][25:16] ;
			cfg_chnl_read_valid	<=	sdpram_inxram_rdata0[0][26] ;
		end
		else if(cfg_hash_waddr[17]) begin
			cfg_chnl_raddr		<=	sdpram_inxram_rdata0[1][25:16] ;
			cfg_chnl_read_valid	<=	sdpram_inxram_rdata0[1][26] ;
		end
		else if(cfg_hash_waddr[18]) begin
			cfg_chnl_raddr		<=	sdpram_inxram_rdata0[2][25:16] ;
			cfg_chnl_read_valid	<=	sdpram_inxram_rdata0[2][26] ;
		end
		else if(cfg_hash_waddr[19]) begin
			cfg_chnl_raddr		<=	sdpram_inxram_rdata0[3][25:16] ;
			cfg_chnl_read_valid	<=	sdpram_inxram_rdata0[3][26] ;
		end
		else if(cfg_hash_waddr[20]) begin
			cfg_chnl_raddr		<=	sdpram_inxram_rdata0[4][25:16] ;
			cfg_chnl_read_valid	<=	sdpram_inxram_rdata0[4][26] ;
		end
		else if(cfg_hash_waddr[21]) begin
			cfg_chnl_raddr		<=	sdpram_inxram_rdata0[5][25:16] ;
			cfg_chnl_read_valid	<=	sdpram_inxram_rdata0[5][26] ;
		end
		else if(cfg_hash_waddr[22]) begin
			cfg_chnl_raddr		<=	sdpram_inxram_rdata0[6][25:16] ;
			cfg_chnl_read_valid	<=	sdpram_inxram_rdata0[6][26] ;
		end
		else if(cfg_hash_waddr[23]) begin
			cfg_chnl_raddr		<=	sdpram_inxram_rdata0[7][25:16] ;
			cfg_chnl_read_valid	<=	sdpram_inxram_rdata0[7][26] ;
		end
	end
end


always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        sdpram_inxram_wren_dly <= 8'b00;
    end
    else begin
        sdpram_inxram_wren_dly <= {sdpram_inxram_wren_dly[6:0],cfg_chnl_wren};
    end
end

//hash 配置
always @(posedge sys_clk , posedge sys_rst) begin
	if(sys_rst) begin 
		sdpram_inxram_wren	<=	8'h0 ;
		sdpram_inxram_waddr	<=	10'h0 ;
		sdpram_inxram_wdata	<=	26'h0 ;
		tdp_ccam_wren		<=	1'b0 ;
	end
	else if(cfg_chnl_wren) begin 
		tdp_ccam_wren		<= 1'b1 ;
		sdpram_inxram_wren	<= cfg_hash_waddr[23:16] ;
		sdpram_inxram_waddr	<= cfg_hash_waddr[9:0] ;
		if((cfg_chnl_write_srcip==0)&(cfg_chnl_write_srcport==0))
			sdpram_inxram_wdata <= '0 ;
		else
			sdpram_inxram_wdata	<= {1'b1,cfg_chnl_waddr,hash_crc16_cfg} ; //16 + 10 + 1 = 26
	end
	else begin 
		tdp_ccam_wren		<= 1'b0 ;
		sdpram_inxram_waddr	<= cfg_hash_waddr[9:0] ;
		sdpram_inxram_wren	<= '0 ;
	end
end


tdpram_ctrl_mod #(
    .WWIDTH                 (48                         ),
    .RWIDTH                 (48                         ),
    .DEPTH                  (1024                       )
)u_tdp_ccam_mod(
    .clka                   (sys_clk                    ),


    .rsta                   (sys_rst                    ),
    .wea                    (tdp_ccam_wren              ),
    .addra                  (ram_addr_port0             ),
    .dina                   ({cfg_chnl_write_srcip,
                                cfg_chnl_write_srcport}	),
    .douta                  ({cfg_read_srcip,
                                cfg_read_srcport}  		),

    .clkb                   (sys_clk                    ),
    .rstb                   (sys_rst                    ),
    .web                    (1'b0                       ),
    .addrb                  (tx_info_query_addr         ),
    .dinb                   (64'b0                      ),
    .doutb                  ({  udp_tx_srcip,
                                udp_tx_srcport}         )
);


generate
genvar      ii;
for(ii=0; ii<8; ii=ii+1)begin
tdpram_ctrl_mod #(
    .WWIDTH                 (27                         ),
    .RWIDTH                 (27                         ),
    .DEPTH                  (1024                       )
)u_sdpram_inxram_mod(
    .rsta					(sys_rst                    ),
    .clka                   (sys_clk                    ),
    .wea                    (sdpram_inxram_wren[ii]     ),
    .addra                  (sdpram_inxram_waddr        ),
    .dina                   (sdpram_inxram_wdata        ),
	.douta					(sdpram_inxram_rdata0[ii]	),

    .rstb					(sys_rst                    ),
    .clkb                   (sys_clk                    ),
    .web                    (1'b0                       ),
    .addrb                  (sdpram_inxram_raddr        ),
    .dinb                   (58'b0                      ),
    .doutb                  (sdpram_inxram_rdata[ii]    ) 
);
end
endgenerate

//---------------------------------------------------------------------------------------------------------
// 发送速率配置

logic[9:0]                  cfgspeed_buf_raddr;
logic[9:0]                  cfgspeed_buf_raddr_d;
logic                       cfgspeed_buf_rden;

logic   [2:0]				cfgspeed_buf_pri;
logic   [31:0]              cfgspeed_buf_txspeed;

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        cfgspeed_buf_raddr	<= 10'd0;
        cfgspeed_buf_raddr_d<= 10'd0;
        cfgspeed_buf_rden	<= 1'b0;
    end
    else begin
        cfgspeed_buf_raddr	<= cfgspeed_buf_raddr + 1'b1;
        cfgspeed_buf_raddr_d<= cfgspeed_buf_raddr;
        cfgspeed_buf_rden	<= 1'b1;
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        ecn_cfg_en 		<= 1'b0;
        ecn_cfg_chnl    <= 10'd0;
        ecn_cfg_txspeed <= 32'd0;
    end
    else begin
        ecn_cfg_en 		<= cfgspeed_buf_rden;
        ecn_cfg_chnl 	<= cfgspeed_buf_raddr_d;
        ecn_cfg_txspeed <= cfgspeed_buf_txspeed;
    end
end

tdpram_ctrl_mod #(
    .WWIDTH                 (35                         ),
    .RWIDTH                 (35                         ),
    .DEPTH                  (1024                       )
)u_cfgspeed_buf_mod(
    .clka                   (sys_clk                    ),
    .rsta                   (sys_rst                    ),
    .wea                    (cfg_port_chnl_wren         ),
    .addra                  (cfg_port_chnl_addr[9:0]	),
    .dina                   ({  cfg_port_chnl_write_pri,
								cfg_port_chnl_write_txspeed }),
    .douta                  ({  cfg_port_chnl_read_pri,
								cfg_port_chnl_read_txspeed}),

    .clkb                   (sys_clk                    ),
    .rstb                   (sys_rst                    ),
    .web                    (1'b0                       ),
    .addrb                  (cfgspeed_buf_raddr         ),
    .dinb                   (64'b0                      ),
    .doutb                  ({  cfgspeed_buf_pri,
								cfgspeed_buf_txspeed } 	)
);
//---------------------------------------------------------------------------------------------------------

assign udp_netf_port = cfg_tx_port[1:0] == 2'b0 ? {cfg_tx_port[3:2],2'b01} : cfg_tx_port;

// 发送端口配置
tdpram_ctrl_mod #(
    .WWIDTH                 (4                         	),
    .RWIDTH                 (4                         	),
    .DEPTH                  (1024                       )
)u_tdp_port_mod(
    .clka                   (sys_clk                    ),
    .rsta                   (sys_rst                    ),
    .wea                    (cfg_port_chnl_wren         ),
    .addra                  (cfg_port_chnl_addr[9:0]	),
    .dina                   (cfg_port_chnl_write_port	),
    .douta                  (cfg_port_chnl_read_port	),

    .clkb                   (sys_clk                    ),
    .rstb                   (sys_rst                    ),
    .web                    (1'b0                       ),
    .addrb                  (tx_info_query_addr         ),
    .dinb                   (3'b0                      	),
    .doutb                  (cfg_tx_port				)
);

endmodule
