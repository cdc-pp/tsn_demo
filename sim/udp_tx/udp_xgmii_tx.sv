`timescale 1ns/1ps
import udp_pkg::*;

module udp_xgmii_tx #(
   parameter int unsigned IDLE_WAIT = 3;  // 帧间空闲周期
)(
   input  logic            tx_gmii_clk,
   input  logic            rst_n,
   output logic [63:0]     xgmii_txd,   // <-> IP txgmii_txd (64-bit XGMII 数据)
   output logic [7:0]      xgmii_txc,   // <-> IP txgmii_txc (8-bit XGMII 控制)
   output logic            txgmii_tx_en,// <-> IP txgmii_tx_en
   output logic            txgmii_tx_err// <-> IP txgmii_tx_err (低有效)
);

  // ============ 共享调度状态 ============
  semaphore sem;                          // 保护共享队列
  xgmii_word_t frame_q[int][$][$];       // flow_id -> 本流剩余帧队列(每帧=一串 XGMII 字)
  logic [11:0] n_flows = 0;               // 已注册流数
  logic [11:0] pend[int];                 // flow_id -> 本流尚未发送的帧数
logic [11:0] total_per_flow[int];       // flow_id -> 本流总帧数

    initial begin
    xgmii_txd  = 64'h0;
    xgmii_txc  = 8'h0;
    txgmii_tx_en = 1'b0;
    txgmii_tx_err = 1'b1;
  end
  initial begin
    sem = semaphore::new(1);
  end

  // ============ 调度进程: 每轮随机挑一流, 只发一帧 ============
task automatic dispatch();
     xgmii_word_t fr[$];
     logic [11:0] fid, i, csz;
     logic [11:0] cand[$];
     bit any;
     logic [31:0] rnd;
     int stream_w = 0;
    forever begin
      sem.get(1);
      any = 0;
      for (i = 0; i < n_flows; i++) if (frame_q[i].size() > 0) any = 1;
      if (!any) begin                         // 无剩余帧, 空闲等待
        sem.put(1);
        @(posedge tx_gmii_clk);
        continue;
      end
      cand = {};
      for (i = 0; i < n_flows; i++) if (frame_q[i].size() > 0) cand.push_back(i);
      csz = cand.size();
      rnd = $random();
      fid = cand[rnd % csz];
fr  = frame_q[fid].pop_front();
        sem.put(1);
       // 发送这一帧(XGMII 字必须连续: 首字 SOF, 末字 EOF)
       foreach (fr[k]) begin
         @(posedge tx_gmii_clk);
         xgmii_txd    = fr[k].txd;
         xgmii_txc    = fr[k].txc;
         txgmii_tx_en = 1'b1;
         txgmii_tx_err = 1'b1;
         stream_w++;
       end
       @(posedge tx_gmii_clk);          // 先把末字保持一个完整周期再清零, 避免同 delta 内被覆盖
       xgmii_txd  = 64'h0;
       xgmii_txc  = 8'h0;
       txgmii_tx_en = 1'b0;
       txgmii_tx_err = 1'b1;
@(posedge tx_gmii_clk) repeat(IDLE_WAIT);
        sem.get(1);
        pend[fid] = pend[fid] - 1;
        sem.put(1);
     end
   endtask

  // ============ 对外唯一入口 ============
  task automatic send_udp_stream(
     input  logic [47:0] dst_mac,
     input  logic [47:0] src_mac,
     input  logic [31:0] ip_src,       // SIP
     input  logic [31:0] ip_dst,       // DIP
     input  logic [7:0]  dscp,         // DSCP (6bit)
     input  logic [15:0] payload_len,  // 流总长度(字节)
     input  logic [11:0] max_udp_payload = 12'd1472  // 单包 UDP 数据最大长度(<=1472)
  );
    logic [11:0] i, seq, num_frames, off, k, frame_len, total_bytes;
logic [15:0]  ip_total_len, udp_len, csum, id_field;
    logic [7:0]  tos;
    byte ip_header[20];
    byte udp_header[8];
    byte payload[$];
byte frame_data[$];
     byte m_dst[6], m_src[6];
    logic [11:0] flow_id;
    logic [31:0] frame_seq;
    logic [15:0] udp_src, udp_dst;
    xgmii_word_t word_q[$];

    // 注册流号
    sem.get(1);
    flow_id = n_flows;
    n_flows = n_flows + 1;
    sem.put(1);

    // 单包最大长度限幅
    if (max_udp_payload > 1472) max_udp_payload = 12'd1472;
    if (max_udp_payload == 0)   max_udp_payload = 12'd1472;

    // 流样例数据(递增字节; 可替换为真实流 push_back)
    for (i = 0; i < payload_len; i++) payload.push_back(i[7:0]);

    // 拆包数
    num_frames = (payload_len + max_udp_payload - 1) / max_udp_payload;
    total_per_flow[flow_id] = num_frames;
     sem.get(1);
     pend[flow_id] = num_frames;
     sem.put(1);

    for (seq = 0; seq < num_frames; seq++) begin
      off = seq * max_udp_payload;
      frame_len = ((payload_len - off) > max_udp_payload)
                  ? max_udp_payload : (payload_len - off);

      // ---- 帧序号: 由 UDP 源/目的端口组成 ----
      frame_seq[31] = (seq == 0);                       // 首帧
      frame_seq[30] = (seq == (num_frames - 1));        // 尾帧
      frame_seq[29:0] = seq;                            // 帧序号
      udp_src = frame_seq[31:16];                      // 高16位 = 源端口
      udp_dst = frame_seq[15:0];                       // 低16位 = 目的端口

      // ---- 公共字段 ----
      ip_total_len = 20 + 8 + frame_len;
      udp_len      = 8 + frame_len;
      tos          = {2'b00, dscp[5:0]};               // DSCP(6b)+ECN(2b)

      // ---- IPv4 头 (20B) ----
      ip_header[0] = 8'h45;
      ip_header[1] = tos;
      ip_header[2] = ip_total_len[15:8];
      ip_header[3] = ip_total_len[7:0];
      id_field = 16'h1234;
      ip_header[4] = id_field[15:8];
      ip_header[5] = id_field[7:0];
      ip_header[6] = 8'h40;
      ip_header[7] = 8'h00;
      ip_header[8] = 8'h40;
      ip_header[9] = 8'h11;
      ip_header[10] = 8'h00;
      ip_header[11] = 8'h00;
      ip_header[12] = ip_src[31:24];
      ip_header[13] = ip_src[23:16];
      ip_header[14] = ip_src[15:8];
      ip_header[15] = ip_src[7:0];
      ip_header[16] = ip_dst[31:24];
      ip_header[17] = ip_dst[23:16];
      ip_header[18] = ip_dst[15:8];
      ip_header[19] = ip_dst[7:0];
      csum = ip_csum(ip_header, 20);
      ip_header[10] = csum[15:8];
      ip_header[11] = csum[7:0];

      // ---- UDP 头 (8B) ----
      udp_header[0] = udp_src[15:8];
      udp_header[1] = udp_src[7:0];
      udp_header[2] = udp_dst[15:8];
      udp_header[3] = udp_dst[7:0];
      udp_header[4] = udp_len[15:8];
      udp_header[5] = udp_len[7:0];
      udp_header[6] = 8'h00;
      udp_header[7] = 8'h00;

      // ---- 拼接整帧: Eth(14) + IP(20) + UDP(8) + payload ----
      frame_data = {};
       m_dst = {dst_mac[47:40], dst_mac[39:32], dst_mac[31:24],
                dst_mac[23:16], dst_mac[15:8],  dst_mac[7:0]};
       m_src = {src_mac[47:40], src_mac[39:32], src_mac[31:24],
                src_mac[23:16], src_mac[15:8],  src_mac[7:0]};
       for (k = 0; k < 6; k++) frame_data.push_back(m_dst[k]);
       for (k = 0; k < 6; k++) frame_data.push_back(m_src[k]);
       frame_data.push_back(8'h08);
       frame_data.push_back(8'h00);
       for (k = 0; k < 20; k++) frame_data.push_back(ip_header[k]);
       for (k = 0; k < 8; k++) frame_data.push_back(udp_header[k]);
       for (k = 0; k < frame_len; k++) frame_data.push_back(payload[off + k]);
       if (frame_data.size() < 46)
         frame_data.push_back(8'h00);
       // ---- 帧数据补 8 字节对齐, 然后每 8 字节打包成一个 XGMII 字 ----
       while (frame_data.size() % 8 != 0)
         frame_data.push_back(8'h00);
      total_bytes = frame_data.size();

      word_q = {};
      for (int w = 0; w < total_bytes; w += 8) begin
        xgmii_word_t wd;
logic special;
         wd.txd = 64'h0;
         wd.txc = 8'h0;
         for (int b = 0; b < 8; b++) begin
           int idx = w + b;
           // 全局字节序: 本帧首字节(SOF)/末字节(EOF)控制位置1, 其余为0
           special = (idx == 0) || (idx == total_bytes-1) ? 1'b1 : 1'b0;
wd.txd = wd.txd | ({56{1'b0}, frame_data[idx]} << (8*b));
            wd.txc = wd.txc | ((special ? 8'h01 : 8'h00) << b);
         end
        word_q.push_back(wd);
      end

      // ---- 压入共享队列(等待调度), 实现流间交叉 ----
      sem.get(1);
      frame_q[flow_id].push_back(word_q);
      sem.put(1);
    end

    // 等待本流所有帧被调度发送完毕
    while (pend[flow_id] > 0) @(posedge tx_gmii_clk);
    $display("[UDP_TX] flow_id=%0d 流发送完成, 共 %0d 帧", flow_id, num_frames);
  endtask

  // ============ 启动调度进程 ============
  initial begin : start_dispatch
    while (rst_n === 1'b0) @(posedge tx_gmii_clk);
    fork
      dispatch();
    join_none
  end

endmodule