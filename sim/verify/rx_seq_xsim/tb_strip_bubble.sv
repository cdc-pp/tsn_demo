`timescale 1ns/1ps
import pci_pkg::*;
// Verify strip_frame_header with long-flow frames that carry tvalid bubbles:
// S2/S3/S4 must wait for valid handshakes and lock_seqcnt_valid must align
// with the beat2 data (EOP/SOP/FragSeq) of each frame.
module tb_strip_bubble;
  reg clk=0; always #5 clk=~clk;
  reg rst=1;
  count_en_intf cen();
  reg [127:0] s_tdata=0; reg [15:0] s_tkeep=0; reg s_tvalid=0, s_tlast=0; reg [20:0] s_tuser=0;
  wire s_tready;
  wire [127:0] m_tdata; wire [15:0] m_tkeep; wire m_tvalid; reg m_tready=1; wire m_tlast; wire [DMA_RHEAD_W-1:0] m_tuser;
  dma_rxhead rh; assign rh = m_tuser;

  strip_frame_header #(.UW(21),.F_AW(13),.Q5_NUM(1024),.DATA_WIDTH(128),.KEEP_WIDTH(16)) dut(
    .i_sys_clk(clk),.i_sys_rst(rst),.count_en(cen),.i_rxlist_rst(1'b0),
    .i_buf_full(5'd0),.o_buf_full_timeout_dispen(),
    .s_axis_tdata(s_tdata),.s_axis_tkeep(s_tkeep),.s_axis_tvalid(s_tvalid),.s_axis_tready(s_tready),.s_axis_tlast(s_tlast),.s_axis_tuser(s_tuser),
    .m_axis_tdata(m_tdata),.m_axis_tkeep(m_tkeep),.m_axis_tvalid(m_tvalid),.m_axis_tready(m_tready),.m_axis_tlast(m_tlast),.m_axis_tuser(m_tuser)
  );

  byte unsigned fb[$];
  task automatic build_long(input reg sop, input reg eop, input [9:0] frag,
                            input [3:0] msg, input byte base);
    integer i;
    reg [15:0] sp;
    begin
      fb.delete();
      for(i=0;i<1514;i++) fb.push_back(0);
      fb[0]=8'h66;fb[1]=8'h55;fb[2]=8'h44;fb[3]=8'h33;fb[4]=8'h12;fb[5]=8'h34;
      fb[6]=8'h11;fb[7]=8'h22;fb[8]=8'h33;fb[9]=8'h44;fb[10]=8'h56;fb[11]=8'h78;
      fb[12]=8'h08;fb[13]=8'h00;
      fb[14]=8'h45;fb[15]=8'h14;         // dscp=5
      fb[16]=8'h05;fb[17]=8'hdc;         // IP total 1500
      fb[18]=8'h00;fb[19]=8'h01;fb[20]=8'h40;fb[21]=8'h00;
      fb[22]=8'hff;fb[23]=8'h11;fb[24]=8'h12;fb[25]=8'h34;
      fb[26]=8'hc0;fb[27]=8'ha8;fb[28]=8'h00;fb[29]=8'h01;
      fb[30]=8'hc0;fb[31]=8'ha8;fb[32]=8'h00;fb[33]=8'h02;
      sp={sop,eop,msg,frag};
      fb[34]=sp[15:8];fb[35]=sp[7:0];
      fb[36]=8'h0f;fb[37]=8'ha0;         // UDP dport 4000
      fb[38]=8'h05;fb[39]=8'hc8;         // UDP len 1480
      fb[40]=8'h00;fb[41]=8'h00;
      for(i=0;i<1472;i++) fb[42+i]=(base+i)&8'hff;
    end
  endtask

  // Send one frame with tvalid bubbles before beats (beat0 no gap; later beats 1..3 cycles)
  task automatic send_frame();
    int idx=0,b,gap; reg [127:0] d; reg [15:0] k;
    begin
      while(idx<fb.size()) begin
        d='0;k='0;
        for(b=0;b<16;b++) if(idx<fb.size()) begin
          d[8*(15-b)+:8]=fb[idx]; k[15-b]=1'b1; idx++;
        end
        if ((idx-16) > 0) begin // not first beat of frame
          gap = ((idx/16) % 3) + 1;
          @(negedge clk); s_tvalid=0; s_tlast=0; s_tkeep=0; s_tdata=0;
          repeat(gap) @(posedge clk);
        end
        @(negedge clk); s_tdata=d; s_tkeep=k; s_tvalid=1; s_tlast=(idx>=fb.size());
        @(posedge clk);
        while(!s_tready) @(posedge clk);
      end
      @(negedge clk); s_tvalid=0; s_tlast=0; s_tkeep=0; s_tdata=0;
    end
  endtask

  integer errors=0;
  integer s4_cnt=0;
  reg exp_sop[0:2]; reg exp_eop[0:2]; reg [9:0] exp_frag[0:2];

  always @(posedge clk) begin
    if(!rst) begin
      if(dut.lock_seqcnt_valid) begin
        if(!(s_tvalid && s_tready)) begin
          $display("FAIL lock_seqcnt_valid without valid handshake at %0t",$time);
          errors=errors+1;
        end
        if(s4_cnt<3) begin
          if(s_tdata[111] !== exp_sop[s4_cnt] || s_tdata[110] !== exp_eop[s4_cnt] ||
             s_tdata[105:96] !== exp_frag[s4_cnt]) begin
            $display("FAIL S4 align frame%0d: data sop=%b eop=%b frag=%0d exp sop=%b eop=%b frag=%0d",
              s4_cnt,s_tdata[111],s_tdata[110],s_tdata[105:96],
              exp_sop[s4_cnt],exp_eop[s4_cnt],exp_frag[s4_cnt]);
            errors=errors+1;
          end else begin
            $display("OK S4 align frame%0d: sop=%b eop=%b msg=%0d frag=%0d",
              s4_cnt,s_tdata[111],s_tdata[110],s_tdata[109:106],s_tdata[105:96]);
          end
        end
        s4_cnt=s4_cnt+1;
      end
      if(dut.seq_cnt_err) begin
        $display("FAIL seq_cnt_err asserted at %0t",$time);
        errors=errors+1;
      end
    end
  end

  integer out_frames=0, out_bytes=0, frame_bytes=0;
  always @(posedge clk) if(!rst && m_tvalid && m_tready) begin
    out_bytes = out_bytes + $countones(m_tkeep);
    frame_bytes = frame_bytes + $countones(m_tkeep);
    if(m_tlast) begin
      $display("OUT frame %0d bytes=%0d sop=%b eop=%b frame_state=%b",
               out_frames, frame_bytes, rh.sop, rh.eop, rh.frame_state);
      if(frame_bytes != 1472) begin
        $display("FAIL output frame%0d bytes=%0d exp1472",out_frames,frame_bytes);
        errors=errors+1;
      end
      out_frames = out_frames + 1;
      frame_bytes = 0;
    end
  end

  initial begin
    exp_sop[0]=1; exp_eop[0]=0; exp_frag[0]=0;
    exp_sop[1]=0; exp_eop[1]=0; exp_frag[1]=1;
    exp_sop[2]=0; exp_eop[2]=1; exp_frag[2]=2;
    repeat(5) @(posedge clk); rst<=0;
    repeat(8300) @(posedge clk); // wait lkup table init 8192
    build_long(1'b1,1'b0,10'd0,4'd0,8'h10); send_frame();
    repeat(20) @(posedge clk);
    build_long(1'b0,1'b0,10'd1,4'd0,8'h20); send_frame();
    repeat(20) @(posedge clk);
    build_long(1'b0,1'b1,10'd2,4'd0,8'h30); send_frame();
    repeat(200) @(posedge clk);
    if(out_frames != 3) begin
      $display("FAIL out_frames=%0d exp3",out_frames); errors=errors+1;
    end
    if(s4_cnt != 3) begin
      $display("FAIL s4_cnt=%0d exp3",s4_cnt); errors=errors+1;
    end
    if(errors==0) $display("BUBBLE_PASS out_frames=%0d out_bytes=%0d",out_frames,out_bytes);
    else $display("BUBBLE_FAIL errors=%0d",errors);
    $finish;
  end
  initial begin #2000000; $display("TIMEOUT"); $finish; end
endmodule
