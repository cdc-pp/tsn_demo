`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/20 20:40:56
// Design Name: 
// Module Name: dma_cache_manager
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

module dma_cache_manager#(
    parameter                           CH_NUM                     = 5     ,//5个优先级
    parameter                           RAM_DEPTH                  = 4096  ,//双buffer总深度(2x2048)
    parameter                           RAM_AW                     = $clog2(RAM_DEPTH)
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    output logic [4:0]                  o_tready                   ,   
    //dma to fpga
    input        [2:0]                  i_ch                       ,
    input                               i5_last_req                ,//q5 最后一个4K请求
    input                               i5_first_req               ,
    input              [DMA_AW-1: 0]    i_fdma_raddr               ,
    input                               i_fdma_rreq                ,
    input              [  31: 0]        i_fdma_rsize               ,//单位字节
    input                               i_fdma_rbusy               ,
    input              [DMA_DW-1: 0]    i_fdma_rdata               ,
    input                               i_fdma_rvalid              ,
    input                               i_fdma_rready              ,
    //清W0 W1
    input                               i_clrw0_ren                ,
    output logic        [DMA_AW-1: 0]   o_clrw0_addr               ,
    output logic                        o_clrw0_empty              ,
    //RAM ctrl
    output logic        [CH_NUM-1:0]    o_sfifo_empty              ,
    input               [CH_NUM-1:0]    i_sfifo_ren                ,
    output logic      [DMA_CACHE_BW-1:0]o_sfifo_rdata[CH_NUM]      ,
    output logic        [DMA_DW-1:0]    o_ram_rdata[CH_NUM]        ,
    input  logic        [RAM_AW-1:0]    i_ram_raddr[CH_NUM]

);

typedef enum bit [1:0] { 
    S0_IDLE,
    S1_WRITE,
    S2_DONE
} dma_st;
dma_st                      st;

dma_cache_info              info[CH_NUM];
logic [2:0]                 lock_ch=0;
logic [RAM_AW-1:0]          lock_saddr[CH_NUM];
logic                       wr_bank[CH_NUM];//0:bank0(0~2047), 1:bank1(2048~4095)

//bram ctrl
logic                       q_wen[CH_NUM];
logic [RAM_AW-1:0]          q_waddr[CH_NUM];
logic [DMA_DW-1:0]          q_wdata[CH_NUM];
logic [RAM_AW-1:0]          q_raddr[CH_NUM];
logic [DMA_DW-1:0]          q_rdata[CH_NUM];
//sfifo
logic                       sfifo_wen[CH_NUM];
logic [DMA_CACHE_BW-1:0]    sfifo_wdata[CH_NUM];
logic                       sfifo_ren[CH_NUM];
logic [DMA_CACHE_BW-1:0]    sfifo_rdata[CH_NUM];
logic                       sfifo_pful[CH_NUM];
logic                       sfifo_empty[CH_NUM];
logic [3:0]                 wr_count[CH_NUM];
logic [3:0]                 rd_count[CH_NUM];


initial begin
    for (integer i = 0; i < CH_NUM; i++) begin
        lock_saddr[i] = 0;
        q_wen[i] = 0;
        q_waddr[i] = 0;
        q_wdata[i] = 0;
        info[i] = 0;
        wr_bank[i] = 0;
    end
end


assign o_tready = {!sfifo_pful[4],!sfifo_pful[3],!sfifo_pful[2],!sfifo_pful[1],!sfifo_pful[0]};

//---------------------------------------------------------------------------------------
// 缓存DMA数据 RAM + SFIFO 
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin 
        st                              <= S0_IDLE;
    end else begin
        case (st)
            S0_IDLE: begin
                st                      <= i_fdma_rreq && !i_fdma_rbusy ? S1_WRITE : S0_IDLE;
                lock_ch                 <= i_fdma_rreq && !i_fdma_rbusy ? i_ch : lock_ch;
                // 请求被受理时锁存本次DMA传输在RAM中的写起始地址；
                // 原写法在S1_WRITE里用 rreq&&!rbusy 锁存，但 axi_read_master 收到rreq的同一拍就拉高rbusy，
                // 条件恒不成立，导致 lock_saddr 一直保持旧值(0)，后续4K分块/多buf的 saddr 全部错误
                if (i_fdma_rreq && !i_fdma_rbusy)
                    lock_saddr[i_ch]    <= q_waddr[i_ch];
            end
            S1_WRITE: begin
                st                      <= i_fdma_rreq == 0 && i_fdma_rbusy==0 ? S2_DONE : S1_WRITE;
                q_wen[lock_ch]          <= i_fdma_rvalid;
                q_wdata[lock_ch]        <= i_fdma_rdata;
            end
            S2_DONE: begin 
                st                      <= S0_IDLE;
                q_wen[lock_ch]          <= 'd0;
            end 
            default:st                  <= S0_IDLE; 
        endcase
    end
end

`ifndef SIM_MOD
ila_256b u_ila_data_in
(
    .clk            (i_sys_clk), // input wire clk 
    .probe0         ({st, lock_ch, i_fdma_rvalid, i_fdma_rreq,  i_fdma_rbusy}) // input wire [255:0] probe0
);
`endif

//写RAM 地址
always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin
        for (integer i = 0; i < CH_NUM; i++) begin
            q_waddr[i]                  <= 'd0;
            wr_bank[i]                  <= 1'b0;
        end
    end
    //双buffer乒乓：一个buffer写完(Q5最后4K请求/其它通道每包)后切到另一bank起始地址
    else if(st == S2_DONE)begin
        if(lock_ch == 3'd2)begin
            if(i5_last_req)begin
                wr_bank[lock_ch]        <= ~wr_bank[lock_ch];
                q_waddr[lock_ch]        <= {~wr_bank[lock_ch], {(RAM_AW-1){1'b0}}};
            end
        end
        else begin
            wr_bank[lock_ch]            <= ~wr_bank[lock_ch];
            q_waddr[lock_ch]            <= {~wr_bank[lock_ch], {(RAM_AW-1){1'b0}}};
        end
    end
    else if(q_wen[lock_ch]) begin
        q_waddr[lock_ch]                <= q_waddr[lock_ch] + 'd1;
    end
end
//写长度统计
always@(posedge i_sys_clk) begin
    if(st == S0_IDLE) begin 
        for (integer i = 0; i < CH_NUM; i++) begin
            info[i].dlen                <= 'd0;
        end
    end else if (st == S1_WRITE && i_fdma_rvalid) begin
        info[lock_ch].dlen              <= info[lock_ch].dlen + 'd1;
    end
end 
//写SOP
always@(posedge i_sys_clk) begin
    if(st == S0_IDLE) begin 
        for (integer i = 0; i < CH_NUM; i++) begin
            info[i].sop                 <= 'd0;
        end
    end else if (st == S2_DONE) begin
        info[lock_ch].sop               <= 'd0;
    end else if (st == S1_WRITE && lock_ch == 2 && i5_first_req) begin
        info[lock_ch].sop               <= 'd1;
    end else if (st == S1_WRITE && lock_ch != 2) begin
        info[lock_ch].sop               <= 'd1;
    end
end 
//eop
always@(posedge i_sys_clk) begin
    if(st == S0_IDLE) begin 
        for (integer i = 0; i < CH_NUM; i++) begin
            info[i].eop                 <= 'd0;
        end
    end else if (st == S2_DONE) begin
        info[lock_ch].eop               <= 'd0;
    end else if (st == S1_WRITE && lock_ch == 2 && i5_last_req) begin
        info[lock_ch].eop               <= 'd1;
    end else if (st == S1_WRITE && lock_ch != 2) begin
        info[lock_ch].eop               <= 'd1;
    end
end 
//通道号
always@(posedge i_sys_clk) begin
    info[lock_ch].ch <= lock_ch[1:0];
    for (integer i = 0; i < CH_NUM; i++) begin
        info[i].saddr <= lock_saddr[i];
    end
end 
//---------------------------------------------------------------------------------------
// DMA缓存 Q7 Q6 Q3 Q0
//---------------------------------------------------------------------------------------
generate
    for(genvar i = 0 ; i < CH_NUM ; i++) begin 
        //ram 帧起始地址
        // assign info[i].saddr = lock_saddr[i];
        //写sfifo
        assign sfifo_wen[i]         = st == S2_DONE && lock_ch == i;
        assign sfifo_wdata[i]       = info[i];

        assign sfifo_ren[i]         = i_sfifo_ren[i];
        assign o_sfifo_rdata[i]     = sfifo_rdata[i];
        assign o_sfifo_empty[i]     = sfifo_empty[i];

        assign q_raddr[i]           = i_ram_raddr[i];
        assign o_ram_rdata[i]       = q_rdata[i];

        xpm_ram_sdpram#(
            .VIVADO_VERSION                     ("2022.2"                  ),//"2017.4"
            .ADDR_WIDTH_A                       (RAM_AW                    ),//Range: 1 - 20. Default value = 6.
            .ADDR_WIDTH_B                       (RAM_AW                    ),//Range: 1 - 20. Default value = 6.
            .CLOCKING_MODE                      ("common_clock"            ),//Allowed values: common_clock, independent_clock. Default value = common_clock.
            .MEMORY_PRIMITIVE                   ("block"                   ),//Allowed values: auto, block, distributed, ultra. Default value = auto.
            .READ_DATA_WIDTH_B                  (DMA_DW                    ),//Range: 1 - 4608. Default value = 32.
            .READ_LATENCY_B                     (1                         ),//Range: 0 - 100. Default value = 2.
            .WRITE_DATA_WIDTH_A                 (DMA_DW                    ),//Range: 1 - 4608. Default value = 32.
            .WRITE_MODE_B                       ("read_first"              ) //Allowed values: read_first, no_change, write_first. Default value = read_first.
        )u_bram_cache(
            .i_wrclk                            (i_sys_clk                 ),
            .i_ena                              (1'b1                      ),
            .i_wen                              (q_wen[i]                  ),
            .i_wraddra                          (q_waddr[i]                ),
            .i_wrdataa                          (q_wdata[i]                ),
            .i_rdclk                            (i_sys_clk                 ),
            .i_enb                              (1'b1                      ),
            .i_rdaddrb                          (q_raddr[i]                ),
            .o_rddatab                          (q_rdata[i]                ) 
        );
        sfifo_w25_d16 u_sfifo (
            .clk                                (i_sys_clk                 ),// input wire clk
            .rst                                (i_sys_rst                 ),// input wire [24 : 0] din
            .din                                (sfifo_wdata[i]            ),// input wire [24 : 0] din
            .wr_en                              (sfifo_wen[i]              ),// input wire wr_en
            .rd_en                              (sfifo_ren[i]              ),// input wire rd_en
            .dout                               (sfifo_rdata[i]            ),// output wire [24 : 0] dout
            .full                               (                          ),// output wire full
            .empty                              (sfifo_empty[i]            ),// output wire empty
            .data_count                         (rd_count[i]               ) // output wire [10 : 0] data_count
          );
        // xpm_fifo_gen #(
        //     .FIFO_TYPE                          ("sync"                    ),// sync or async
        //     .W_WIDTH                            (DMA_CACHE_BW              ),//32 ,
        //     .R_WIDTH                            (DMA_CACHE_BW              ),//32 ,
        //     .DEPTH                              (16                        ),//512,
        //     .READ_MODE                          ("fwft"                    ),// std or fwft;
        //     .FIFO_MEMORY_TYPE                   ("distributed"             ),//auto, block, distributed, or ultra(sync);
        //     .READ_LATENCY                       (0                         ),
        //     .PROG_FULL                          (10                        ),//DEPTH/4*3,
        //     .PROG_EMPTY                         (10                        ) //DEPTH/4,
        // )u_sfifo(
        //     .i_reset_n                          (!i_sys_rst                ),
        //     .i_wr_clk                           (i_sys_clk                 ),
        //     .i_wr_en                            (sfifo_wen[i]              ),
        //     .i_din                              (sfifo_wdata[i]            ),
        //     .i_rd_clk                           (i_sys_clk                 ),
        //     .i_rd_en                            (sfifo_ren[i]              ),
        //     .o_dout                             (sfifo_rdata[i]            ),
        //     .o_full                             (                          ),
        //     .o_empty                            (sfifo_empty[i]            ),
        //     .o_prog_full                        (                          ),
        //     .o_prog_empty                       (                          ),
        //     .o_al_empty                         (                          ),
        //     .o_al_full                          (                          ),
        //     .o_wr_count                         (wr_count[i]               ), 
        //     .o_rd_count                         (rd_count[i]               ) 
        // );
    end 
endgenerate

//assign sfifo_pful[0] = rd_count[2] >= 7 ? 'd1 : 'd0;
//assign sfifo_pful[1] = rd_count[2] >= 7 ? 'd1 : 'd0;
//assign sfifo_pful[2] = rd_count[2] >= 3 ? 'd1 : 'd0;
//assign sfifo_pful[3] = rd_count[2] >= 7 ? 'd1 : 'd0;
//assign sfifo_pful[4] = rd_count[2] >= 7 ? 'd1 : 'd0;

assign sfifo_pful[0] = rd_count[0] >= 6 ? 'd1 : 'd0;
assign sfifo_pful[1] = rd_count[1] >= 6 ? 'd1 : 'd0;
assign sfifo_pful[2] = rd_count[2] >= 3 ? 'd1 : 'd0;
assign sfifo_pful[3] = rd_count[3] >= 6 ? 'd1 : 'd0;
assign sfifo_pful[4] = rd_count[4] >= 6 ? 'd1 : 'd0;

//---------------------------------------------------------------------------------------
// 清W0 W1                                                                                    
//---------------------------------------------------------------------------------------
logic               clrw0_fifo_wen;
logic [DMA_AW-1:0]  clrw0_fifo_wdata;
logic [DMA_AW-1:0]  lock_fdma_addr=0;
logic [DMA_AW-1:0]  q5_buf_base=0;

always@(posedge i_sys_clk) begin
    if(i_sys_rst) begin
        lock_fdma_addr  <= 'd0;
        q5_buf_base     <= 'd0;
        clrw0_fifo_wen  <= 1'b0;
        clrw0_fifo_wdata <= 'd0;
    end else begin
        if(st == S0_IDLE && i_fdma_rreq && !i_fdma_rbusy) begin
            lock_fdma_addr <= i_fdma_raddr;
            // Q5一个32K buf拆成多个4K DMA请求，记录buffer首地址
            if(i_ch == 3'd2 && i5_first_req)
                q5_buf_base <= i_fdma_raddr;
        end
        clrw0_fifo_wen <= 1'b0;
        if(st == S2_DONE) begin
            if(lock_ch == 3'd2) begin
                // Q5只在最后一个4K分块完成后清一次该buf的描述头(W0/W1)，
                // 原来每个4K分块都清一次，会额外占用大量FDMA写事务并清错地址
                if(info[lock_ch].eop) begin
                    clrw0_fifo_wen   <= 1'b1;
                    clrw0_fifo_wdata <= q5_buf_base;
                end
            end else begin
                clrw0_fifo_wen   <= 1'b1;
                clrw0_fifo_wdata <= lock_fdma_addr;
            end
        end
    end
end


logic     [15:0]    clrw0_rd_cnt       ;
logic     [15:0]    clrw0_wr_cnt       ;
always@(posedge i_sys_clk or posedge i_sys_rst)begin
    if(i_sys_rst == 1'b1)begin
        clrw0_rd_cnt   <= 'd0;
        clrw0_wr_cnt   <= 'd0;
    end
    else begin
        if(i_clrw0_ren == 1'b1)
            clrw0_rd_cnt   <= clrw0_rd_cnt + 1'b1;
        if(clrw0_fifo_wen == 1'b1)
            clrw0_wr_cnt   <= clrw0_wr_cnt + 1'b1;
    end
end

`ifndef SIM_MOD
ila_256b u_ila_clrw0w1
(
    .clk            (i_sys_clk), // input wire clk 
    .probe0         ({i_clrw0_ren,
                      o_clrw0_empty,
                      o_clrw0_addr ,
                      clrw0_wr_cnt ,
                      clrw0_rd_cnt
                    }) // input wire [255:0] probe0
);
`endif

xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (DMA_AW                    ),//32 ,
    .R_WIDTH                            (DMA_AW                    ),//32 ,
    .DEPTH                              (256                       ),//256, 侧路节流时缓存更多clrw0请求
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("distributed"             ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (10                        ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_clrw0(
    .i_reset_n                          (!i_sys_rst                ),
    .i_wr_clk                           (i_sys_clk                 ),
    .i_wr_en                            (clrw0_fifo_wen            ),
    .i_din                              (clrw0_fifo_wdata          ),
    .i_rd_clk                           (i_sys_clk                 ),
    .i_rd_en                            (i_clrw0_ren               ),
    .o_dout                             (o_clrw0_addr              ),
    .o_full                             (                          ),
    .o_empty                            (o_clrw0_empty             ),
    .o_prog_full                        (                          ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);

endmodule
