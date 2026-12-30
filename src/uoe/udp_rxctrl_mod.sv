`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2024/05/02 16:13:09
// Design Name:
// Module Name: udp_rxctrl_mod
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

module udp_rxctrl_mod(
input                       sys_clk,
input                       sys_rst,

input                       uoe_count_clr,
output logic[63:0]          uoe_chnlrx_count,
output logic[63:0]          uoe_unpack_count,

output logic[31:0]          udp_rxpkt_dst_ip,
output logic[15:0]          udp_rxpkt_dst_port,
output logic                udp_rxpkt_query_req,
input logic[11:0]           udp_rxpkt_rchnl_code,
input logic                 udp_rxpkt_rchnl_hit,

udp_rxintf.source           udp_rx_out,
udp_rxintf.source           udp_user_seginf,

output logic                s_mac_axis_rx_tready,
input[127:0]                s_mac_axis_rx_tdata,
input[15:0]                 s_mac_axis_rx_tkeep,
input                       s_mac_axis_rx_tlast,
input[15:0]                 s_mac_axis_rx_tuser,
input                       s_mac_axis_rx_tvalid
);

logic                       len_clr;
logic[2:0]                  step;
logic[127:0]                mac_axis_rx_tdata_w;
logic[15:0]                 mac_axis_rx_tkeep_w;
logic                       mac_axis_rx_tlast_w;
logic[15:0]                 mac_axis_rx_tuser_w;
logic                       mac_axis_rx_tvalid_w;

logic                       udp_datfifo_rden;
logic                       udp_datfifo_empty;
logic                       udp_datfifo_full;
logic                       udp_datfifo_pfull;

logic                       udp_infofifo_wren;
logic[15:0]                 udp_infofifo_wdata;
logic                       udp_infofifo_rden;
logic[15:0]                 udp_infofifo_rdata;
logic                       udp_infofifo_empty;

udp_rxintf                  udp_rx_out_w();
udp_rxintf                  udp_user_seginf_w();

assign udp_rx_out.udp_tsop              = udp_rx_out_w.udp_tsop;
assign udp_rx_out.udp_teop              = udp_rx_out_w.udp_teop;
assign udp_rx_out.udp_tsof              = udp_rx_out_w.udp_tsof;
assign udp_rx_out.udp_teof              = udp_rx_out_w.udp_teof;
assign udp_rx_out.udp_tvalid            = udp_rx_out_w.udp_tvalid;
assign udp_rx_out.udp_tdata             = reverse_16Byte(udp_rx_out_w.udp_tdata);
assign udp_rx_out.udp_tkeep             = reverse_16b(udp_rx_out_w.udp_tkeep);
assign udp_rx_out_w.udp_tready          = udp_rx_out.udp_tready;

assign udp_rx_out.udp_tchnl             = udp_rx_out_w.udp_tchnl;
assign udp_rx_out.udp_sport             = udp_rx_out_w.udp_sport;
assign udp_rx_out.udp_sip               = udp_rx_out_w.udp_sip;
assign udp_rx_out.udp_dscp              = udp_rx_out_w.udp_dscp;
assign udp_rx_out.udp_length            = udp_rx_out_w.udp_length;
assign udp_rx_out.udp_fraglen           = udp_rx_out_w.udp_fraglen;
assign udp_rx_out.udp_offset            = udp_rx_out_w.udp_offset;
assign udp_rx_out.udp_segid             = udp_rx_out_w.udp_segid;
assign udp_rx_out.udp_netf             	= udp_rx_out_w.udp_netf;


assign udp_user_seginf.udp_tsop         = udp_user_seginf_w.udp_tsop;
assign udp_user_seginf.udp_teop         = udp_user_seginf_w.udp_teop;
assign udp_user_seginf.udp_tsof         = udp_user_seginf_w.udp_tsof;
assign udp_user_seginf.udp_teof         = udp_user_seginf_w.udp_teof;
assign udp_user_seginf.udp_tvalid       = udp_user_seginf_w.udp_tvalid;
assign udp_user_seginf.udp_tdata        = reverse_16Byte(udp_user_seginf_w.udp_tdata);
assign udp_user_seginf.udp_tkeep        = reverse_16b(udp_user_seginf_w.udp_tkeep);
assign udp_user_seginf_w.udp_tready     = udp_user_seginf.udp_tready;

assign udp_user_seginf.udp_tchnl        = udp_user_seginf_w.udp_tchnl;
assign udp_user_seginf.udp_sport        = udp_user_seginf_w.udp_sport;
assign udp_user_seginf.udp_sip          = udp_user_seginf_w.udp_sip;
assign udp_user_seginf.udp_dscp         = udp_user_seginf_w.udp_dscp;
assign udp_user_seginf.udp_length       =  udp_user_seginf_w.udp_length;
assign udp_user_seginf.udp_fraglen      =  udp_user_seginf_w.udp_fraglen;
assign udp_user_seginf.udp_offset       =  udp_user_seginf_w.udp_offset;
assign udp_user_seginf.udp_segid        =  udp_user_seginf_w.udp_segid;
assign udp_user_seginf.udp_netf        	=  udp_user_seginf_w.udp_netf;

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        uoe_chnlrx_count <= 64'b0;
    end
    else begin
        if(uoe_count_clr)begin
            uoe_chnlrx_count <= 64'b0;
        end
        else if(s_mac_axis_rx_tvalid & s_mac_axis_rx_tlast)begin
            uoe_chnlrx_count <= uoe_chnlrx_count + 1;
        end
        else begin
            uoe_chnlrx_count <= uoe_chnlrx_count;
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        uoe_unpack_count <= 64'b0;
    end
    else begin
        if(uoe_count_clr)begin
            uoe_unpack_count <= 64'b0;
        end
        else if(udp_rx_out.udp_teof & udp_rx_out.udp_tvalid)begin
            uoe_unpack_count <= uoe_unpack_count + 1;
        end
        else begin
            uoe_unpack_count <= uoe_unpack_count;
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        len_clr <= 1'b0;
    end
    else begin
        len_clr <= (s_mac_axis_rx_tvalid & s_mac_axis_rx_tlast);
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        udp_infofifo_wren   <= 1'b0;
        udp_infofifo_wdata  <= 16'b0;
    end
    else begin
        udp_infofifo_wren <= (s_mac_axis_rx_tvalid & s_mac_axis_rx_tlast);
        if( len_clr )begin
            udp_infofifo_wdata <= 16'b0;
        end
        else if(s_mac_axis_rx_tvalid)begin
            udp_infofifo_wdata <= udp_infofifo_wdata + count_ones_16b(s_mac_axis_rx_tkeep);
        end
    end
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        step <= 3'd0;
    end
    else begin
        case(step)
            3'd0: begin step <= (udp_infofifo_empty == 1'b0)? 3'd1 : 3'd0; end
            3'd1: begin step <= (mac_axis_rx_tlast_w & mac_axis_rx_tvalid_w)? 3'd2 : 3'd1; end
            default : begin step <= (step == 3'd4)? 3'd0 : (step + 3'd1); end
        endcase
    end
end

assign udp_datfifo_rden     = (step == 2'd1);
assign udp_infofifo_rden    = (mac_axis_rx_tlast_w & mac_axis_rx_tvalid_w);
assign mac_axis_rx_tvalid_w = ((udp_datfifo_empty==1'b0) && (step == 2'd1));

udp_unpack_mod u_udp_unpack_mod(
    .sys_clk                    (sys_clk                    ),
    .sys_rst                    (sys_rst                    ),

    .udp_rxpkt_dst_ip           (udp_rxpkt_dst_ip           ),
    .udp_rxpkt_dst_port         (udp_rxpkt_dst_port         ),
    .udp_rxpkt_query_req        (udp_rxpkt_query_req        ),
    .udp_rxpkt_rchnl_code       (udp_rxpkt_rchnl_code       ),
    .udp_rxpkt_rchnl_hit        (udp_rxpkt_rchnl_hit        ),

    .udp_rx_out                 (udp_rx_out_w               ),
    .udp_user_seginf            (udp_user_seginf_w          ),

    .s_mac_axis_rx_tdata        (mac_axis_rx_tdata_w        ),
    .s_mac_axis_rx_tkeep        (mac_axis_rx_tkeep_w        ),

    .s_mac_axis_rx_tlast        (mac_axis_rx_tlast_w & mac_axis_rx_tvalid_w       ),
    .s_mac_axis_rx_tuser        (mac_axis_rx_tuser_w        ),
    .s_mac_axis_rx_tlen         (udp_infofifo_rdata         ),
    .s_mac_axis_rx_tvalid       (mac_axis_rx_tvalid_w       )
);

assign s_mac_axis_rx_tready = ~udp_datfifo_pfull;
sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (161                        ),
    .READ_DATA_WIDTH            (161                        ),
    .FIFO_WRITE_DEPTH           (256                        ),
    .PROG_FULL_THRESH           (128                        )
)u_udp_datfifo_mod(
    .rst                        (sys_rst                    ),
    .clk                        (sys_clk                    ),
    .din                        ({
                                    s_mac_axis_rx_tlast,
                                    s_mac_axis_rx_tuser,
                                    s_mac_axis_rx_tkeep,
                                    s_mac_axis_rx_tdata
                                }),
    .wr_en                      (s_mac_axis_rx_tvalid       ),
    .rd_en                      (udp_datfifo_rden           ),
    .dout                       ({
                                    mac_axis_rx_tlast_w,
                                    mac_axis_rx_tuser_w,
                                    mac_axis_rx_tkeep_w,
                                    mac_axis_rx_tdata_w
                                }),
    .full                       (udp_datfifo_full           ),
    .almost_full                (),
    .empty                      (udp_datfifo_empty          ),
    .almost_empty               (),
    .prog_full                  (udp_datfifo_pfull          ),
    .rd_data_count              (),
    .wr_data_count              (),
    .wr_rst_busy                (),
    .rd_rst_busy                ()
);

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (16                         ),
    .READ_DATA_WIDTH            (16                         ),
    .FIFO_WRITE_DEPTH           (256                        ),
    .PROG_FULL_THRESH           (128                        )
)u_udp_infofifo_mod(
    .rst                        (sys_rst                    ),
    .clk                        (sys_clk                    ),
    .din                        (udp_infofifo_wdata         ),
    .wr_en                      (udp_infofifo_wren          ),
    .rd_en                      (udp_infofifo_rden          ),
    .dout                       (udp_infofifo_rdata         ),
    .full                       (),
    .almost_full                (),
    .empty                      (udp_infofifo_empty         ),
    .almost_empty               (),
    .prog_full                  (),
    .rd_data_count              (),
    .wr_data_count              (),
    .wr_rst_busy                (),
    .rd_rst_busy                ()
);


endmodule
