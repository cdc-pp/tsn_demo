package ptp_pkg;
	//ptp multicast MAC
	localparam	PTP_MUTL0_MAC			=	48'h0180_C200_000E				;
	localparam	PTP_MUTL1_MAC			=	48'h0180_C200_000E				;
	//ptp type 
	localparam	sync_mgType				=	4'h0 ;//同步报文类型
	localparam	delay_req_mgType		=	4'h1 ;//
	localparam	pdelay_req_mgType		=	4'h2 ;
	localparam	pdelay_resp_mgType		=	4'h3 ;
	localparam	follow_up_mgType		=	4'h8 ;
	localparam	delay_resp_mgType		=	4'h9 ;
	localparam	pdelay_resp_follow_mgType	=	4'hA ;
	localparam	announce_mgType			=	4'hB ;
	localparam	signaling_mgType		=	4'hC ;
	localparam	management_mgType		=	4'hD ;

	localparam	ONE_SEC 				=	48'h3B9A_CA00_0000				;

	`ifndef SIM_ENA
	localparam	ONE_SEC_CNT				=	32'd156_250_000					;
	localparam	ONE_MS_CNT				=	32'd156_250						;
	`endif

	`ifdef SIM_ENA
	localparam	ONE_SEC_CNT				=	32'd156_25						;
	localparam	ONE_MS_CNT				=	32'd156_2						;
	`endif
	
	localparam	SEND_WAIT				=	16'd1024						;
	localparam	NSYNC_NUM				=	3								;
	localparam	PTP_ETH_type			=	16'h88f7						;
	localparam	majorSdoId 				=	4'h1							;
	localparam	majorSdoId_CMLDS		=	4'h2							;
	
	localparam	minorVersionPTP			=	4'h1							;
	localparam	versionPTP 				=	4'h2							;
	localparam	sync_messageLength 		=	16'h002C						;
	localparam	fu_messageLength		=	16'h004C						;
	localparam	preq_messageLength 		=	16'h0036						;
	localparam	presp_messageLength		=	16'h0036						;
	localparam	pfu_messageLength		=	16'h0036						;
	localparam	ann_messageLength		=	16'h004C						;
	localparam	domainNumber			=	8'h0							;
	localparam	minorSdoId				=	8'h0							;
	//flag
	//[15]	: 面向所有报文，预留
	//[14]	: 面向所有报文，不清楚，待确定
	//[13]	: 面向所有报文，不清楚，待确定
	//[12]	: 面向所有报文，单播地址标识
	//[11]	: 未定义，保留
	//[10]	: 未定义，保留
	//[9]	: 面向sync，pdelay_resp ，双步标识
	//[8]	: 面向announ~，sync，follow~，delay_resp，备用主标识
	//[7]	: 未定义，保留
	//[6]	: 面向announ~，同步不确定，具体含义待补充     
	//[5]	: 面向announ~，频率可追溯，具体含义待补充 
	//[4]	: 面向announ~，时间可追溯，具体含义待补充 
	//[3]	: 面向announ~，ptp时标，具体含义待补充    
	//[2]	: 面向announ~，当前UTC偏移有效
	//[1]	: 面向announ~，leap59，具体含义待补充
	//[0]	: 面向announ~，leap61，具体含义待补充
	localparam	sync_flagField			=	16'h0200						;
	localparam	pdelay_presp_flagField	=	16'h0200						;
	localparam	other_flagField			=	16'h0000						;
	localparam	ann_flagField			=	16'h000C						;
	localparam	sourcePortIdentity		=	80'h0							;
	//controlField
	localparam	sync_ctrlfield			=	8'h00							;
	localparam	delay_req_ctrlfield		=	8'h01							;
	localparam	follow_up_ctrlfield		=	8'h02							;
	localparam	delay_resp_ctrlfield	=	8'h03							;
	localparam	management_ctrlfield	=	8'h04							;
	localparam	others_ctrlfield		=	8'h05							;
	//
	localparam	logMessageInterval		=	8'h7f							;
	//矫正值

	typedef struct packed {
		bit	[3:0]	p_majorSdold;//0
		bit	[3:0]	p_messageType;
		bit	[3:0]	p_minorVersionPTP;//1
		bit	[3:0]	p_VerionPTP;
		bit	[15:0]	p_messageLength;//2
		bit	[7:0]	p_domainNumber;//4
		bit	[7:0]	p_minorSdoId;//5
		bit	[15:0]	p_flags;//6
		bit	[63:0]	p_correctionField;//矫正时间，ns时间乘2的16次方，2.5ns表示未0x00_00_00_00_00_02_80_00
		bit	[31:0]	p_messageTypeSpecific;//未使用时置零，具体含义待确认
		bit	[79:0]	p_sourcePortIdentity;//源端口表示
		bit	[15:0]	p_sequenceId;//30
		bit	[7:0]	p_controlField;//32
		bit	[7:0]	p_logMessageInterval;//33
	} PTP_HEADER;

	typedef struct packed {
		bit	[15:0]	currentUtcOffset ;
		bit	[7:0]	reserved ;
		bit	[7:0]	grandmaseterPriority1 ;
		bit	[31:0]	grandmasterClockQuality ;
		bit	[7:0]	grandmasterPriortity2 ;
		bit	[63:0]	grandmasterIdentity ;
		bit	[15:0]	stepsRemoved ;
		bit	[7:0]	timeSoure ;
	} ANNOUNCE_HEADER;

	typedef struct packed {
		bit	[15:0]	tlv_tlvType;//0
		bit	[15:0]	tlv_lenthField;//2
		bit	[23:0]	tlv_organizationId;//4
		bit	[23:0]	tlv_organizationSubType;//7
		bit	[31:0]	tlv_cumulativeScaledRateOffset;//10
		bit	[15:0]	tlv_gmTimeBaseIndicator;//14
		bit	[95:0]	tlv_lastGmPhaseChange;//16
		bit	[31:0]	tlv_scaledLastGmFreqChange;//28
	} TLV_DAT;

	//sync and delay_req message
	typedef struct packed {
		PTP_HEADER	header ;
		bit	[79:0]	originTimestamp ;
	} SYS_OR_DELAY;

	//follow up message
	typedef struct packed {
		PTP_HEADER	header ;
		bit	[79:0]	precise_originTimestamp ;
	} FOLLOW_UP;

	//Pdelay_resp message
	typedef struct packed {
		PTP_HEADER	header ;
		bit	[79:0]	requestReceipt_Timestamp ;
		bit	[79:0]	requesting_PortIdentity ;
	} PDELAY_RESP;

	//Pdelay_resp_follow_up messages
	typedef struct packed {
		PTP_HEADER	header ;
		bit	[79:0]	response_originTimestamp ;
		bit	[79:0]	requesting_PortIdentity ;
	} PDELAY_RESP_FU;

	typedef enum bit[2:0] { 
	SYNC			=	3'h0 ,
	SYNC_F			=	3'h1 ,
	PD_REQ			=	3'h2 ,
	PD_RESP			=	3'h3 ,
	PD_RESPF		=	3'h4 ,
	ANNOUNCE		=	3'h5
	} PTP_TYPE ;

	typedef enum bit[3:0] { 
	INITIAL			=	4'h1 , //初始化状态
	FAULTY			=	4'h2 , //
	DISABLED		=	4'h3 , //失步状态
	LISTENING		=	4'h4 , //监听状态
	PRE_MASTER		=	4'h5 , //
	MASTER			=	4'h6 , //时钟服务器状态
	PASSIVE			=	4'h7 , //
	UNCALIBRATED	=	4'h8 , //
	SLAVE			=	4'h9   //时钟终端状态
	} PORT_STATE;

	typedef enum bit[3:0] { 
	SYNC_STATE0		=	4'h0 ,//端到端模式
	SYNC_STATE1		=	4'h1  //点到点模式
	} SYNC_MOD_STATE;

	function PTP_HEADER PTP_header_init(input	PTP_TYPE a) ;
		begin 
			PTP_header_init.p_majorSdold					=	majorSdoId ;
			PTP_header_init.p_minorVersionPTP				=	minorVersionPTP ;
			PTP_header_init.p_VerionPTP						=	versionPTP ;
			PTP_header_init.p_domainNumber					=	8'h0 ;
			PTP_header_init.p_minorSdoId					=	8'h0 ;
			PTP_header_init.p_correctionField				=	64'h0 ;
			PTP_header_init.p_messageTypeSpecific			=	32'h0 ;
			PTP_header_init.p_sourcePortIdentity			=	80'h0 ;
			PTP_header_init.p_sequenceId					=	16'h0 ;
			case(a)
				SYNC	: begin 
					PTP_header_init.p_flags					=	sync_flagField ;
					PTP_header_init.p_messageType			=	sync_mgType ;
					PTP_header_init.p_messageLength			=	sync_messageLength ;
					PTP_header_init.p_controlField			= 	sync_ctrlfield ;
				end
				SYNC_F	: begin 
					PTP_header_init.p_flags					=	other_flagField ;
					PTP_header_init.p_messageType			=	follow_up_mgType ;
					PTP_header_init.p_messageLength			=	fu_messageLength ;
					PTP_header_init.p_controlField			= 	follow_up_ctrlfield ;
				end
				PD_REQ	: begin 
					PTP_header_init.p_majorSdold			=	majorSdoId_CMLDS  ;
					PTP_header_init.p_flags					=	other_flagField ;
					PTP_header_init.p_messageType			=	pdelay_req_mgType ;
					PTP_header_init.p_messageLength			=	preq_messageLength ;
					PTP_header_init.p_controlField			= 	others_ctrlfield ;
				end
				PD_RESP	: begin 
					PTP_header_init.p_majorSdold			=	majorSdoId_CMLDS ;
					PTP_header_init.p_flags					=	pdelay_presp_flagField ;
					PTP_header_init.p_messageType			=	pdelay_resp_mgType ;
					PTP_header_init.p_messageLength			=	presp_messageLength ;
					PTP_header_init.p_controlField			= 	others_ctrlfield ;
					PTP_header_init.p_logMessageInterval	=	8'h7f ;
				end
				PD_RESPF : begin 
					PTP_header_init.p_majorSdold			=	majorSdoId_CMLDS ;
					PTP_header_init.p_flags					=	other_flagField ;
					PTP_header_init.p_messageType			=	pdelay_resp_follow_mgType ;
					PTP_header_init.p_messageLength			=	pfu_messageLength ;
					PTP_header_init.p_controlField			= 	others_ctrlfield ;
					PTP_header_init.p_logMessageInterval	=	8'h7f ;
				end
				ANNOUNCE : begin
					PTP_header_init.p_flags					=	ann_flagField ;
					PTP_header_init.p_messageType			=	announce_mgType ;
					PTP_header_init.p_messageLength			=	ann_messageLength ;
					PTP_header_init.p_controlField			= 	others_ctrlfield ;
				end
				default : begin 
					PTP_header_init.p_flags					=	other_flagField ;
					PTP_header_init.p_messageType			=	pdelay_req_mgType ;
					PTP_header_init.p_messageLength			=	preq_messageLength ;
					PTP_header_init.p_controlField			= 	others_ctrlfield ;
				end
			endcase
		end
	endfunction

	function ANNOUNCE_HEADER ann_init();
		begin 
			ann_init.currentUtcOffset 			=	16'h0 ;
			ann_init.reserved 					=	8'h00 ;
			ann_init.grandmaseterPriority1 		=	8'h80 ;
			ann_init.grandmasterClockQuality	=	32'hF821436A ;
			ann_init.grandmasterPriortity2 		=	8'h80 ;
			ann_init.grandmasterIdentity 		=	64'h0 ;
			ann_init.stepsRemoved 				=	16'h0 ;
			ann_init.timeSoure 					=	8'ha0 ;
		end
	endfunction

	function  TLV_DAT tlv_init() ;
		begin 
			tlv_init.tlv_tlvType					=	16'h0003 ;
			tlv_init.tlv_lenthField					=	16'h001C ;
			tlv_init.tlv_organizationId				=	24'h0080c2 ;
			tlv_init.tlv_organizationSubType		=	24'h000001 ;
			tlv_init.tlv_cumulativeScaledRateOffset	=	32'h0 ;
			tlv_init.tlv_gmTimeBaseIndicator		=	16'h0 ;
			tlv_init.tlv_lastGmPhaseChange			=	96'h0 ;
			tlv_init.tlv_scaledLastGmFreqChange		=	32'h0 ;
		end
	endfunction

	`ifndef SIM_ENA
	function bit[39:0] sync_Intervald_to_period(input [7:0] sync_Intervald);
		case(sync_Intervald)
			8'h07 : sync_Intervald_to_period	= 48'd20_000_000_000 ; //128s
			8'h06 : sync_Intervald_to_period	= 48'd10_000_000_000 ; //64s
			8'h05 : sync_Intervald_to_period	= 48'd5_000_000_000 ; //32s
			8'h04 : sync_Intervald_to_period	= 48'd2_500_000_000 ; //16s
			8'h03 : sync_Intervald_to_period	= 48'd1_250_000_000 ; //8s
			8'h02 : sync_Intervald_to_period	= 48'd625_000_000 ; //4s
			8'h01 : sync_Intervald_to_period	= 48'd312_500_000 ; //2s
			8'h00 : sync_Intervald_to_period	= 48'd156_250_000 ; //1s
			8'hFF : sync_Intervald_to_period	= 48'd78_125_000 ; //500ms
			8'hFE : sync_Intervald_to_period	= 48'd39_062_500 ; //250ms
			8'hFD : sync_Intervald_to_period	= 48'd19_531_250 ; //125ms
			8'hFC : sync_Intervald_to_period	= 48'd9_765_625 ; //62.5ms
			8'hFB : sync_Intervald_to_period	= 48'd4_882_812 ; //31.25ms
			8'hFA : sync_Intervald_to_period	= 48'd2_441_406 ; //15.625ms
			8'hF9 : sync_Intervald_to_period	= 48'd1_220_703 ; //7.8125ms
			default : sync_Intervald_to_period	= 48'd78_125_000 ; //500ms
		endcase
	endfunction
	`endif

	
	`ifdef SIM_ENA
	function bit[39:0] sync_Intervald_to_period(input [7:0] sync_Intervald);
		case(sync_Intervald)
			8'h07 : sync_Intervald_to_period	= 48'd156250 ;
			8'h06 : sync_Intervald_to_period	= 48'd156250 ;
			8'h05 : sync_Intervald_to_period	= 48'd156250 ;
			8'h04 : sync_Intervald_to_period	= 48'd156250 ;
			8'h03 : sync_Intervald_to_period	= 48'd156250 ;
			8'h02 : sync_Intervald_to_period	= 48'd156250 ;
			8'h01 : sync_Intervald_to_period	= 48'd156250 ;
			8'h00 : sync_Intervald_to_period	= 48'd156250 ;
			8'hFF : sync_Intervald_to_period	= 48'd156250 ;
			8'hFE : sync_Intervald_to_period	= 48'd156250 ;
			8'hFD : sync_Intervald_to_period	= 48'd156250 ;
			8'hFC : sync_Intervald_to_period	= 48'd156250 ;
			8'hFB : sync_Intervald_to_period	= 48'd156250 ;
			8'hFA : sync_Intervald_to_period	= 48'd156250 ;
			8'hF9 : sync_Intervald_to_period	= 48'd156250 ;
			default : sync_Intervald_to_period	= 48'd156250 ;
		endcase
	endfunction
	`endif

endpackage                                                 