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
module axi_write_master#(
    parameter                           DATA_WAITH                 = 128   ,
    parameter                           ADDR_WAITH                 = 64    
 )
(
    input                               ARESETN                    ,
    input                               ACLK                       ,
    input              [   3: 0]        M_AXI_AWID                 ,
    input              [ADDR_WAITH-1: 0]M_AXI_AWADDR               ,
    input              [   7: 0]        M_AXI_AWLEN                ,// Burst Length: 0-255
    input              [   2: 0]        M_AXI_AWSIZE               ,// Burst Size
    input              [   1: 0]        M_AXI_AWBURST              ,// Burst Type
    input                               M_AXI_AWLOCK               ,
    input              [   3: 0]        M_AXI_AWCACHE              ,
    input              [   2: 0]        M_AXI_AWPROT               ,
    input              [   3: 0]        M_AXI_AWQOS                ,
    input                               M_AXI_AWVALID              ,
    output logic                        M_AXI_AWREADY              ,
    output logic       [3:0]            M_AXI_RID                  ,
    output logic       [DATA_WAITH-1: 0]M_AXI_WDATA                ,
    output logic       [   1: 0]        M_AXI_WRESP                ,
    output logic                        M_AXI_WLAST                ,
    output logic                        M_AXI_WVALID               ,
    input                               M_AXI_WREADY               ,
    input              [ADDR_WAITH-1: 0]fdma_waddr                 ,
    input                               fdma_wreq                  ,
    input              [  31: 0]        fdma_wsize                 ,
    output logic                        fdma_wbusy                 ,
    input              [DATA_WAITH-1: 0]fdma_wdata                 ,
    output logic                        fdma_wvalid                ,
    input                               fdma_wready                ,
    input                               c2h_dsc_byp_ready          ,
    output logic       [ADDR_WAITH-1: 0]c2h_dsc_byp_dst_addr       ,
    output logic       [  27: 0]        c2h_dsc_byp_len            ,
    output logic                        c2h_dsc_byp_load
);

    localparam AXI_BYTE      = DATA_WAITH / 8;       // 每 beat 字节数 (16)
    localparam AXI_BYTE_WIDTH= $clog2(AXI_BYTE);     // (4)
    localparam LEN_4K_SIZE   = (4096 / AXI_BYTE);    // 4KB 对应的 beat 数 (256)
    localparam CNT_W         =  $clog2(LEN_4K_SIZE);// (8)
    
    dma_rx_dsc_head     dbg_rd_dsc  ;

    typedef enum bit [1:0] {
        S0_IDLE,
        S1_LOAD,
        S2_WAIT,
        S3_DONE
    } dsc_st;

    dsc_st             dst;
    logic              c2h_done;
    logic    [3:0]     axi_id;
    logic    [31:0]    wd_cnt        = 32'd0;   // 段内已发 beat
    logic    [31:0]    lock_fdma_wsize = 32'd0; // 总 beat = ceil(size/16)
    logic              awready;
    logic              ar_active;             // 段起始，允许接受外部 AW
    logic    [ 7:0]    burst_rem;             // 段内突发剩余 beat

    // 描述符 bypass
    assign c2h_dsc_byp_dst_addr = fdma_waddr;
    assign c2h_dsc_byp_len      = fdma_wsize;

    assign M_AXI_AWREADY = (dst == S2_WAIT) && !ar_active;
    assign M_AXI_RID     = axi_id;
    assign M_AXI_WRESP   = 2'd0;
    assign M_AXI_WDATA   = reserv_byte(fdma_wdata);
    assign fdma_wvalid   = M_AXI_WVALID && M_AXI_WREADY;
     
    assign dbg_rd_dsc    = fdma_wdata   ;

    // ---- 跨 4K 关键：WLAST 在两个条件触发 ----
    // (1) 段内累计到达 4KB 边界 (256 beat) -> 每 4K 切一段
    // (2) 累计到达总 beat 数               -> 整段传输结束
    assign M_AXI_WLAST = (M_AXI_WVALID && M_AXI_WREADY && (wd_cnt[7:0]   == (LEN_4K_SIZE - 1)))  ||
                         (M_AXI_WVALID && M_AXI_WREADY && (wd_cnt[31:0]  == (lock_fdma_wsize - 1)));

    assign c2h_done = (M_AXI_WVALID && M_AXI_WREADY && (wd_cnt[31:0] == (lock_fdma_wsize - 1)));

    // 状态机：参数加载
    always@(posedge ACLK) begin
        if(!ARESETN) begin 
            dst                 <= S0_IDLE;
            fdma_wbusy          <= 1'b0;
            c2h_dsc_byp_load    <= 1'b0;
            lock_fdma_wsize     <= 32'd0;
        end 
        else begin
            case (dst)
                S0_IDLE: begin                 
                    fdma_wbusy          <= 1'b0;
                    c2h_dsc_byp_load    <= 1'b0;
                    if(fdma_wready && c2h_dsc_byp_ready && fdma_wreq)begin
                        dst                 <= S1_LOAD;
                        fdma_wbusy          <= 1'b1;
                        c2h_dsc_byp_load    <= 1'b1;
                        lock_fdma_wsize     <= fdma_wsize[31:AXI_BYTE_WIDTH] + |fdma_wsize[AXI_BYTE_WIDTH-1:0];
                    end
                end
                S1_LOAD: begin
                    if(c2h_dsc_byp_load && c2h_dsc_byp_ready && fdma_wreq)begin
                        c2h_dsc_byp_load    <= 1'b0;
                        dst                 <= S2_WAIT;
                    end
                end 
                S2_WAIT: begin
                    if(c2h_done)
                        dst <= S3_DONE;
                end 
                S3_DONE: begin 
                    dst        <= S0_IDLE;
                    fdma_wbusy <= 'd0;
                end 
                default: dst <= S0_IDLE;
            endcase
        end
    end 

    // 数据发送 + 跨 4K 计数
    always@(posedge ACLK) begin
        if(!ARESETN || dst == S0_IDLE)begin
            ar_active    <= 1'b0 ;
            M_AXI_WVALID <= 1'b0 ;
            burst_rem    <= 8'd0 ;
            wd_cnt       <= 32'd0;
            axi_id       <= 4'd0 ;
        end 
        else begin
            // 段起始：接受外部一段的 AW
            if(M_AXI_AWVALID && M_AXI_AWREADY)begin
                ar_active    <= 1'b0;
                axi_id       <= M_AXI_AWID ;
                burst_rem    <= M_AXI_AWLEN;
                wd_cnt       <= 32'd0;
                M_AXI_WVALID <= 1'b1;
            end
            // 逐 beat 发送
            if(M_AXI_WVALID && M_AXI_WREADY)begin
                wd_cnt <= wd_cnt + 1'b1;
                if(burst_rem == 8'd0)begin
                    M_AXI_WVALID <= 1'b0;
                    ar_active    <= 1'b0;
                end 
                else begin
                    burst_rem <= burst_rem - 8'd1;
                end
            end
        end
    end

    // awready
    always@(posedge ACLK) begin
        if(!ARESETN) begin 
            awready <= 'd0;
        end else if(!awready && M_AXI_AWVALID && M_AXI_AWREADY) begin 
            awready <= 'd1;
        end else if(M_AXI_WVALID && M_AXI_WREADY && M_AXI_WLAST) begin 
            awready <= 'd0;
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

ila_0 u_ila_01 (
    .clk   (ACLK), // input wire clk
    
    .probe0(probe0) // input wire [255:0] probe0
 );
 
assign probe0={dma_wr_ren,dma_wr_req,dma_wr_addr,dma_wr_len,dma_wdata,wr_state,M_AXI_AWVALID,M_AXI_WLAST,M_AXI_WVALID,
				M_AXI_AWREADY,M_AXI_WREADY,reg_w_len,M_AXI_AWADDR,c2h_dsc_byp_ready,c2h_dsc_byp_dst_addr[31:0],c2h_dsc_byp_len,
				c2h_dsc_byp_load,rd_cnt,M_AXI_AWLEN,M_AXI_AWID,rx_state,M_AXI_AWADDR[31:0]};
*/
endmodule
     