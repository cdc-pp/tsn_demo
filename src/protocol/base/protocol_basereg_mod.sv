`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/18 13:42:20
// Design Name:
// Module Name: protocol_basereg_mod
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

module protocol_basereg_mod#(
parameter                       ILA_ENA = 0
)(
input                           sys_clk                 ,
input                           sys_rst                 ,

input                           lb_pro_wren             ,
input           [15:0]          lb_pro_waddr            ,
input           [31:0]          lb_pro_wdata            ,
input                           lb_pro_rden             ,
input           [15:0]          lb_pro_raddr            ,
output  logic   [31:0]          lb_pro_rdata            ,
output  logic                   lb_pro_rvld             ,

output  logic   [47:0]          local_mac_porta         ,
output  logic   [47:0]          local_mac_portb         ,
output  logic   [31:0]          local_ip_porta          ,
output  logic   [31:0]          local_ip_portb          ,

output logic                    uoe_count_clr           ,
input logic[63:0]               uoe_chnltx_count        ,
input logic[63:0]               uoe_chnlrx_count        ,
input logic[63:0]               uoe_unpack_count        ,
input logic[63:0]               uoe_dis_count	        ,

output  logic                   cfg_port_chnl_wren      ,
output  logic   [15:0]          cfg_port_chnl_addr      ,
output  logic   [2:0]           cfg_port_chnl_write_pri ,
output  logic   [31:0]          cfg_port_chnl_write_txspeed,
output  logic   [3:0]           cfg_port_chnl_write_port,
input           [2:0]           cfg_port_chnl_read_pri  ,
input           [31:0]          cfg_port_chnl_read_txspeed,
input           [3:0]           cfg_port_chnl_read_port ,

output  logic                   cfg_chnl_wren           ,
output  logic   [23:0]          cfg_hash_waddr          ,
output  logic   [15:0]          cfg_chnl_waddr          ,
output  logic   [31:0]          cfg_chnl_write_srcip    ,
output  logic   [15:0]          cfg_chnl_write_srcport  ,

input           [15:0]          cfg_chnl_raddr          ,
input           [31:0]          cfg_chnl_read_srcip     ,
input           [15:0]          cfg_chnl_read_srcport   ,

output  logic                   arp_chnl_wren           ,
output  logic   [15:0]          arp_chnl_addr           ,
output  logic   [31:0]          arp_chnl_write_ip       ,
output  logic   [47:0]          arp_chnl_write_mac      ,
input           [31:0]          arp_chnl_read_ip        ,
input           [47:0]          arp_chnl_read_mac       ,

input           [63:0]          rtc_time                ,   //logic time
input           [63:0]          rtc_framtx_count        ,   //rtc_framtx_count
input           [63:0]          rtc_framrx_count        ,   //rtc_framrx_count
output  logic                   rtc_cfg_en              ,   //1:enable
output  logic   [1:0]           rtc_cfg_master          ,   //0:client 1:server 2:backup server
output  logic                   rtc_cfg_time_en         ,   //1:rtc_cfg_time valid
output  logic   [63:0]          rtc_cfg_time            ,   //server rtc_cfg_time
output  logic   [31:0]          rtc_cfg_txgap           ,   //ms
output  logic   [31:0]          rtc_cfg_rxtimeout           //ms
);

logic           [31:0]          lb_test_reg;
logic[3:0]                      lb_pro_rden_dly;

logic           [2:0]           cfg_chnl_flag ;
logic           [2:0]           arp_chnl_flag ;
logic           [2:0]           port_chnl_flag;

`ifndef SIM_MOD
generate
if(0)begin
ila_protocol_basereg_mod u_ila_protocol_basereg_mod(
    .clk(sys_clk),
    .probe0(
    {
        cfg_chnl_write_srcip,
        cfg_chnl_wren,
        cfg_chnl_waddr,
        cfg_hash_waddr,
        cfg_chnl_write_srcport,
        cfg_chnl_read_srcip,
        cfg_chnl_read_srcport,
        lb_pro_wren,
        lb_pro_waddr,
        lb_pro_wdata,
        lb_pro_rden,
        lb_pro_raddr,
        lb_pro_rdata,
        lb_pro_rvld
    }
    )
);
end
endgenerate
`endif

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        lb_test_reg             <= 32'h5555_5555;
        local_mac_porta         <= 48'h0;
        local_mac_portb         <= 48'h0;
        local_ip_porta          <= 32'h0;
        local_ip_portb          <= 32'h0;
        cfg_chnl_wren           <= 1'b0;
        cfg_chnl_waddr          <= 16'b0;
        cfg_hash_waddr          <= 24'h0;
        cfg_port_chnl_write_pri      <= 3'b0;
        cfg_chnl_write_srcip    <= 32'b0;
        cfg_chnl_write_srcport  <= 16'b0;
        cfg_port_chnl_write_txspeed  <= 16'b0;

        arp_chnl_wren           <= 1'b0;
        arp_chnl_addr           <= 16'b0;
        arp_chnl_write_ip       <= 32'b0;
        arp_chnl_write_mac      <= 48'b0;

        cfg_chnl_flag           <= '0 ;
        arp_chnl_flag           <= '0 ;

        rtc_cfg_en              <= 1'b0;
        rtc_cfg_master          <= 2'b0;
        rtc_cfg_time_en         <= 1'b0;
        rtc_cfg_time            <= 64'd0;
        rtc_cfg_txgap           <= 32'd125000;
        rtc_cfg_rxtimeout       <= 32'd250000;

        port_chnl_flag          <= 3'b0;
        cfg_port_chnl_wren      <= 1'b0;
        cfg_port_chnl_addr      <= 16'b0;
        cfg_port_chnl_write_port<= 4'b0;

        uoe_count_clr           <= 1'b0;
    end
    else begin
        cfg_chnl_wren           <= 1'b0;
        arp_chnl_wren           <= 1'b0;
        rtc_cfg_time_en         <= 1'b0;
        cfg_port_chnl_wren      <= 1'b0;
        if(lb_pro_wren)begin
            case(lb_pro_waddr[15:0])
                16'h0000 : begin lb_test_reg                <= lb_pro_wdata; end
                16'h0010 : begin local_mac_porta[31:0]      <= lb_pro_wdata[31:0]; end
                16'h0014 : begin local_mac_porta[47:32]     <= lb_pro_wdata[15:0]; end
                16'h0018 : begin local_mac_portb[31:0]      <= lb_pro_wdata[31:0]; end
                16'h001C : begin local_mac_portb[47:32]     <= lb_pro_wdata[15:0]; end
                16'h0020 : begin local_ip_porta             <= lb_pro_wdata[31:0]; end
                16'h0024 : begin local_ip_portb             <= lb_pro_wdata[31:0]; end

                16'h0040 : begin cfg_port_chnl_write_pri    <= lb_pro_wdata[2:0]    ; port_chnl_flag[0] <= 1'b1;end
                16'h0044 : begin cfg_port_chnl_write_txspeed<= lb_pro_wdata         ; port_chnl_flag[1] <= 1'b1;end
                16'h0048 : begin cfg_port_chnl_write_port   <= lb_pro_wdata[3:0]    ; port_chnl_flag[2] <= 1'b1;end
                16'h004C : begin
                                cfg_port_chnl_wren          <= |port_chnl_flag;
                                port_chnl_flag              <= 3'b0;
                                cfg_port_chnl_addr          <= lb_pro_wdata[15:0];
                           end

                16'h00B0 : begin cfg_chnl_write_srcip       <= lb_pro_wdata         ; cfg_chnl_flag[0] <= 1'b1 ;  end
                16'h00B4 : begin cfg_chnl_write_srcport     <= lb_pro_wdata[15:0]   ; cfg_chnl_flag[1] <= 1'b1 ;  end
                16'h00BC : begin cfg_chnl_waddr             <= lb_pro_wdata[15:0]   ; cfg_chnl_flag[2] <= 1'b1 ;  end
                16'h00C0 : begin
                                cfg_chnl_wren   <= |cfg_chnl_flag ;
                                cfg_chnl_flag   <= '0 ;
                                cfg_hash_waddr  <= lb_pro_wdata[23:0];
                           end
                16'h00F0 : begin arp_chnl_write_ip          <= lb_pro_wdata[31:0]; arp_chnl_flag[0]<= 1 ; end
                16'h00F4 : begin arp_chnl_write_mac[31:0]   <= lb_pro_wdata[31:0]; arp_chnl_flag[1]<= 1 ; end
                16'h00F8 : begin arp_chnl_write_mac[47:32]  <= lb_pro_wdata[15:0]; arp_chnl_flag[2]<= 1 ; end
                16'h00FC : begin
                                arp_chnl_wren   <= |arp_chnl_flag;
                                arp_chnl_flag   <= '0 ;
                                arp_chnl_addr   <= lb_pro_wdata[15:0];
                           end
                16'h0118 : begin uoe_count_clr <= lb_pro_wdata[0]; end

                16'h1000: begin rtc_cfg_en          <= lb_pro_wdata[0];     end
                16'h1004: begin rtc_cfg_master      <= lb_pro_wdata[1:0];   end
                16'h1008: begin rtc_cfg_time[31:0]  <= lb_pro_wdata;        end
                16'h100C: begin rtc_cfg_time[63:32] <= lb_pro_wdata;
                                rtc_cfg_time_en     <= 1'b1;
                           end
                16'h1010: begin rtc_cfg_txgap       <= lb_pro_wdata;        end
                16'h1014: begin rtc_cfg_rxtimeout   <= lb_pro_wdata;        end
            endcase
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        lb_pro_rden_dly <= 4'd0;
    end
    else begin
        lb_pro_rden_dly <= {lb_pro_rden_dly[2:0],lb_pro_rden};
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        lb_pro_rvld <= 1'b0;
    end
    else begin
        lb_pro_rvld <= lb_pro_rden_dly[3];
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        lb_pro_rdata <= 32'b0;
    end
    else begin
        if(lb_pro_rden)begin
            case(lb_pro_raddr[15:0])
                16'h0000 : begin lb_pro_rdata <= ~lb_test_reg;end

                16'h0010 : begin lb_pro_rdata <= local_mac_porta[31:0]; end
                16'h0014 : begin lb_pro_rdata <= {16'b0,local_mac_porta[47:32]}; end
                16'h0018 : begin lb_pro_rdata <= local_mac_portb[31:0]; end
                16'h001C : begin lb_pro_rdata <= {16'b0,local_mac_portb[47:32]}; end
                16'h0020 : begin lb_pro_rdata <= local_ip_porta; end
                16'h0024 : begin lb_pro_rdata <= local_ip_portb; end

                16'h0040 : begin lb_pro_rdata <= {29'b0,cfg_port_chnl_read_pri};end
                16'h0044 : begin lb_pro_rdata <= cfg_port_chnl_read_txspeed ;end
                16'h0048 : begin lb_pro_rdata <= {28'b0,cfg_port_chnl_read_port};end
                16'h004C : begin lb_pro_rdata <= {16'b0,cfg_port_chnl_addr}; end

                16'h00B0 : begin lb_pro_rdata <= cfg_chnl_read_srcip; end
                16'h00B4 : begin lb_pro_rdata <= cfg_chnl_read_srcport; end
                16'h00BC : begin lb_pro_rdata <= {16'd0,cfg_chnl_raddr }; end
                16'h00C0 : begin lb_pro_rdata <= {8'd0,cfg_hash_waddr}; end

                16'h00F0 : begin lb_pro_rdata <= arp_chnl_read_ip; end
                16'h00F4 : begin lb_pro_rdata <= arp_chnl_read_mac[31:0]; end
                16'h00F8 : begin lb_pro_rdata <= {16'b0,arp_chnl_read_mac[47:32]}; end
                16'h00FC : begin lb_pro_rdata <= {16'b0,arp_chnl_addr}; end

                16'h0100 : begin lb_pro_rdata <= uoe_chnltx_count[31:0];end
                16'h0104 : begin lb_pro_rdata <= uoe_chnltx_count[63:32];end
                16'h0108 : begin lb_pro_rdata <= uoe_chnlrx_count[31:0];end
                16'h010c : begin lb_pro_rdata <= uoe_chnlrx_count[63:32];end
                16'h0110 : begin lb_pro_rdata <= uoe_unpack_count[31:0];end
                16'h0114 : begin lb_pro_rdata <= uoe_unpack_count[63:32];end
                16'h0118 : begin lb_pro_rdata <= {31'b0,uoe_count_clr};end
                16'h0120 : begin lb_pro_rdata <= uoe_dis_count[31:0];end
                16'h0124 : begin lb_pro_rdata <= uoe_dis_count[63:32];end				

                16'h1000: begin lb_pro_rdata  <= {31'd0,rtc_cfg_en};end
                16'h1004: begin lb_pro_rdata  <= {30'd0,rtc_cfg_master};end
                16'h1008: begin lb_pro_rdata  <= rtc_cfg_time[31:0];end
                16'h100C: begin lb_pro_rdata  <= rtc_cfg_time[63:32];end
                16'h1010: begin lb_pro_rdata  <= rtc_cfg_txgap;end
                16'h1014: begin lb_pro_rdata  <= rtc_cfg_rxtimeout;end
                16'h1018: begin lb_pro_rdata  <= rtc_time[31:0];end
                16'h101C: begin lb_pro_rdata  <= rtc_time[63:32];end

                16'h1100: begin lb_pro_rdata  <= rtc_framtx_count[31:0];end
                16'h1104: begin lb_pro_rdata  <= rtc_framtx_count[63:32];end
                16'h1108: begin lb_pro_rdata  <= rtc_framrx_count[31:0];end
                16'h110C: begin lb_pro_rdata  <= rtc_framrx_count[63:32];end
                default:begin lb_pro_rdata <= 32'hb5b5b5b5;end
            endcase
        end
    end
end

endmodule
