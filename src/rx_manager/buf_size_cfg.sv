`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/30 15:32:10
// Design Name: 
// Module Name: buf_size_cfg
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

import pci_pkg::*;

module buf_size_cfg(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,

    //间接寄存器地址配置
    output ext_reg                      o_ext_reg                  ,
    input  ext_reg                      i_ext_reg                  ,

    output logic [5:0]                  o0_buf_size                ,
    output logic [5:0]                  o3_buf_size                ,
    output logic [5:0]                  o5_buf_size                ,
    output logic [5:0]                  o6_buf_size                ,
    output logic [5:0]                  o7_buf_size                
);

//д
always @(posedge i_sys_clk)begin
    if(i_sys_rst == 1'b1) begin
	    o0_buf_size <= 'd1;
	    o3_buf_size <= 'd1;
	    o5_buf_size <= 'd16;
	    o6_buf_size <= 'd1;
	    o7_buf_size <= 'd1;
	end
	else if(i_ext_reg.exte_reg_wr == 1'b1 && i_ext_reg.exte_reg_rec == 1'b1 && i_ext_reg.exte_addr_valid == 1'b1) begin
	   case(i_ext_reg.exte_reg_addr)
	       16'hA000 : begin
                    o0_buf_size  <= i_ext_reg.exte_reg_data[5:0];
		   end
		   16'hA001 : begin
                    o3_buf_size  <= i_ext_reg.exte_reg_data[5:0];
		   end
	       16'hA002 : begin
                    o5_buf_size  <= i_ext_reg.exte_reg_data[5:0];
		   end
		   16'hA003 : begin
                    o6_buf_size  <= i_ext_reg.exte_reg_data[5:0];
           end 
		   16'hA004 : begin
                    o7_buf_size  <= i_ext_reg.exte_reg_data[5:0];
		   end
		   default :;
	   endcase
	end
	else begin
	    o0_buf_size <= o0_buf_size;
	    o3_buf_size <= o3_buf_size;
	    o5_buf_size <= o5_buf_size;
	    o6_buf_size <= o6_buf_size;
	    o7_buf_size <= o7_buf_size;
	end
end	
//读

always @(posedge i_sys_clk)begin
    if(i_sys_rst == 1'b1) begin
        o_ext_reg.exte_rdata            <= 'd0;
        o_ext_reg.exte_rdata_valid      <= 'd0;
    end else if(i_ext_reg.exte_reg_rd == 1'b1 && i_ext_reg.exte_reg_rec == 1'b1 && i_ext_reg.exte_reg_addr == 16'hA000 && i_ext_reg.exte_addr_valid == 1'b1) begin 
        o_ext_reg.exte_rdata            <= o0_buf_size;
        o_ext_reg.exte_rdata_valid      <= 'd1;
    end else if(i_ext_reg.exte_reg_rd == 1'b1 && i_ext_reg.exte_reg_rec == 1'b1 && i_ext_reg.exte_reg_addr == 16'hA001 && i_ext_reg.exte_addr_valid == 1'b1) begin 
        o_ext_reg.exte_rdata            <= o3_buf_size;
        o_ext_reg.exte_rdata_valid      <= 'd1;
    end else if(i_ext_reg.exte_reg_rd == 1'b1 && i_ext_reg.exte_reg_rec == 1'b1 && i_ext_reg.exte_reg_addr == 16'hA002 && i_ext_reg.exte_addr_valid == 1'b1) begin 
        o_ext_reg.exte_rdata            <= o5_buf_size;
        o_ext_reg.exte_rdata_valid      <= 'd1;
    end else if(i_ext_reg.exte_reg_rd == 1'b1 && i_ext_reg.exte_reg_rec == 1'b1 && i_ext_reg.exte_reg_addr == 16'hA003 && i_ext_reg.exte_addr_valid == 1'b1) begin 
        o_ext_reg.exte_rdata            <= o6_buf_size;
        o_ext_reg.exte_rdata_valid      <= 'd1;
    end else if(i_ext_reg.exte_reg_rd == 1'b1 && i_ext_reg.exte_reg_rec == 1'b1 && i_ext_reg.exte_reg_addr == 16'hA004 && i_ext_reg.exte_addr_valid == 1'b1) begin 
        o_ext_reg.exte_rdata            <= o7_buf_size;
        o_ext_reg.exte_rdata_valid      <= 'd1;
    end else begin 
        o_ext_reg.exte_rdata_valid      <= 'd0;
    end 
end 
endmodule
