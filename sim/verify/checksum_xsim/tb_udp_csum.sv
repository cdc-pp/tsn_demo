`timescale 1ns/1ps
import eth_pkg::*;
module tb_udp_csum;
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
  byte unsigned fb[];
  localparam int MAXB=200;
  function automatic [15:0] ones_csum(input byte unsigned data[], input int n);
    int i; int unsigned s=0; int unsigned w;
    begin
      for(i=0;i<n;i+=2) begin
        w = data[i];
        if(i+1<n) w = (w<<8)|data[i+1]; else w=w<<8;
        s += w;
      end
      while(s>>16) s=(s&16'hffff)+(s>>16);
      ones_csum = ~s & 16'hffff;
    end
  endfunction
  task automatic build(input int plen, input int seed);
    int i;
    byte unsigned ip[20];
    begin
      fb = new[42+plen];
      // no randomness issue
      fb[0]=8'h66;fb[1]=8'h55;fb[2]=8'h44;fb[3]=8'h33;fb[4]=8'h12;fb[5]=8'h34;
      fb[6]=8'h11;fb[7]=8'h22;fb[8]=8'h33;fb[9]=8'h44;fb[10]=8'h56;fb[11]=8'h78;
      fb[12]=8'h08;fb[13]=8'h00;
      // IP header 20
      fb[14]=8'h45; fb[15]=8'h14; // dscp5
      fb[16]=((20+8+plen)>>8)&8'hff; fb[17]=(20+8+plen)&8'hff;
      fb[18]=8'h12;fb[19]=8'h34+seed[7:0];
      fb[20]=8'h40;fb[21]=8'h00;
      fb[22]=8'hff;fb[23]=8'h11;
      fb[24]=8'h00;fb[25]=8'h00; // IP checksum dummy
      fb[26]=8'hc0;fb[27]=8'ha8;fb[28]=8'h00;fb[29]=8'h01+seed[7:0];
      fb[30]=8'hc0;fb[31]=8'ha8;fb[32]=8'h00;fb[33]=8'h02+(seed[7:0]<<1);
      // UDP header
      fb[34]=8'h80;fb[35]=seed[7:0]; // source port
      fb[36]=8'h00;fb[37]=8'h02;
      fb[38]=((8+plen)>>8)&8'hff; fb[39]=(8+plen)&8'hff;
      fb[40]=8'h00;fb[41]=8'h00; // checksum field
      for(i=0;i<plen;i++) fb[42+i]=8'h10+i+seed;
    end
  endtask
  task automatic send_frame(input [VLAN_INFO_BW-1:0] tuser);
    int idx,b; reg [127:0] d; reg [15:0] k;
    begin
      idx=0;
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
  byte unsigned outbytes[$];
  reg out_last_seen=0;
  integer out_beats=0;
  byte unsigned cur[];
  task automatic recv_frame(output byte unsigned arr[]);
    begin
      arr=new[0]; // no
    end
  endtask
  always @(posedge clk) begin
    if(!rst_n) begin outbytes.delete(); out_beats=0; end
    else if(out_if.tvalid && out_if.tready) begin
      for(int b=0;b<16;b++) if(out_if.tkeep[15-b]) outbytes.push_back(out_if.tdata[8*(15-b)+:8]);
      out_beats++;
      if(out_if.tlast) out_last_seen<=1;
    end
  end
  // drive tuser: port_inf={rtag_en,port1_en,port0_en,vlan_en}=4'b0011; stream_id=0x0023; dma_chnl=2
  localparam [VLAN_INFO_BW-1:0] TUSER = {4'b0011, 16'h0023, 12'd2};
  integer expected_len;
  initial begin
    in_if.tvalid=0; in_if.tlast=0; in_if.tkeep=0; in_if.tdata=0; in_if.tuser=0;
    out_if.tready=1;
    repeat(5)@(posedge clk); rst_n=1; repeat(5)@(posedge clk);
    // frame1 payload 20
    build(20,1);
    expected_len=62;
    outbytes.delete();
    send_frame(TUSER);
    wait(out_last_seen); @(posedge clk); out_last_seen=0;
    repeat(5) @(posedge clk);
    begin
      byte unsigned tmp[];
      byte unsigned pseudo[12];
      int n=outbytes.size();
      logic [15:0] got,exp;
      logic [15:0] ipexp,ipgot;
      $display("FRAME1 len=%0d (exp %0d)", n, expected_len);
      if(n!=expected_len) $display("LEN_FAIL");
      // dump bytes 34..41
      $write("FRAME1 UDP hdr: "); for(int i=34;i<42;i++) $write("%02x ", outbytes[i]); $write("\n");
      // compute expected UDP checksum: pseudo + UDP header with csum=0 + payload
      pseudo[0]=outbytes[26];pseudo[1]=outbytes[27];pseudo[2]=outbytes[28];pseudo[3]=outbytes[29];
      pseudo[4]=outbytes[30];pseudo[5]=outbytes[31];pseudo[6]=outbytes[32];pseudo[7]=outbytes[33];
      pseudo[8]=0;pseudo[9]=outbytes[23];
      pseudo[10]=outbytes[38];pseudo[11]=outbytes[39];
      tmp=new[n-34];
      for(int i=34;i<n;i++) tmp[i-34]=outbytes[i];
      tmp[6]=0; tmp[7]=0;
      // compute ones sum over pseudo+tmp
      begin
        int unsigned s=0; int w;
        for(int i=0;i<12;i+=2) s+= (pseudo[i]<<8)|pseudo[i+1];
        for(int i=0;i<tmp.size();i+=2) begin
          w=tmp[i]; s+= (i+1<tmp.size())? ((tmp[i]<<8)|tmp[i+1]) : (tmp[i]<<8);
        end
        while(s>>16) s=(s&16'hffff)+(s>>16);
        exp=~s & 16'hffff;
      end
      got=(outbytes[40]<<8)|outbytes[41];
      $display("UDP_CSUM got=%04h exp=%04h %s", got, exp, (got==exp)?"PASS":"FAIL");
      // IP checksum unchanged? input IP checksum zero; module doesn't calculate IP; skip
    end
    $finish;
  end
  initial begin #100000; $display("TIMEOUT"); $finish; end
endmodule
