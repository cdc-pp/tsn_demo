`timescale 1ns/1ps
import pci_pkg::*;
module tb_strip_seq_check;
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
  task automatic build();
    int i;
    begin
      fb.delete();
      for(i=0;i<50;i++) fb.push_back(0);
      fb[0]=8'h66;fb[1]=8'h55;fb[2]=8'h44;fb[3]=8'h33;fb[4]=8'h12;fb[5]=8'h34;
      fb[6]=8'h11;fb[7]=8'h22;fb[8]=8'h33;fb[9]=8'h44;fb[10]=8'h56;fb[11]=8'h78;
      fb[12]=8'h08;fb[13]=8'h00;
      fb[14]=8'h45;fb[15]=8'h14;
      fb[16]=8'h00;fb[17]=8'h1f;
      fb[18]=8'h00;fb[19]=8'h01;fb[20]=8'h40;fb[21]=8'h00;fb[22]=8'hff;fb[23]=8'h11;
      fb[24]=8'h12;fb[25]=8'h34;
      fb[26]=8'hc0;fb[27]=8'ha8;fb[28]=8'h00;fb[29]=8'h01;
      fb[30]=8'hc0;fb[31]=8'ha8;fb[32]=8'h00;fb[33]=8'h02;
      fb[34]=8'hc0;fb[35]=8'h00;fb[36]=8'h00;fb[37]=8'h02;
      fb[38]=8'h00;fb[39]=8'h0b;fb[40]=8'h00;fb[41]=8'h00;
      fb[42]=8'h10;fb[43]=8'h11;fb[44]=8'h12;
      // padding bytes 45..49 zeros
    end
  endtask
  task automatic send();
    int idx=0,b; reg [127:0] d; reg [15:0] k;
    begin
      while(idx<fb.size()) begin
        d='0;k='0;
        for(b=0;b<16;b++) if(idx<fb.size()) begin d[8*(15-b)+:8]=fb[idx];k[15-b]=1;idx++;end
        @(negedge clk); s_tdata=d;s_tkeep=k;s_tvalid=1;s_tlast=(idx>=fb.size());s_tuser=21'h00000a;
        @(posedge clk); while(!s_tready) @(posedge clk);
      end
      @(negedge clk); s_tvalid=0;s_tlast=0;s_tkeep=0;s_tdata=0;
    end
  endtask
  byte unsigned got[$];
  integer outbeats=0;
  always @(posedge clk) if(!rst && m_tvalid && m_tready) begin
    outbeats++;
    $display("OUT beat %0d last=%b keep=%04h data=%032h frame_state=%b seq=%b flow=%0d",outbeats,m_tlast,m_tkeep,m_tdata,rh.frame_state,rh.frame_state[0],rh.flow_id);
  end
  initial begin
    repeat(5)@(posedge clk); rst<=0;
    repeat(8300)@(posedge clk);
    build(); fb[34]=8'h80; fb[35]=8'h00; send();
    repeat(50)@(posedge clk);
    build(); fb[34]=8'h00; fb[35]=8'h01; send();
    repeat(200)@(posedge clk);
    $display("DONE outbeats=%0d",outbeats);
    $finish;
  end
  initial begin #1000000; $display("TIMEOUT"); $finish; end
endmodule
