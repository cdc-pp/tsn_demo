`timescale 1ns/1ps
module clk_wiz_0 
 (
  // Clock out ports
  output        clk100mhz,
  output        clk10mhz,
  // Status and control signals
  input         reset,
  output        locked,
 // Clock in ports
  input         clk_in1
 );

 reg clk_100m;
 reg clk_10m;
 reg lock;

 assign locked=lock;
 assign clk100mhz=clk_100m;
 assign clk10mhz=clk_10m;

 initial
 begin
     lock=0;
     #100;
     lock=1;
 end

 initial
 begin
     clk_100m=0;
     @(posedge lock);
     forever
     begin
        #5;
        clk_100m=1;
        #5;
        clk_100m=0;
    end
 end

 initial
 begin
     clk_10m=0;
     @(posedge lock);
     forever
     begin
        #50;
        clk_10m=1;
        #50;
        clk_10m=0;
    end
 end

endmodule
