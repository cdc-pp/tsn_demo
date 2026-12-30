`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/04/07 15:25:18
// Design Name:
// Module Name: chnl_cfgarp_mod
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


module chnl_cfgarp_mod(
input                       sys_clk,
input                       sys_rst,

input                       arp_chnl_wren,
input[8:0]                  arp_chnl_addr,
input[31:0]                 arp_chnl_write_ip,
input[47:0]                 arp_chnl_write_mac,
output logic[31:0]          arp_chnl_read_ip,
output logic[47:0]          arp_chnl_read_mac,

input[31:0]                 udp_dst_ip,
output logic[47:0]          udp_dst_mac,
input[31:0]                 udp_src_ip,
output logic[47:0]          udp_src_mac
);

logic[79:0]                 chnl_cfgarp_mac[0:255];

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        for(integer ii=0; ii<256; ii=ii+1)begin
            chnl_cfgarp_mac[ii] <= {48{1'b1}};
        end
    end
    else begin
        if(arp_chnl_wren)begin
            chnl_cfgarp_mac[arp_chnl_addr] <= {arp_chnl_write_ip,arp_chnl_write_mac};
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        arp_chnl_read_ip <= 32'b0;
        arp_chnl_read_mac <= 48'b0;
    end
    else begin
        arp_chnl_read_ip <= chnl_cfgarp_mac[arp_chnl_addr][48 +: 32];
        arp_chnl_read_mac <= chnl_cfgarp_mac[arp_chnl_addr][0 +: 48];
    end
end

always @(*)begin
    udp_dst_mac = {48{1'b1}};
    for(integer ii=0; ii<256; ii=ii+1)begin
        if( chnl_cfgarp_mac[ii][48 +: 32] == udp_dst_ip )begin
            udp_dst_mac = chnl_cfgarp_mac[ii][0 +: 48];
        end
    end
end

always @(*)begin
    udp_src_mac = {48{1'b1}};
    for(integer ii=0; ii<256; ii=ii+1)begin
        if(chnl_cfgarp_mac[ii][48 +: 32] == udp_src_ip)begin
            udp_src_mac = chnl_cfgarp_mac[ii][0 +: 48];
        end
    end
end

endmodule
