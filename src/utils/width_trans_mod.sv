 `timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/14 14:55:23
// Design Name: 
// Module Name: width_trans_mod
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


module width_trans_mod #(
	parameter						FIFO_EN		 = 1	,
	parameter						ILA_ENA		 = 0	,
	parameter						DW_IN		 = 64	,
	parameter						DW_OUT		 = 64	,
	parameter						UW			 = 16	,
	parameter						DI_FIFO_DEPTH= 64	,
	parameter						DI_FIFO_PFULL= 52	,
	parameter						DO_FIFO_DEPTH= 64	,
	parameter						DO_FIFO_PFULL= 52
)(
	input 							sys_clk				,
	input 							sys_rst				,

  	output 	logic					s_axis_tready		,
	input							s_axis_tvalid		,
	input 			[DW_IN-1:0]		s_axis_tdata		,
	input 			[DW_IN/8-1:0]	s_axis_tkeep		,
	input			[UW-1:0]		s_axis_tuser		,
	input 							s_axis_tlast		,

	input 							m_axis_tready		,
	output 	logic					m_axis_tvalid		,
	output 	logic	[DW_OUT-1:0]	m_axis_tdata		,
	output 	logic	[DW_OUT/8-1:0]	m_axis_tkeep		,
	output	logic	[UW-1:0]		m_axis_tuser		,
	output 	logic					m_axis_tlast
);

localparam 	KW_IN 		= DW_IN/8; 
localparam 	KW_OUT 		= DW_OUT/8; 


localparam 	RATIO	= (DW_IN >= DW_OUT) ? (DW_IN/DW_OUT - 1) : (DW_OUT/DW_IN - 1);

typedef	enum bit[2:0]	{ST_IDLE, ST_COMB, ST_SEPA, ST_TRANS} STATE;
STATE								st				;
logic								din_fifo_rden	;
logic								din_fifo_empty	;
logic								din_fifo_pfull	;
logic			[DW_IN-1:0]			din_tdata		;	
logic			[KW_IN-1:0]			din_tkeep		;	
logic			[UW-1:0]			din_tuser		;	
logic								din_tlast       ;
logic			[DW_IN-1:0]			din_tdata_lock	;	
logic			[KW_IN-1:0]			din_tkeep_lock	;	
logic			[UW-1:0]			din_tuser_lock	;	
logic								din_tlast_lock 	;
logic								din_tsof		;
logic								din_tvld       	;
logic			[7:0]				wr_cnt			;
logic								dou_fifo_rden	;
logic								dou_fifo_empty	;
logic								dou_fifo_pfull	;

logic								tvalid			;
logic			[DW_OUT-1:0]		tdata			;
logic			[KW_OUT-1:0]		tkeep			;
logic			[UW-1:0]			tuser			;
logic								tlast	        ;

generate if(FIFO_EN) begin 
	assign s_axis_tready = ~din_fifo_pfull;

	sfifo_ctrl_mod #(
		.WRITE_DATA_WIDTH           (KW_IN+DW_IN+UW+1	),
		.READ_DATA_WIDTH            (KW_IN+DW_IN+UW+1	),
		.FIFO_WRITE_DEPTH           (DI_FIFO_DEPTH		),
		.PROG_FULL_THRESH           (DI_FIFO_PFULL		)
	)u_user_rx_dfifo_mod(
		.rst                        (sys_rst            ),
		.clk                     	(sys_clk            ),
		.din                        ({s_axis_tlast,s_axis_tuser,s_axis_tkeep,s_axis_tdata}),
		.wr_en                      (/*s_axis_tready & */s_axis_tvalid),
		.rd_en                      (din_fifo_rden		),
		.dout                       ({din_tlast,din_tuser,din_tkeep,din_tdata}),
		.full                       (),
		.almost_full                (),
		.empty                      (din_fifo_empty		),
		.almost_empty               (),
		.prog_full                  (din_fifo_pfull		),
		.rd_data_count              (),
		.wr_data_count              (),
		.wr_rst_busy                (),
		.rd_rst_busy                ()
	);

	assign din_fifo_rden= ((din_fifo_empty == 0) && (dou_fifo_pfull == 0) && ((DW_IN > DW_OUT && wr_cnt == RATIO) || (DW_IN <= DW_OUT))) ? 1'b1 : 1'b0;
	assign din_tvld 	= din_fifo_rden;

end 
else begin 

	assign s_axis_tready = (m_axis_tready && ((DW_IN > DW_OUT && wr_cnt == RATIO) || (DW_IN <= DW_OUT))) ? 1'b1 : 1'b0;
	assign din_tvld 	= s_axis_tready & s_axis_tvalid;
	assign din_tlast	= s_axis_tlast;
	assign din_tuser	= s_axis_tuser;
	assign din_tkeep	= s_axis_tkeep;
	assign din_tdata	= s_axis_tdata;
end 
endgenerate

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)
		din_tsof	<= 1'b0;
	else if(din_tvld)
		din_tsof	<= din_tlast;
end 

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst) begin
		din_tdata_lock	<= {DW_IN{1'b0}};
	    din_tkeep_lock  <= {KW_IN{1'b0}};
	    din_tuser_lock  <= {UW{1'b0}};
		din_tlast_lock	<= 1'b0;
	end 
	else if(din_tvld) begin 
		din_tdata_lock	<= din_tdata;
	    din_tkeep_lock  <= din_tkeep;
	    din_tuser_lock  <= din_tuser;
		din_tlast_lock	<= din_tlast;
	end 
end 

//大端序
always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)
		wr_cnt		<= RATIO; 
	else if(DW_IN > DW_OUT) begin //大位宽转小位宽
		if(din_tvld)  
			wr_cnt	<= RATIO - 1;
		else if(wr_cnt != RATIO)
			wr_cnt	<= (wr_cnt == 8'd0 )? RATIO : (wr_cnt - 1);
		else 
			wr_cnt	<= RATIO;
	end 
	else if(DW_IN < DW_OUT)begin  //小位宽转大位宽
		if(din_tvld & din_tsof)  //֡ͷ
			wr_cnt 	<= RATIO - 1;
		else if(din_tvld & din_tlast)
			wr_cnt	<= RATIO;
		else if(din_tvld)
			wr_cnt	<= (wr_cnt == 8'd0 )? RATIO : (wr_cnt - 1);
		else 
			wr_cnt	<= wr_cnt;
	end 
	else  //透传
		wr_cnt	<= wr_cnt; 
end 

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)			
		tvalid	<= 1'b0;
	else if(DW_IN > DW_OUT) begin //大位宽转小位宽
		if(din_tvld) 
			tvalid		<= |din_tkeep[wr_cnt*KW_OUT+:KW_OUT];
		else if(wr_cnt != RATIO)
			tvalid		<= |din_tkeep_lock[wr_cnt*KW_OUT+:KW_OUT];
		else
			tvalid		<= 1'b0;
	end 
	else if(DW_IN < DW_OUT)begin  //小位宽转大位宽
		if(((wr_cnt == 8'b0 && din_tsof == 0) || din_tlast) && din_tvld)
			tvalid		<= 1'b1;
		else
			tvalid		<= 1'b0;	
	end 
	else  //透传 
		tvalid	<= din_tvld;
end 

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)			
		tlast	<= 1'b0;
	else if(DW_IN > DW_OUT) begin //大位宽转小位宽
		if(din_tvld && din_tlast && din_tkeep[0+:(KW_IN-KW_OUT)] == 0)
			tlast	<= 1'b1;
		else if(din_tlast_lock && wr_cnt < RATIO && wr_cnt > 0 && din_tkeep_lock[(wr_cnt-1)*KW_OUT+:KW_OUT] == 0)
			tlast	<= 1'b1;
		else if(din_tlast_lock && wr_cnt < RATIO && wr_cnt == 0 && din_tkeep_lock[0+:KW_OUT] != 0)
			tlast	<= 1'b1;
		else 
			tlast	<= 1'b0;
	end 
	else //小位宽转大位宽, 透传 
		tlast	<= din_tlast;
end 

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)
		tuser	<= {UW{1'b0}};
	else if(din_tvld)
		tuser	<= din_tuser;
end 

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst) begin 			
		tdata	<= {DW_OUT{1'b0}};
		tkeep	<= {KW_OUT{1'b0}};
	end 
	else if(DW_IN > DW_OUT) begin //大位宽转小位宽
		if(din_tvld) begin 
			tdata	<= din_tdata[wr_cnt*DW_OUT+:DW_OUT]; 
			tkeep	<= din_tkeep[wr_cnt*KW_OUT+:KW_OUT]; 
		end 
		else begin
			tdata	<= din_tdata_lock[wr_cnt*DW_OUT+:DW_OUT];
			tkeep	<= din_tkeep_lock[wr_cnt*KW_OUT+:KW_OUT];
		end 
	end 
	else if(DW_IN < DW_OUT) begin //小位宽转大位宽
		if(wr_cnt == RATIO || (din_tvld & din_tsof)) begin
			tdata	<= {DW_OUT{1'b0}};
			tkeep	<= {KW_OUT{1'b0}};
			tdata[RATIO*DW_IN+:DW_IN]<= din_tdata; 
			tkeep[RATIO*KW_IN+:KW_IN]<= din_tkeep;		
		end 
		else begin 
			tdata[wr_cnt*DW_IN+:DW_IN]<= din_tdata; 
			tkeep[wr_cnt*KW_IN+:KW_IN]<= din_tkeep; 
		end 
	end 
	else begin //透传 
		tdata	<= din_tdata;
		tkeep	<= din_tkeep;
	end 
end 

generate if(FIFO_EN) begin 
	assign dou_fifo_rden 	= ((~dou_fifo_empty)& m_axis_tready) ? 1'b1 : 1'b0;
	assign m_axis_tvalid 	= dou_fifo_rden;

	sfifo_ctrl_mod #(
		.WRITE_DATA_WIDTH           (KW_OUT+DW_OUT+UW+1	),
		.READ_DATA_WIDTH            (KW_OUT+DW_OUT+UW+1	),
		.FIFO_WRITE_DEPTH           (DO_FIFO_DEPTH		),
		.PROG_FULL_THRESH           (DO_FIFO_PFULL		)
	)u_user_tx_dfifo_mod(
		.rst                        (sys_rst            ),
		.clk                     	(sys_clk            ),
		.din                        ({tlast,tuser,tkeep,tdata}),
		.wr_en                      (tvalid				),
		.rd_en                      (dou_fifo_rden		),
		.dout                       ({m_axis_tlast,m_axis_tuser,m_axis_tkeep,m_axis_tdata}),
		.full                       (),
		.almost_full                (),
		.empty                      (dou_fifo_empty		),
		.almost_empty               (),
		.prog_full                  (dou_fifo_pfull		),
		.rd_data_count              (),
		.wr_data_count              (),
		.wr_rst_busy                (),
		.rd_rst_busy                ()
	);
end 
else begin	
	assign m_axis_tvalid	= tvalid;		
	assign m_axis_tdata	    = tdata;
	assign m_axis_tkeep	    = tkeep;
	assign m_axis_tuser	    = tuser;
	assign m_axis_tlast     = tlast;
end	
endgenerate

`ifndef SIM_MOD
	generate
		if(ILA_ENA)begin
			ila_width_trans_mod u_width_trans_mod(
				.clk	(sys_clk					),	
				.probe0	(s_axis_tready				),  //[0:0]
				.probe1	(s_axis_tvalid				),  //[0:0]
				.probe2	(s_axis_tdata				),  //[63:0]
				.probe3	(s_axis_tkeep				),  //[7:0]
				.probe4	(s_axis_tuser[0]			),  //[0:0]
				.probe5	(s_axis_tlast				),  //[0:0]
				.probe6	(m_axis_tready				),  //[0:0]
				.probe7	(m_axis_tvalid				),  //[0:0]
				.probe8	(m_axis_tdata				),  //[255:0]
				.probe9	(m_axis_tkeep				),  //[31:0]
				.probe10(m_axis_tuser[0]			),  //[0:0]
				.probe11(m_axis_tlast				),  //[0:0]
				.probe12(din_fifo_pfull				),  //[0]
				.probe13(dou_fifo_pfull				)   //[0]
			);
		end
	endgenerate
`endif

endmodule