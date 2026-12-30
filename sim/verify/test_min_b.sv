import eth_pkg::*;
module tbb;
  reg clk = 0;
  always #(5) clk = ~clk;
  mac_user_intf#(.DW(128),.UW(266)) s_axis_intf();
  mac_user_intf#(.DW(128),.UW(16)) m_axis_intf();
  initial begin
    @(posedge clk);
    s_axis_intf.tvalid = 1'b1;
    s_axis_intf.tlast  = 1'b1;
    s_axis_intf.tuser  = {ETH_INFO_BW{1'b0}};
    @(posedge clk);
    $display("drift tvalid=%0d tlast=%0d", s_axis_intf.tvalid, s_axis_intf.tlast);
    $finish;
  end
endmodule