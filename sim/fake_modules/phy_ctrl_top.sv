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

reg resetdone;

assign phy_resetdone_out=resetdone;
assign phy_core_status[0]=1'b1;


initial
begin
    resetdone=0;
    @(negedge sys_rst);
    repeat(4) @(posedge refclk);
    resetdone=1;
    repeat(4) @(posedge refclk);
    resetdone=0;
    repeat(4) @(posedge refclk);
    resetdone=1;
end


  xgmii_intf xgmii_if(refclk);

//   assign xgmii_rxd=xgmii_if.txd;
//   assign xgmii_rxc=xgmii_if.txc;
  assign xgmii_rxd=xgmii_txd;
  assign xgmii_rxc=xgmii_txc;

//   assign xgmii_if.rxd=xgmii_txd;
//   assign xgmii_if.rxc=xgmii_txc;

endmodule
