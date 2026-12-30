interface mac_intf(input clk);

  //10Ge MAC+PHY IP to User Logic
  logic          rx_axis_tvalid;
  logic [63:0]   rx_axis_tdata;
  logic          rx_axis_tlast;
  logic [7:0]    rx_axis_tkeep;
  logic          rx_axis_tuser;
  
  //User Logic to 10Ge MAC+PHY IP
  logic          tx_axis_tready;
  logic          tx_axis_tvalid;
  logic [63:0]   tx_axis_tdata;
  logic          tx_axis_tlast;
  logic [7:0]    tx_axis_tkeep;
  logic          tx_axis_tuser;

  initial
  begin
        tx_axis_tready  = 1'b1;
        rx_axis_tvalid  = 1'h0;
        rx_axis_tdata   = 64'h0;
        rx_axis_tlast   = 1'h0;
        rx_axis_tkeep   = 8'h0;
        rx_axis_tuser   = 1'h0;
  end
endinterface
