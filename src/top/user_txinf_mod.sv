`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/17 15:07:53
// Design Name:
// Module Name: user_txinf_mod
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

module user_txinf_mod(
input                       sys_clk,
input                       sys_rst,

udp_user_intf.source        udp_user_txinf,

input                       user_inf_txvalid,
input                       user_inf_txsof,
input                       user_inf_txeof,
input logic                 user_inf_txsop,
input logic                 user_inf_txeop,
input[27:0]                 user_inf_txlen,
input[15:0]                 user_inf_txrelen,
input[CAW:0]                user_inf_txchnl,
input[127:0]                user_inf_txdata,
output                      user_inf_txready
);

typedef enum logic[2:0]{
ST_IDLE,ST_HEAD,ST_DATA,ST_DONE
}state_t;

state_t                     st;
logic                       user_datfifo_pfull;
logic                       user_datfifo_full;
logic                       user_datfifo_empty;
logic                       user_datfifo_rden;
logic[127:0]                user_datfifo_rdata;
logic                       user_datfifo_tsop;
logic                       user_datfifo_tsop_d;
logic                       user_datfifo_teop;
logic                       user_datfifo_teop_d;
logic[15:0]                 user_datfifo_relen;
logic[27:0]                 pkt_len_cnt;
logic                       m_axis_pcie_tx_sof_d;

assign udp_user_txinf.udp_offset    = 0;
assign udp_user_txinf.udp_segid     = 0;
assign udp_user_txinf.udp_fraglen   = 0;
assign udp_user_txinf.udp_tsop      = user_datfifo_tsop_d & udp_user_txinf.udp_tvalid;
assign udp_user_txinf.udp_teop      = user_datfifo_teop_d & udp_user_txinf.udp_tvalid;
assign udp_user_txinf.udp_tsof      = (m_axis_pcie_tx_sof_d & udp_user_txinf.udp_tvalid);
assign user_datfifo_rden            = ((st== ST_HEAD) || (st == ST_DATA));

always @(posedge sys_clk)begin
    user_datfifo_tsop_d <= user_datfifo_tsop;
end

always @(posedge sys_clk)begin
    user_datfifo_teop_d <= user_datfifo_teop;
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        m_axis_pcie_tx_sof_d        <= 1'b1;
    end
    else begin
        if( udp_user_txinf.udp_tvalid )
            m_axis_pcie_tx_sof_d    <= udp_user_txinf.udp_teof;
        else
            m_axis_pcie_tx_sof_d    <= m_axis_pcie_tx_sof_d;
    end
end

always @(posedge sys_clk or posedge sys_rst) begin
    if(sys_rst)begin
        st <= ST_IDLE;
        pkt_len_cnt <= 28'b0;
        udp_user_txinf.udp_teof <= 1'b0;
        udp_user_txinf.udp_tvalid <= 1'b0;
        udp_user_txinf.udp_tdata <= 128'b0;
        udp_user_txinf.udp_tkeep <= 16'b0;
        udp_user_txinf.udp_length <= 16'b0;
        udp_user_txinf.udp_tchnl <= 16'b0;
        udp_user_txinf.udp_port <= 16'b0;
        udp_user_txinf.udp_ip <= 32'b0;
        udp_user_txinf.udp_pri <= 3'b0;
    end
    else begin
        case(st)
            ST_IDLE:
            begin
                pkt_len_cnt <= 28'd0;
                st <= ((user_datfifo_empty==1'b0) && (udp_user_txinf.udp_tready))? ST_HEAD : ST_IDLE;
                udp_user_txinf.udp_teof <= 1'b0;
                udp_user_txinf.udp_tvalid <= 1'b0;
            end
            ST_HEAD:
            begin
                st <= ST_DATA;
                pkt_len_cnt <= user_datfifo_rdata[23:0];

            //    udp_user_txinf.udp_length   <= user_datfifo_rdata[0 +: 20];
                udp_user_txinf.udp_length   <= user_datfifo_relen;
                udp_user_txinf.udp_pri      <= user_datfifo_rdata[26 +: 3];
                udp_user_txinf.udp_tchnl    <= user_datfifo_rdata[32 +: 16];
                udp_user_txinf.udp_port     <= user_datfifo_rdata[48 +: 16];
                udp_user_txinf.udp_ip       <= user_datfifo_rdata[64 +: 32];
            end
            ST_DATA:
            begin
                udp_user_txinf.udp_teof <= 1'b0;
                udp_user_txinf.udp_tvalid <= 1'b0;
                if(user_datfifo_empty==1'b0)begin
                    udp_user_txinf.udp_tvalid <= 1'b1;
                    udp_user_txinf.udp_tdata <= user_datfifo_rdata[127:0];
                    if( pkt_len_cnt <= 28'd16 )begin
                        st <= ST_DONE;
                        udp_user_txinf.udp_teof <= 1'b1;
                        case(pkt_len_cnt)
                            30'd1 : begin udp_user_txinf.udp_tkeep <= 16'h0001; end
                            30'd2 : begin udp_user_txinf.udp_tkeep <= 16'h0003; end
                            30'd3 : begin udp_user_txinf.udp_tkeep <= 16'h0007; end
                            30'd4 : begin udp_user_txinf.udp_tkeep <= 16'h000F; end
                            30'd5 : begin udp_user_txinf.udp_tkeep <= 16'h001F; end
                            30'd6 : begin udp_user_txinf.udp_tkeep <= 16'h003F; end
                            30'd7 : begin udp_user_txinf.udp_tkeep <= 16'h007F; end
                            30'd8 : begin udp_user_txinf.udp_tkeep <= 16'h00FF; end
                            30'd9 : begin udp_user_txinf.udp_tkeep <= 16'h01FF; end
                            30'd10: begin udp_user_txinf.udp_tkeep <= 16'h03FF; end
                            30'd11: begin udp_user_txinf.udp_tkeep <= 16'h07FF; end
                            30'd12: begin udp_user_txinf.udp_tkeep <= 16'h0FFF; end
                            30'd13: begin udp_user_txinf.udp_tkeep <= 16'h1FFF; end
                            30'd14: begin udp_user_txinf.udp_tkeep <= 16'h3FFF; end
                            30'd15: begin udp_user_txinf.udp_tkeep <= 16'h7FFF; end
                            30'd16: begin udp_user_txinf.udp_tkeep <= 16'hFFFF; end
                        endcase
                    end
                    else begin
                        st <= ST_DATA;
                        pkt_len_cnt <= (pkt_len_cnt - 30'd16);
                        udp_user_txinf.udp_teof     <= 1'b0;
                        udp_user_txinf.udp_tkeep   <= 16'hFFFF;
                    end
                end
            end
            ST_DONE:
            begin
                st <= ST_IDLE;
                pkt_len_cnt <= 28'd0;
                udp_user_txinf.udp_teof  <= 1'b0;
                udp_user_txinf.udp_tvalid   <= 1'b0;
                udp_user_txinf.udp_tkeep    <= 16'h00;
            end
        endcase
    end
end

//---------------------------------------------------------------------------------------------

assign user_inf_txready = (~user_datfifo_pfull);

//user_datfifo_tsop

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH       (146                        ),
    .READ_DATA_WIDTH        (146                        ),
    .FIFO_WRITE_DEPTH       (1024                       ),
    .PROG_FULL_THRESH       (256                        )
)u_user_datfifo_mod(
    .rst                    (sys_rst                    ),
    .clk                    (sys_clk                    ),
    .din                    ({
                                user_inf_txsop,
                                user_inf_txeop,
                                user_inf_txrelen,
                                user_inf_txdata
                            }            ),
    .wr_en                  (user_inf_txvalid           ),
    .rd_en                  (user_datfifo_rden          ),
    .dout                   ({
                                user_datfifo_tsop,
                                user_datfifo_teop,
                                user_datfifo_relen,
                                user_datfifo_rdata
                            }         ),
    .full                   (user_datfifo_full          ),
    .almost_full            (),
    .empty                  (user_datfifo_empty         ),
    .almost_empty           (),
    .prog_full              (user_datfifo_pfull         ),
    .rd_data_count          (),
    .wr_data_count          (),
    .wr_rst_busy            (),
    .rd_rst_busy            ()
);

`ifndef SIM_MOD
generate
if(0)begin
logic[31:0]                 user_inf_txcnt;

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        user_inf_txcnt <= 32'b0;
    end
    else begin
        if(user_inf_txvalid & user_inf_txready & user_inf_txeof)begin
            user_inf_txcnt <= user_inf_txcnt + 32'd1;
        end
        else begin
            user_inf_txcnt <= user_inf_txcnt;
        end
    end
end

ila_user_txinf_mod u_ila_user_txinf_mod(
    .clk(sys_clk),
    .probe0(
    {
        udp_user_txinf.udp_tready,
        user_inf_txvalid,
        user_inf_txsof,
        user_inf_txeof,
        user_inf_txsop,
        user_inf_txeop,
        user_inf_txlen,
        user_inf_txrelen,
        user_inf_txchnl,
        user_inf_txdata,
        user_inf_txready,
        st,
        user_datfifo_pfull,
        user_datfifo_full,
        user_datfifo_empty,
        user_datfifo_rden,
        pkt_len_cnt,
        user_inf_txcnt,
        udp_user_txinf.udp_tsop,
        udp_user_txinf.udp_teop,
        udp_user_txinf.udp_tsof,
        udp_user_txinf.udp_teof,
        udp_user_txinf.udp_tvalid,
        udp_user_txinf.udp_tdata
    }
    )
);
end
endgenerate
`endif

endmodule
