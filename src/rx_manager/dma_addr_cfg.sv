`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/28 19:48:56
// Design Name: 
// Module Name: dma_addr_cfg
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

module dma_addr_cfg#(
    parameter                           AW                         = 13'd13,//BUF索引号位宽
    parameter                           BUF_NUM                    = 1024,
    parameter                           BASE_ADDR_L                = 17'h0_0000,
    parameter                           BASE_ADDR_H                = 17'h0_0000,
    parameter                           ILA_EN                     = 0
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,

    input        [AW-1: 0]              i_buf_id                   ,
    output logic [DMA_AW-1:0]           o_dma_addr                 ,
    //间接寄存器配置
    input ext_reg                       i_ext_reg                  ,
    output ext_reg                      o_ext_reg
);

    logic                               h_bufaddr_ram_wren;
    logic [AW-1:0]                      h_bufaddr_ram_addr;
    logic [31:0]                        h_bufaddr_ram_wdina;
    logic [31:0]                        h_bufaddr_ram_pcie_rdina;

    logic                               l_bufaddr_ram_wren;
    logic [AW-1:0]                      l_bufaddr_ram_addr;
    logic [31:0]                        l_bufaddr_ram_wdina;
    logic [31:0]                        l_bufaddr_ram_pcie_rdina;

    logic                               l_ext_raddr_valid;
    logic                               h_ext_raddr_valid;
    logic                               l_ext_raddr_valid_dly;
    logic                               h_ext_raddr_valid_dly;

`ifndef SIM_MOD
generate
    if(ILA_EN == 1)begin
        ila_256b u_ila_dma_addr
        (
            .clk            (i_sys_clk), // input wire clk 
            .probe0         ({i_buf_id      ,
                              o_dma_addr    ,
                              i_ext_reg     ,
                              o_ext_reg
                            }) // input wire [255:0] probe0
        );        
    end
endgenerate
`endif

generate
    if (DMA_AW == 64) begin
//---------------------------------------------------------------------------------------
// 配置DMA地址                                                                                    
//---------------------------------------------------------------------------------------
//高32配置
always @(posedge i_sys_clk)begin
    if(i_sys_rst == 1'b1)begin
        h_ext_raddr_valid               <= 1'b0;
        h_bufaddr_ram_wren              <= 1'b0;
		h_bufaddr_ram_addr              <= 'd0;
		h_bufaddr_ram_wdina             <= 32'd0;
    end else if(i_ext_reg.exte_reg_wr == 1'b1 && i_ext_reg.exte_reg_send == 1'b1 && i_ext_reg.exte_reg_addr >= BASE_ADDR_H && 
                i_ext_reg.exte_reg_addr < (BASE_ADDR_H + BUF_NUM) && i_ext_reg.exte_addr_valid == 1'b1)begin 

        h_ext_raddr_valid               <= 1'b0;
        h_bufaddr_ram_wren              <= 1'b1;
		h_bufaddr_ram_addr              <= i_ext_reg.exte_reg_addr - BASE_ADDR_H;
		h_bufaddr_ram_wdina             <= i_ext_reg.exte_reg_data;
    end else if(i_ext_reg.exte_reg_rd == 1'b1 && i_ext_reg.exte_reg_send == 1'b1 && i_ext_reg.exte_reg_addr >= BASE_ADDR_H && 
                i_ext_reg.exte_reg_addr < (BASE_ADDR_H + BUF_NUM) && i_ext_reg.exte_addr_valid == 1'b1) begin

        h_ext_raddr_valid               <= 'd1;
        h_bufaddr_ram_wren              <= 1'b0;
        h_bufaddr_ram_addr              <= i_ext_reg.exte_reg_addr - BASE_ADDR_H;
    end else begin
        h_ext_raddr_valid               <= 1'b0;
        h_bufaddr_ram_wren              <= 1'b0;
        h_bufaddr_ram_addr              <= 'd0;
        h_bufaddr_ram_wdina             <= 32'd0;
    end
end 

//低32bit
always @(posedge i_sys_clk)begin
    if(i_sys_rst == 1'b1)begin
        l_ext_raddr_valid               <= 1'b0;
        l_bufaddr_ram_wren              <= 1'b0;
		l_bufaddr_ram_addr              <= 'd0;
		l_bufaddr_ram_wdina             <= 32'd0;
    end else if(i_ext_reg.exte_reg_wr == 1'b1 && i_ext_reg.exte_reg_send == 1'b1 && i_ext_reg.exte_reg_addr >= BASE_ADDR_L && 
                i_ext_reg.exte_reg_addr < (BASE_ADDR_L + BUF_NUM) && i_ext_reg.exte_addr_valid == 1'b1)begin

        l_ext_raddr_valid               <= 1'b0;
        l_bufaddr_ram_wren              <= 1'b1;
		l_bufaddr_ram_addr              <= i_ext_reg.exte_reg_addr - BASE_ADDR_L;
		l_bufaddr_ram_wdina             <= i_ext_reg.exte_reg_data;
    end else if(i_ext_reg.exte_reg_rd == 1'b1 && i_ext_reg.exte_reg_send == 1'b1 && i_ext_reg.exte_reg_addr >= BASE_ADDR_L &&
                i_ext_reg.exte_reg_addr < (BASE_ADDR_L + BUF_NUM) && i_ext_reg.exte_addr_valid == 1'b1) begin

        l_ext_raddr_valid               <= 1'b1;
        l_bufaddr_ram_wren              <= 1'b0;
        l_bufaddr_ram_addr              <= i_ext_reg.exte_reg_addr - BASE_ADDR_L;
        l_bufaddr_ram_wdina             <= 32'd0;
    end else begin 
        l_ext_raddr_valid               <= 1'b0;
        l_bufaddr_ram_wren              <= 1'b0;
        l_bufaddr_ram_addr              <= 'd0;
        l_bufaddr_ram_wdina             <= 32'd0;
    end 
end 

//---------------------------------------------------------------------------------------
// 回读数据                                                                                    
//---------------------------------------------------------------------------------------
initial begin
    o_ext_reg.exte_rdata = 0;
end
always @(posedge i_sys_clk)begin
    if (h_ext_raddr_valid_dly) begin
        o_ext_reg.exte_rdata            <= h_bufaddr_ram_pcie_rdina;
    end else if(l_ext_raddr_valid_dly) begin
        o_ext_reg.exte_rdata            <= l_bufaddr_ram_pcie_rdina;
    end
    o_ext_reg.exte_rdata_valid          <= h_ext_raddr_valid_dly | l_ext_raddr_valid_dly;
    h_ext_raddr_valid_dly               <= h_ext_raddr_valid;
    l_ext_raddr_valid_dly               <= l_ext_raddr_valid;
end

//---------------------------------------------------------------------------------------
// 高32bit                                                                                    
//---------------------------------------------------------------------------------------
tdpram_ctrl_mod # (
    .CLOCKING_MODE                      ("common_clock"            ),//"common_clock", "independent_clock"
    .RAM_STYLE                          ("block"                   ),//"auto", "block", "distributed",
    .WWIDTH                             (32                        ),
    .RWIDTH                             (32                        ),
    .DEPTH                              (BUF_NUM                   ),
    .READ_LATENCY_A                     (1                         ),
    .READ_LATENCY_B                     (1                         ),
    .ADDR_WIDTH_A                       ($clog2(BUF_NUM)           ),
    .ADDR_WIDTH_B                       ($clog2(BUF_NUM)           ) 
) haddr (
    .clka                               (i_sys_clk                 ),
    .rsta                               (0                         ),
    .wea                                (h_bufaddr_ram_wren        ),
    .addra                              (h_bufaddr_ram_addr        ),
    .dina                               (h_bufaddr_ram_wdina       ),
    .douta                              (h_bufaddr_ram_pcie_rdina  ),
    .clkb                               (i_sys_clk                 ),
    .rstb                               (0                         ),
    .web                                (0                         ),
    .addrb                              (i_buf_id                  ),
    .dinb                               (                          ),
    .doutb                              (o_dma_addr[DMA_AW-1:DMA_AW/2]) 
  );

//---------------------------------------------------------------------------------------
// 低32bit                                                                                    
//---------------------------------------------------------------------------------------
  tdpram_ctrl_mod # (
    .CLOCKING_MODE                      ("common_clock"            ),//"common_clock", "independent_clock"
    .RAM_STYLE                          ("block"                   ),//"auto", "block", "distributed",
    .WWIDTH                             (32                        ),
    .RWIDTH                             (32                        ),
    .DEPTH                              (BUF_NUM                   ),
    .READ_LATENCY_A                     (1                         ),
    .READ_LATENCY_B                     (1                         ),
    .ADDR_WIDTH_A                       ($clog2(BUF_NUM)           ),
    .ADDR_WIDTH_B                       ($clog2(BUF_NUM)           ) 
) laddr (
    .clka                               (i_sys_clk                 ),
    .rsta                               (0                         ),
    .wea                                (l_bufaddr_ram_wren        ),
    .addra                              (l_bufaddr_ram_addr        ),
    .dina                               (l_bufaddr_ram_wdina       ),
    .douta                              (l_bufaddr_ram_pcie_rdina  ),
    .clkb                               (i_sys_clk                 ),
    .rstb                               (0                         ),
    .web                                (0                         ),
    .addrb                              (i_buf_id                  ),
    .dinb                               (                          ),
    .doutb                              (o_dma_addr[DMA_AW/2-1:0]  ) 
  );

////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
end else begin : DMA_ADDR_32
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

//低32bit
always @(posedge i_sys_clk)begin
    if(i_sys_rst == 1'b1)begin
        l_ext_raddr_valid               <= 1'b0;
        l_bufaddr_ram_wren              <= 1'b0;
		l_bufaddr_ram_addr              <= 'd0;
		l_bufaddr_ram_wdina             <= 32'd0;
    end else if(i_ext_reg.exte_reg_wr == 1'b1 && i_ext_reg.exte_reg_send == 1'b1 && i_ext_reg.exte_reg_addr >= BASE_ADDR_L && 
                i_ext_reg.exte_reg_addr < (BASE_ADDR_L + BUF_NUM) && i_ext_reg.exte_addr_valid == 1'b1)begin

        l_ext_raddr_valid               <= 1'b0;
        l_bufaddr_ram_wren              <= 1'b1;
		l_bufaddr_ram_addr              <= i_ext_reg.exte_reg_addr - BASE_ADDR_L;
		l_bufaddr_ram_wdina             <= i_ext_reg.exte_reg_data;
    end else if(i_ext_reg.exte_reg_rd == 1'b1 && i_ext_reg.exte_reg_send == 1'b1 && i_ext_reg.exte_reg_addr >= BASE_ADDR_H &&
                i_ext_reg.exte_reg_addr < (BASE_ADDR_H + BUF_NUM) && i_ext_reg.exte_addr_valid == 1'b1) begin

        l_ext_raddr_valid               <= 1'b1;
        l_bufaddr_ram_wren              <= 1'b0;
        l_bufaddr_ram_addr              <= 'd0;
        l_bufaddr_ram_wdina             <= 32'd0;
    end else begin 
        l_ext_raddr_valid               <= 1'b0;
        l_bufaddr_ram_wren              <= 1'b0;
        l_bufaddr_ram_addr              <= 'd0;
        l_bufaddr_ram_wdina             <= 32'd0;
    end 
end 

always @(posedge i_sys_clk)begin
    o_ext_reg.exte_rdata                <= l_bufaddr_ram_pcie_rdina;
    o_ext_reg.exte_rdata_valid          <= l_ext_raddr_valid_dly;
    l_ext_raddr_valid_dly               <= l_ext_raddr_valid;
end


  tdpram_ctrl_mod # (
    .CLOCKING_MODE                      ("common_clock"            ),//"common_clock", "independent_clock"
    .RAM_STYLE                          ("block"                   ),//"auto", "block", "distributed",
    .WWIDTH                             (32                        ),
    .RWIDTH                             (32                        ),
    .DEPTH                              (BUF_NUM                   ),
    .READ_LATENCY_A                     (1                         ),
    .READ_LATENCY_B                     (1                         ),
    .ADDR_WIDTH_A                       ($clog2(BUF_NUM)           ),
    .ADDR_WIDTH_B                       ($clog2(BUF_NUM)           ) 
  ) buf_addr (
    .clka                               (i_sys_clk                 ),
    .rsta                               (0                         ),
    .wea                                (l_bufaddr_ram_wren        ),
    .addra                              (l_bufaddr_ram_addr        ),
    .dina                               (l_bufaddr_ram_wdina       ),
    .douta                              (l_bufaddr_ram_pcie_rdina  ),
    .clkb                               (i_sys_clk                 ),
    .rstb                               (0                         ),
    .web                                (0                         ),
    .addrb                              (i_buf_id                  ),
    .dinb                               (                          ),
    .doutb                              (o_dma_addr[DMA_AW/2-1:0]  ) 
  );
end 
endgenerate    




endmodule
