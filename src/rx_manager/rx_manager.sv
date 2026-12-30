`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/28 13:58:11
// Design Name: 
// Module Name: rx_manager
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
module rx_manager(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    input                               i_rxlist_rst               ,
    input [9:0]                         i_timeout                  ,
    count_en_intf.soutput               count_en                   ,
    //间接寄存器
    output ext_reg                      o_ext_reg                  ,
    input  ext_reg                      i_ext_reg                  ,
    //清W0 W1
    output                              o_clrw0_ren                ,
    input              [DMA_AW-1: 0]    i_clrw0_addr               ,
    input                               i_clrw0_empty              ,

    output logic [4:0]                  o_buf_full_timeout_dispen  ,
    //接收DMA 索引
    input [12:0]                        i0_rbuf_num                ,
    input                               i0_rbuf_num_valid          ,
    input [12:0]                        i3_rbuf_num                ,
    input                               i3_rbuf_num_valid          ,
    input [12:0]                        i5_rbuf_num                ,
    input                               i5_rbuf_num_valid          ,
    input [12:0]                        i6_rbuf_num                ,
    input                               i6_rbuf_num_valid          ,
    input [12:0]                        i7_rbuf_num                ,
    input                               i7_rbuf_num_valid          ,
    //FDMA接口
    output logic       [DMA_AW-1:0]     o_fdma_waddr               ,
    output logic                        o_fdma_wreq                ,
    output logic       [  31: 0]        o_fdma_wsize               ,//单位字节
    input                               i_fdma_wbusy               ,
    output logic       [DMA_DW-1:0]     o_fdma_wdata               ,
    input                               i_fdma_wvalid              ,
    output logic                        o_fdma_wready              ,
	mac_user_intf.sink      			mac_user_tx_intf	        //mac->protocol的数据流接口
    );

    localparam                          AW                         = 10    ;
    localparam                          F_AW                       = $clog2(TXLIST_DP);
    localparam                          Q5_NUM                     = 1024;//流消息通道最大数量，影响到查表RAM地址宽度
    localparam                          MAC_UW                     = $clog2(TXLIST_DP) + 6 + 1 + 1;


    mac_user_intf#(.DW(DMA_DW),.UW(DMA_RHEAD_W)) srtip_intf();
    count_en_intf strip_count_en();
    count_en_intf arbit_count_en();

    ext_reg                             o0_ext_reg;
    ext_reg                             o3_ext_reg;
    ext_reg                             o5_ext_reg;
    ext_reg                             o6_ext_reg;
    ext_reg                             o7_ext_reg;
    ext_reg                             bufsize_ext_reg;

    logic [4:0]                         buf_full;

    logic                               q0_tready              ;
    logic                               q3_tready              ;
    logic                               q5_tready              ;
    logic                               q6_tready              ;
    logic                               q7_tready              ;

    logic [5-1:0]                       last_frame             ;//buf最后一帧标致
    logic [DMA_AW-1:0]                  fdma_waddr[5]          ;
    logic                               fdma_wreq[5]           ;
    logic [  31: 0]                     fdma_wsize[5]          ;//单位字节
    logic                               fdma_wbusy[5]          ;
    logic [DMA_DW-1:0]                  fdma_wdata[5]          ;
    logic                               fdma_wvalid[5]         ;
    logic                               fdma_wready[5]         ;  


    //帧头信息fifo                      
    dma_rx_dsc_head                     o5_head_info           ;
    logic       [DMA_AW-1:0]            o5_dma_phy_addr        ;
    logic                               o5_head_info_empty     ;
    logic                               i5_head_info_ren       ;

    logic       [5:0]                   buf0_size;
    logic       [5:0]                   buf3_size;
    logic       [5:0]                   buf5_size;
    logic       [5:0]                   buf6_size;
    logic       [5:0]                   buf7_size;
//---------------------------------------------------------------------------------------
// 间接寄存器仲裁                                                                                    
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if(o0_ext_reg.exte_rdata_valid) begin 
        o_ext_reg.exte_rdata            <= o0_ext_reg.exte_rdata;
        o_ext_reg.exte_rdata_valid      <= o0_ext_reg.exte_rdata_valid;
    end else if(o3_ext_reg.exte_rdata_valid) begin
        o_ext_reg.exte_rdata            <= o3_ext_reg.exte_rdata;
        o_ext_reg.exte_rdata_valid      <= o3_ext_reg.exte_rdata_valid;
    end else if(o5_ext_reg.exte_rdata_valid) begin
        o_ext_reg.exte_rdata            <= o5_ext_reg.exte_rdata;
        o_ext_reg.exte_rdata_valid      <= o5_ext_reg.exte_rdata_valid;
    end else if(o6_ext_reg.exte_rdata_valid) begin
        o_ext_reg.exte_rdata            <= o6_ext_reg.exte_rdata;
        o_ext_reg.exte_rdata_valid      <= o6_ext_reg.exte_rdata_valid;
    end else if(o7_ext_reg.exte_rdata_valid) begin
        o_ext_reg.exte_rdata            <= o7_ext_reg.exte_rdata;
        o_ext_reg.exte_rdata_valid      <= o7_ext_reg.exte_rdata_valid;
    end else if(bufsize_ext_reg.exte_rdata_valid) begin 
        o_ext_reg.exte_rdata            <= bufsize_ext_reg.exte_rdata;
        o_ext_reg.exte_rdata_valid      <= bufsize_ext_reg.exte_rdata_valid;
    end else begin 
        o_ext_reg.exte_rdata_valid      <= 'd0;
    end 
end
dma_rxhead srtip_head;
assign srtip_head = srtip_intf.tuser;
always@(*) begin
    srtip_intf.tready = 1'b0;
    if (srtip_intf.tvalid) begin
        // 输出拍路由以strip输出的rx_head为准，保证尾拍/反压时路由不随下一帧输入变化
        if (srtip_head.frame_state[2]) begin
            srtip_intf.tready = q0_tready;
        end else begin
            case (srtip_head.dscp)
                PRI_Q3: srtip_intf.tready = q3_tready;
                PRI_Q5: srtip_intf.tready = q5_tready;
                PRI_Q6: srtip_intf.tready = q6_tready;
                PRI_Q7: srtip_intf.tready = q7_tready;
                default: srtip_intf.tready = 1'b0;
            endcase
        end
    end else if (mac_user_tx_intf.tvalid) begin
        // strip尚未输出时，按当前帧输入tuser选择，S0起始握手用
        if (mac_user_tx_intf.tuser[MAC_UW-1] == 'd1) begin
            srtip_intf.tready = q0_tready;
        end else begin
            case (mac_user_tx_intf.tuser[(MAC_UW-F_AW-2):(MAC_UW-F_AW-7)])
                PRI_Q3: srtip_intf.tready = q3_tready;
                PRI_Q5: srtip_intf.tready = q5_tready;
                PRI_Q6: srtip_intf.tready = q6_tready;
                PRI_Q7: srtip_intf.tready = q7_tready;
                default: srtip_intf.tready = 1'b0;
            endcase
        end
    end
end
//---------------------------------------------------------------------------------------
// 统计接口赋值                                                                                    
//---------------------------------------------------------------------------------------
assign count_en.q0_rframe_cnt_en        = strip_count_en.q0_rframe_cnt_en   ;
assign count_en.q3_rframe_cnt_en        = strip_count_en.q3_rframe_cnt_en   ;
assign count_en.q5_rframe_cnt_en        = strip_count_en.q5_rframe_cnt_en   ;
assign count_en.q6_rframe_cnt_en        = strip_count_en.q6_rframe_cnt_en   ;
assign count_en.q7_rframe_cnt_en        = strip_count_en.q7_rframe_cnt_en   ;
assign count_en.q5_rxiu_cnt_en          = strip_count_en.q5_rxiu_cnt_en     ;
assign count_en.tatol_rframe_cnt_en     = strip_count_en.tatol_rframe_cnt_en;

assign count_en.q0_bufful_dsip_en       = strip_count_en.q0_bufful_dsip_en;
assign count_en.q3_bufful_dsip_en       = strip_count_en.q3_bufful_dsip_en;
assign count_en.q5_bufful_dsip_en       = strip_count_en.q5_bufful_dsip_en;
assign count_en.q6_bufful_dsip_en       = strip_count_en.q6_bufful_dsip_en;
assign count_en.q7_bufful_dsip_en       = strip_count_en.q7_bufful_dsip_en;
assign count_en.q5_multi_dsip_en        = strip_count_en.q5_multi_dsip_en;

assign count_en.arbit_q0_reqhead_en     = arbit_count_en.arbit_q0_reqhead_en    ;
assign count_en.arbit_q3_reqhead_en     = arbit_count_en.arbit_q3_reqhead_en    ;
assign count_en.arbit_q6_reqhead_en     = arbit_count_en.arbit_q6_reqhead_en    ;
assign count_en.arbit_q7_reqhead_en     = arbit_count_en.arbit_q7_reqhead_en    ;
assign count_en.arbit_q5_reqhead_en     = arbit_count_en.arbit_q5_reqhead_en    ;
assign count_en.arbit_q5_reqhead_seqerr = arbit_count_en.arbit_q5_reqhead_seqerr;

//---------------------------------------------------------------------------------------
// 剥离DMAC SMAC TYPE            
//---------------------------------------------------------------------------------------
strip_frame_header # (
    .UW                                 (MAC_UW                    ),
    .F_AW                               (F_AW                      ),
    .Q5_NUM                             (Q5_NUM                    ),
    .DATA_WIDTH                         (DMA_DW                    ),
    .KEEP_WIDTH                         (DMA_DW/8                  ) 
) strip_frame_header_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_rxlist_rst                       (i_rxlist_rst              ),
    .count_en                           (strip_count_en            ),

    .i_buf_full                         (buf_full                  ),
    .o_buf_full_timeout_dispen          (o_buf_full_timeout_dispen ),
    .s_axis_tdata                       (mac_user_tx_intf.tdata    ),
    .s_axis_tkeep                       (mac_user_tx_intf.tkeep    ),
    .s_axis_tvalid                      (mac_user_tx_intf.tvalid   ),
    .s_axis_tready                      (mac_user_tx_intf.tready   ),
    .s_axis_tlast                       (mac_user_tx_intf.tlast    ),
    .s_axis_tuser                       (mac_user_tx_intf.tuser    ),

    .m_axis_tdata                       (srtip_intf.tdata          ),
    .m_axis_tkeep                       (srtip_intf.tkeep          ),
    .m_axis_tvalid                      (srtip_intf.tvalid         ),
    .m_axis_tready                      (srtip_intf.tready         ),
    .m_axis_tlast                       (srtip_intf.tlast          ),
    .m_axis_tuser                       (srtip_intf.tuser          ) 
);
//---------------------------------------------------------------------------------------
// 接收buf 管理                                                                                    
//---------------------------------------------------------------------------------------
buf_size_cfg  buf_size_cfg_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .o_ext_reg                          (bufsize_ext_reg           ),
    .i_ext_reg                          (i_ext_reg                 ),
    .o0_buf_size                        (buf0_size                 ),
    .o3_buf_size                        (buf3_size                 ),
    .o5_buf_size                        (buf5_size                 ),
    .o6_buf_size                        (buf6_size                 ),
    .o7_buf_size                        (buf7_size                 ) 
  );
//---------------------------------------------------------------------------------------
//地址管理
//---------------------------------------------------------------------------------------
dma_rxaddr_manager # (
    .AW                                 (AW                        ),
    .PRI                                (PRI_Q0                    ),
    .DEBUG                              (1                         ),
    .BUF_NUM                            (RX_BUF_NUM                ),//BUF 数量
    .BASE_ADDR_L                        (RXBUF_BASE_L0             ),
    .BASE_ADDR_H                        (RXBUF_BASE_H0             ) 
  )
Q0_rxdma (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_rbuf_num                         (i0_rbuf_num               ),
    .i_rbuf_num_valid                   (i0_rbuf_num_valid         ),
    .o_ext_reg                          (o0_ext_reg                ),
    .i_ext_reg                          (i_ext_reg                 ),
    .o_buf_full                         (buf_full[0]               ),
    .o_last_frame                       (last_frame [0]            ),
    .o_fdma_waddr                       (fdma_waddr [0]            ),
    .o_fdma_wreq                        (fdma_wreq  [0]            ),
    .o_fdma_wsize                       (fdma_wsize [0]            ),
    .i_fdma_wbusy                       (fdma_wbusy [0]            ),
    .o_fdma_wdata                       (fdma_wdata [0]            ),
    .i_fdma_wvalid                      (fdma_wvalid[0]            ),
    .o_fdma_wready                      (fdma_wready[0]            ),

    .s_axis_tdata                       (srtip_intf.tdata          ),
    .s_axis_tkeep                       (srtip_intf.tkeep          ),
    .s_axis_tvalid                      (srtip_intf.tvalid         ),
    .s_axis_tready                      (q0_tready                 ),
    .s_axis_tlast                       (srtip_intf.tlast          ),
    .s_axis_tuser                       (srtip_intf.tuser          ) 
);

dma_rxaddr_manager # (
    .AW                                 (AW                        ),
    .PRI                                (PRI_Q3                    ),
    .BUF_NUM                            (RX_BUF_NUM                ),//BUF 数量
    .BASE_ADDR_L                        (RXBUF_BASE_L3             ),
    .BASE_ADDR_H                        (RXBUF_BASE_H3             ) 
  )
  Q3_rxdma (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_rbuf_num                         (i3_rbuf_num               ),
    .i_rbuf_num_valid                   (i3_rbuf_num_valid         ),
    .o_ext_reg                          (o3_ext_reg                ),
    .i_ext_reg                          (i_ext_reg                 ),
    .o_buf_full                         (buf_full[1]               ),
    .o_last_frame                       (last_frame [1]            ),
    .o_fdma_waddr                       (fdma_waddr [1]            ),
    .o_fdma_wreq                        (fdma_wreq  [1]            ),
    .o_fdma_wsize                       (fdma_wsize [1]            ),
    .i_fdma_wbusy                       (fdma_wbusy [1]            ),
    .o_fdma_wdata                       (fdma_wdata [1]            ),
    .i_fdma_wvalid                      (fdma_wvalid[1]            ),
    .o_fdma_wready                      (fdma_wready[1]            ),
    
    .s_axis_tdata                       (srtip_intf.tdata          ),
    .s_axis_tkeep                       (srtip_intf.tkeep          ),
    .s_axis_tvalid                      (srtip_intf.tvalid         ),
    .s_axis_tready                      (q3_tready                 ),
    .s_axis_tlast                       (srtip_intf.tlast          ),
    .s_axis_tuser                       (srtip_intf.tuser          ) 
);
dma_rxaddr_manager # (
    .AW                                 (AW                        ),
    .PRI                                (PRI_Q6                    ),
    .BUF_NUM                            (RX_BUF_NUM                ),//BUF 数量
    .BASE_ADDR_L                        (RXBUF_BASE_L6             ),
    .BASE_ADDR_H                        (RXBUF_BASE_H6             ) 
)
  Q6_rxdma (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_rbuf_num                         (i6_rbuf_num               ),
    .i_rbuf_num_valid                   (i6_rbuf_num_valid         ),
    .o_ext_reg                          (o6_ext_reg                ),
    .i_ext_reg                          (i_ext_reg                 ),
    .o_buf_full                         (buf_full[3]               ),
    .o_last_frame                       (last_frame [3]            ),
    .o_fdma_waddr                       (fdma_waddr [3]            ),
    .o_fdma_wreq                        (fdma_wreq  [3]            ),
    .o_fdma_wsize                       (fdma_wsize [3]            ),
    .i_fdma_wbusy                       (fdma_wbusy [3]            ),
    .o_fdma_wdata                       (fdma_wdata [3]            ),
    .i_fdma_wvalid                      (fdma_wvalid[3]            ),
    .o_fdma_wready                      (fdma_wready[3]            ),
    
    .s_axis_tdata                       (srtip_intf.tdata          ),
    .s_axis_tkeep                       (srtip_intf.tkeep          ),
    .s_axis_tvalid                      (srtip_intf.tvalid         ),
    .s_axis_tready                      (q6_tready                 ),
    .s_axis_tlast                       (srtip_intf.tlast          ),
    .s_axis_tuser                       (srtip_intf.tuser          ) 
);
dma_rxaddr_manager # (
    .AW                                 (AW                        ),
    .PRI                                (PRI_Q7                    ),
    .BUF_NUM                            (RX_BUF_NUM                ),//BUF 数量
    .BASE_ADDR_L                        (RXBUF_BASE_L7             ),
    .BASE_ADDR_H                        (RXBUF_BASE_H7             ) 
  )
  Q7_rxdma (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_rbuf_num                         (i7_rbuf_num               ),
    .i_rbuf_num_valid                   (i7_rbuf_num_valid         ),
    .o_ext_reg                          (o7_ext_reg                ),
    .i_ext_reg                          (i_ext_reg                 ),
    .o_buf_full                         (buf_full[4]               ),
    .o_last_frame                       (last_frame [4]            ),
    .o_fdma_waddr                       (fdma_waddr [4]            ),
    .o_fdma_wreq                        (fdma_wreq  [4]            ),
    .o_fdma_wsize                       (fdma_wsize [4]            ),
    .i_fdma_wbusy                       (fdma_wbusy [4]            ),
    .o_fdma_wdata                       (fdma_wdata [4]            ),
    .i_fdma_wvalid                      (fdma_wvalid[4]            ),
    .o_fdma_wready                      (fdma_wready[4]            ),
    
    .s_axis_tdata                       (srtip_intf.tdata          ),
    .s_axis_tkeep                       (srtip_intf.tkeep          ),
    .s_axis_tvalid                      (srtip_intf.tvalid         ),
    .s_axis_tready                      (q7_tready                 ),
    .s_axis_tlast                       (srtip_intf.tlast          ),
    .s_axis_tuser                       (srtip_intf.tuser          ) 
);
//---------------------------------------------------------------------------------------
// 组包管理Q5                                                                                    
//---------------------------------------------------------------------------------------
Q5_wrapper # (
    .AW                                 (AW                        ),
    .PRI                                (PRI_Q5                    ),
    .Q5_NUM                             (Q5_NUM                    ),
    .BUF_NUM                            (RX_BUF_NUM                ),
    .BASE_ADDR_L                        (RXBUF_BASE_L5             ),
    .BASE_ADDR_H                        (RXBUF_BASE_H5             ) 
  )
Q5_wrapper_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .i_timeout                          (i_timeout                 ),
    .o5_head_info                       (o5_head_info              ),
    .o5_dma_phy_addr                    (o5_dma_phy_addr           ),
    .o5_head_info_empty                 (o5_head_info_empty        ),
    .i5_head_info_ren                   (i5_head_info_ren          ),

    .i_rbuf_num                         (i5_rbuf_num               ),
    .i_rbuf_num_valid                   (i5_rbuf_num_valid         ),
    .o_ext_reg                          (o5_ext_reg                ),
    .i_ext_reg                          (i_ext_reg                 ),
    .i_buf_size                         (buf5_size                 ),
    .o_buf_full                         (buf_full[2]               ),
    .o_last_frame                       (last_frame [2]            ),
    .o_fdma_waddr                       (fdma_waddr [2]            ),
    .o_fdma_wreq                        (fdma_wreq  [2]            ),
    .o_fdma_wsize                       (fdma_wsize [2]            ),
    .i_fdma_wbusy                       (fdma_wbusy [2]            ),
    .o_fdma_wdata                       (fdma_wdata [2]            ),
    .i_fdma_wvalid                      (fdma_wvalid[2]            ),
    .o_fdma_wready                      (fdma_wready[2]            ),
    .s_axis_tdata                       (srtip_intf.tdata          ),
    .s_axis_tkeep                       (srtip_intf.tkeep          ),
    .s_axis_tvalid                      (srtip_intf.tvalid         ),
    .s_axis_tready                      (q5_tready                 ),
    .s_axis_tlast                       (srtip_intf.tlast          ),
    .s_axis_tuser                       (srtip_intf.tuser          ) 
);

//---------------------------------------------------------------------------------------
// 仲裁 写DMA申请                                                                                    
//---------------------------------------------------------------------------------------
arbit_dma_wreq # (
    .NUM                                (5                         ) 
)
arbit_dma_wreq_inst (
    .i_sys_clk                          (i_sys_clk                 ),
    .i_sys_rst                          (i_sys_rst                 ),
    .count_en                           (arbit_count_en            ),    

    .o_clrw0_ren                        (o_clrw0_ren               ),
    .i_clrw0_addr                       (i_clrw0_addr              ),
    .i_clrw0_empty                      (i_clrw0_empty             ),
    .o5_dma_head_ren                    (i5_head_info_ren          ),      
    .i5_dma_head_empty                  (o5_head_info_empty        ),
    .i5_dma_head_data                   (o5_head_info              ),  
    .i5_dma_head_addr                   (o5_dma_phy_addr           ),
    //后级模块
    .i_last_frame                       (last_frame                ),
    .i_fdma_waddr                       (fdma_waddr                ),
    .i_fdma_wreq                        (fdma_wreq                 ),
    .i_fdma_wsize                       (fdma_wsize                ),
    .o_fdma_wbusy                       (fdma_wbusy                ),
    .i_fdma_wdata                       (fdma_wdata                ),
    .o_fdma_wvalid                      (fdma_wvalid               ),
    .i_fdma_wready                      (fdma_wready               ),
    //dma接口
    .o_fdma_waddr                       (o_fdma_waddr              ),
    .o_fdma_wreq                        (o_fdma_wreq               ),
    .o_fdma_wsize                       (o_fdma_wsize              ),
    .i_fdma_wbusy                       (i_fdma_wbusy              ),
    .o_fdma_wdata                       (o_fdma_wdata              ),
    .i_fdma_wvalid                      (i_fdma_wvalid             ),
    .o_fdma_wready                      (o_fdma_wready             ) 
  );

endmodule
