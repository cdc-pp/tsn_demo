`timescale 1ns/1ps
import eth_pkg::*;
module tb_rx_tag_parse;
  reg clk=0; always #5 clk=~clk;
  reg rst=1;
  // input frame without VLAN, with RTAG at offset 12
  byte unsigned fb[];
  localparam int LEN = 68;
  task automatic build_frame();
    int i;
    byte unsigned ip[20] = '{8'h45,8'h14,8'h00,8'h30,8'h00,8'h01,8'h40,8'h00,8'hff,8'h11,
                              8'h12,8'h34,8'hc0,8'ha8,8'h00,8'h01,8'hc0,8'ha8,8'h00,8'h02};
    fb = new[LEN];
    for (i=0;i<LEN;i++) fb[i]=0;
    // DMAC, SMAC
    fb[0]=8'h66;fb[1]=8'h55;fb[2]=8'h44;fb[3]=8'h33;fb[4]=8'h12;fb[5]=8'h34;
    fb[6]=8'h11;fb[7]=8'h22;fb[8]=8'h33;fb[9]=8'h44;fb[10]=8'h56;fb[11]=8'h78;
    // RTAG F1C1 0000 0000
    fb[12]=8'hf1;fb[13]=8'hc1;fb[14]=8'h00;fb[15]=8'h00;fb[16]=8'h00;fb[17]=8'h00;
    // EtherType
    fb[18]=8'h08;fb[19]=8'h00;
    // IPv4
    for (i=0;i<20;i++) fb[20+i]=ip[i];
    // UDP header
    fb[40]=8'h00;fb[41]=8'h01;fb[42]=8'h00;fb[43]=8'h02;fb[44]=8'h00;fb[45]=8'h1c;fb[46]=8'h00;fb[47]=8'h00;
    // payload
    for (i=0;i<20;i++) fb[48+i]=8'h10+i;
  endtask

  // interface to cb_frame_analysis (DW=256, UW_IN=1, UW_OUT=ETH_INFO_BW)
  mac_user_intf#(.DW(256),.UW(1)) ana_in();
  mac_user_intf#(.DW(256),.UW(ETH_INFO_BW)) ana_out();
  cb_frame_analysis_mod #(.DW(256),.UW_IN(1),.UW_OUT(ETH_INFO_BW)) u_ana(
    .sys_clk(clk), .sys_rst(rst), .cnt_rst(1'b0), .port(1'b0),
    .cb_fram_cnt(), .nocb_fram_cnt(),
    .s_axis_intf(ana_in), .m_axis_intf(ana_out)
  );

  mac_user_intf#(.DW(256),.UW(ETH_INFO_BW)) de_in();
  mac_user_intf#(.DW(256),.UW(ETH_INFO_BW)) de_out();
  rtag_delect_mod u_de(
    .sys_clk(clk), .sys_rst(rst), .s_axis_intf(de_in), .m_axis_intf(de_out)
  );

  // Drive ana input and de input together
  task automatic send_frames();
    int idx, b;
    reg [255:0] d;
    reg [31:0] k;
    idx=0;
    while (idx < fb.size()) begin
      d='0;k='0;
      for (b=0;b<32;b++) begin
        if (idx < fb.size()) begin
          d[8*(31-b)+:8] = fb[idx];
          k[31-b]=1'b1;
          idx++;
        end
      end
      @(negedge clk);
      ana_in.tvalid=1; ana_in.tdata=d; ana_in.tkeep=k; ana_in.tlast=(idx>=fb.size()); ana_in.tuser=0;
      de_in.tvalid=1;  de_in.tdata=d;  de_in.tkeep=k;  de_in.tlast=(idx>=fb.size());
      de_in.tuser={ETH_INFO_BW{1'b0}};
      @(posedge clk);
      while(!ana_in.tready || !de_in.tready) @(posedge clk);
    end
    @(negedge clk);
    ana_in.tvalid=0; ana_in.tlast=0; ana_in.tkeep=0; ana_in.tdata=0;
    de_in.tvalid=0; de_in.tlast=0; de_in.tkeep=0; de_in.tdata=0;
  endtask

  reg [255:0] cand[0:15];
  integer candidx=0;
  reg saw_ana=0;
  reg de_done=0;
  eth_info info;
  byte unsigned got[$];
  always @(posedge clk) begin
    if(!rst) begin
      if(ana_out.tvalid && ana_out.tready) begin
        if(!saw_ana) begin
          info = ana_out.tuser;
          saw_ana = 1;
          $display("ANA first beat cb_en=%b vlan_en=%b cb_cnt=%0d pri=%0d dscp=%0d ip_pro=%0d src=%08h dst=%08h sport=%04h dport=%04h dstmac=%012h srcmac=%012h",
            info.cb_en,info.vlan_en,info.cb_cnt,info.pri,info.dscp,info.ip_pro,info.src_ip,info.dst_ip,info.src_port,info.dst_port,info.dst_mac,info.src_mac);
        end
      end
      if(de_out.tvalid && de_out.tready && !de_done) begin
        int b;
        for(b=0;b<32;b++) if(de_out.tkeep[31-b]) got.push_back(de_out.tdata[8*(31-b)+:8]);
        if(de_out.tlast) de_done <= 1'b1;
      end
    end
  end

  initial begin
    build_frame();
    ana_out.tready=1; de_out.tready=1;
    repeat(5) @(posedge clk); rst<=0; repeat(5) @(posedge clk);
    ana_in.tvalid=0; de_in.tvalid=0;
    ana_in.tlast=0; de_in.tlast=0; ana_in.tkeep=0; de_in.tkeep=0; ana_in.tdata=0; de_in.tdata=0;
    ana_in.tuser=0; de_in.tuser=0;
    send_frames();
    repeat(200) @(posedge clk);
    $display("DE_OUT len=%0d", got.size());
    begin
      int ok=1; int expd[62];
      // expected frame without RTAG: fb[0..11], fb[18..67]
      if (got.size()!=62) ok=0;
      else begin
        for(int i=0;i<12;i++) if(got[i]!==fb[i]) ok=0;
        for(int i=12;i<62;i++) if(got[i]!==fb[i+6]) ok=0;
      end
      $display("DE_OUT_MATCH=%0d", ok);

    end
    if (saw_ana && info.cb_en==1 && info.vlan_en==0 && info.cb_cnt==0 && info.dscp==5 &&
        info.ip_pro==17 && info.src_ip==32'hc0a80001 && info.dst_ip==32'hc0a80002 &&
        info.src_port==16'h0001 && info.dst_port==16'h0002 &&
        info.dst_mac==48'h665544331234 && info.src_mac==48'h112233445678 && info.pri==5)
      $display("ANA_PARSE_PASS");
    else
      $display("ANA_PARSE_FAIL saw=%0d", saw_ana);
    $finish;
  end
  initial begin #10000; $display("TIMEOUT"); $finish; end
endmodule
