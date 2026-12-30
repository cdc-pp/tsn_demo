`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/05/30 10:36:42
// Design Name: 
// Module Name: wdt_timestamp_mod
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

module wdt_timestamp_tx_mod (
	input							i_clk						,
	input							i_rstn 						,
	//
	input	[79:0]					ptp_time					,
	//
	input	[7:0]					s_axis_tkeep				,
	input	[63:0]					s_axis_tdata				,
	input							s_axis_tvalid				,
	input							s_axis_tlast				,
	output	logic					s_axis_tready				,
	//
	output	logic[7:0]				m_axis_tkeep				,
	output	logic[63:0]				m_axis_tdata				,
	output 	logic					m_axis_tvalid				,
	output	logic					m_axis_tlast				,
	input							m_axis_tready
);


typedef enum bit[3:0] { ST_IDLE , ST_TYPE , TX_TIME , ST_TRAN} ST_STATE ;
ST_STATE							st_sta						;
logic		[79:0]					ptp_time_r					;

logic								fifo_waxis_tvalid			;
logic								fifo_waxis_tready			;
logic	[63 : 0]					fifo_waxis_tdata			;
logic	[7 : 0]						fifo_waxis_tkeep			;
logic								fifo_waxis_tlast			;
logic								axis_prog_full				;

always @(posedge i_clk , negedge i_rstn) begin 
	if(i_rstn == 0) begin 
		fifo_waxis_tdata	<=	'0 ;
		fifo_waxis_tkeep	<=	'0 ;
		fifo_waxis_tlast	<=	'0 ;
		fifo_waxis_tvalid	<=	'0 ;
		ptp_time_r			<= 	'0 ;
		st_sta				<=	ST_IDLE ;
	end
	else begin 
		fifo_waxis_tvalid	<=	'0 ;
		case(st_sta)
			ST_IDLE : begin 
				if( s_axis_tvalid & s_axis_tready) begin 
					fifo_waxis_tdata	<=	s_axis_tdata	;
					fifo_waxis_tkeep	<=	s_axis_tkeep	;
					fifo_waxis_tlast	<=	s_axis_tlast	;
					fifo_waxis_tvalid	<=	1'b1	;
					ptp_time_r			<=	ptp_time ;
					st_sta				<=	s_axis_tlast ? ST_IDLE : ST_TYPE ;
				end
			end
			ST_TYPE : begin 
				if( s_axis_tvalid & s_axis_tready) begin 
					fifo_waxis_tdata	<=	s_axis_tdata	;
					fifo_waxis_tkeep	<=	s_axis_tkeep	;
					fifo_waxis_tlast	<=	s_axis_tlast	;
					fifo_waxis_tvalid	<=	1'b1	;
					// if(s_axis_tdata[31:16] == 16'h1818) begin 
						// st_sta			<=	s_axis_tlast ? ST_IDLE : TX_TIME ;
						// fifo_waxis_tdata<=	{s_axis_tdata[63:16],ptp_time_r[79:64]} ;
					// end
					// else  begin 
						st_sta			<=	s_axis_tlast ? ST_IDLE : ST_TRAN ;
					// end
				end
				else 
					fifo_waxis_tvalid	<= 1'b0;
			end
			TX_TIME : begin 
				if( s_axis_tvalid & s_axis_tready) begin 
					fifo_waxis_tdata	<=	ptp_time_r[63:0]	;
					fifo_waxis_tkeep	<=	s_axis_tkeep	;
					fifo_waxis_tlast	<=	s_axis_tlast	;
					fifo_waxis_tvalid	<=	1'b1	;
					st_sta				<=	s_axis_tlast ? ST_IDLE : ST_TRAN ;
				end
				else 
					fifo_waxis_tvalid	<= 1'b0;
			end
			ST_TRAN : begin 
				if( s_axis_tvalid & s_axis_tready) begin 
					fifo_waxis_tdata	<=s_axis_tdata;
					fifo_waxis_tkeep	<=	s_axis_tkeep	;
					fifo_waxis_tlast	<=	s_axis_tlast	;
					fifo_waxis_tvalid	<=	1'b1	;
					st_sta				<=	s_axis_tlast ? ST_IDLE : ST_TRAN ;
				end
				else 
					fifo_waxis_tvalid	<= 1'b0;
			end
			default : ;
		endcase
	end
end

//axis fifo 深度512 将满300

sync_axis_fifo u_sync_axis_fifo (
  .wr_rst_busy		(					),	// output wire wr_rst_busy
  .rd_rst_busy		(					),	// output wire rd_rst_busy
  .s_aclk			(i_clk				),	// input wire s_aclk
  .s_aresetn		(i_rstn				),	// input wire s_aresetn
  .s_axis_tvalid	(fifo_waxis_tvalid	),	// input wire s_axis_tvalid
  .s_axis_tready	(fifo_waxis_tready	),	// output wire s_axis_tready
  .s_axis_tdata		(fifo_waxis_tdata	),	// input wire [63 : 0] s_axis_tdata
  .s_axis_tkeep		(fifo_waxis_tkeep	),	// input wire [7 : 0] s_axis_tkeep
  .s_axis_tlast		(fifo_waxis_tlast	),	// input wire s_axis_tlast
  .m_axis_tvalid	(m_axis_tvalid		),	// output wire m_axis_tvalid
  .m_axis_tready	(m_axis_tready		),	// input wire m_axis_tready
  .m_axis_tdata		(m_axis_tdata		),	// output wire [63 : 0] m_axis_tdata
  .m_axis_tkeep		(m_axis_tkeep		),	// output wire [7 : 0] m_axis_tkeep
  .m_axis_tlast		(m_axis_tlast		),	// output wire m_axis_tlast
  .axis_prog_full	(axis_prog_full		)  // output wire axis_prog_full
);

assign s_axis_tready = ~axis_prog_full ;

endmodule
