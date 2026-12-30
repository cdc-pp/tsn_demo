`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/17 20:29:28
// Design Name:
// Module Name: protocol_layer_wrapper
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
import utils_func::*;
module protocol_layer_wrapper#(
parameter                       ILA_ENA = 0
)(
input                           sys_clk             ,
input                           sys_rst             ,

input                           lb_pro_wren         ,//寄存器
input       [15:0]              lb_pro_waddr        ,
input       [31:0]              lb_pro_wdata        ,
input                           lb_pro_rden         ,
input       [15:0]              lb_pro_raddr        ,
output      [31:0]              lb_pro_rdata        ,
output                          lb_pro_rvld         ,

output      [1023:0]            sch_queue_tready    ,
input       [1023:0]            sch_txcnt_vld       ,
output      [1:0][1023:0]       sch_queue_txen      ,
output      [1023:0]            sch_queue_unspeed   ,

input       [7:0]               sch_pri_tready_c0   ,//7—0:8路优先级反压
input       [7:0]               sch_pri_tready_c1   ,//7—0:8路优先级反压

udp_txintf.sink                 udp_user_txinf      ,//pcie->protocol,udp数据流接口

udp_rxintf.source               udp_user_rxinf      ,//protocol->pcie,udp数据流接口
udp_rxintf.source               udp_user_seginf      ,//protocol->pcie,udp数据流接口

mac_user_intf.source            pro_user_tx_intf    ,//protocol->mac的数据流接口
mac_user_intf.sink              pro_user_rx_intf     //mac->protocol的数据流接口
);
//通道寄存器RAM读写接口，每个通道的源IP，源port，通道发送速率，通道接收最大数据量(16字节)，arp配置表
logic                           cfg_port_chnl_wren          ;
logic           [15:0]          cfg_port_chnl_addr          ;
logic           [2:0]           cfg_port_chnl_write_pri     ;
logic           [31:0]          cfg_port_chnl_write_txspeed ;
logic           [3:0]           cfg_port_chnl_write_port    ;
logic           [2:0]           cfg_port_chnl_read_pri      ;
logic           [31:0]          cfg_port_chnl_read_txspeed  ;
logic           [3:0]           cfg_port_chnl_read_port     ;

logic                           cfg_chnl_wren               ;
logic           [15:0]          cfg_chnl_waddr              ;
logic           [23:0]          cfg_hash_waddr              ;
logic           [31:0]          cfg_chnl_write_srcip        ;
logic           [15:0]          cfg_chnl_write_srcport      ;


logic           [15:0]          cfg_chnl_raddr              ;
logic           [31:0]          cfg_chnl_read_srcip         ;
logic           [15:0]          cfg_chnl_read_srcport       ;

logic                           arp_chnl_wren               ;
logic           [15:0]          arp_chnl_addr               ;
logic           [31:0]          arp_chnl_write_ip           ;
logic           [47:0]          arp_chnl_write_mac          ;
logic           [31:0]          arp_chnl_read_ip            ;
logic           [47:0]          arp_chnl_read_mac           ;

//基础寄存器
logic                           uoe_count_clr               ;
logic[63:0]                     uoe_chnltx_count            ;
logic[63:0]                     uoe_chnlrx_count            ;
logic[63:0]                     uoe_unpack_count            ;
logic[63:0]                     uoe_dis_count	            ;

logic           [63:0]          rtc_time                    ;   //logic time
logic           [63:0]          rtc_framtx_count            ;   //rtc_framtx_count
logic           [63:0]          rtc_framrx_count            ;   //rtc_framrx_count
logic                           rtc_cfg_en                  ;   //1:enable
logic           [1:0]           rtc_cfg_master              ;   //0:client 1:server 2:backup server
logic                           rtc_cfg_time_en             ;   //1:rtc_cfg_time valid
logic           [63:0]          rtc_cfg_time                ;   //master rtc_cfg_time
logic           [31:0]          rtc_cfg_txgap               ;   //ms
logic           [31:0]          rtc_cfg_rxtimeout           ;   //ms
//限速配置
logic                           ecn_cfg_en                  ;
logic           [9:0]           ecn_cfg_chnl                ;
logic           [31:0]          ecn_cfg_txspeed             ;
logic           [31:0]          ecn_cfg_txspeed_new         ;
//udp发送组包帧内容请求
logic           [47:0]          local_mac_porta             ;
logic           [47:0]          local_mac_portb             ;
logic           [31:0]          local_ip_porta              ;
logic           [31:0]          local_ip_portb              ;
logic           [11:0]          udp_txpkt_txchnl            ;
logic           [31:0]          udp_txpkt_srcip             ;
logic           [15:0]          udp_txpkt_srcport           ;
logic           [3:0]           udp_netf_port              	;
logic           [31:0]          udp_rxpkt_dstip             ;
logic           [15:0]          udp_rxpkt_dstport           ;
logic                           udp_rxpkt_rchnl_hit         ;
logic                           udp_rxpkt_query_req         ;
logic           [11:0]          udp_rxpkt_rchnl_num         ;
//RTC 发送请求与响应
logic                           rtc_frame_req               ;
logic                           rtc_frame_ack               ;

udp_txintf                      cnp_frinf()                 ;
mac_user_intf#(.UW(32))         pro_tx_intf()               ;
mac_user_intf                   pro_user_rx_intf_1()        ;

assign cnp_frinf.udp_tsof       = 1'b0;
assign cnp_frinf.udp_teof       = 1'b0;
assign cnp_frinf.udp_tsop       = 1'b0;
assign cnp_frinf.udp_teop       = 1'b0;
assign cnp_frinf.udp_tvalid     = 1'b0;
assign cnp_frinf.udp_tdata      = 128'b0;
assign cnp_frinf.udp_tkeep      = 16'b0;

assign cnp_frinf.udp_tchnl      = 16'b0;
assign cnp_frinf.udp_length     = 20'b0;
assign cnp_frinf.udp_dport      = 32'b0;
assign cnp_frinf.udp_dip        = 6'b0;
assign cnp_frinf.udp_dscp       = 16'b0;
assign cnp_frinf.udp_dmac       = 16'b0;
assign cnp_frinf.udp_strmid     = 16'b0;


//protocol层寄存器模块
protocol_basereg_mod #(
    .ILA_ENA                            (ILA_ENA                            )
)u_protocol_basereg_mod(
    .sys_clk                            (sys_clk                            ),
    .sys_rst                            (sys_rst                            ),

    .lb_pro_wren                        (lb_pro_wren                        ),
    .lb_pro_waddr                       (lb_pro_waddr                       ),
    .lb_pro_wdata                       (lb_pro_wdata                       ),
    .lb_pro_rden                        (lb_pro_rden                        ),
    .lb_pro_raddr                       (lb_pro_raddr                       ),
    .lb_pro_rvld                        (lb_pro_rvld                        ),
    .lb_pro_rdata                       (lb_pro_rdata                       ),

    .local_mac_porta                    (local_mac_porta                    ),
    .local_mac_portb                    (local_mac_portb                    ),
    .local_ip_porta                     (local_ip_porta                     ),
    .local_ip_portb                     (local_ip_portb                     ),

    .uoe_count_clr                      (uoe_count_clr                      ),
    .uoe_chnltx_count                   (uoe_chnltx_count                   ),
    .uoe_chnlrx_count                   (uoe_chnlrx_count                   ),
    .uoe_unpack_count                   (uoe_unpack_count                   ),
    .uoe_dis_count                   	(uoe_dis_count                   	),

    .cfg_port_chnl_wren                 (cfg_port_chnl_wren                 ),
    .cfg_port_chnl_addr                 (cfg_port_chnl_addr                 ),
    .cfg_port_chnl_write_pri            (cfg_port_chnl_write_pri            ),
    .cfg_port_chnl_write_txspeed        (cfg_port_chnl_write_txspeed        ),
    .cfg_port_chnl_write_port           (cfg_port_chnl_write_port           ),
    .cfg_port_chnl_read_pri             (cfg_port_chnl_read_pri             ),
    .cfg_port_chnl_read_txspeed         (cfg_port_chnl_read_txspeed         ),
    .cfg_port_chnl_read_port            (cfg_port_chnl_read_port            ),

    .cfg_chnl_wren                      (cfg_chnl_wren                      ),
    .cfg_chnl_waddr                     (cfg_chnl_waddr                     ),
    .cfg_hash_waddr                     (cfg_hash_waddr                     ),
    .cfg_chnl_write_srcip               (cfg_chnl_write_srcip               ),
    .cfg_chnl_write_srcport             (cfg_chnl_write_srcport             ),

    .cfg_chnl_raddr                     (cfg_chnl_raddr                     ),
    .cfg_chnl_read_srcip                (cfg_chnl_read_srcip                ),
    .cfg_chnl_read_srcport              (cfg_chnl_read_srcport              ),

    .arp_chnl_wren                      (arp_chnl_wren                      ),
    .arp_chnl_addr                      (arp_chnl_addr                      ),
    .arp_chnl_write_ip                  (arp_chnl_write_ip                  ),
    .arp_chnl_write_mac                 (arp_chnl_write_mac                 ),
    .arp_chnl_read_ip                   (arp_chnl_read_ip                   ),
    .arp_chnl_read_mac                  (arp_chnl_read_mac                  ),

    .rtc_time                           (rtc_time                           ),
    .rtc_framtx_count                   (rtc_framtx_count                   ),
    .rtc_framrx_count                   (rtc_framrx_count                   ),
    .rtc_cfg_en                         (rtc_cfg_en                         ),
    .rtc_cfg_master                     (rtc_cfg_master                     ),
    .rtc_cfg_time_en                    (rtc_cfg_time_en                    ),
    .rtc_cfg_time                       (rtc_cfg_time                       ),
    .rtc_cfg_txgap                      (rtc_cfg_txgap                      ),
    .rtc_cfg_rxtimeout                  (rtc_cfg_rxtimeout                  )
);


//通道的srcip/srcport/srcmac/datavolume/speed
// cfg_chnl_write_txspeed
chnl_cfginfo_mod#(
.ILA_ENA                                (ILA_ENA                            )
)u_chnl_cfginfo_mod(
    .sys_clk                            (sys_clk                            ),
    .sys_rst                            (sys_rst                            ),

    .tx_info_query_addr                 (udp_txpkt_txchnl                   ),
    .udp_tx_srcip                       (udp_txpkt_srcip                    ),
    .udp_tx_srcport                     (udp_txpkt_srcport                  ),
    .udp_netf_port                 		(udp_netf_port                     	),

    .udp_rxpkt_query_req                (udp_rxpkt_query_req                ),
    .udp_rxpkt_dstip                    (udp_rxpkt_dstip                    ),
    .udp_rxpkt_dstport                  (udp_rxpkt_dstport                  ),
    .udp_rxpkt_rchnl_num                (udp_rxpkt_rchnl_num                ),
    .udp_rxpkt_rchnl_hit                (udp_rxpkt_rchnl_hit                ),

    .cfg_port_chnl_wren                 (cfg_port_chnl_wren                 ),
    .cfg_port_chnl_addr                 (cfg_port_chnl_addr                 ),
    .cfg_port_chnl_write_pri            (cfg_port_chnl_write_pri            ),
    .cfg_port_chnl_write_txspeed        (cfg_port_chnl_write_txspeed        ),
    .cfg_port_chnl_write_port           (cfg_port_chnl_write_port           ),
    .cfg_port_chnl_read_pri             (cfg_port_chnl_read_pri             ),
    .cfg_port_chnl_read_txspeed         (cfg_port_chnl_read_txspeed         ),
    .cfg_port_chnl_read_port            (cfg_port_chnl_read_port            ),

    .cfg_chnl_wren                      (cfg_chnl_wren                      ),
    .cfg_chnl_waddr                     (cfg_chnl_waddr                     ),
    .cfg_hash_waddr                     (cfg_hash_waddr                     ),
    .cfg_chnl_write_srcip               (cfg_chnl_write_srcip               ),
    .cfg_chnl_write_srcport             (cfg_chnl_write_srcport             ),

    .cfg_chnl_raddr                     (cfg_chnl_raddr                     ),
    .cfg_chnl_read_srcip                (cfg_chnl_read_srcip                ),
    .cfg_chnl_read_srcport              (cfg_chnl_read_srcport              ),

    .ecn_cfg_en                         (ecn_cfg_en                         ),
    .ecn_cfg_chnl                       (ecn_cfg_chnl                       ),
    .ecn_cfg_txspeed                    (ecn_cfg_txspeed                    )
);

assign rtc_framrx_count = 64'd0;
assign rtc_framtx_count = 64'd0;
assign rtc_time         = 64'd0;
assign rtc_frame_req    = 1'b0;
/* rtc_frame_mod#(
    .ILA_ENA                            (ILA_ENA                            )
)u_rtc_frame_mod(
    .sys_clk                            (sys_clk                            ),
    .sys_rst                            (sys_rst                            ),

    .rtc_cfg_en                         (rtc_cfg_en                         ),
    .rtc_cfg_master                     (rtc_cfg_master                     ),
    .rtc_cfg_time_en                    (rtc_cfg_time_en                    ),
    .rtc_cfg_time                       (rtc_cfg_time                       ),
    .rtc_cfg_txgap                      (rtc_cfg_txgap                      ),
    .rtc_cfg_rxtimeout                  (rtc_cfg_rxtimeout                  ),
    .rtc_framtx_count                   (rtc_framtx_count                   ),
    .rtc_framrx_count                   (rtc_framrx_count                   ),

    .rtc_time                           (rtc_time                           ),
    .rtc_frame_req                      (rtc_frame_req                      ),
    .rtc_frame_ack                      (rtc_frame_ack                      ),

    .s_axis_tready                      (                                   ),
    .s_axis_tvalid                      (pro_user_rx_intf_1.tvalid & pro_user_rx_intf_1.tready),
    .s_axis_tdata                       (pro_user_rx_intf_1.tdata               ),
    .s_axis_tkeep                       (pro_user_rx_intf_1.tkeep               ),
    .s_axis_tuser                       (pro_user_rx_intf_1.tuser               ),
    .s_axis_tlast                       (pro_user_rx_intf_1.tlast               )
); */

udp_ctrl_wrapper u_udp_ctrl_wrapper(
    .sys_clk                            (sys_clk                            ),
    .sys_rst                            (sys_rst                            ),

    .local_mac_porta                    (local_mac_porta                    ),
    .local_mac_portb                    (local_mac_portb                    ),
    .local_ip_porta                     (local_ip_porta                     ),
    .local_ip_portb                     (local_ip_portb                     ),

    .uoe_count_clr                      (uoe_count_clr                      ),
    .uoe_chnltx_count                   (uoe_chnltx_count                   ),
    .uoe_chnlrx_count                   (uoe_chnlrx_count                   ),
    .uoe_unpack_count                   (uoe_unpack_count                   ),

    .rtc_time                           (rtc_time                           ),
    .rtc_frame_req                      (rtc_frame_req                      ),
    .rtc_frame_ack                      (rtc_frame_ack                      ),

    .arp_chnl_wren                      (arp_chnl_wren                      ),
    .arp_chnl_addr                      (arp_chnl_addr                      ),
    .arp_chnl_write_ip                  (arp_chnl_write_ip                  ),
    .arp_chnl_write_mac                 (arp_chnl_write_mac                 ),
    .arp_chnl_read_ip                   (arp_chnl_read_ip                   ),
    .arp_chnl_read_mac                  (arp_chnl_read_mac                  ),

    .udp_txpkt_txchnl                   (udp_txpkt_txchnl                   ),
    .udp_txpkt_srcip                    (udp_txpkt_srcip                    ),
    .udp_txpkt_srcport                  (udp_txpkt_srcport                  ),
    .udp_netf_port                     	(udp_netf_port                     	),
    .udp_rxpkt_dstip                    (udp_rxpkt_dstip                    ),
    .udp_rxpkt_dstport                  (udp_rxpkt_dstport                  ),
    .udp_rxpkt_rchnl_num                (udp_rxpkt_rchnl_num                ),
    .udp_rxpkt_rchnl_hit                (udp_rxpkt_rchnl_hit                ),
    .udp_rxpkt_query_req                (udp_rxpkt_query_req                ),

    .udp_user_txinf                     (udp_user_txinf                     ),
    .udp_user_rxinf                     (udp_user_rxinf                     ),
    .udp_user_seginf                    (udp_user_seginf                    ),
    .cnp_user_txinf                     (cnp_frinf                          ),

    .s_mac_axis_rx_tready               (pro_user_rx_intf_1.tready          ),
    .s_mac_axis_rx_tdata                (pro_user_rx_intf_1.tdata           ),
    .s_mac_axis_rx_tkeep                (pro_user_rx_intf_1.tkeep           ),
    .s_mac_axis_rx_tlast                (pro_user_rx_intf_1.tlast           ),
    .s_mac_axis_rx_tuser                (pro_user_rx_intf_1.tuser           ),
    .s_mac_axis_rx_tvalid               (pro_user_rx_intf_1.tvalid          ),

    .s_mac_axis_tx_tdata                (pro_tx_intf.tdata                  ),
    .s_mac_axis_tx_tkeep                (pro_tx_intf.tkeep                  ),
    .s_mac_axis_tx_tuser                (pro_tx_intf.tuser                  ),
    .s_mac_axis_tx_tlast                (pro_tx_intf.tlast                  ),
    .s_mac_axis_tx_tready               (pro_tx_intf.tready                 ),
    .s_mac_axis_tx_tvalid               (pro_tx_intf.tvalid                 )
);

assign pro_tx_intf.tready       = pro_user_tx_intf.tready ;
assign pro_user_tx_intf.tdata   = reverse_16Byte(pro_tx_intf.tdata);
assign pro_user_tx_intf.tkeep   = reverse_16b(pro_tx_intf.tkeep);
assign pro_user_tx_intf.tuser   = pro_tx_intf.tuser;
assign pro_user_tx_intf.tlast   = pro_tx_intf.tlast;
assign pro_user_tx_intf.tvalid  = pro_tx_intf.tvalid;
assign ecn_cfg_txspeed_new      = (ecn_cfg_txspeed >= 32'h1000) ? (ecn_cfg_txspeed - 64'h1000) : ecn_cfg_txspeed;
/*
assign sch_queue_tready     = {1024{1'b1}};
assign sch_queue_txen       = {1024{1'b1}};
assign sch_queue_unspeed    = {1024{1'b1}};
*/
//限速模块，CHNL与SUBCHNL需为2的N次方数
data_tx_ctrl_mod#(
    .CHNL                           (1024                                   ),
    .CHNL_DW                        (10                                     ),
    .SUBCHNL                        (256                                    ),
    .SUBCHNL_DW                     (8                                      ),
	.PORT							(2										),
    .ILA_ENA                        (ILA_ENA                                )
)u_data_tx_ctrl_mod(
    .sys_clk                        (sys_clk                                ),
    .sys_rst                        (sys_rst                                ),

    .tx_vld                         (cfg_port_chnl_wren                     ),
    .tx_chnl                        (cfg_port_chnl_addr[0+:10]              ),
    .tx_pri                         (cfg_port_chnl_write_pri                ),

    .cfg_en                         (ecn_cfg_en                             ),
    .cfg_stop                       (1'b0                                   ),
    .cfg_chnl                       (ecn_cfg_chnl                           ),
    .cfg_txspeed                    ({32'd0,ecn_cfg_txspeed_new}            ),

    .cfg_port_wren                  (cfg_port_chnl_wren                     ),
    .cfg_port_addr                  (cfg_port_chnl_addr[0+:10]              ),
    .cfg_port_write_port            (cfg_port_chnl_write_port[1:0]          ),

    .data_tx_chnl                   (pro_user_tx_intf.tuser[0+:10]          ),
    .data_tx_chnl_vld               (pro_user_tx_intf.tvalid                ),
    .data_tx_keep                   (pro_user_tx_intf.tkeep                 ),
    .data_tx_last                   (pro_user_tx_intf.tvalid & pro_user_tx_intf.tlast),

    .sch_pri_tready					({sch_pri_tready_c1,sch_pri_tready_c0}	),
    .sch_txcnt_vld                  (sch_txcnt_vld                          ),
    .sch_queue_tready               (sch_queue_tready                       ),
    .sch_queue_txen                 (sch_queue_txen                         ),
    .sch_queue_unspeed              (sch_queue_unspeed                      )
);
fram_adjust_mod#(
    .ILA_ENA                        (0                                      ),
    .DA_DW                          (128                                    ),
    .KE_DW                          (16                                     ),
    .USR_DW                         (16                                     ),
    .DLY                            (1                                      )
)u_fram_adjust_mod(
    .sys_clk                        (sys_clk                                ),
    .sys_rst                        (sys_rst                                ),

	.uoe_count_clr					(uoe_count_clr							),
	.uoe_dis_count					(uoe_dis_count							),

    .s_axis_tready                  (pro_user_rx_intf.tready                ),
    .s_axis_tvalid                  (pro_user_rx_intf.tvalid                ),
    .s_axis_tdata                   (pro_user_rx_intf.tdata                 ),
    .s_axis_tkeep                   (pro_user_rx_intf.tkeep                 ),
    .s_axis_tuser                   (pro_user_rx_intf.tuser                 ),
    .s_axis_tlast                   (pro_user_rx_intf.tlast                 ),

    .m_axis_tready                  (pro_user_rx_intf_1.tready              ),
    .m_axis_tvalid                  (pro_user_rx_intf_1.tvalid              ),
    .m_axis_tdata                   (pro_user_rx_intf_1.tdata               ),
    .m_axis_tkeep                   (pro_user_rx_intf_1.tkeep               ),
    .m_axis_tuser                   (pro_user_rx_intf_1.tuser               ),
    .m_axis_tlast                   (pro_user_rx_intf_1.tlast               )
);

endmodule
