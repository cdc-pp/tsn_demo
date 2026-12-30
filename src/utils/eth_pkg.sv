`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:  2025年3月20日 10:23:19
// Design Name: 
// Module Name:	eth_pkg
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

package eth_pkg;

localparam 			MS_COUNT			=	64'd156_250		;//156.25M
localparam 			MS_COUNT_10			=	64'd1562_500	;//156.25M
localparam 			S_COUNT				=	64'd156_250_000	;//156.25M
localparam 			PFC_FRAME_COUNT		=	12'd4		;

localparam			IPV4_TYPE			= 	16'h0800	;
localparam			IPV4_VERSION		= 	4'h4		;
localparam			IPV4_HEADLEN		= 	4'h5		;
localparam			IPV4_DSCP			= 	6'h0		;
localparam			IPV4_ECN			= 	2'h0		;
localparam			IPV4_ECN_TXEN		= 	2'b10		;
localparam			IPV4_ECN_RXEN		= 	2'b11		;

localparam 			UDP_IPV4_PROTOCOL	=	8'h11		;

localparam 			PFC_DST_MAC			=	48'h01_80_C2_00_00_01;
localparam 			PFC_TYPE			=	16'h88_08	;
localparam 			PFC_OP_CODE			=	16'h01_01	;


localparam 			CNP_IPV4_DSCP		=	6'h2E		;
localparam 			CNP_IPV4_LEN		=	16'd102		;
localparam 			CNP_IPV4_FLAG		=	3'b010		;
localparam 			CNP_IPV4_OFFSET		=	13'd0		;
localparam 			CNP_IPV4_TTL		=	8'd64		;
localparam 			CNP_DSTPORT			=	16'd4791	;
localparam 			CNP_UDP_LEN			=	16'd28		;
localparam 			CNP_OP_CODE			=	8'h81		;

localparam 			SOKT				=   1024		;//SOKET通道号
localparam 			SOKT_DW				=   10			;//SOKET通道号位宽

localparam			TSTRM				=   256			;//发送流通道
localparam			TSTRM_DW			=   8			;//发送流通道位宽

localparam			RSTRM				=   8192		;//接收流通道
localparam			RSTRM_DW			=   13			;//接收流通道位宽
// localparam			RSTRM				=   512			;//接收流通道
// localparam			RSTRM_DW			=   9			;//接收流通道位宽

localparam			HASH_DEPTH			= 	1024		;//接收流HASH RAM深度
localparam			HASH_DW				= 	10			;//接收流HASH RAM深度的位宽
localparam			HASH_CNT			= 	4			;//接收流HASH个数
localparam			HASH_CNTDW			= 	2			;//接收流HASH个数位宽

localparam			PORT				= 	2			;//物理端口号
localparam			TRSPARNT			=	1 			;//透传通道 默认优先级0走透传 

//14字节
typedef struct packed{
	logic			[47:0]			d_mac			;
	logic			[47:0]			s_mac			;
	logic			[15:0]			type_id			;
}eth_mac_header;

//20字节
typedef struct packed{
	logic			[3:0]			ipv4_ver		;//ipv4版本
	logic			[3:0]			ipv4_ihl		;//ipv4头长度(4字节为单位)
	logic			[5:0]			ipv4_dscp		;//服务类型
	logic			[1:0]			ipv4_ecn		;//ECN标识 ipv4_ecn[1]:是否支持ecn,ipv4_ecn[0]:是否拥塞
	logic			[15:0]			ipv4_len		;//IP报文长度
	logic			[15:0]			ipv4_id			;//IP报文ID
	logic			[2:0]			ipv4_flag		;//ipv4_flag[2]:默认为0,ipv4_flag[1]: dont_Fragmen , ipv4_flag[0]:more_Fragmen
	logic			[12:0]			ipv4_offset		;//偏移,字节为单位
	logic			[7:0]			ipv4_ttl		;//生存时间
	logic			[7:0]			ipv4_protocol	;//协议
	logic			[15:0]			ipv4_chksum		;//校验和
	logic			[31:0]			ipv4_src_ip		;//Դip
	logic			[31:0]			ipv4_dst_ip		;//目的IP
}eth_ipv4_header;

//8字节
typedef struct packed{
	logic 			[15:0]			udp_sport		;//目的端口
	logic 			[15:0]			udp_dport		;//源端口
	logic 			[15:0]			udp_len			;//udp报文长度
	logic 			[15:0]			udp_chksum		;//udp报文校验和
}eth_udp_header;

//44字节
typedef struct packed{
	logic			[15:0]			opcode			;//16'h01_01
	logic			[15:0]			pri_en			;//低8bit有效，从低置高表示1-8的优先级反压使能
	logic			[7:0][15:0]		pri_en_time		;//反压时间
	logic			[12:0][15:0]	pad				;//填充置0
	// logic 			[31:0]			crc				;//循环冗余校验
}eth_pfc_info;

//12字节
typedef struct packed{
	logic			[7:0]			opcode			;//8'h81
	logic							solicited_event	;//由响应者生成一个事件
	logic							migreq			;//沟通迁移状态
	logic			[1:0]			pad_count		;//PAD填充4字节个数,默认为0
	logic			[3:0]			trans_header_ver;//IBA传输头部的版本,默认为0
	logic			[15:0]			partition_key	;//数据与哪个逻辑分区关联
	logic							f_res			;//F(FECN)：0-未收到FECN 指示;1-数据包经过了拥塞点。注：发送置0，接收忽略
	logic							b_res			;//B(BECN)：0-数据包未经过拥塞点，或经过拥塞点未被标记;1-由该头部指示的数据包经历了前向拥塞。B位在ACK或CN BTH中被设置。注：发送置0，接收忽略
	logic			[5:0]			reserved		;//发送置0，接收忽略
	logic			[23:0]			dst_qp			;//目标端的工作队列对（QP）编号
	logic 							ack_req			;//指示:由响应方对（此数据包）进行确认（acknowledge）的调度,默认为0
	logic 			[6:0]			reserved1		;//发送置0，接收忽略
	logic 			[23:0]			pack_seq_num	;//检测丢失或重复的数据包,发送置0
}eth_cnp_bth;

//16字节
typedef struct packed{
	logic 			[31:0]			queue_pair		;//触发拥塞的源队列对编号(标识发送端)
	logic 			[31:0]			reserved		;//发送置0，接收忽略
	logic							f_ecn			;//前向显式拥塞通知，1：数据包在转发时经历了拥塞
	logic							b_ecn			;//后向显式拥塞通知，1：接收端检测到拥塞
	logic			[29:0]			reserved1		;//发送置0，接收忽略
	logic			[31:0]			timestamp		;//时间戳
	// logic 			[31:0]			crc				;//循环冗余校验
}eth_cnp_info;


typedef struct packed{
	eth_mac_header					mac_header	;
	eth_pfc_info					pfc_info	;
}pfc_frame_info;

typedef struct packed{
	eth_cnp_bth						cnp_bth		;
	eth_cnp_info					cnp_info	;
}cnp_data_info;

typedef struct packed{
	eth_mac_header					mac_header	;
	eth_ipv4_header					ipv4_header	;
	eth_udp_header					udp_header	;
	eth_cnp_bth						cnp_bth		;
	eth_cnp_info					cnp_info	;
}cnp_frame_info;

typedef struct packed{
	eth_mac_header					mac_header	;
	eth_ipv4_header					ipv4_header	;
	eth_udp_header					udp_header	;
}udp_frame_header;

typedef struct packed{
	eth_mac_header					mac_header	;
	eth_ipv4_header					ipv4_header	;
	eth_udp_header					udp_header	;
	logic			[7:0]			opcode		;
}udp_frame_info;

typedef struct packed{
	logic			[RSTRM_DW-1:0]	stream_id	;
	logic 							stream_en	;
	logic 			[47:0]			src_mac		;
	logic 			[47:0]			dst_mac		;
	logic 			[2:0]			pri			;
	logic 			[11:0]			vlan_id		;
	logic 			[15:0]			cb_cnt		;
	logic 			[5:0]			dscp		;
	logic 			[15:0]			offset		;
	logic 			[7:0]			ip_pro		;
	logic 			[31:0]			src_ip		;
	logic 			[31:0]			dst_ip		;	
	logic 			[15:0]			dst_port	;
	logic 			[15:0]			src_port	;	
	logic 							cb_en		;
	logic 							vlan_en		;  
	logic 							port		;//0：物理端口1   1：物理端口2
}eth_info;

localparam ETH_INFO_BW = $bits(eth_info);

typedef struct packed{
	logic							rtag_en		;//RTAG添加使能
	logic							port1_en	;//端口1发送使能
	logic							port0_en	;//端口0发送使能
	logic							vlan_en		;//VLAN 使能
}port_info;

localparam PORT_INFO_BW = $bits(port_info);

typedef struct packed{
	port_info						port_inf	;//通道配置信息
	logic			[15:0]			stream_id	;//流ID号
	logic			[11:0]			dma_chnl	;//DMA通道号
}vlan_info;

localparam VLAN_INFO_BW = $bits(vlan_info);

typedef struct packed{
	port_info						port_inf	;//通道配置信息
	logic			[15:0]			stream_id	;//流ID号
	logic			[2:0]			pri			;//优先级
}rtag_info;

localparam RTAG_INFO_BW = $bits(rtag_info);

typedef struct packed{
	port_info						port_inf	;//通道配置信息
	logic			[2:0]			pri			;//优先级
	logic			[15:0]			seq_cnt		;//流ID的seq_cnt
}rtagadd_info;

localparam RTAGADD_INFO_BW = $bits(rtagadd_info);

typedef struct packed{
	port_info						port_inf	;//通道配置信息
	logic			[2:0]			pri			;//优先级
}pri_info;

localparam PRI_INFO_BW = $bits(pri_info);


typedef struct packed{
	port_info						port_inf	;//通道配置信息
    logic           [2:0]           pri         ;//优先级
	logic			[3:0]			addr		;//TAS_CBS模块使用
}pctrl_info;

localparam PCTL_INFO_BW = $bits(pctrl_info);

typedef struct packed{
	port_info						port_inf	;//通道配置信息
}rep_info;

localparam REP_INFO_BW = $bits(rep_info);

typedef struct packed{
	logic			[63:0]			timescale	;//监控时间戳
	logic							crc_flag	;//1:crc_correct  0: crc_err
}monrx_info;

localparam MONRX_INFO_BW = $bits(monrx_info);

typedef struct packed{
	logic							crc_flag	;//1:crc_correct  0: crc_err
}phyrx_info;

localparam PHYRX_INFO_BW = $bits(phyrx_info);

endpackage
