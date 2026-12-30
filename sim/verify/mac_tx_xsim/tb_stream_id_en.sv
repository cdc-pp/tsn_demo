`timescale 1ns/1ps
import eth_pkg::*;
import pci_pkg::*;
// Check stream_id_inquire_mod stream_en pulse aligns with first output beat (DLY=3)
module tb_stream_id_en;
  reg clk=0; always #5 clk=~clk;
  reg rst=1;
  mac_user_intf#(.DW(256),.UW(ETH_INFO_BW)) s_intf();
  mac_user_intf#(.DW(256),.UW(ETH_INFO_BW)) m_intf();
  reg [255:0] td=0; reg [31:0] tk=0; reg tv=0, tl=0; reg [ETH_INFO_BW-1:0] tu=0;
  assign s_intf.tdata=td; assign s_intf.tkeep=tk; assign s_intf.tvalid=tv; assign s_intf.tlast=tl; assign s_intf.tuser=tu;
  assign m_intf.tready=1'b1;

  stream_id_inquire_mod #(.DW(256),.UW(ETH_INFO_BW)) dut(
    .sys_clk(clk),.sys_rst(rst),.i_rxlist_rst(1'b0),
    .stream_ram_wren(1'b0),.stream_ram_waddr('0),.stream_ram_wdata(32'd0),.stream_ram_rdata_cfg(),
    .s_axis_intf(s_intf),.m_axis_intf(m_intf)
  );

  integer errors=0;
  integer in_frame=0, in_beat=0;
  integer out_frame=0, out_beat=0;
  always @(posedge clk) begin
    if(!rst) begin
      if(tv && s_intf.tready) begin
        if(in_beat==0) in_frame=in_frame+1;
        if(tl) begin in_beat=0; end else in_beat=in_beat+1;
      end
      if(m_intf.tvalid) begin
        if(out_beat==0) begin
          if(m_intf.tuser[256] !== 1'b1) begin
            $display("FAIL out frame%0d beat0 stream_en=%b (stream_id=%0d)",out_frame,m_intf.tuser[256],m_intf.tuser[269:257]);
            errors=errors+1;
          end else begin
            $display("OK out frame%0d beat0 stream_en=1 stream_id=%0d",out_frame,m_intf.tuser[269:257]);
          end
        end else begin
          if(m_intf.tuser[256] !== 1'b0) begin
            $display("FAIL out frame%0d beat%0d stream_en=%b should0",out_frame,out_beat,m_intf.tuser[256]);
            errors=errors+1;
          end
        end
        if(m_intf.tlast) begin out_beat=0; out_frame=out_frame+1; end
        else out_beat=out_beat+1;
      end
    end
  end

  eth_info frm;
  task automatic send_frame(input integer nbeats, input [31:0] sip);
    integer i,b;
    begin
      frm='0;
      frm.src_ip=sip; frm.dst_ip=32'hc0a80104; frm.dscp=6'd5; frm.pri=3'd5;
      frm.cb_en=1'b1; frm.vlan_en=1'b1; frm.cb_cnt=16'h1234;
      tu=frm;
      for(i=0;i<nbeats;i=i+1) begin
        td={8{32'h11223344+i}}; tk={32{1'b1}};
        @(negedge clk); tv=1'b1; tl=(i==nbeats-1);
        @(posedge clk);
        while(!s_intf.tready) @(posedge clk);
      end
      @(negedge clk); tv=0; tl=0; tk=0; td=0;
    end
  endtask

  initial begin
    wait(!rst); // dummy
  end
  initial begin
    repeat(5) @(posedge clk); rst<=0; @(posedge clk);
    send_frame(4,32'hc0a80103);
    send_frame(4,32'hc0a80104);
    send_frame(4,32'hc0a80105);
    repeat(50) @(posedge clk);
    if(out_frame!=3) begin $display("FAIL out_frame=%0d exp3",out_frame); errors=errors+1; end
    if(errors==0) $display("STREAM_ID_EN_PASS frames=%0d",out_frame);
    else $display("STREAM_ID_EN_FAIL errors=%0d",errors);
    $finish;
  end
  initial begin #200000; $display("TIMEOUT"); $finish; end
endmodule
