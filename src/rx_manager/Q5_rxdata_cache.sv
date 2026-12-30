`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/30 11:30:23
// Design Name: 
// Module Name: Q5_rxdata_cache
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

import pci_pkg::*;

module Q5_rxdata_cache#(
    parameter                           UW                         = 32    ,
    parameter                           PRI                        = 6'd5  ,
    parameter                           DFIFO_DW                   = 128   ,
    parameter                           DFIFO_DP                   = 2048  ,
    parameter                           DFIFO_PFULL                = 1920  ,//32KB data cache, leaves 128-word headroom
    parameter                           SFIFO_DW                   = 128   ,
    parameter                           SFIFO_DP                   = 64
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    //数据接口
    input              [DFIFO_DW-1:0]   s_axis_tdata               ,
    input              [DFIFO_DW/8-1:0] s_axis_tkeep               ,
    input                               s_axis_tvalid              ,
    output logic                        s_axis_tready              ,
    input                               s_axis_tlast               ,
    input              [UW-1:0]         s_axis_tuser               ,
    //fifo读数据接口
    input                               i_dfifo_ren                ,
    output logic       [DFIFO_DW-1:0]   o_dfifo_rdata              ,
    output logic                        o_eof                      ,

    input                               i_sfifo_ren                ,
    output logic       [SFIFO_DW-1:0]   o_sfifo_rdata              ,
    output logic                        o_sfifo_empty              
);

logic [7:0]                         rxcnt;
logic                               dfifo_wen;
dma_rxhead                          rx_head;
logic                               fifo_pfull;
logic                               sfifo_full;
assign rx_head = s_axis_tuser;

generate
if (PRI == 'd0) begin
    assign s_axis_tready = !fifo_pfull && !sfifo_full && rx_head.frame_state[2]==1;
    assign dfifo_wen     = s_axis_tvalid && s_axis_tready;
end else begin
    assign s_axis_tready = !fifo_pfull && !sfifo_full && rx_head.dscp == PRI && rx_head.frame_state[2]==0;
    assign dfifo_wen     = s_axis_tvalid && s_axis_tready;
end
endgenerate


//---------------------------------------------------------------------------------------
// 缓存数据
//---------------------------------------------------------------------------------------
xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (DMA_DW+1                  ),//32 ,
    .R_WIDTH                            (DMA_DW+1                  ),//32 ,
    .DEPTH                              (DFIFO_DP                  ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("block"                   ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (DFIFO_PFULL               ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_Q5_dma_rxdata(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (dfifo_wen                 ),
    .i_din                              ({s_axis_tlast,s_axis_tdata}),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (i_dfifo_ren               ),
    .o_dout                             ({o_eof,o_dfifo_rdata}     ),
    .o_full                             (                          ),
    .o_empty                            (                          ),
    .o_prog_full                        (fifo_pfull                ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);

always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        rxcnt                           <= 'd1;
    end else begin
        rxcnt                           <= dfifo_wen && s_axis_tlast ? 'd1 : (dfifo_wen ? rxcnt + 'd1 : rxcnt);
    end
end

xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (SFIFO_DW                  ),//32 ,
    .R_WIDTH                            (SFIFO_DW                  ),//32 ,
    .DEPTH                              (SFIFO_DP                  ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("distributed"             ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (10                        ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_Q5_dma_rxhead(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (dfifo_wen && s_axis_tlast),
    .i_din                              ({s_axis_tuser[SFIFO_DW-1:8],rxcnt}),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (i_sfifo_ren               ),
    .o_dout                             (o_sfifo_rdata             ),
    .o_full                             (sfifo_full                ),
    .o_empty                            (o_sfifo_empty             ),
    .o_prog_full                        (                          ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          )
);



endmodule


/*
module Q5_rxdata_cache#(
    parameter                           PRI                        = 6'd5  ,
    parameter                           RAM_AW                     = 9     ,
    parameter                           RAM_DW                     = 128   ,
    parameter                           UW                         = 128   ,
    parameter                           SFIFO_DW                   = 128   
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    //数据接口
    input              [RAM_DW-1:0]     s_axis_tdata               ,
    input              [RAM_DW/8-1:0]   s_axis_tkeep               ,
    input                               s_axis_tvalid              ,
    output logic                        s_axis_tready              ,
    input                               s_axis_tlast               ,
    input              [UW-1:0]         s_axis_tuser               ,
    //fifo读数据接口
    input                               i_dram_ren                 ,
    input              [RAM_AW-1:0]     i_dram_raddr               ,
    output logic       [RAM_DW-1:0]     o_dram_rdata               ,

    input                               i_sfifo_ren                ,
    output logic       [SFIFO_DW-1:0]   o_sfifo_rdata              ,
    output logic                        o_sfifo_empty              
);

localparam FULL_CNT = (1 << RAM_AW)*RAM_DW/8/1472 - 1;

logic                                   ram_wen;
logic [RAM_AW-1:0]                      ram_waddr=0;
logic [RAM_DW-1:0]                      ram_wdata;

logic [RAM_AW-1:0]                      ram_raddr;
logic [RAM_DW-1:0]                      ram_rdata;

logic                                   sfifo_wen;
logic [SFIFO_DW-1:0]                    sfifo_wdata;

logic                                   sfifo_pull;
logic [$clog2(FULL_CNT):0]              rd_count;
logic                                   dly_sof;
logic [RAM_AW-1:0]                      lock_saddr=0;
logic [7:0]                             rxcnt;

dma_rxhead                              rx_head;

assign rx_head = s_axis_tuser;

//---------------------------------------------------------------------------------------
// RAM缓存 数据                                                                                    
//---------------------------------------------------------------------------------------
assign s_axis_tready = !sfifo_pull && rx_head.dscp == PRI;
assign ram_wen = s_axis_tvalid && rx_head.dscp == PRI;

always@(posedge i_sys_clk) begin
    ram_waddr   <= ram_wen ? ram_waddr + 'd1 : ram_waddr;
end
assign ram_wdata = s_axis_tdata;

assign ram_raddr = i_dram_raddr;
assign o_dram_rdata = ram_rdata;

assign sfifo_wen = s_axis_tvalid && s_axis_tlast;
assign sfifo_wdata = dly_sof && s_axis_tvalid && s_axis_tlast ? {ram_waddr,s_axis_tuser[UW-1:8],rxcnt} : {lock_saddr,s_axis_tuser[UW-1:8],rxcnt} ;

always@(posedge i_sys_clk) begin
    lock_saddr  <= dly_sof && s_axis_tvalid ? ram_waddr : lock_saddr;
    if(i_sys_rst) begin 
        dly_sof                         <= 'd1;
    end else if(s_axis_tvalid) begin
        dly_sof                         <= s_axis_tlast;
    end
end

always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        rxcnt                           <= 'd1;
    end else begin
        rxcnt                           <= dfifo_wen && s_axis_tlast ? 'd1 : (dfifo_wen ? rxcnt + 'd1 : rxcnt);
    end
end
xpm_ram_sdpram#(
    .VIVADO_VERSION                     ("2022.2"                  ),//"2017.4"
    .ADDR_WIDTH_A                       (RAM_AW                    ),//Range: 1 - 20. Default value = 6.
    .ADDR_WIDTH_B                       (RAM_AW                    ),//Range: 1 - 20. Default value = 6.
    .CLOCKING_MODE                      ("common_clock"            ),//Allowed values: common_clock, independent_clock. Default value = common_clock.
    .MEMORY_PRIMITIVE                   ("block"                   ),//Allowed values: auto, block, distributed, ultra. Default value = auto.
    .READ_DATA_WIDTH_B                  (RAM_DW                    ),//Range: 1 - 4608. Default value = 32.
    .READ_LATENCY_B                     (1                         ),//Range: 0 - 100. Default value = 2.
    .WRITE_DATA_WIDTH_A                 (RAM_DW                    ),//Range: 1 - 4608. Default value = 32.
    .WRITE_MODE_B                       ("read_first"              ) //Allowed values: read_first, no_change, write_first. Default value = read_first.
)u_bram_cache(
    .i_wrclk                            (i_sys_clk                 ),
    .i_ena                              (1'b1                      ),
    .i_wen                              (ram_wen                   ),
    .i_wraddra                          (ram_waddr                 ),
    .i_wrdataa                          (ram_wdata                 ),
    .i_rdclk                            (i_sys_clk                 ),
    .i_enb                              (1'b1                      ),
    .i_rdaddrb                          (ram_raddr                 ),
    .o_rddatab                          (ram_rdata                 ) 
);

//---------------------------------------------------------------------------------------
// ״̬fifo                                                                                    
//---------------------------------------------------------------------------------------
xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (SFIFO_DW                  ),//32 ,
    .R_WIDTH                            (SFIFO_DW                  ),//32 ,
    .DEPTH                              (16                        ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("block"                   ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (10                        ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_Q5_sfifo(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (sfifo_wen                 ),
    .i_din                              (sfifo_wdata               ),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (i_sfifo_ren               ),
    .o_dout                             (o_sfifo_rdata             ),
    .o_full                             (                          ),
    .o_empty                            (o_sfifo_empty             ),
    .o_prog_full                        (                          ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (rd_count                  ) 
);

assign sfifo_pull = rd_count > FULL_CNT;

endmodule
*/