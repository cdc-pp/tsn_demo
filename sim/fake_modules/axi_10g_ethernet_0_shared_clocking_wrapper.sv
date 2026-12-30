`timescale 1ns/1ps
module axi_10g_ethernet_0_shared_clocking_wrapper  (
   input          reset,
   input          refclk_p,
   input          refclk_n,
   input          dclk,
   input          txoutclk,
   output         txoutclk_out,
   output         coreclk,
   output wire areset_coreclk,
   output         gttxreset,
   output         gtrxreset,
   output         txuserrdy,
   output         txusrclk,
   output         txusrclk2,
   output         reset_counter_done,
   output         qplllock_out,
   output         qplloutclk,
   output         qplloutrefclk
   );

reg core_clk;

assign qplllock_out=1'b1;
assign coreclk=core_clk;

initial
begin
    forever
    begin
        core_clk=0;
        #3.2;
        core_clk=1;
        #3.2;
    end
end
endmodule
