`timescale 1ns/1ps
////////////////////////////////////////////////////////////////////////////////
// UDP / IPv4 组包 XGMII 发送驱动 (单接口, 对齐 ten_gig_eth_pcs_pma_0 XGMII TX)
////////////////////////////////////////////////////////////////////////////////
package udp_pkg;

  // XGMII 一字: 8 字节数据 + 8 控制位 (控制位 b 对应数据字节 b)
  typedef struct {
    logic [63:0] txd;   // 8 字节数据, 字节 b 在 txd[8*b+7 : 8*b]
    logic [7:0]  txc;   // 8 控制位, txc[b] 对应第 b 个数据字节
  } xgmii_word_t;

  // ================= IPv4/UDP 校验和（反码求和） =================
  function automatic [15:0] ip_csum(input byte data[], input int len);
    longint sum; int j;
    sum = 0;
    for (j = 0; j < len; j += 2)
      sum += {data[j], data[j+1]};         // 大端 16-bit 字
    while (sum >> 16) sum = (sum & 16'hffff) + (sum >> 16);
    return $unsigned(~sum);
  endfunction

  typedef bit [7:0] byte_t;
  typedef bit [15:0] word16_t;
  typedef bit [31:0] word32_t;
  typedef struct packed {
    bit [63:0] txd;
    bit [7:0]  txc;
  } xgmii_beat_t;

  localparam MAX_UDP_PAYLOAD = 1472;
  localparam ETH_TYPE_IPV4   = 16'h0800;
  localparam IP_PROTO_UDP    = 8'h11;
  word32_t seq_table [bit [31:0]];

  //IP header checksum
  function automatic word16_t ip_checksum(byte_t hdr[]);
    word32_t sum = 0;
    for (int i = 0; i < hdr.size(); i += 2) begin
      word16_t w = {hdr[i], (i+1<hdr.size()) ? hdr[i+1] : 8'h00};
      sum += w;
    end
    while(sum >> 16) sum = (sum & 16'hffff) + (sum >> 16);
    return ~sum;
  endfunction

  //udp check sum
  function automatic word16_t udp_checksum(
    word32_t sip, dip,
    byte_t payload [],
    int udp_len
  );
    word32_t sum;
    int i;
    sum = 0;
    for (i = 0; i < udp_len; i += 2) begin
      if (i + 1 < udp_len)
        sum += {payload[i], payload[i+1]};
      else
        sum += {payload[i], 8'h00};
    end
    sum += sip[31:16];
    sum += sip[15:0];
    sum += dip[31:16];
    sum += dip[15:0];
    sum += 16'h0011;
    sum = sum + udp_len;
    while(sum >> 16) sum = (sum & 16'hffff) + (sum >> 16);
    return ~sum;
  endfunction

  task automatic gen_xgmii(
    output xgmii_beat_t xgmii_out,
    input bit clk,
    input byte_t frame[]
  );
    int idx = 0;
    byte_t pre_sfd[0:7] = '{8'h55,8'h55,8'h55,8'h55,8'h55,8'h55,8'h55,8'hd5};
    $display("start xgmii");
    // 帧前导空闲
    xgmii_out.txd = 64'h07070707_07070707;
    xgmii_out.txc = 8'hff;
    @(posedge clk);
    $display("wait clk posedge");
    // Preamble(7×0x55) + SFD(0xD5)
    xgmii_out.txd = {pre_sfd[0],pre_sfd[1],pre_sfd[2],pre_sfd[3],pre_sfd[4],pre_sfd[5],pre_sfd[6],pre_sfd[7]};
    xgmii_out.txc = 8'h00;
    @(posedge clk);
    $display("frame.size() = %0d",frame.size());

    while (idx < frame.size()) begin
      bit [63:0] data = 0;
      bit [7:0]  ctrl = 0;
      for (int b = 0; b < 8; b++) begin
        if (idx < frame.size()) begin
          data[8*b + 7 -:8] = frame[idx];
          if (idx == 0) ctrl[b] = 1'b1;
        end else begin
          data[8*b + 7 -:8] = 8'h07;
          ctrl[b] = 1'b1;
        end
        idx++;
      end
      xgmii_out.txd = data;
      xgmii_out.txc = ctrl;
      @(posedge clk);
    end

    // EOF 字
    xgmii_out.txd = 64'hfd070707_07070707;
    xgmii_out.txc = 8'h01;
    @(posedge clk);

    xgmii_out.txd = 64'h07070707_07070707;
    xgmii_out.txc = 8'hff;
    @(posedge clk);
    $display("end xgmii");

  endtask

  task automatic send_udp_pkt(
    input int payload_len,
    input word32_t sip,dip,
    input bit [5:0] dscp,
    input word16_t sport,dport,
    input bit is_first_pkt,
    input bit is_last_pkt,
    output xgmii_beat_t xgmii_out,
    input clk
  );
    
    // ============ 声明部分(必须先声明) ============
    bit [31:0] flow_key = {sport, dport};
    word32_t seq = seq_table[flow_key];
    word32_t pkt_tag = {is_first_pkt, is_last_pkt, seq[29:0]};
    byte_t udp_payload [] = new[payload_len];
    byte_t ip_hdr [20];
    word16_t ip_tot_len  = 20 + 8 + payload_len;
    byte_t udp_hdr_pl [] = new[8 + payload_len];
    byte_t eth_frame []  = new[14 + 20 + 8 + payload_len + 4];
    int udp_total_len = 8 + payload_len;
    int i;
    $display("start udp pkt");
    // ============ 语句部分 ============
    seq_table[flow_key] = seq + 'd1;

    // ---- IPv4 头 (20B) ----
    ip_hdr[0] = 8'h45;
    ip_hdr[1] = {dscp,2'h0};
    {ip_hdr[2],ip_hdr[3]} = ip_tot_len;
    {ip_hdr[4],ip_hdr[5]} = $random;
    {ip_hdr[6],ip_hdr[7]} = 16'h4000;
    ip_hdr[8] = 8'h40;
    ip_hdr[9] = IP_PROTO_UDP;
    {ip_hdr[10],ip_hdr[11]} = 16'h0000;
    {ip_hdr[12],ip_hdr[13]} = sip[31:16];
    {ip_hdr[14],ip_hdr[15]} = sip[15:0];
    {ip_hdr[16],ip_hdr[17]} = dip[31:16];
    {ip_hdr[18],ip_hdr[19]} = dip[15:0];
    {ip_hdr[10],ip_hdr[11]} = ip_checksum(ip_hdr);

    // ---- UDP 头(8B) + 负载 ----
    for (i = 0; i < payload_len; i++) udp_payload[i] = i;
    {udp_hdr_pl[0],udp_hdr_pl[1]} = pkt_tag[31:16];
    {udp_hdr_pl[2],udp_hdr_pl[3]} = pkt_tag[15:0];
    {udp_hdr_pl[4],udp_hdr_pl[5]} = udp_total_len;
    {udp_hdr_pl[6],udp_hdr_pl[7]} = 16'h0000;
    for (i = 0; i < payload_len; i++) udp_hdr_pl[8+i] = udp_payload[i];
    {udp_hdr_pl[6],udp_hdr_pl[7]} = udp_checksum(sip,dip,udp_hdr_pl,udp_total_len);

    // ---- 以太网帧: Eth(14)+IP(20)+UDP(udp_total_len)+VLAN(4) ----
    eth_frame[0:5]  = '{8'h00,8'h11,8'h22,8'h33,8'h44,8'h55};
    eth_frame[6:11] = '{8'hAA,8'hBB,8'hCC,8'hDD,8'hEE,8'hFF};

    for (i = 0; i < 20; i++) eth_frame[14+i] = ip_hdr[i];
    for (i = 0; i < udp_total_len; i++) eth_frame[34+i] = udp_hdr_pl[i];

    {eth_frame[eth_frame.size()-4],eth_frame[eth_frame.size()-3],
     eth_frame[eth_frame.size()-2],eth_frame[eth_frame.size()-1]} = $random;

    gen_xgmii(xgmii_out, clk, eth_frame);
    $display("end udp pkt");
  endtask

endpackage