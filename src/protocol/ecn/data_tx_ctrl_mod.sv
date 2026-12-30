`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/04/11 10:20:00
// Design Name:
// Module Name: data_tx_ctrl_mod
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

module data_tx_ctrl_mod#(
    parameter                       CHNL        = 256   ,
    parameter                       CHNL_DW     = 8     ,
    parameter                       SUBCHNL     = 256   ,
    parameter                       SUBCHNL_DW  = 8     ,
    parameter                       PORT        = 2     ,
    parameter                       ILA_ENA     = 0
)(
    input                           sys_clk         ,
    input                           sys_rst         ,

    input                           tx_vld          ,
    input           [CHNL_DW-1:0]   tx_chnl         ,
    input           [2:0]           tx_pri          ,

    input                           cfg_en          ,
    input                           cfg_stop        ,
    input           [CHNL_DW-1:0]   cfg_chnl        ,
    input           [63:0]          cfg_txspeed     ,

    input                           cfg_port_wren   ,
    input           [CHNL_DW-1:0]   cfg_port_addr   ,
    input           [1:0]           cfg_port_write_port,

    input           [CHNL_DW-1:0]   data_tx_chnl    ,
    input                           data_tx_chnl_vld,
    input           [15:0]          data_tx_keep    ,
    input                           data_tx_last    ,

    input           [8*PORT-1:0]    sch_pri_tready  ,
    input           [7:0]           sch_pri_tready_c1,
    input           [CHNL-1:0]      sch_txcnt_vld   ,
    output  logic   [CHNL-1:0]      sch_queue_tready,
    output  logic   [1:0][CHNL-1:0] sch_queue_txen  ,
    output  logic   [CHNL-1:0]      sch_queue_unspeed
);

localparam RAM_CNT = CHNL / SUBCHNL;
logic           [63:0]          time_cnt            ;
logic                           next_time_wren      ;
logic           [CHNL_DW-1:0]   next_time_waddr     ;
logic           [63:0]          next_time           ;
logic           [RAM_CNT-1:0]   next_time_wren_1    ;
logic           [RAM_CNT-1:0]   cfg_en_1            ;
logic           [1:0]           cfg_port_write_port_1;

cfg_speed_ctrl_mod #(
    .CHNL                           (CHNL               ),
    .CHNL_DW                        (CHNL_DW            ),
    .ILA_ENA                        (ILA_ENA            )
)u_cfg_speed_ctrl_mod(
    .sys_clk                        (sys_clk            ),
    .sys_rst                        (sys_rst            ),

    .cfg_en                         (cfg_en             ),
    .cfg_chnl                       (cfg_chnl           ),
    .cfg_txspeed                    (cfg_txspeed        ),

    .data_tx_chnl                   (data_tx_chnl       ),
    .data_tx_chnl_vld               (data_tx_chnl_vld   ),
    .data_tx_keep                   (data_tx_keep       ),
    .data_tx_last                   (data_tx_last       ),

    .time_cnt                       (time_cnt           ),
    .next_time_wren                 (next_time_wren     ),
    .next_time_waddr                (next_time_waddr    ),
    .next_time                      (next_time          )
);

generate for(genvar ii = 0; ii < RAM_CNT; ii = ii + 1) begin
    assign next_time_wren_1[ii] = next_time_waddr[CHNL_DW-1:SUBCHNL_DW] == ii ? next_time_wren : 1'b0;
    assign cfg_en_1[ii]         = cfg_chnl[CHNL_DW-1:SUBCHNL_DW] == ii ? cfg_en : 1'b0;
    tx_limit_mod#(
        .SUBCHNL                        (SUBCHNL                ),
        .SUBCHNL_DW                     (SUBCHNL_DW             ),
        .ILA_ENA                        (ILA_ENA                )
    )u_tx_limit_mod(
        .sys_clk                        (sys_clk                ),
        .sys_rst                        (sys_rst                ),

        .cfg_en                         (cfg_en_1[ii]           ),
        .cfg_chnl                       (cfg_chnl[0+:SUBCHNL_DW]),
        .cfg_stop                       (cfg_stop               ),
        .cfg_txspeed                    (cfg_txspeed            ),

        .time_cnt                       (time_cnt               ),
        .next_time_wren                 (next_time_wren_1[ii]   ),
        .next_time_waddr                (next_time_waddr[0+:SUBCHNL_DW] ),
        .next_time                      (next_time              ),

        .sch_queue_tready               (sch_queue_tready[SUBCHNL*ii+:SUBCHNL]),
        .sch_queue_unspeed              (sch_queue_unspeed[SUBCHNL*ii+:SUBCHNL])
    );
end
endgenerate

assign cfg_port_write_port_1 = cfg_port_write_port ? cfg_port_write_port : 2'b01;

generate for(genvar ii = 0; ii < PORT; ii = ii + 1) begin
    pri_speed_ctrl_mod#(
        .CHNL                           (CHNL                   ),
        .CHNL_DW                        (CHNL_DW                ),
        .ILA_ENA                        (ILA_ENA                )
    )u_pri_speed_ctrl_mod(
        .sys_clk                        (sys_clk                ),
        .sys_rst                        (sys_rst                ),

        .tx_vld                         (tx_vld                 ),
        .tx_chnl                        (tx_chnl                ),
        .tx_pri                         (tx_pri                 ),

        .cfg_port_wren                  (cfg_port_wren          ),
        .cfg_port_addr                  (cfg_port_addr          ),
        .cfg_port_write_port            (cfg_port_write_port_1[ii]),

        .sch_pri_tready                 (sch_pri_tready[((ii+1)*8-1):(ii*8)] ),
        .sch_txcnt_vld                  (sch_txcnt_vld          ),
        .sch_queue_tready               (sch_queue_tready       ),
        .sch_queue_txen                 (sch_queue_txen[ii]     )
    );
end
endgenerate

endmodule
