`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/23 09:07:00
// Design Name: 
// Module Name: unpacket_module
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


module unpacket_module#(
    parameter                           I_UW                       = 10    ,
    parameter                           O_UW                       = 10    ,
    parameter                           DATA_WIDTH                 = 128   ,
    parameter                           KEEP_WIDTH                 = DATA_WIDTH/8
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,

    // input                               
    // Slave AXIS input: full ethernet frame
    output logic                        s_axis_tready              ,
    input  [DATA_WIDTH-1:0]             s_axis_tdata               ,
    input  [KEEP_WIDTH-1:0]             s_axis_tkeep               ,
    input                               s_axis_tvalid              ,
    input                               s_axis_tlast               ,
    input  [I_UW-1:0]                   s_axis_tuser               ,//flow_id + port端口信息

    // Master AXIS output: UDP payload only
    input                               m_axis_tready              ,
    output logic [DATA_WIDTH-1:0]       m_axis_tdata               ,
    output logic [KEEP_WIDTH-1:0]       m_axis_tkeep               ,
    output logic                        m_axis_tvalid              ,
    output logic                        m_axis_tlast               ,
    output logic [O_UW-1:0]             m_axis_tuser                
);

    localparam                          FIFO_DP                    = 256   ;
    localparam                          FIFO_PFULL                 = 190   ;
    localparam                          FIFO_PEMPTY                = 10    ;

    localparam                          SITE_DMAC                  = 0     ;
    localparam                          SITE_DIP_H                 = 1     ;
    localparam                          SITE_DIP_L                 = 2     ;

    logic                               dfifo_empty                        ;
    logic                               dfifo_full                         ;
    logic                               dfifo_pfull                        ;

    logic                               sfifo_empty                        ;
    logic                               sfifo_full                         ;
    logic                               sfifo_pfull                        ;

    logic                               tans_en                            ;
    logic        [O_UW-1:0]             sfifo_data                         ;

    logic        [47:0]                 lock_dmac                          ;
    logic        [32:0]                 lock_dip                           ;
    logic        [7:0]                  frame_cnt                          ;
    logic                               sof                                ;

    assign s_axis_tready = !dfifo_pfull;
    assign m_axis_tvalid = !dfifo_empty;


always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        sof                             <= 'd1;
    end else if(s_axis_tvalid && s_axis_tready) begin
        sof                             <= s_axis_tlast;
    end
end

always@(posedge i_sys_clk) begin
    if(sof) begin 
        frame_cnt                       <= 'd0;
    end else if(s_axis_tvalid && s_axis_tready && s_axis_tlast) begin
        frame_cnt                       <= 'd0;
    end else if(s_axis_tvalid && s_axis_tready) begin
        frame_cnt                       <= frame_cnt + 'd1;
    end
end



//---------------------------------------------------------------------------------------
// 数据fifo缓存                                                                                    
//---------------------------------------------------------------------------------------
xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (DATA_WIDTH + KEEP_WIDTH + 1),//32 ,
    .R_WIDTH                            (DATA_WIDTH + KEEP_WIDTH + 1),//32 ,
    .DEPTH                              (FIFO_DP                   ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("block"                   ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (FIFO_PFULL                ),//DEPTH/4*3,
    .PROG_EMPTY                         (FIFO_PEMPTY               ) //DEPTH/4,
)u_xpm_dfifo_gen(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (s_axis_tvalid && s_axis_tready),
    .i_din                              ({s_axis_tlast,s_axis_tkeep,s_axis_tdata}),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (m_axis_tready && m_axis_tvalid),
    .o_dout                             ({m_axis_tlast,m_axis_tkeep,m_axis_tdata}),
    .o_full                             (dfifo_full                ),
    .o_empty                            (dfifo_empty               ),
    .o_prog_full                        (dfifo_pfull               ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);


xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (O_UW                      ),//32 ,
    .R_WIDTH                            (O_UW                      ),//32 ,
    .DEPTH                              (16                        ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("distributed"             ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (10                        ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_xpm_sfifo_gen(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (s_axis_tvalid && s_axis_tready && s_axis_tlast),
    .i_din                              (sfifo_data                ),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (m_axis_tvalid && m_axis_tready && m_axis_tlast),
    .o_dout                             (m_axis_tuser              ),
    .o_full                             (sfifo_full                ),
    .o_empty                            (sfifo_empty               ),
    .o_prog_full                        (sfifo_pfull               ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);


endmodule
