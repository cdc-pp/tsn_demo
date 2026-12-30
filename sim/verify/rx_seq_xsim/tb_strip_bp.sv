`timescale 1ns/1ps
import pci_pkg::*;
// Backpressure test for strip_frame_header:
// m_axis_tready periodically drops; output must hold stable and no payload
// bytes may be lost/duplicated/shifted.
module tb_strip_bp;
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

  // deterministic downstream backpressure: ready low 3 out of every 7 cycles
  integer cyc=0;
  always @(negedge clk) begin
    cyc <= cyc + 1;
    if (rst) m_tready <= 1'b1;
    else m_tready <= ((cyc % 7) != 1) && ((cyc % 7) != 2) && ((cyc % 7) != 3);
  end

  byte unsigned fb[$];
  task automatic build_frame(input integer plen, input integer fid);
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
      sp=16'hC000;
      fb[34]=sp[15:8];fb[35]=sp[7:0];
      fb[36]=8'h0f;fb[37]=8'ha0;
      fb[38]=udp_len[15:8];fb[39]=udp_len[7:0];
      fb[40]=8'h00;fb[41]=8'h00;
      for(i=0;i<plen;i++) fb[42+i]=(fid*7 + i*13 + 8'h5a)&8'hff;
    end
  endtask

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
  integer out_frame=0;
  byte unsigned obuf[$];
  integer exp_plen[0:9];
  integer bb;
  reg [127:0] hold_tdata; reg [15:0] hold_tkeep; reg hold_tlast; reg [DMA_RHEAD_W-1:0] hold_tuser;
  reg stalled=0;

  always @(posedge clk) begin
    if(!rst) begin
      if(stalled) begin
        if(!m_tvalid || m_tdata!==hold_tdata || m_tkeep!==hold_tkeep ||
           m_tlast!==hold_tlast || m_tuser!==hold_tuser) begin
          $display("FAIL AXI output changed during stall at %0t",$time);
          errors=errors+1;
        end
      end
      if(m_tvalid && !m_tready) begin
        stalled <= 1'b1;
        hold_tdata <= m_tdata; hold_tkeep <= m_tkeep; hold_tlast <= m_tlast; hold_tuser <= m_tuser;
      end else begin
        stalled <= 1'b0;
      end

      if(m_tvalid && m_tready) begin
        for(bb=0;bb<16;bb=bb+1)
          if(m_tkeep[15-bb]) obuf.push_back((m_tdata >> (8*(15-bb))) & 8'hff);
        if(m_tlast) begin
          if(out_frame<10) begin
            if(obuf.size() != exp_plen[out_frame]) begin
              $display("FAIL frame%0d len got=%0d exp=%0d",out_frame,obuf.size(),exp_plen[out_frame]);
              errors=errors+1;
            end else begin
              for(bb=0;bb<exp_plen[out_frame];bb=bb+1) begin
                if(obuf[bb] !== ((out_frame*7 + bb*13 + 8'h5a)&8'hff)) begin
                  $display("FAIL frame%0d byte%0d got=%02x exp=%02x",out_frame,bb,obuf[bb],
                           (out_frame*7 + bb*13 + 8'h5a)&8'hff);
                  errors=errors+1;
                  break;
                end
              end
            end
          end
          out_frame = out_frame + 1;
          obuf.delete();
        end
      end
    end
  end

  integer pl[0:9];
  integer fi;
  initial begin
    pl[0]=17; pl[1]=59; pl[2]=100; pl[3]=3; pl[4]=6;
    pl[5]=7; pl[6]=1472; pl[7]=80; pl[8]=368; pl[9]=1472;
    for(fi=0;fi<10;fi=fi+1) exp_plen[fi]=pl[fi];
    repeat(5) @(posedge clk); rst<=0;
    repeat(8300) @(posedge clk);
    for(fi=0;fi<10;fi=fi+1) begin
      build_frame(pl[fi],fi);
      send_frame();
    end
    @(negedge clk); s_tvalid=0; s_tlast=0; s_tkeep=0; s_tdata=0;
    repeat(1000) @(posedge clk);
    if(out_frame != 10) begin $display("FAIL out_frame=%0d exp10",out_frame); errors=errors+1; end
    if(errors==0) $display("BP_PASS frames=%0d",out_frame);
    else $display("BP_FAIL errors=%0d frames=%0d",errors,out_frame);
    $finish;
  end
  initial begin #3000000; $display("TIMEOUT frames=%0d",out_frame); $finish; end
endmodule
