`timescale 1ns/1ps
import pci_pkg::*;
// Deterministic back-to-back frame test:
// Frame A has payload=17B (frame len=59B), which takes S8_DONE flush path.
// Frame B (1514B) and C immediately follow with tvalid held continuously.
// Checks that S4/EOP and lock_seqcnt_valid stay aligned for every frame.
module tb_strip_b2b;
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
  task automatic build_frame(input integer plen, input reg sop, input reg eop,
                             input [9:0] frag, input [3:0] msg, input byte base);
    integer i, total;
    reg [15:0] sp, ip_len, udp_len;
    begin
      total = 42 + plen;
      fb.delete();
      for(i=0;i<total;i++) fb.push_back(0);
      fb[0]=8'h66;fb[1]=8'h55;fb[2]=8'h44;fb[3]=8'h33;fb[4]=8'h12;fb[5]=8'h34;
      fb[6]=8'h11;fb[7]=8'h22;fb[8]=8'h33;fb[9]=8'h44;fb[10]=8'h56;fb[11]=8'h78;
      fb[12]=8'h08;fb[13]=8'h00;
      fb[14]=8'h45;fb[15]=8'h14;
      ip_len = plen + 28; udp_len = plen + 8;
      fb[16]=ip_len[15:8];fb[17]=ip_len[7:0];
      fb[18]=8'h00;fb[19]=8'h01;fb[20]=8'h40;fb[21]=8'h00;
      fb[22]=8'hff;fb[23]=8'h11;fb[24]=8'h12;fb[25]=8'h34;
      fb[26]=8'hc0;fb[27]=8'ha8;fb[28]=8'h00;fb[29]=8'h01;
      fb[30]=8'hc0;fb[31]=8'ha8;fb[32]=8'h00;fb[33]=8'h02;
      sp={sop,eop,msg,frag};
      fb[34]=sp[15:8];fb[35]=sp[7:0];
      fb[36]=8'h0f;fb[37]=8'ha0;
      fb[38]=udp_len[15:8];fb[39]=udp_len[7:0];
      fb[40]=8'h00;fb[41]=8'h00;
      for(i=0;i<plen;i++) fb[42+i]=(base+i)&8'hff;
    end
  endtask

  // Continuous tvalid back-to-back frame sender (no bubbles between frames)
  task automatic send_frame();
    int idx=0,b; reg [127:0] d; reg [15:0] k;
    begin
      while(idx<fb.size()) begin
        d='0;k='0;
        for(b=0;b<16;b++) if(idx<fb.size()) begin
          d[8*(15-b)+:8]=fb[idx]; k[15-b]=1'b1; idx++;
        end
        @(negedge clk); s_tdata=d; s_tkeep=k; s_tvalid=1; s_tlast=(idx>=fb.size());
        @(posedge clk);
        while(!s_tready) @(posedge clk);
      end
    end
  endtask

  integer errors=0;
  integer s4_cnt=0;
  reg [15:0] exp_sp[0:2];

  always @(posedge clk) begin
    if(!rst) begin
      if(dut.lock_seqcnt_valid) begin
        if(!(s_tvalid && s_tready)) begin
          $display("FAIL lock_seqcnt_valid without valid handshake at %0t",$time);
          errors=errors+1;
        end
        if(s4_cnt<3) begin
          if(s_tdata[111:96] !== exp_sp[s4_cnt]) begin
            $display("FAIL S4 align frame%0d: got sp=%04x exp=%04x (sop=%b eop=%b frag=%0d)",
              s4_cnt,s_tdata[111:96],exp_sp[s4_cnt],s_tdata[111],s_tdata[110],s_tdata[105:96]);
            errors=errors+1;
          end else begin
            $display("OK S4 align frame%0d: sp=%04x sop=%b eop=%b frag=%0d",
              s4_cnt,s_tdata[111:96],s_tdata[111],s_tdata[110],s_tdata[105:96]);
          end
        end else begin
          $display("FAIL extra lock_seqcnt_valid at %0t sp=%04x",$time,s_tdata[111:96]);
          errors=errors+1;
        end
        s4_cnt=s4_cnt+1;
      end
      if(dut.seq_cnt_err) begin
        $display("FAIL seq_cnt_err asserted at %0t",$time);
        errors=errors+1;
      end
    end
  end

  integer out_frames=0, frame_bytes=0;
  integer exp_bytes[0:2];
  integer exp_base[0:2];
  byte unsigned obuf[$];
  integer bb;
  always @(posedge clk) if(!rst && m_tvalid && m_tready) begin
    frame_bytes = frame_bytes + $countones(m_tkeep);
    for(bb=0;bb<16;bb=bb+1)
      if(m_tkeep[15-bb]) obuf.push_back((m_tdata >> (8*(15-bb))) & 8'hff);
    if(m_tlast) begin
      $display("OUT frame %0d bytes=%0d sop=%b eop=%b frame_state=%b",
               out_frames, frame_bytes, rh.sop, rh.eop, rh.frame_state);
      if(out_frames<3 && frame_bytes != exp_bytes[out_frames]) begin
        $display("FAIL output frame%0d bytes=%0d exp=%0d",out_frames,frame_bytes,exp_bytes[out_frames]);
        errors=errors+1;
      end
      if(out_frames<3) begin
        for(bb=0;bb<exp_bytes[out_frames];bb=bb+1) begin
          if(bb >= obuf.size() || obuf[bb] !== ((exp_base[out_frames]+bb)&8'hff)) begin
            $display("FAIL output frame%0d content byte%0d got=%02x exp=%02x",
              out_frames,bb,(bb<obuf.size()?obuf[bb]:8'hxx),(exp_base[out_frames]+bb)&8'hff);
            errors=errors+1;
            break;
          end
        end
      end
      out_frames = out_frames + 1;
      frame_bytes = 0;
      obuf.delete();
    end
  end

  initial begin
    exp_sp[0]=16'hC000; // A: sop1 eop1 msg0 frag0
    exp_sp[1]=16'h8000; // B: sop1 eop0 msg0 frag0
    exp_sp[2]=16'h4001; // C: sop0 eop1 msg0 frag1
    exp_bytes[0]=17; exp_bytes[1]=1472; exp_bytes[2]=1472;
    exp_base[0]=8'h10; exp_base[1]=8'h20; exp_base[2]=8'h30;
    repeat(5) @(posedge clk); rst<=0;
    repeat(8300) @(posedge clk);
    build_frame(17,  1'b1,1'b1,10'd0,4'd0,8'h10); send_frame();
    build_frame(1472,1'b1,1'b0,10'd0,4'd0,8'h20); send_frame();
    build_frame(1472,1'b0,1'b1,10'd1,4'd0,8'h30); send_frame();
    @(negedge clk); s_tvalid=0; s_tlast=0; s_tkeep=0; s_tdata=0;
    repeat(300) @(posedge clk);
    if(out_frames != 3) begin $display("FAIL out_frames=%0d exp3",out_frames); errors=errors+1; end
    if(s4_cnt != 3) begin $display("FAIL s4_cnt=%0d exp3",s4_cnt); errors=errors+1; end
    if(errors==0) $display("B2B_PASS out_frames=%0d",out_frames);
    else $display("B2B_FAIL errors=%0d",errors);
    $finish;
  end
  initial begin #2000000; $display("TIMEOUT"); $finish; end
endmodule
