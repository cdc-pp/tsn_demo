`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/24 15:03:27
// Design Name:
// Module Name: axififo_ctrl_mod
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


module axififo_ctrl_mod #(
parameter   CLOCKING_MODE   = "common_clock",
parameter   FIFO_DEPTH = 2048,
parameter   TDATA_WIDTH = 128,
parameter   PROG_FULL_THRESH = 100,
parameter   TUSER_WIDTH = 1,
localparam  TKEEP_WIDTH = (TDATA_WIDTH/8)
)(

input                       s_aclk,
input                       s_aresetn,
output                      s_axis_tready,
input[(TDATA_WIDTH-1):0]    s_axis_tdata,
input[(TKEEP_WIDTH-1):0]    s_axis_tkeep,
input                       s_axis_tlast,
input[(TUSER_WIDTH-1):0]    s_axis_tuser,
input                       s_axis_tvalid,
output                      prog_full_axis,

input                       m_aclk,
input                       m_axis_tready,
output[(TDATA_WIDTH-1):0]   m_axis_tdata,
output[(TKEEP_WIDTH-1):0]   m_axis_tkeep,
output                      m_axis_tlast,
output[(TUSER_WIDTH-1):0]   m_axis_tuser,
output                      m_axis_tvalid
);


xpm_fifo_axis #(
    .CDC_SYNC_STAGES            (2                          ),
    .CLOCKING_MODE              (CLOCKING_MODE              ),
    .ECC_MODE                   ("no_ecc"                   ),
    .FIFO_DEPTH                 (FIFO_DEPTH                 ),
    .FIFO_MEMORY_TYPE           ("auto"                     ),
    .PACKET_FIFO                ("true"                     ),
    .PROG_EMPTY_THRESH          (10                         ),
    .PROG_FULL_THRESH           (PROG_FULL_THRESH           ),
    .RD_DATA_COUNT_WIDTH        (32                         ),
    .RELATED_CLOCKS             (0                          ),
    .TDATA_WIDTH                (TDATA_WIDTH                ),
    .TDEST_WIDTH                (1                          ),
    .TID_WIDTH                  (1                          ),
    .TUSER_WIDTH                (TUSER_WIDTH                ),
    .USE_ADV_FEATURES           ("1000"                     ),
    .WR_DATA_COUNT_WIDTH        (32                         )
) xpm_fifo_axis_inst (
    .s_aclk                     (s_aclk                     ),
    .s_aresetn                  (s_aresetn                  ),
    .s_axis_tready              (s_axis_tready              ),
    .s_axis_tdata               (s_axis_tdata               ),
    .s_axis_tdest               (1'b0                       ),
    .s_axis_tid                 (1'b0                       ),
    .s_axis_tkeep               (s_axis_tkeep               ),
    .s_axis_tlast               (s_axis_tlast               ),
    .s_axis_tstrb               (1'b1                       ),
    .s_axis_tuser               (s_axis_tuser               ),
    .s_axis_tvalid              (s_axis_tvalid              ),
    .prog_full_axis             (prog_full_axis             ),

    .m_aclk                     (m_aclk                     ),
    .m_axis_tready              (m_axis_tready              ),
    .m_axis_tdata               (m_axis_tdata               ),
    .m_axis_tdest               (),
    .m_axis_tid                 (),
    .m_axis_tkeep               (m_axis_tkeep               ),
    .m_axis_tlast               (m_axis_tlast               ),
    .m_axis_tstrb               (),
    .m_axis_tuser               (m_axis_tuser               ),
    .m_axis_tvalid              (m_axis_tvalid              ),
    .prog_empty_axis            (),
    .rd_data_count_axis         (),

    .sbiterr_axis               (),
    .wr_data_count_axis         (),
    .injectdbiterr_axis         (),
    .injectsbiterr_axis         (),
    .almost_empty_axis          (),
    .almost_full_axis           (),
    .dbiterr_axis               ()

);


endmodule
