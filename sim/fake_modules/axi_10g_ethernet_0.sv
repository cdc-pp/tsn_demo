

// IP VLNV: xilinx.com:ip:axi_10g_ethernet:3.1
// IP Revision: 10

`timescale 1ns/1ps

module axi_10g_ethernet_0 (
  tx_axis_aresetn,
  rx_axis_aresetn,
  tx_ifg_delay,
  dclk,
  txp,
  txn,
  rxp,
  rxn,
  signal_detect,
  tx_fault,
  tx_disable,
  pcspma_status,
  sim_speedup_control,
  rxrecclk_out,
  mac_tx_configuration_vector,
  mac_rx_configuration_vector,
  mac_status_vector,
  pcs_pma_configuration_vector,
  pcs_pma_status_vector,
  areset_coreclk,
  txusrclk,
  txusrclk2,
  txoutclk,
  txuserrdy,
  tx_resetdone,
  rx_resetdone,
  coreclk,
  areset,
  gttxreset,
  gtrxreset,
  qplllock,
  qplloutclk,
  qplloutrefclk,
  reset_counter_done,
  s_axis_tx_tdata,
  s_axis_tx_tkeep,
  s_axis_tx_tlast,
  s_axis_tx_tready,
  s_axis_tx_tuser,
  s_axis_tx_tvalid,
  s_axis_pause_tdata,
  s_axis_pause_tvalid,
  m_axis_rx_tdata,
  m_axis_rx_tkeep,
  m_axis_rx_tlast,
  m_axis_rx_tuser,
  m_axis_rx_tvalid,
  tx_statistics_valid,
  tx_statistics_vector,
  rx_statistics_valid,
  rx_statistics_vector
);


 input tx_axis_aresetn;
  input rx_axis_aresetn;
  input [7:0]tx_ifg_delay;
  input dclk;
  output txp;
  output txn;
  input rxp;
  input rxn;
  input signal_detect;
  input tx_fault;
  output tx_disable;
  output [7:0]pcspma_status;
  input sim_speedup_control;
  output rxrecclk_out;
  input [79:0]mac_tx_configuration_vector;
  input [79:0]mac_rx_configuration_vector;
  output [2:0]mac_status_vector;
  input [535:0]pcs_pma_configuration_vector;
  output [447:0]pcs_pma_status_vector;
  input areset_coreclk;
  input txusrclk;
  input txusrclk2;
  output txoutclk;
  input txuserrdy;
  output tx_resetdone;
  output rx_resetdone;
  input coreclk;
  input areset;
  input gttxreset;
  input gtrxreset;
  input qplllock;
  input qplloutclk;
  input qplloutrefclk;
  input reset_counter_done;
  input [63:0]s_axis_tx_tdata;
  input [7:0]s_axis_tx_tkeep;
  input s_axis_tx_tlast;
  output s_axis_tx_tready;
  input [0:0]s_axis_tx_tuser;
  input s_axis_tx_tvalid;
  input [15:0]s_axis_pause_tdata;
  input s_axis_pause_tvalid;
  output [63:0]m_axis_rx_tdata;
  output [7:0]m_axis_rx_tkeep;
  output m_axis_rx_tlast;
  output m_axis_rx_tuser;
  output m_axis_rx_tvalid;
  output tx_statistics_valid;
  output [25:0]tx_statistics_vector;
  output rx_statistics_valid;
  output [29:0]rx_statistics_vector;

reg resetdone;

assign txoutclk=coreclk;
assign tx_resetdone=resetdone;
assign rx_resetdone=resetdone;
assign pcspma_status[0]=1'b1;
assign mac_status_vector[1:0]=2'h0;


initial
begin
    resetdone=0;
    @(negedge areset);
    repeat(4) @(posedge coreclk);
    resetdone=1;
    repeat(4) @(posedge coreclk);
    resetdone=0;
    repeat(4) @(posedge coreclk);
    resetdone=1;
end

mac_intf mac_if(coreclk);

  //10Ge MAC+PHY IP to User Logic
  assign   m_axis_rx_tvalid= mac_if.rx_axis_tvalid;
  assign   m_axis_rx_tdata = mac_if.rx_axis_tdata;
  assign   m_axis_rx_tlast = mac_if.rx_axis_tlast;
  assign   m_axis_rx_tkeep = mac_if.rx_axis_tkeep;
  assign   m_axis_rx_tuser = mac_if.rx_axis_tuser;
  
  //User Logic to 10Ge MAC+PHY IP
  assign   s_axis_tx_tready      = mac_if.tx_axis_tready;
  assign   mac_if.tx_axis_tvalid = s_axis_tx_tvalid;
  assign   mac_if.tx_axis_tdata  = s_axis_tx_tdata;
  assign   mac_if.tx_axis_tlast  = s_axis_tx_tlast;
  assign   mac_if.tx_axis_tkeep  = s_axis_tx_tkeep;
  assign   mac_if.tx_axis_tuser  = s_axis_tx_tuser[0];

endmodule
