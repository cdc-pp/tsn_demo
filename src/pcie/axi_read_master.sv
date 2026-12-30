`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: ALINX榛戦噾
// Engineer: 鑰佹?
// 
// Create Date: 2016/11/17 10:27:06
// Design Name: 
// Module Name: mem_test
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
 module axi_read_master#(
    parameter                           DATA_WAITH                 = 128   ,
    parameter                           ADDR_WAITH                 = 64    
 )(
    // Reset, Clock
    input                               ARESETN                    ,
    input                               ACLK                       ,
    // Master Read Address
    input              [   3: 0]        M_AXI_ARID                 ,
    input              [ADDR_WAITH-1: 0]M_AXI_ARADDR               ,
    input              [   7: 0]        M_AXI_ARLEN                ,
    input              [   2: 0]        M_AXI_ARSIZE               ,
    input              [   1: 0]        M_AXI_ARBURST              ,
    input              [   0: 0]        M_AXI_ARLOCK               ,
    input              [   3: 0]        M_AXI_ARCACHE              ,
    input              [   2: 0]        M_AXI_ARPROT               ,
    input              [   3: 0]        M_AXI_ARQOS                ,
    input                               M_AXI_ARVALID              ,
    output logic                        M_AXI_ARREADY              ,
    // Master Read Data 
    input              [DATA_WAITH-1: 0]M_AXI_RDATA                ,
    input              [  15: 0]        M_AXI_RSTRB                ,
    input                               M_AXI_RLAST                ,
    input                               M_AXI_RVALID               ,
    output logic                        M_AXI_RREADY               ,
    //bid
    output logic      [   3: 0]         M_AXI_BID                  ,
    output logic      [   1: 0]         M_AXI_BRESP                ,
    output logic                        M_AXI_BVALID               ,
    input                               M_AXI_BREADY               ,
    // DMA Bus
    input              [ADDR_WAITH-1: 0]fdma_raddr                 ,
    input                               fdma_rreq                  ,
    input              [  31: 0]        fdma_rsize                 ,//单位字节
    output logic                        fdma_rbusy                 ,
    output logic       [DATA_WAITH-1: 0]fdma_rdata                 ,
    output logic                        fdma_rvalid                ,
    input                               fdma_rready                ,
    //dsb
    input                               h2c_dsc_byp_ready          ,
    output logic                        h2c_dsc_byp_load           ,
    output logic       [ADDR_WAITH-1: 0]h2c_dsc_byp_src_addr       ,
    output logic       [  27: 0]        h2c_dsc_byp_len             //单位字节
);
  
localparam                          AXI_BYTE                   = DATA_WAITH / 8;
localparam                          AXI_BYTE_WIDTH             = $clog2(AXI_BYTE);

typedef enum bit [1:0] {
    S0_IDLE,
    S1_LOAD,
    S2_WAIT,
    S3_DONE
}dsc_st;

dsc_st          dst;
logic           h2c_done;
logic [3:0]     axi_id;
logic [31:0]    rd_cnt=0;
logic [31:0]    lock_fdma_rsize=0;//单位是AXI_BYTE

logic           aw_active       ;
logic           last_burst_done ;

dma_tx_dsc_head     dbg_wd_dsc  ;

assign h2c_dsc_byp_src_addr = fdma_raddr;
assign h2c_dsc_byp_len      = fdma_rsize;

assign M_AXI_ARREADY = (dst == S2_WAIT) && !aw_active && !last_burst_done;

assign M_AXI_BID     = axi_id;
assign M_AXI_BRESP   = 2'd0;
assign fdma_rdata    = reserv_byte(M_AXI_RDATA);
assign fdma_rvalid   = M_AXI_RVALID && M_AXI_RREADY;
assign dbg_wd_dsc    = fdma_rdata;
assign h2c_done = (rd_cnt >= lock_fdma_rsize-1) && M_AXI_RVALID && M_AXI_RREADY && M_AXI_RLAST;

always@(posedge ACLK) begin
    if(!ARESETN) begin 
        dst                             <= S0_IDLE ;
        fdma_rbusy                      <= 1'b0    ;
        h2c_dsc_byp_load                <= 1'b0    ;
        lock_fdma_rsize                 <= 32'd0   ;
    end 
    else begin
        case (dst)
            S0_IDLE: begin 
                fdma_rbusy              <= 'd0;
                if(fdma_rready && h2c_dsc_byp_ready && fdma_rreq)begin
                    dst                 <= S1_LOAD                                                         ;
                    fdma_rbusy          <= 1'b1                                                            ;
                    h2c_dsc_byp_load    <= 1'b1                                                            ;
                    lock_fdma_rsize     <= fdma_rsize[31:AXI_BYTE_WIDTH] + |fdma_rsize[AXI_BYTE_WIDTH-1:0] ;
                end
            end 
            S1_LOAD: begin 
                if(h2c_dsc_byp_load && h2c_dsc_byp_ready)begin
                    h2c_dsc_byp_load    <= 1'b0     ;
                    dst                 <= S2_WAIT  ;
                end 
            end 
            S2_WAIT: begin 
                if(last_burst_done && !aw_active)
                    dst                     <= S3_DONE;
            end 
            S3_DONE: begin 
                dst                     <= S0_IDLE;
                fdma_rbusy              <= 'd0;
            end 
            default: dst                <= S0_IDLE;
        endcase
    end
end

always@(posedge ACLK)begin
    if(!ARESETN || dst == S0_IDLE) begin 
        aw_active       <= 1'b0 ;
        M_AXI_RREADY    <= 1'b0 ;
        M_AXI_BVALID    <= 1'b0 ;
        last_burst_done <= 1'b0 ;
        rd_cnt          <= 32'd0;
        axi_id          <= 4'd0 ;
    end
    else begin
        if(M_AXI_ARVALID && M_AXI_ARREADY)begin
            aw_active    <= 1'b1         ;
            axi_id       <= M_AXI_ARID   ;
            M_AXI_RREADY <= 1'b1         ;
        end
        if(M_AXI_RVALID && M_AXI_RREADY)begin
            rd_cnt       <= rd_cnt + 32'd1;
            if(M_AXI_RLAST)begin
                M_AXI_RREADY <= 1'b0;
                M_AXI_BVALID <= 1'b1;
                if(rd_cnt >= lock_fdma_rsize -1)
                    last_burst_done   <= 1'b1;
            end
        end
        if(M_AXI_BVALID && M_AXI_BREADY)begin
            M_AXI_BVALID <= 1'b0;
            aw_active    <= 1'b0;
        end
    end
end

function logic [DATA_WAITH-1:0] reserv_byte;
    input [DATA_WAITH-1:0] i_data;
    begin 
        for (integer i = 0; i < DATA_WAITH / 8; i++) begin
            reserv_byte[8*i+:8] = i_data[(DATA_WAITH-8*i-8)+:8];
        end
    end
endfunction
  
  /*
  wire [511:0] probe0;
  
  ila_0 u_ila_01(
      .clk   (ACLK), // input wire clk
      
      .probe0(probe0) // input wire [255:0] probe0
   );
   
  assign probe0={M_AXI_ARREADY,M_AXI_ARADDR[31:0],M_AXI_ARLEN,M_AXI_RREADY,M_AXI_RVALID,M_AXI_RLAST,M_AXI_RDATA,sfifo_wren,M_AXI_BVALID,M_AXI_BREADY,M_AXI_ARID,
                  dfifo_wren,dfifo_wrdata,dfifo_empty,dma_rd_vld,rd_state,dma_rd_len,dma_rd_addr,dma_rd_req,M_AXI_ARVALID,
                  h2c_dsc_byp_ready,h2c_dsc_byp_load,h2c_dsc_byp_src_addr[31:0],h2c_dsc_byp_len,tx_state};
  */                
  endmodule       
                  
  