`timescale 1ns/1ps
import eth_pkg::*;
module tb_udp_csum_stall;
  reg clk=0; always #5 clk=~clk;
  reg rst_n=0;
  mac_user_intf#(.DW(128),.UW(VLAN_INFO_BW)) in_if();
  mac_user_intf#(.DW(128),.UW(VLAN_INFO_BW)) out_if();
  udp_checksum #(.DMA_DW(128),.DMA_DBW(16),.USER_W(VLAN_INFO_BW),.BUF_DEPTH(256)) dut(
    .clk(clk),.rst_n(rst_n),
    .s_axis_tready(in_if.tready),.s_axis_tvalid(in_if.tvalid),.s_axis_tdata(in_if.tdata),
    .s_axis_tkeep(in_if.tkeep),.s_axis_tuser(in_if.tuser),.s_axis_tlast(in_if.tlast),
    .m_axis_tready(out_if.tready),.m_axis_tvalid(out_if.tvalid),.m_axis_tdata(out_if.tdata),
    .m_axis_tkeep(out_if.tkeep),.m_axis_tuser(out_if.tuser),.m_axis_tlast(out_if.tlast)
  );
  byte unsigned fb[$];
  task automatic build(input int plen, input int seed, input [31:0] sip, input [31:0] dip);
    int i;
    begin
      fb.delete();
      for(i=0;i<42+plen;i++) fb.push_back(0);
      fb[0]=8'h66;fb[1]=8'h55;fb[2]=8'h44;fb[3]=8'h33;fb[4]=8'h12;fb[5]=8'h34;
      fb[6]=8'h11;fb[7]=8'h22;fb[8]=8'h33;fb[9]=8'h44;fb[10]=8'h56;fb[11]=8'h78;
      fb[12]=8'h08;fb[13]=8'h00;
      fb[14]=8'h45; fb[15]=8'h14;
      fb[16]=((20+8+plen)>>8)&8'hff; fb[17]=(20+8+plen)&8'hff;
      fb[18]=8'h12;fb[19]=(8'h34+seed)&8'hff;
      fb[20]=8'h40;fb[21]=8'h00;
      fb[22]=8'hff;fb[23]=8'h11;
      fb[24]=8'h00;fb[25]=8'h00;
      fb[26]=sip[31:24];fb[27]=sip[23:16];fb[28]=sip[15:8];fb[29]=sip[7:0];
      fb[30]=dip[31:24];fb[31]=dip[23:16];fb[32]=dip[15:8];fb[33]=dip[7:0];
      fb[34]=8'h80;fb[35]=seed&8'hff;
      fb[36]=8'h00;fb[37]=8'h02;
      fb[38]=((8+plen)>>8)&8'hff; fb[39]=(8+plen)&8'hff;
      fb[40]=8'h00;fb[41]=8'h00;
      for(i=0;i<plen;i++) fb[42+i]=(8'h10+i+seed)&8'hff;
    end
  endtask
  task automatic send_frame(input [VLAN_INFO_BW-1:0] tuser);
    int idx=0; reg [127:0] d; reg [15:0] k; int b;
    begin
      while(idx<fb.size()) begin
        d='0;k='0;
        for(b=0;b<16;b++) begin
          if(idx<fb.size()) begin d[8*(15-b)+:8]=fb[idx]; k[15-b]=1; idx++; end
        end
        @(negedge clk); in_if.tvalid=1; in_if.tdata=d; in_if.tkeep=k; in_if.tlast=(idx>=fb.size()); in_if.tuser=tuser;
        @(posedge clk); while(!in_if.tready) @(posedge clk);
      end
      @(negedge clk); in_if.tvalid=0; in_if.tlast=0; in_if.tkeep=0; in_if.tdata=0;
    end
  endtask
  integer fd;
  integer fcnt=0;
  integer beat_idx=0;
  reg frame_done=0;
  always @(posedge clk) begin
    if(!rst_n) begin fcnt<=0; beat_idx<=0; frame_done<=0; end
    else begin
      if(out_if.tvalid && out_if.tready) begin
        $fwrite(fd,"%0d %0d %04h %032h\n", fcnt, out_if.tlast, out_if.tkeep, out_if.tdata);
        if(out_if.tlast) begin fcnt<=fcnt+1; frame_done<=1; end
      end
    end
  end
  localparam [VLAN_INFO_BW-1:0] TUSER = {4'b0011, 16'h0023, 12'd2};
  task automatic do_frame(input int plen, input int seed, input [31:0] sip, input [31:0] dip);
    begin
      build(plen,seed,sip,dip);
      frame_done=0;
      send_frame(TUSER);
      wait(frame_done);
      repeat(3) @(posedge clk);
    end
  endtask
  initial begin
    fd=$fopen("out_csum_stall.txt","w");
    in_if.tvalid=0; in_if.tlast=0; in_if.tkeep=0; in_if.tdata=0; in_if.tuser=0;
    out_if.tready=1;
    repeat(5)@(posedge clk); rst_n=1; repeat(5)@(posedge clk);
    fork
      begin
        do_frame(20,1,32'hc0a80001,32'hc0a80002);
      end
      begin
        wait(out_if.tvalid === 1'b1);
        @(negedge clk); out_if.tready = 1'b0;
        repeat(3) @(posedge clk);
        @(negedge clk); out_if.tready = 1'b1;
      end
    join
    repeat(20) @(posedge clk);
    $fclose(fd);
    $display("DONE frames=%0d", fcnt);
    $finish;
  end
  initial begin #2000000; $display("TIMEOUT"); $finish; end
endmodule
