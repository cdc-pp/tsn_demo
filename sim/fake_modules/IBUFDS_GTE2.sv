`timescale 1ns/1ps

module IBUFDS_GTE2(
output      O,
output      ODIV2,
input       CEB,
input       I,
input       IB
);

assign ODIV2    = 1'b0;
assign O        = I;

endmodule

