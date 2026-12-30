`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/19 10:14:56
// Design Name:
// Module Name: clk_rst_mod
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


module clk_rst_mod(
input                   sys_clk_pad,
output  logic           locked,
output                  clk100mhz,
output                  clk10mhz,
output  logic           sys_rst
);

logic[15:0]             rst_dly_cnt;

always @(posedge clk100mhz or negedge locked)begin
    if(locked==1'b0)begin
        rst_dly_cnt <= 16'b0;
        sys_rst <= 1'b1;
    end
    else begin
        if(rst_dly_cnt == 16'd1000)begin
            rst_dly_cnt <= rst_dly_cnt;
            sys_rst <= 1'b0;
        end
        else begin
            rst_dly_cnt <= rst_dly_cnt + 16'b1;
            sys_rst <= 1'b1;
        end
    end
end

clk_wiz_0 u_clk_wiz_0(
    .clk100mhz          (clk100mhz          ),
    .clk10mhz          	(clk10mhz          	),
    .reset              (1'b0               ),
    .locked             (locked             ),
    .clk_in1            (sys_clk_pad        )
);

endmodule
