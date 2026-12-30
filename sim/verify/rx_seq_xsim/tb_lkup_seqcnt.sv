`timescale 1ns/1ps
module tb_lkup_seqcnt;
  reg clk=0; always #5 clk=~clk;
  reg rst=1;
  reg [12:0] addr=0;
  reg [3:0] msg=0; reg [9:0] frag=0; reg sop=0,eop=0,valid=0;
  wire err;
  lkup_seqcnt #(.RAM_DW(16),.RAM_DP(8192)) dut(
    .i_sys_clk(clk), .i_sys_rst(rst),
    .i_lkup_addr(addr), .i_lkup_msgseq(msg), .i_lkup_fragseq(frag),
    .i_lkup_sop(sop), .i_lkup_eop(eop),
    .i_lkup_seqcnt_valid(valid), .o_seq_cnt_err(err)
  );
  integer errors=0;
  task automatic send(input [12:0] a, input s, input e, input [3:0] m, input [9:0] f, input exp_err, input [255:0] name);
    begin
      @(negedge clk); addr=a; sop=s; eop=e; msg=m; frag=f; valid=1;
      @(negedge clk); valid=0;
      repeat(5) @(posedge clk);
      if (err !== exp_err) begin
        $display("FAIL %0s: got err=%b exp=%b (a=%0d sop=%b eop=%b msg=%0d frag=%0d)", name, err, exp_err,a,s,e,m,f);
        errors=errors+1;
      end else begin
        $display("PASS %0s", name);
      end
    end
  endtask
  integer f;
  initial begin
    repeat(5) @(posedge clk); rst<=0;
    repeat(8300) @(posedge clk); // wait table init (8192)
    // basic flow A
    send(13'd1,1,0,4'd5,10'd0,0,"A sop frag0");
    send(13'd1,0,0,4'd5,10'd1,0,"A cont frag1");
    send(13'd1,0,0,4'd6,10'd2,1,"A wrong msg");
    send(13'd1,0,0,4'd5,10'd2,1,"A stuck discard");
    send(13'd1,1,1,4'd7,10'd0,0,"A new single recover");
    send(13'd1,0,0,4'd7,10'd1,1,"A stray after complete");
    // flow B SOP may start at nonzero FragSeq
    send(13'd2,1,0,4'd1,10'd3,0,"B sop frag3");
    send(13'd2,0,0,4'd1,10'd4,0,"B cont frag4");
    send(13'd2,0,1,4'd1,10'd5,0,"B eop frag5");
    send(13'd2,1,0,4'd1,10'd1,0,"B sop frag1 recover");
    send(13'd2,0,0,4'd1,10'd1,1,"B wrong repeat frag1");
    send(13'd2,1,0,4'd1,10'd0,0,"B valid sop");
    send(13'd2,0,0,4'd1,10'd1,0,"B cont frag1");
    // independent flow A unaffected
    send(13'd1,1,0,4'd8,10'd0,0,"A new sop while B active");
    send(13'd2,0,1,4'd1,10'd2,0,"B cont frag2 eop");
    // duplicate / out-of-order
    send(13'd3,1,0,4'd2,10'd0,0,"C sop");
    send(13'd3,0,0,4'd2,10'd2,1,"C wrong frag");
    send(13'd3,1,0,4'd3,10'd0,0,"C recover sop");
    // 1024-fragment limit with non-EOP at frag1023 should fail
    send(13'd4,1,0,4'd9,10'd0,0,"D sop");
    for (f=1; f<=1022; f=f+1)
      send(13'd4,0,0,4'd9,f[9:0],0,"D cont");
    send(13'd4,0,0,4'd9,10'd1023,1,"D frag1023 not eop");
    send(13'd4,0,1,4'd9,10'd1023,1,"D after limit discard");
    // valid 1024 fragments: frag 0..1023, final eop=1
    send(13'd5,1,0,4'd10,10'd0,0,"E sop");
    for (f=1; f<=1022; f=f+1)
      send(13'd5,0,0,4'd10,f[9:0],0,"E cont");
    send(13'd5,0,1,4'd10,10'd1023,0,"E frag1023 eop");
    send(13'd5,0,1,4'd10,10'd1023,1,"E extra after complete");
    // MsgSeq wrap test: new SOP can use any MsgSeq; duplicate SOP restarts
    send(13'd6,1,0,4'd15,10'd0,0,"F sop msg15");
    send(13'd6,0,0,4'd15,10'd1,0,"F cont");
    send(13'd6,1,0,4'd0,10'd0,0,"F new sop msg0");
    // received long-flow sequence: SOP=1 frag=1, cont frag=2, EOP frag=3
    send(13'd7,1,0,4'd3,10'd1,0,"G sop frag1");
    send(13'd7,0,0,4'd3,10'd2,0,"G cont frag2");
    send(13'd7,0,1,4'd3,10'd3,0,"G eop frag3");
    send(13'd7,0,1,4'd3,10'd3,1,"G extra after eop");
    if (errors==0) $display("ALL_PASS");
    else $display("TOTAL_ERRORS=%0d",errors);
    $finish;
  end
endmodule
