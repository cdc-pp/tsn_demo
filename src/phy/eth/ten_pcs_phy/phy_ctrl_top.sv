`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2024/03/07 09:31:42
// Design Name: 
// Module Name: phy_ctrl_top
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


module phy_ctrl_top (
	input					phy_dclk,
	input					sys_rst,
	
	// output					core_clk,
	input  [63 : 0]			xgmii_txd,
	input  [7 : 0] 			xgmii_txc,
	output [63 : 0]			xgmii_rxd,
	output [7 : 0] 			xgmii_rxc,
	output          		phy_resetdone_out,
	output [7:0]    		phy_core_status,
	
	input					sim_speedup_control,
	// input          			phy_refclk_p,
	// input          			phy_refclk_n,
	input 					refclk,
	input 					qplllock,
	input 					qplloutclk,
	input 					qplloutrefclk,
	output         			phy_txp,
	output         			phy_txn,
	input          			phy_rxp,
	input          			phy_rxn
);

wire[535:0]   			configuration_vector;
wire		 			pma_loopback;
wire		 			pma_reset;
wire		 			global_tx_disable;
wire		 			pcs_loopback;
wire		 			pcs_reset;
wire [57:0] 			test_patt_a_b;
wire		 			data_patt_sel;
wire		 			test_patt_sel;
wire		 			rx_test_patt_en;
wire		 			tx_test_patt_en;
wire		 			prbs31_tx_en;
wire		 			prbs31_rx_en;
wire		 			set_pma_link_status;
wire		 			set_pcs_link_status;
wire		 			clear_pcs_status2;
wire		 			clear_test_patt_err_count;



assign pma_loopback = 1'b0;
assign pma_reset = 1'b0;
assign global_tx_disable = 1'b0;
assign pcs_loopback = 1'b0;
assign pcs_reset = 1'b0;
assign test_patt_a_b = 58'b0;
assign data_patt_sel = 1'b0;
assign test_patt_sel = 1'b0;
assign rx_test_patt_en = 1'b0;
assign tx_test_patt_en = 1'b0;
assign prbs31_tx_en = 1'b0;
assign prbs31_rx_en = 1'b0;
assign set_pma_link_status = 1'b0;
assign set_pcs_link_status = 1'b0;
assign clear_pcs_status2 = 1'b0;
assign clear_test_patt_err_count = 1'b0;

assign configuration_vector[0]   = pma_loopback;
assign configuration_vector[14:1] = 0;
assign configuration_vector[15]  = pma_reset;
assign configuration_vector[16]  = global_tx_disable;
assign configuration_vector[79:17] = 0;
assign configuration_vector[83:80] = 0;
assign configuration_vector[109:84] = 0;
assign configuration_vector[110] = pcs_loopback;
assign configuration_vector[111] = pcs_reset;
assign configuration_vector[169:112] = test_patt_a_b;
assign configuration_vector[175:170] = 0;
assign configuration_vector[233:176] = test_patt_a_b;
assign configuration_vector[239:234] = 0;
assign configuration_vector[240] = data_patt_sel;
assign configuration_vector[241] = test_patt_sel;
assign configuration_vector[242] = rx_test_patt_en;
assign configuration_vector[243] = tx_test_patt_en;
assign configuration_vector[244] = prbs31_tx_en;
assign configuration_vector[245] = prbs31_rx_en;
assign configuration_vector[269:246] = 0;
assign configuration_vector[271:270] = 0;
assign configuration_vector[383:272] = 0;
assign configuration_vector[399:384] = 16'h4C4B;
assign configuration_vector[511:400] = 0;
assign configuration_vector[512] = set_pma_link_status;
assign configuration_vector[515:513] = 0;
assign configuration_vector[516] = set_pcs_link_status;
assign configuration_vector[517] = 0;
assign configuration_vector[518] = clear_pcs_status2;
assign configuration_vector[519] = clear_test_patt_err_count;
assign configuration_vector[535:520] = 0;

ten_gig_eth_pcs_pma_0_support u_ten_gig_phy_mod(
	// .refclk_p						(phy_refclk_p					),
	// .refclk_n						(phy_refclk_n					),
	.refclk							(refclk							),
	.qplllock						(qplllock						),
	.qplloutclk						(qplloutclk						),
	.qplloutrefclk					(qplloutrefclk					),
	.dclk							(phy_dclk						),
	// .coreclk_out					(core_clk						),
	.reset							(sys_rst						),
	.sim_speedup_control			(sim_speedup_control			),
	.qplloutclk_out					(),
	.qplloutrefclk_out				(),
	.qplllock_out					(),
	.areset_datapathclk_out			(),
	.txusrclk_out					(),
	.txusrclk2_out					(),
	.gttxreset_out					(),
	.gtrxreset_out					(),
	.txuserrdy_out					(),
	.rxrecclk_out					(),
	.reset_counter_done_out			(),
	.xgmii_txd						(xgmii_txd						),
	.xgmii_txc						(xgmii_txc						),
	.xgmii_rxd						(xgmii_rxd						),
	.xgmii_rxc						(xgmii_rxc						),
	.txp							(phy_txp						),
	.txn							(phy_txn						),
	.rxp							(phy_rxp						),
	.rxn							(phy_rxn						),
	.configuration_vector			(configuration_vector			),
	.status_vector					(),
	.core_status					(phy_core_status				),
	.resetdone_out					(phy_resetdone_out				),
	.signal_detect					(1'b1							),
	.tx_fault						(1'b0							),
	.pma_pmd_type					(3'b101							),
	.tx_disable						()
);	

	
	
endmodule
