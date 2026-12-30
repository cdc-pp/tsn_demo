`timescale 1ns/1ps
// Check clrw0 (clear W0/W1) generation for Q5 4K-split buffer vs non-Q5:
// Q5 buffer must generate only one clear at the buffer base after the last 4K chunk.
module tb_clrw0_check;
  reg clk=0; always #5 clk=~clk;
  reg rst=1;

  reg  [2:0] dma_ch=0;
  reg i5_last_req=0, i5_first_req=0;
  reg [63:0] fdma_raddr=0;
  reg fdma_rreq=0, fdma_rbusy=0;
  reg [31:0] fdma_rsize=0;
  reg [127:0] fdma_rdata=0;
  reg fdma_rvalid=0;
  wire [4:0] tready, sfifo_empty, sfifo_ren;
  wire [24:0] sfifo_rdata[0:4];
  wire [127:0] ram_rdata[0:4];
  wire [11:0] ram_raddr[0:4];
  wire [63:0] clrw0_addr; wire clrw0_empty;
  reg clrw0_ren=0;
  reg [11:0] i_ram_raddr[0:4];

  dma_cache_manager #(.CH_NUM(5),.RAM_DEPTH(4096),.RAM_AW(12)) dut(
    .i_sys_clk(clk),.i_sys_rst(rst),.o_tready(tready),
    .i_ch(dma_ch),.i5_last_req(i5_last_req),.i5_first_req(i5_first_req),
    .i_fdma_raddr(fdma_raddr),.i_fdma_rreq(fdma_rreq),.i_fdma_rsize(fdma_rsize),
    .i_fdma_rbusy(fdma_rbusy),.i_fdma_rdata(fdma_rdata),.i_fdma_rvalid(fdma_rvalid),
    .i_fdma_rready(1'b1),
    .i_clrw0_ren(clrw0_ren),.o_clrw0_addr(clrw0_addr),.o_clrw0_empty(clrw0_empty),
    .o_sfifo_empty(sfifo_empty),.i_sfifo_ren(5'd0),.o_sfifo_rdata(sfifo_rdata),
    .o_ram_rdata(ram_rdata),.i_ram_raddr(i_ram_raddr)
  );

  integer errors=0;
  integer clr_cnt=0;
  reg [63:0] clr_addr[0:7];

  // pop clrw0 entries and record
  always @(posedge clk) begin
    if(!rst) begin
      if(!clrw0_empty && !clrw0_ren) begin
        clrw0_ren <= 1'b1;
      end else if(clrw0_ren) begin
        // clrw0_addr valid in fwft; record before pop
        clr_addr[clr_cnt] = clrw0_addr;
        clr_cnt = clr_cnt + 1;
        clrw0_ren <= 1'b0;
      end
    end
  end

  task automatic dma_xfer(input [2:0] ch, input [63:0] raddr,
                          input reg first, input reg last, input integer nwords);
    integer i;
    begin
      @(negedge clk);
      dma_ch=ch; fdma_raddr=raddr; i5_first_req=first; i5_last_req=last;
      fdma_rreq=1;
      @(posedge clk); fdma_rbusy <= 1;
      @(posedge clk); fdma_rreq <= 0;
      for(i=0;i<nwords;i=i+1) begin
        @(negedge clk); fdma_rvalid=1; fdma_rdata=128'h1000+i;
      end
      @(negedge clk); fdma_rvalid=0;
      @(posedge clk); fdma_rbusy <= 0;
      @(posedge clk); @(posedge clk); @(posedge clk);
      i5_first_req=0; i5_last_req=0;
    end
  endtask

  initial begin
    clrw0_ren=0;
    repeat(5) @(posedge clk); rst<=0; @(posedge clk);
    // Q5 2 chunks: chunk0 first raddr=0x1000, chunk1 last raddr=0x2000
    dma_xfer(3'd2, 64'h1000, 1'b1, 1'b0, 8);
    if(clr_cnt!=0) begin $display("FAIL Q5 chunk0 generated clr cnt=%0d",clr_cnt); errors=errors+1; end
    dma_xfer(3'd2, 64'h2000, 1'b0, 1'b1, 8);
    repeat(5) @(posedge clk);
    if(clr_cnt!=1) begin $display("FAIL Q5 after last cnt=%0d exp1",clr_cnt); errors=errors+1; end
    else if(clr_addr[0]!==64'h1000) begin $display("FAIL Q5 clr addr=%h exp1000",clr_addr[0]); errors=errors+1; end
    // non-Q5 one request -> one clear at its own raddr
    dma_xfer(3'd3, 64'h7000, 1'b0, 1'b0, 8);
    repeat(5) @(posedge clk);
    if(clr_cnt!=2) begin $display("FAIL after Q6 cnt=%0d exp2",clr_cnt); errors=errors+1; end
    else if(clr_addr[1]!==64'h7000) begin $display("FAIL Q6 clr addr=%h exp7000",clr_addr[1]); errors=errors+1; end
    if(errors==0) $display("CLRW0_PASS cnt=%0d addr0=%h addr1=%h",clr_cnt,clr_addr[0],clr_addr[1]);
    else $display("CLRW0_FAIL errors=%0d",errors);
    $finish;
  end
  initial begin #100000; $display("TIMEOUT"); $finish; end
endmodule
