`timescale 1ns/1ps
import pci_pkg::*;
module tb_dma_req_flow;
    reg clk = 0; always #5 clk = ~clk;
    reg rst = 1;
    reg [4:0] tready = 5'b11111;
    reg txdone = 0;
    reg [2:0] tx_ch = 0;
    wire o0_rden, o3_rden, o5_rden, o6_rden, o7_rden;
    wire [12:0] o0_addr, o3_addr, o5_addr, o6_addr, o7_addr;
    wire [2:0] o_ch;
    wire o_last_req, o_first_req, o_dma_req;
    wire [31:0] o_dma_rlen;
    wire [DMA_AW-1:0] o_dma_raddr;
    reg dma_rbusy = 0;
    wire dma_rack = o_dma_req;

    dma_rreq_arbit #(.AW(13), .TYPE_4K_TURN(1)) u_arb (
        .i_sys_clk(clk), .i_sys_rst(rst),
        .i_tready(tready), .i_txdone(txdone), .i_tx_ch(tx_ch),
        .o0_tbuf_fifo_rden(o0_rden), .i0_tbuf_empty(1'b1), .i0_tbuf_index(13'd0), .i0_tbuf_rlen(11'd0), .o0_dma_raddr(o0_addr), .i0_dma_addr(12'd0),
        .o3_tbuf_fifo_rden(o3_rden), .i3_tbuf_empty(1'b1), .i3_tbuf_index(13'd0), .i3_tbuf_rlen(11'd0), .o3_dma_raddr(o3_addr), .i3_dma_addr(12'd0),
        .o5_tbuf_fifo_rden(o5_rden), .i5_tbuf_empty(1'b0), .i5_tbuf_index(13'd0), .i5_tbuf_rlen(11'd82), .o5_dma_raddr(o5_addr), .i5_dma_addr(12'd0),
        .o6_tbuf_fifo_rden(o6_rden), .i6_tbuf_empty(1'b1), .i6_tbuf_index(13'd0), .i6_tbuf_rlen(11'd0), .o6_dma_raddr(o6_addr), .i6_dma_addr(12'd0),
        .o7_tbuf_fifo_rden(o7_rden), .i7_tbuf_empty(1'b1), .i7_tbuf_index(13'd0), .i7_tbuf_rlen(11'd0), .o7_dma_raddr(o7_addr), .i7_dma_addr(12'd0),
        .o_ch(o_ch), .o_last_req(o_last_req), .o_first_req(o_first_req),
        .o_dma_req(o_dma_req), .o_dma_rlen(o_dma_rlen), .o_dma_raddr(o_dma_raddr),
        .i_dma_rbusy(dma_rbusy), .i_dma_rack(dma_rack)
    );

    integer req_cnt = 0, rden_cnt = 0;
    always @(posedge clk) begin
        if (!rst && dma_rack && o_dma_req) req_cnt = req_cnt + 1;
        if (!rst && o5_rden) rden_cnt = rden_cnt + 1;
    end
    integer before_done, after_done;
    initial begin
        repeat (5) @(posedge clk);
        rst <= 0;
        repeat (500) @(posedge clk);
        before_done = req_cnt;
        $display("BEFORE txdone: req_cnt=%0d rden_cnt=%0d bufcnt2=%0d", req_cnt, rden_cnt, u_arb.buf_cnt[2]);
        txdone <= 1; tx_ch <= 3'd2;
        @(posedge clk);
        txdone <= 0; tx_ch <= 3'd0;
        repeat (500) @(posedge clk);
        after_done = req_cnt;
        $display("AFTER  txdone: req_cnt=%0d rden_cnt=%0d bufcnt2=%0d", req_cnt, rden_cnt, u_arb.buf_cnt[2]);
        if (before_done == 6 && after_done == 9)
            $display("FLOW_TEST_PASS");
        else
            $display("FLOW_TEST_FAIL before=%0d after=%0d", before_done, after_done);
        $finish;
    end
endmodule
