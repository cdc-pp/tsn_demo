`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2024/05/02 13:15:50
// Design Name:
// Module Name: udp_txpreps_mod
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

module udp_txpreps_mod #(
parameter IP_MTU = 1480,
parameter ILA_ENA = 0
)(
input                           sys_clk,
input                           sys_rst,

output[31:0]                    user_destip_inquire,
output                          user_destip_inqflag,
input[47:0]                     user_destip_mac,

output [8:0]                    info_tbl_addr,
output   [31:0]                 int_udp_tx_dstip,
output   [15:0]                 int_udp_tx_dstport,
output    [2:0]                 int_udp_tx_pri,
output   [15:0]                 int_udp_tx_len,
output [47:0]                   int_udp_tx_mac,

output                          udata_gfifo_rvld,
output[145:0]                   udata_gfifo_rdata,
output                          udata_gfifo_empty,
input                           udata_gfifo_rden,
output                          udata_infofifo_empty,
input                           udata_infofifo_rden,

// udp tx user inf
output                          udp_tx_ready,
input   [127:0]                 udp_tx_data,
input                           udp_tx_valid,
input                           udp_tx_sop,
input                           udp_tx_eop,
input                           udp_tx_sof,
input                           udp_tx_eof,
input   [15:0]                  udp_tx_keep,
input   [31:0]                  udp_tx_dstip,
input   [15:0]                  udp_tx_dstport,
input    [8:0]                  udp_tx_chnum,
input    [2:0]                  udp_tx_pri,
input   [15:0]                  udp_tx_len
);

localparam  ST_IDLE     = 3'd0;
localparam  ST_JLEN     = 3'd1;
localparam  ST_WDAT0    = 3'd2;
localparam  ST_WDAT1    = 3'd3;
localparam  ST_WDAT2    = 3'd4;
localparam  ST_DONE     = 3'd5;

reg[2:0]                    st;
wire                        udata_infifo_empty;
wire                        udata_infifo_pfull;
wire                        udata_gfifo_pfull;
wire                        udata_gfifo_full;
wire                        udata_infifo_full;
wire                        udata_infofifo_pfull;
reg                         udata_gfifo_wren;
reg[127:0]                  udata_gfifo_wdata;
reg                         udata_gfifo_wsof;
reg                         udata_gfifo_weof;
reg[15:0]                   udata_gfifo_tkeep;
wire                        udata_infifo_rvld;
wire                        udata_infifo_rden;
wire[127:0]                 udata_infifo_rdata;
wire                        udata_infifo_sop;
wire                        udata_infifo_eop;
wire[15:0]                  udata_infifo_tkeep;
reg[63:0]                   udata_infifo_rdbuf;
reg[7:0]                    udata_infifo_rdkeep;
reg                         udata_infifo_rdbuf_vld;
wire                        uinfo_infifo_rden;
wire                        uinfo_infifo_rvld;
wire                        uinfo_infifo_empty;
wire                        uinfo_infifo_pfull;
wire   [31:0]               udp_tx_dstip_w;
wire   [15:0]               udp_tx_dstport_w;
wire    [8:0]               udp_tx_chnum_w;
wire    [2:0]               udp_tx_pri_w;
wire   [15:0]               udp_tx_len_w;
reg[15:0]                   udata_gfifo_wcnt;
reg[15:0]                   udata_gfifo_wcnt_f;
reg[15:0]                   udp_pkt_remain_len;
reg[15:0]                   udp_pkt_cur_len;


function [4:0] count_ones_16b;
    input[15:0]     data;
    begin
        count_ones_16b = data[0] + data[1] + data[2] + data[3] + data[4] + data[5] + data[6] + data[7] + data[8] +
                                data[9] + data[10] + data[11] + data[12] + data[13] + data[14] + data[15];
    end
endfunction

always @(posedge sys_clk or posedge sys_rst)begin
    if( sys_rst )begin
        udata_gfifo_wcnt <= 16'b0;
    end
    else begin
        if( st == ST_IDLE )
            udata_gfifo_wcnt <= 16'b0;
        else if( udata_gfifo_wren )
            udata_gfifo_wcnt <= udata_gfifo_wcnt + count_ones_16b(udata_gfifo_tkeep);
        else
            udata_gfifo_wcnt <= udata_gfifo_wcnt;
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if( sys_rst )begin
        udata_gfifo_wcnt_f <= 16'b0;
    end
    else begin
        if( st == ST_JLEN )
            udata_gfifo_wcnt_f <= 16'b0;
        else if( udata_gfifo_wren )
            udata_gfifo_wcnt_f <= udata_gfifo_wcnt_f + count_ones_16b(udata_gfifo_tkeep);
        else
            udata_gfifo_wcnt_f <= udata_gfifo_wcnt_f;
    end
end

assign user_destip_inquire  = udp_tx_dstip_w;
assign user_destip_inqflag  = (udp_tx_sop && udp_tx_valid);
assign udp_tx_ready         = (~udata_infifo_pfull) & (~uinfo_infifo_pfull);

always @(posedge sys_clk or posedge sys_rst)begin
    if( sys_rst )begin
        udata_gfifo_wsof <= 1'b0;
    end
    else begin
        if( udata_gfifo_wren )
            udata_gfifo_wsof <= 1'b0;
        else if( (st == ST_IDLE) || (st == ST_JLEN) )
            udata_gfifo_wsof <= 1'b1;
        else
            udata_gfifo_wsof <= udata_gfifo_wsof;
    end
end

assign uinfo_infifo_rden = ( (udata_infifo_empty == 1'b0) && (uinfo_infifo_empty == 1'b0) && (st == ST_IDLE) );
assign udata_infifo_rden = ( (st == ST_WDAT0) || (st == ST_WDAT1) );

always @(posedge sys_clk or posedge sys_rst)begin
    if( sys_rst )begin
        st <= ST_IDLE;
        udata_gfifo_wren <= 1'b0;
        udata_gfifo_wdata <= 128'b0;
        udata_gfifo_weof <= 1'b0;
        udata_infifo_rdbuf <=  64'b0;
        udata_infifo_rdkeep <= 8'b0;
        udata_infifo_rdbuf_vld <= 1'b0;
        udata_gfifo_tkeep <= 16'b0;
        udp_pkt_remain_len <= 16'b0;
        udp_pkt_cur_len <= 16'b0;
    end
    else begin
        case(st)
            ST_IDLE:
            begin
                udata_infifo_rdbuf_vld <= 1'b0;
                udata_gfifo_weof <= 1'b0;
                udata_infifo_rdkeep <= 8'b0;
                if( (udata_infifo_empty == 1'b0) && (uinfo_infifo_empty == 1'b0) )begin
                    st <= ST_WDAT0;

                    if( udp_tx_len_w >= (IP_MTU - 16'd8) )begin
                        udp_pkt_cur_len <= (IP_MTU - 16'd8);
                        udp_pkt_remain_len <= (udp_tx_len_w - IP_MTU + 16'd8);
                    end
                    else begin
                        udp_pkt_cur_len <= udp_tx_len_w;
                        udp_pkt_remain_len <= 16'b0;
                    end
                end
            end
            ST_JLEN:
            begin
                udata_gfifo_tkeep <= 16'b0;
                udata_gfifo_wren <= 1'b0;
                udata_gfifo_weof <= 1'b0;
                if( udp_pkt_remain_len == 16'd0)begin
                    st <= ST_IDLE;
                end
                else begin
                    if( udata_infifo_rdbuf_vld )
                        st <= (udp_pkt_remain_len <= 16'd8)? ST_WDAT2 : ST_WDAT1;
                    else
                        st <= ST_WDAT0;
                end

                if( udp_pkt_remain_len >= IP_MTU )begin
                    udp_pkt_remain_len <= udp_pkt_remain_len - IP_MTU;
                    udp_pkt_cur_len <= IP_MTU;
                end
                else begin
                    udp_pkt_remain_len <= 16'd0;
                    udp_pkt_cur_len <= udp_pkt_remain_len;
                end
            end
            ST_WDAT0:
            begin
                udata_gfifo_wren <= 1'b0;
                udata_gfifo_weof <= 1'b0;
                if( udata_infifo_rvld )begin

                    udata_gfifo_wren <= 1'b1;
                    udata_gfifo_weof <= (udp_pkt_cur_len <= 16'd16);
                    st <= (udp_pkt_cur_len <= 16'd16)? ST_DONE : ST_WDAT0;

                    if( udp_pkt_cur_len >= 16'd16 )begin
                        udp_pkt_cur_len <= (udp_pkt_cur_len - 16'd16);
                        udata_gfifo_wdata <= udata_infifo_rdata[127:0];
                        udata_infifo_rdbuf <= 64'b0;
                        udata_infifo_rdbuf_vld <= 1'b0;
                        udata_gfifo_tkeep <= 16'hFFFF;
                    end
                    else begin
                        udp_pkt_cur_len <= 16'd0;
                        if( udp_pkt_remain_len == 16'b0 )begin
                            // last frame
                            udata_gfifo_wdata <= udata_infifo_rdata;
                            udata_infifo_rdbuf <= 64'b0;
                            udata_infifo_rdbuf_vld <= 1'b0;
                            udata_gfifo_tkeep <= udata_infifo_tkeep;
                        end
                        else begin
                            // must be 8Bytes
                            udata_gfifo_wdata <= {udata_infifo_rdata[127:64],64'b0};
                            udata_infifo_rdbuf <= udata_infifo_rdata[63:0];
                            udata_infifo_rdkeep <= udata_infifo_tkeep[7:0];
                            udata_infifo_rdbuf_vld <= 1'b1;
                            udata_gfifo_tkeep <= 16'hFF00;
                        end
                    end
                end
            end
            ST_WDAT1:
            begin
                udata_gfifo_wren <= 1'b0;
                udata_gfifo_weof <= 1'b0;
                if( udata_infifo_rvld )begin
                    udata_gfifo_wren <= 1'b1;
                    udata_gfifo_weof <= (udp_pkt_cur_len <= 16'd16);

                    if( udp_pkt_cur_len <= 16'd24 )
                        st <= (udp_pkt_cur_len <= 16'd16)? ST_DONE : ST_WDAT2;
                    else
                        st <= ST_WDAT1;

                    udp_pkt_cur_len <= (udp_pkt_cur_len >= 16'd16)? (udp_pkt_cur_len - 16'd16) : 16'b0;
                    udata_gfifo_wdata <= {udata_infifo_rdbuf[63:0],udata_infifo_rdata[127:64]};
                    udata_gfifo_tkeep <= {udata_infifo_rdkeep[7:0],udata_infifo_tkeep[15:8]};

                    udata_infifo_rdbuf <= udata_infifo_rdata[63:0];
                    udata_infifo_rdkeep <= udata_infifo_tkeep[7:0];
                    udata_infifo_rdbuf_vld <= 1'b1;
                end
            end
            ST_WDAT2:
            begin
                st <= ST_DONE;
                udata_infifo_rdbuf_vld <= 1'b0;
                udata_infifo_rdkeep <= 8'b0;
                udata_infifo_rdbuf <= 64'b0;
                udata_gfifo_wren <= 1'b1;
                udata_gfifo_weof <= 1'b1;
                udata_gfifo_wdata <= {udata_infifo_rdbuf[63:0],64'b0};
                udata_gfifo_tkeep <= {udata_infifo_rdkeep[7:0],8'b0};
            end
            ST_DONE:
            begin
                udata_gfifo_tkeep <= 16'b0;
                udata_gfifo_wren <= 1'b0;
                udata_gfifo_weof <= 1'b0;
                if( (udata_infofifo_pfull==1'b0) && (udata_gfifo_pfull==1'b0) )
                    st <= ST_JLEN;
                else
                    st <= ST_DONE;
            end
        endcase
    end
end

//-----------------------------------------------------------------------------------------------

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH       (146                        ),
    .READ_DATA_WIDTH        (146                        ),
    .FIFO_WRITE_DEPTH       (256                        ),
    .PROG_FULL_THRESH       (230                        )
)u_udata_infifo_mod(
    .rst                    (sys_rst                    ),
    .clk                    (sys_clk                    ),
    .din                    ({
                                udp_tx_eop,
                                udp_tx_sop,
                                udp_tx_keep,
                                udp_tx_data
                            }                           ),
    .wr_en                  (udp_tx_valid               ),
    .rd_en                  (udata_infifo_rden          ),
    .dout                   ({
                                udata_infifo_eop,
                                udata_infifo_sop,
                                udata_infifo_tkeep,
                                udata_infifo_rdata
                            }                           ),
    .full                   (udata_infifo_full          ),
    .almost_full            (),
    .empty                  (udata_infifo_empty         ),
    .almost_empty           (),
    .prog_full              (udata_infifo_pfull         ),
    .rd_data_count          (),
    .wr_data_count          (),
    .wr_rst_busy            (),
    .rd_rst_busy            ()
);

assign udata_infifo_rvld = (udata_infifo_rden && (udata_infifo_empty == 1'b0));

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH       (76                         ),
    .READ_DATA_WIDTH        (76                         ),
    .FIFO_WRITE_DEPTH       (256                        ),
    .PROG_FULL_THRESH       (230                        )
)u_uinfo_infofifo_mod(
    .rst                    (sys_rst                    ),
    .clk                    (sys_clk                    ),
    .din                    ({
                                udp_tx_dstip,
                                udp_tx_dstport,
                                udp_tx_pri,
                                udp_tx_len,
                                udp_tx_chnum
                            }                           ),
    .wr_en                  (udp_tx_sop && udp_tx_valid && (|udp_tx_len) ),
    .rd_en                  (uinfo_infifo_rden          ),
    .dout                   ({
                                udp_tx_dstip_w,
                                udp_tx_dstport_w,
                                udp_tx_pri_w,
                                udp_tx_len_w,
                                udp_tx_chnum_w
                            }                           ),
    .full                   (),
    .almost_full            (),
    .empty                  (uinfo_infifo_empty         ),
    .almost_empty           (),
    .prog_full              (uinfo_infifo_pfull         ),
    .rd_data_count          (),
    .wr_data_count          (),
    .wr_rst_busy            (),
    .rd_rst_busy            ()
);
assign uinfo_infifo_rvld = (uinfo_infifo_rden & (uinfo_infifo_empty==1'b0));

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH       (124                        ),
    .READ_DATA_WIDTH        (124                        ),
    .FIFO_WRITE_DEPTH       (256                        ),
    .PROG_FULL_THRESH       (230                        )
)u_udata_infofifo_mod(
    .rst                    (sys_rst                    ),
    .clk                    (sys_clk                    ),
    .din                    ({
                                user_destip_mac,
                                udp_tx_dstip_w,
                                udp_tx_dstport_w,
                                udp_tx_pri_w,
                                udp_tx_len_w,
                                udp_tx_chnum_w
                            }                           ),

    .wr_en                  (uinfo_infifo_rvld          ),
    .rd_en                  (udata_infofifo_rden        ),
    .dout                   ({
                                int_udp_tx_mac,
                                int_udp_tx_dstip,
                                int_udp_tx_dstport,
                                int_udp_tx_pri,
                                int_udp_tx_len,
                                info_tbl_addr
                            }                           ),
    .full                   (),
    .almost_full            (),
    .empty                  (udata_infofifo_empty       ),
    .almost_empty           (),
    .prog_full              (udata_infofifo_pfull       ),
    .rd_data_count          (),
    .wr_data_count          (),
    .wr_rst_busy            (),
    .rd_rst_busy            ()
);

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH       (146                        ),
    .READ_DATA_WIDTH        (146                        ),
    .FIFO_WRITE_DEPTH       (256                        ),
    .PROG_FULL_THRESH       (230                        )
)u_udata_gfifo_mod(
    .rst                    (sys_rst                    ),
    .clk                    (sys_clk                    ),
    .din                    ({
                                udata_gfifo_weof,
                                udata_gfifo_wsof,
                                udata_gfifo_tkeep,
                                udata_gfifo_wdata
                            }                           ),
    .wr_en                  (udata_gfifo_wren           ),
    .rd_en                  (udata_gfifo_rden           ),
    .dout                   (udata_gfifo_rdata          ),
    .full                   (udata_gfifo_full           ),
    .almost_full            (),
    .empty                  (udata_gfifo_empty          ),
    .almost_empty           (),
    .prog_full              (udata_gfifo_pfull          ),
    .rd_data_count          (),
    .wr_data_count          (),
    .wr_rst_busy            (),
    .rd_rst_busy            ()
);


assign udata_gfifo_rvld = (udata_gfifo_rden && (udata_gfifo_empty==1'b0));


endmodule
