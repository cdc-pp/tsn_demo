`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2021/01/25 17:13:02
// Design Name: 
// Module Name: phy_mac_mod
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

import utils_func::*;
module phy_mac_mod(
input					coreclk,
input					sys_reset,
	
output					block_lock,
output            		core_ready,
input					pcs_loopback_sync,
input					dclk,	
output          		txp,
output            		txn,
input             		rxp,
input             		rxn,
	
input					resetdone_out,
output 					rxrecclk_out,  
input 					areset_coreclk,
input	 				txusrclk,
input 					txusrclk2,
output 					txoutclk,
input 					txuserrdy,
output 					tx_resetdone_int,
output 					rx_resetdone_int,
input 					gttxreset,
input 					gtrxreset,
input 					qplllock,
input 					qplloutclk,
input 					qplloutrefclk,
input 					reset_counter_done, 	
	
	
input [63:0]			s_axis_tx_tdata,
input [7:0]				s_axis_tx_tkeep,
input 					s_axis_tx_tlast,
output 					s_axis_tx_tready,
input [0:0]				s_axis_tx_tuser,
input 					s_axis_tx_tvalid,
output [63:0]			m_axis_rx_tdata,
output [7:0]			m_axis_rx_tkeep,
output 					m_axis_rx_tlast,
output 					m_axis_rx_tuser,
output 					m_axis_rx_tvalid
);
//synthesis translate_off
bit		[31:0]			tx_cnt0 ;
always @(posedge coreclk , negedge sys_reset) begin
	if (sys_reset) begin
		tx_cnt0 <= '0 ;
	end
	else if(s_axis_tx_tvalid &s_axis_tx_tlast& s_axis_tx_tready) begin 
		tx_cnt0	<=	tx_cnt0 + 1 ;
	end
end
//synthesis translate_on	

wire      [7:0]  	 	pcspma_status;
wire    [79 : 0]  		mac_tx_configuration_vector; 
wire    [79 : 0]  		mac_rx_configuration_vector;
wire   [2 : 0]    		mac_status_vector;
wire              		no_remote_and_local_faults;
reg       [1:0]   		resetdone_out_count = 2'b0;
wire              		resetdone_out_rising_edge;
reg               		resetdone_out_reg;
wire   [535 : 0]  		pcs_pma_configuration_vector; 
wire   [447 : 0]  		pcs_pma_status_vector;
wire	 [63:0]			m_axis_rx_tdata_1;
wire	 [7:0]			m_axis_rx_tkeep_1;
    
assign block_lock = pcspma_status[0];   
assign mac_tx_configuration_vector = {72'd0,1'b0,4'd0,1'b1,2'b10}; 
assign mac_rx_configuration_vector = {72'd0,1'b0,4'd0,1'b1,2'b10};
assign no_remote_and_local_faults = !mac_status_vector[0] && !mac_status_vector[1] ;
assign core_ready = block_lock && no_remote_and_local_faults && resetdone_out_count[1];
assign pcs_pma_configuration_vector = {425'd0,pcs_loopback_sync,110'd0};

assign m_axis_rx_tdata = reverse_8Byte(m_axis_rx_tdata_1);
assign m_axis_rx_tkeep = reverse_8b(m_axis_rx_tkeep_1);

assign resetdone_out_rising_edge  = resetdone_out & !resetdone_out_reg;
always @(posedge coreclk)
begin
	resetdone_out_reg <= resetdone_out;
end

always @(posedge coreclk)
begin
	if (sys_reset) begin
		resetdone_out_count <= 0;
	end
	else if (resetdone_out_rising_edge) begin
 		resetdone_out_count <= resetdone_out_count + 1;
 	end
end


axi_10g_ethernet_0 u_axi_10g_ethernet_0(
	.tx_axis_aresetn					(~sys_reset						), 
	.rx_axis_aresetn					(~sys_reset						), 
	.tx_ifg_delay						(8'd0							), 
	.dclk								(dclk							), 
	.txp								(txp							), 
	.txn								(txn							), 
	.rxp								(rxp							), 
	.rxn								(rxn							), 
	.signal_detect						(1'b1							), 
	.tx_fault							(1'b0							),	 
	.tx_disable							(), 
	.pcspma_status						(pcspma_status					), 
	.sim_speedup_control				(1'b0							), 
	.rxrecclk_out						(rxrecclk_out					), 
	.mac_tx_configuration_vector		(mac_tx_configuration_vector	), 
  	.mac_rx_configuration_vector		(mac_rx_configuration_vector	), 
	.mac_status_vector					(mac_status_vector				), 
	.pcs_pma_configuration_vector		(pcs_pma_configuration_vector	), 
	.pcs_pma_status_vector				(pcs_pma_status_vector			), 
	.areset_coreclk						(areset_coreclk					),
	//.areset_datapathclk_out				(), 
	.txusrclk							(txusrclk						), 
	.txusrclk2							(txusrclk2						), 
  	.txoutclk							(txoutclk						), 
	.txuserrdy							(txuserrdy						), 
	.tx_resetdone						(tx_resetdone_int				), 
	.rx_resetdone						(rx_resetdone_int				),
	.coreclk							(coreclk						), 
	.areset								(sys_reset						), 
	.gttxreset							(gttxreset						), 
	.gtrxreset							(gtrxreset						),
	.qplllock							(qplllock						), 
	.qplloutclk							(qplloutclk						), 
	.qplloutrefclk						(qplloutrefclk					), 
	.reset_counter_done					(reset_counter_done				),
	.s_axis_tx_tdata					(reverse_8Byte(s_axis_tx_tdata)	), 
	.s_axis_tx_tkeep					(reverse_8b(s_axis_tx_tkeep)	), 
	.s_axis_tx_tlast					(s_axis_tx_tlast				), 
	.s_axis_tx_tready					(s_axis_tx_tready				), 
	.s_axis_tx_tuser					(s_axis_tx_tuser				), 
	.s_axis_tx_tvalid					(s_axis_tx_tvalid				), 
	.s_axis_pause_tdata					(16'b0							), 
	.s_axis_pause_tvalid				(1'b0							), 
	.m_axis_rx_tdata					(m_axis_rx_tdata_1				), 
	.m_axis_rx_tkeep					(m_axis_rx_tkeep_1				), 
	.m_axis_rx_tlast					(m_axis_rx_tlast				), 
	.m_axis_rx_tuser					(m_axis_rx_tuser				), 
	.m_axis_rx_tvalid					(m_axis_rx_tvalid				), 
	.tx_statistics_valid				(), 
	.tx_statistics_vector				(), 
	.rx_statistics_valid				(), 
	.rx_statistics_vector				()
);  
endmodule
