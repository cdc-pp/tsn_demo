`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/17 15:08:07
// Design Name:
// Module Name: user_rxinf_mod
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

module user_rxinf_mod(
input                       sys_clk,
input                       sys_rst,

udp_user_intf.sink          udp_user_rxinf,

input                       user_inf_rxready,
output logic                user_inf_rxvalid,
output logic                user_inf_rxsof,
output logic                user_inf_rxeof,
output logic[27:0]          user_inf_rxlen,
output logic[15:0]          user_inf_rxchnl,
output logic[127:0]         user_inf_rxdata
);

typedef enum logic[1:0]{
    ST_IDLE,
    ST_WDAT,
    ST_DISC
}state_t;

state_t                     st;
logic  [127:0]              pcie_rx_tdata;
logic                       pcie_rx_tvalid;
logic[127:0]                pcie_rxhdr_data;
logic[1:0]                  tready_dis_flag;
logic[19:0]                 pkt_len_cnt;
logic[31:0]                 pkt_disc_cnt;
logic[5:0]                  pkt_tmout_cnt;
logic[3:0]                  pkt_4kpage_count;

logic                       user_inf_rxvalid_d;
logic                       user_inf_rxsof_d;
logic                       user_inf_rxeof_d;
logic[27:0]                 user_inf_rxlen_d;
logic[15:0]                 user_inf_rxchnl_d;
logic[127:0]                user_inf_rxdata_d;

assign pkt_4kpage_count     = udp_user_rxinf.udp_length[12 +: 4];

assign udp_user_rxinf.udp_tready    = (|tready_dis_flag)? 1'b0 : 1'b1;
assign pcie_rxhdr_data[0 +: 32]     = {udp_user_rxinf.udp_tsop,udp_user_rxinf.udp_teop,1'b0,udp_user_rxinf.udp_pri[2:0],6'b0,pkt_4kpage_count,udp_user_rxinf.udp_fraglen[15:0]};
assign pcie_rxhdr_data[32 +: 32]    = {udp_user_rxinf.udp_port,udp_user_rxinf.udp_tchnl[15:0]};
assign pcie_rxhdr_data[64 +: 32]    = udp_user_rxinf.udp_ip[31:0];
assign pcie_rxhdr_data[96 +: 32]    = {udp_user_rxinf.udp_segid,udp_user_rxinf.udp_offset};

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        tready_dis_flag <= 2'b00;
    end
    else begin
        tready_dis_flag <= {tready_dis_flag[0],(udp_user_rxinf.udp_tvalid & udp_user_rxinf.udp_teof)};
    end
end

always @(posedge sys_clk)begin
    pcie_rx_tdata   <= udp_user_rxinf.udp_tdata;
    pcie_rx_tvalid  <= udp_user_rxinf.udp_tvalid & udp_user_rxinf.udp_tready;
end

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        user_inf_rxvalid_d <= 1'b0;
        user_inf_rxsof_d <= 1'b0;
        user_inf_rxeof_d <= 1'b0;
        user_inf_rxlen_d <= 28'b0;
        user_inf_rxchnl_d <= 16'b0;
        user_inf_rxdata_d <= 128'b0;
        pkt_len_cnt <= 28'd0;
        pkt_disc_cnt <= 32'd0;
        pkt_tmout_cnt <= 6'd0;
        st <= ST_IDLE;
    end
    else begin
        case(st)
            ST_IDLE:
            begin
                user_inf_rxeof_d <= 1'b0;
                pkt_tmout_cnt <= 6'd0;
                if(udp_user_rxinf.udp_tvalid & udp_user_rxinf.udp_tsof & udp_user_rxinf.udp_tready)begin

                    pkt_len_cnt <= udp_user_rxinf.udp_fraglen[15:4] + (|udp_user_rxinf.udp_fraglen[3:0]);
                    if(udp_user_rxinf.udp_fraglen > 28'd2048)begin
                        st <= ST_DISC;
                        user_inf_rxvalid_d <= 1'b0;
                        user_inf_rxsof_d <= 1'b0;
                    end
                    else begin
                        st <= ST_WDAT;
                        user_inf_rxvalid_d <= 1'b1;
                        user_inf_rxsof_d <= 1'b1;
                    end
                    user_inf_rxlen_d <= udp_user_rxinf.udp_fraglen[15:4] + (|udp_user_rxinf.udp_fraglen[3:0]) + 1;
                    user_inf_rxchnl_d <= udp_user_rxinf.udp_tchnl;
                    user_inf_rxdata_d <= pcie_rxhdr_data;
                end
                else begin
                    st <= ST_IDLE;
                    pkt_len_cnt <= 28'd0;

                    user_inf_rxsof_d <= 1'b0;
                    user_inf_rxlen_d <= 28'b0;
                    user_inf_rxchnl_d <= 16'b0;
                    user_inf_rxvalid_d <= 1'b0;
                    user_inf_rxdata_d <= 128'b0;
                end
            end
            ST_WDAT:
            begin
                user_inf_rxsof_d <= 1'b0;
                if(pcie_rx_tvalid || (&pkt_tmout_cnt))begin
                    pkt_len_cnt <= (pkt_len_cnt == 28'd1)? 28'd1 : (pkt_len_cnt - 28'd1);
                    st <= (pkt_len_cnt == 28'd1)? ST_IDLE : ST_WDAT;

                    user_inf_rxeof_d <= (pkt_len_cnt == 28'd1);
                    user_inf_rxvalid_d <= 1'b1;
                    user_inf_rxdata_d <= pcie_rx_tdata;
                end
                else begin
                    st <= ST_WDAT;
                    pkt_tmout_cnt <= pkt_tmout_cnt + 1;
                    user_inf_rxeof_d <= 1'b0;
                    user_inf_rxvalid_d <= 1'b0;
                    user_inf_rxdata_d <= user_inf_rxdata_d;
                end
            end
            ST_DISC:
            begin
                pkt_tmout_cnt <= 6'd0;
                if(pcie_rx_tvalid)begin
                    st <= (udp_user_rxinf.udp_teof)? ST_IDLE : ST_DISC;
                    pkt_disc_cnt <= pkt_disc_cnt + 1;
                end
                else begin
                    st <= ST_DISC;
                    pkt_disc_cnt <= pkt_disc_cnt;
                end
            end
        endcase
    end
end

//-----------------------------------------------------------------------------------------------------------
logic                       dat_infofifo_pfull;
logic                       dat_cchfifo_pfull;
logic                       dat_infofifo_rden;
logic                       dat_infofifo_empty;
logic                       dat_cchfifo_rden;
logic                       dat_cchfifo_empty;
logic[1:0]                  dat_step;

assign user_inf_rxvalid     = dat_cchfifo_rden;
assign dat_cchfifo_rden     = ((dat_step == 2'd1) && (dat_cchfifo_empty==1'b0));
assign dat_infofifo_rden    = (user_inf_rxeof && user_inf_rxvalid);


always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
        dat_step <= 2'd0;
    end
    else begin
        case(dat_step)
            2'd0:
            begin
                if((user_inf_rxready && ({dat_infofifo_empty,dat_cchfifo_empty}) ==2'b00) || dat_infofifo_pfull || dat_cchfifo_pfull)begin
                    dat_step <= 2'd1;
                end
                else begin
                    dat_step <= 2'd0;
                end
            end
            2'd1: begin dat_step <= (dat_infofifo_rden)? 2'd2 : 2'd1; end
            2'd2: begin dat_step <= 2'd3; end
            2'd3: begin dat_step <= 2'd0; end
        endcase
    end
end

sfifo_ctrl_mod #(
//    .FIFO_MEMORY_TYPE       ("distributed"              ),
    .WRITE_DATA_WIDTH       (44                         ),
    .READ_DATA_WIDTH        (44                         ),
    .FIFO_WRITE_DEPTH       (256                        ),
    .PROG_FULL_THRESH       (230                        )
)u_dat_infofifo_mod(
    .rst                    (sys_rst                    ),
    .clk                    (sys_clk                    ),
    .din                    ({user_inf_rxlen_d,user_inf_rxchnl_d}),
    .wr_en                  (user_inf_rxeof_d & user_inf_rxvalid_d),
    .rd_en                  (dat_infofifo_rden          ),
    .dout                   ({user_inf_rxlen,user_inf_rxchnl}),
    .full                   (),
    .almost_full            (),
    .empty                  (dat_infofifo_empty         ),
    .almost_empty           (),
    .prog_full              (dat_infofifo_pfull         ),
    .rd_data_count          (),
    .wr_data_count          (),
    .wr_rst_busy            (),
    .rd_rst_busy            ()
);

sfifo_ctrl_mod #(
    .WRITE_DATA_WIDTH       (130                        ),
    .READ_DATA_WIDTH        (130                        ),
    .FIFO_WRITE_DEPTH       (8192                       ),
    .PROG_FULL_THRESH       (7820                       )
)u_dat_cchfifo_mod(
    .rst                    (sys_rst                    ),
    .clk                    (sys_clk                    ),
    .din                    ({user_inf_rxsof_d,user_inf_rxeof_d,user_inf_rxdata_d}),
    .wr_en                  (user_inf_rxvalid_d         ),
    .rd_en                  (dat_cchfifo_rden           ),
    .dout                   ({user_inf_rxsof,user_inf_rxeof,user_inf_rxdata}),
    .full                   (),
    .almost_full            (),
    .empty                  (dat_cchfifo_empty          ),
    .almost_empty           (),
    .prog_full              (dat_cchfifo_pfull          ),
    .rd_data_count          (),
    .wr_data_count          (),
    .wr_rst_busy            (),
    .rd_rst_busy            ()
);

//-----------------------------------------------------------------------------------------------------------

`ifndef SIM_MOD
generate
if(0)begin
ila_user_rxinf_mod u_ila_user_rxinf_mod(
    .clk(sys_clk),
    .probe0(
    {
        udp_user_rxinf.udp_tkeep,
        user_inf_rxvalid_d,
        user_inf_rxsof_d,
        user_inf_rxeof_d,
        user_inf_rxlen_d,
        tready_dis_flag,

        udp_user_rxinf.udp_tsof,
        udp_user_rxinf.udp_teof,
        udp_user_rxinf.udp_tvalid,
        udp_user_rxinf.udp_tdata,
        udp_user_rxinf.udp_tready,
        udp_user_rxinf.udp_tchnl,
        udp_user_rxinf.udp_length,
        udp_user_rxinf.udp_segid,
        udp_user_rxinf.udp_port,
        udp_user_rxinf.udp_ip,
        udp_user_rxinf.udp_pri,

        user_inf_rxready,
        dat_infofifo_pfull,
        dat_cchfifo_pfull,
        dat_infofifo_rden,
        dat_infofifo_empty,
        dat_cchfifo_rden,
        dat_cchfifo_empty,
        dat_step,

        pkt_tmout_cnt,
        pkt_disc_cnt,
        pkt_len_cnt,
        st
    }
    )
);
end
endgenerate
`endif

endmodule
