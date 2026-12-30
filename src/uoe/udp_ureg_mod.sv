`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/18 13:42:20
// Design Name:
// Module Name: udp_ureg_mod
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

import pcie_declares::*;
import oc_crc_func::*;
import utils_func::*;

module udp_ureg_mod(
input                       sys_clk,
input                       sys_rst,

input logic                 llc_conf_wren,
input logic[19:0]           llc_conf_waddr,
input logic[31:0]           llc_conf_wdata,
input logic                 llc_conf_rden,
input logic[19:0]           llc_conf_raddr,
output logic [31:0]         llc_conf_rdata,
output logic                llc_conf_rvld,

output logic[47:0]          local_mac_porta,
output logic[47:0]          local_mac_portb,

output logic                arp_chnl_wren,
output logic[8:0]           arp_chnl_addr,
output logic[31:0]          arp_chnl_write_ip,
output logic[47:0]          arp_chnl_write_mac,
input logic[31:0]           arp_chnl_read_ip,
input logic[47:0]           arp_chnl_read_mac,

output  logic               cfg_chnl_wren,
output logic[8:0]           cfg_chnl_addr,
output logic[31:0]          cfg_chnl_write_srcip,
output logic[15:0]          cfg_chnl_write_srcport,
input[31:0]                 cfg_chnl_read_srcip,
input[15:0]                 cfg_chnl_read_srcport
);

logic[31:0]                 lb_test_reg;
logic                       info_wrflag_cfg;
logic                       info_wrflag_arp;


always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        lb_test_reg             <= 32'h5555_5555;
        cfg_chnl_wren           <= 1'b0;
        cfg_chnl_addr          <= 9'b0;
        cfg_chnl_write_srcip    <= 32'b0;
        cfg_chnl_write_srcport  <= 16'b0;
        info_wrflag_cfg         <= 1'b0;
        local_mac_porta         <= 48'hA10203040506;
        local_mac_portb         <= 48'h101112131415;

        info_wrflag_arp         <= 1'b0;
        arp_chnl_wren           <= 1'b0;
        arp_chnl_addr           <= 9'b0;
        arp_chnl_write_ip       <= 32'b0;
        arp_chnl_write_mac      <= 48'b0;
    end
    else begin
        cfg_chnl_wren <= 1'b0;
        arp_chnl_wren <= 1'b0;
        if(llc_conf_wren)begin
            case(llc_conf_waddr[15:0])
                16'h0000 : begin lb_test_reg <= llc_conf_wdata; end

                16'h0010 : begin local_mac_porta[31:0] <= llc_conf_wdata; end
                16'h0014 : begin local_mac_porta[47:32] <= llc_conf_wdata[15:0]; end

                16'h0018 : begin local_mac_portb[31:0] <= llc_conf_wdata; end
                16'h001C : begin local_mac_portb[47:32] <= llc_conf_wdata[15:0]; end

                16'h00B0 : begin cfg_chnl_write_srcip   <= llc_conf_wdata; end
                16'h00B4 : begin cfg_chnl_write_srcport <= llc_conf_wdata[15:0]; info_wrflag_cfg <= 1'b1; end
                16'h00C0 :
                begin
                    cfg_chnl_wren <= info_wrflag_cfg;
                    info_wrflag_cfg <= 1'b0;
                    cfg_chnl_addr <= llc_conf_wdata[8:0];
                end

                16'h00F0 : begin arp_chnl_write_ip <= llc_conf_wdata; end
                16'h00F4 : begin arp_chnl_write_mac[31:0] <= llc_conf_wdata; end
                16'h00F8 : begin arp_chnl_write_mac[47:32] <= llc_conf_wdata[15:0]; info_wrflag_arp <= 1'b1; end
                16'h00FC :
                begin
                    arp_chnl_wren <= info_wrflag_arp;
                    info_wrflag_arp <= 1'b0;
                    arp_chnl_addr <= llc_conf_wdata[8:0];
                end
            endcase
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        llc_conf_rvld <= 1'b0;
    end
    else begin
        llc_conf_rvld <= llc_conf_rden;
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        llc_conf_rdata <= 32'b0;
    end
    else begin
        if(llc_conf_rden)begin
            case(llc_conf_raddr[15:0])
                16'h0000 : begin llc_conf_rdata <= ~lb_test_reg; end

                16'h0010 : begin llc_conf_rdata <= local_mac_porta[31:0]; end
                16'h0014 : begin llc_conf_rdata <= {16'b0,local_mac_porta[47:32]}; end

                16'h0018 : begin llc_conf_rdata <= local_mac_portb[31:0]; end
                16'h001C : begin llc_conf_rdata <= {16'b0,local_mac_portb[47:32]}; end

                16'h00B0 : begin llc_conf_rdata <= cfg_chnl_read_srcip; end
                16'h00B4 : begin llc_conf_rdata <= cfg_chnl_read_srcport; end
                16'h00C0 : begin llc_conf_rdata <= {23'b0,cfg_chnl_addr}; end

                16'h00F0 : begin llc_conf_rdata <= arp_chnl_read_ip; end
                16'h00F4 : begin llc_conf_rdata <= arp_chnl_read_mac[31:0]; end
                16'h00F8 : begin llc_conf_rdata <= {16'b0,arp_chnl_read_mac[47:32]}; end
            endcase
        end
    end
end

endmodule
