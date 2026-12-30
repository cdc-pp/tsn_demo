`timescale 1ns/1ps
import eth_pkg::*;

module vr_tb;
  localparam PERIOD = 10;
  reg sys_clk = 0;
  always #(PERIOD/2) sys_clk = ~sys_clk;

  logic rst = 1;
  logic cnt_rst = 1;
  logic vector_recovery_en = 1;
  logic cfg_eth_mod = 0;
  logic [31:0] cfg_timeout_ms_1g = 0, cfg_timeout_ms_10g = 0;
  logic [15:0] cfg_recov_seqnum = 63;
  logic cfg_seqnumout_disen = 0;
  logic latent_error_en = 0;
  logic [31:0] latent_error_period = 0, latent_error_reset_period = 0;
  logic [15:0] latent_error_thresh = 0;

  // stimulus + capture interfaces: one set per DUT so no shared drivers
  mac_user_intf#(.DW(128),.UW(ETH_INFO_BW)) s_axis_orig();
  mac_user_intf#(.DW(128),.UW(16))         m_axis_orig();
  mac_user_intf#(.DW(128),.UW(ETH_INFO_BW)) s_axis_broken();
  mac_user_intf#(.DW(128),.UW(16))         m_axis_broken();
  mac_user_intf#(.DW(128),.UW(ETH_INFO_BW)) s_axis_fix();
  mac_user_intf#(.DW(128),.UW(16))         m_axis_fix();

  eth_info u;

  // pulse-level plan: A=2p(cb100), B=2p(cb100, 1-cycle gap), idle,
  // C=2p(cb200 new), idle, cb_en=0 dup A(cb100) must pass.
  typedef struct { bit tvalid; bit tlast; logic [15:0] cb; logic cb_en; logic stream_en; logic [RSTRM_DW-1:0] sid; } Pl;
  Pl plan[$] = '{
    '{1,0,16'd100,1,1,9'd5},
    '{1,1,16'd100,1,1,9'd5},
    '{1,0,16'd100,1,1,9'd5},
    '{1,1,16'd100,1,1,9'd5},
    '{0,0,16'd0,0,0,0},
    '{0,0,16'd0,0,0,0},
    '{1,0,16'd200,1,1,9'd7},
    '{1,1,16'd200,1,1,9'd7},
    '{0,0,16'd0,0,0,0},
    '{1,0,16'd100,0,1,9'd5},
    '{1,1,16'd100,0,1,9'd5},
    '{0,0,16'd0,0,0,0},
    '{0,0,16'd0,0,0,0},
    '{0,0,16'd0,0,0,0},
    '{0,0,16'd0,0,0,0},
    '{0,0,16'd0,0,0,0},
    '{0,0,16'd0,0,0,0},
    '{0,0,16'd0,0,0,0},
    '{0,0,16'd0,0,0,0}
  };

  task stim(bit tvalid, bit tlast, logic [15:0] cb, logic cb_en, logic stream_en, logic [RSTRM_DW-1:0] sid);
    u.cb_cnt = cb; u.cb_en = cb_en; u.stream_en = stream_en; u.stream_id = sid;
    s_axis_orig.tvalid = tvalid; s_axis_orig.tlast = tlast; s_axis_orig.tkeep = 16'hFFFF; s_axis_orig.tdata = 128'h0; s_axis_orig.tuser = u;
    s_axis_broken.tvalid = tvalid; s_axis_broken.tlast = tlast; s_axis_broken.tkeep = 16'hFFFF; s_axis_broken.tdata = 128'h0; s_axis_broken.tuser = u;
    s_axis_fix.tvalid = tvalid; s_axis_fix.tlast = tlast; s_axis_fix.tkeep = 16'hFFFF; s_axis_fix.tdata = 128'h0; s_axis_fix.tuser = u;
  endtask

  vr_orig #(.DW(128)) vr_orig_i (
    .sys_clk(sys_clk), .sys_rst(rst), .cnt_rst(cnt_rst),
    .vector_recovery_en(vector_recovery_en), .cfg_eth_mod(cfg_eth_mod),
    .cfg_timeout_ms_1g, .cfg_timeout_ms_10g, .cfg_recov_seqnum, .cfg_seqnumout_disen,
    .latent_error_en, .latent_error_period, .latent_error_reset_period, .latent_error_thresh,
    .latend_error_difference(), .vector_rx_cb_count(), .vector_rx_cb_dis_count(),
    .vector_rx_nocb_count(), .vector_rx_nocb_dis_count(),
    .s_axis_intf(s_axis_orig), .m_axis_intf(m_axis_orig)
  );
  vr_broken #(.DW(128)) vr_broken_i (
    .sys_clk(sys_clk), .sys_rst(rst), .cnt_rst(cnt_rst),
    .vector_recovery_en(vector_recovery_en), .cfg_eth_mod(cfg_eth_mod),
    .cfg_timeout_ms_1g, .cfg_timeout_ms_10g, .cfg_recov_seqnum, .cfg_seqnumout_disen,
    .latent_error_en, .latent_error_period, .latent_error_reset_period, .latent_error_thresh,
    .latend_error_difference(), .vector_rx_cb_count(), .vector_rx_cb_dis_count(),
    .vector_rx_nocb_count(), .vector_rx_nocb_dis_count(),
    .s_axis_intf(s_axis_broken), .m_axis_intf(m_axis_broken)
  );
  vector_recovery_mod #(.DW(128)) vr_fix_i (
    .sys_clk(sys_clk), .sys_rst(rst), .cnt_rst(cnt_rst),
    .vector_recovery_en(vector_recovery_en), .cfg_eth_mod(cfg_eth_mod),
    .cfg_timeout_ms_1g, .cfg_timeout_ms_10g, .cfg_recov_seqnum, .cfg_seqnumout_disen,
    .latent_error_en, .latent_error_period, .latent_error_reset_period, .latent_error_thresh,
    .latend_error_difference(), .vector_rx_cb_count(), .vector_rx_nocb_count(),
    .vector_rx_cb_dis_count(), .vector_rx_nocb_dis_count(),
    .s_axis_intf(s_axis_fix), .m_axis_intf(m_axis_fix)
  );

  int orig_w = 0, brk_w = 0, fix_w = 0;
  int orig_tx = 0, brk_tx = 0, fix_tx = 0;

  initial begin
    @(negedge sys_clk); rst = 1'b1; cnt_rst = 1'b1;
    repeat (5) @(posedge sys_clk);
    rst = 1'b0; cnt_rst = 1'b0;
    @(posedge sys_clk);

    m_axis_orig.tready = 1'b1; m_axis_broken.tready = 1'b1; m_axis_fix.tready = 1'b1;

    foreach(plan[i]) begin
      @(posedge sys_clk);
      stim(plan[i].tvalid, plan[i].tlast, plan[i].cb, plan[i].cb_en, plan[i].stream_en, plan[i].sid);
    end
    for (int k=0; k<40; k++) begin
      @(posedge sys_clk);
      stim(1'b0, 1'b0, 16'd0, 1'b0, 1'b0, 9'd0);
    end
    @(posedge sys_clk);

    $display("====================================================");
    $display("ram_wren writes :  orig=%0d  broken=%0d  fix=%0d", orig_w, brk_w, fix_w);
    $display("tx frames (tlast): orig=%0d  broken=%0d  fix=%0d", orig_tx, brk_tx, fix_tx);
    $display("cb_count        :  orig=%0d  broken=%0d  fix=%0d", vr_orig_i.vector_rx_cb_count, vr_broken_i.vector_rx_cb_count, vr_fix_i.vector_rx_cb_count);
    $display("nocb_count      :  orig=%0d  broken=%0d  fix=%0d", vr_orig_i.vector_rx_nocb_count, vr_broken_i.vector_rx_nocb_count, vr_fix_i.vector_rx_nocb_count);
    $display("====================================================");
    if (fix_w == orig_w && brk_w != orig_w)
      $display("RESULT: OK - fix matches ORIGINAL, DIFFERS from BROKEN (dedup restored)");
    else if (fix_w == orig_w && brk_w == orig_w)
      $display("RESULT: fix matches original AND broken (stimulus cannot separate them)");
    else
      $display("RESULT: fix DIFFERS from original (mismatch!)");
    $finish;
  end

  always @(posedge sys_clk) begin
    if (vr_orig_i.u_ram_seq_cnt_ctrl_mod.wea) orig_w++;
    if (vr_broken_i.u_ram_seq_cnt_ctrl_mod.wea) brk_w++;
    if (vr_fix_i.u_ram_seq_cnt_ctrl_mod.wea) fix_w++;
    if (vr_orig_i.m_axis_intf.tvalid & vr_orig_i.m_axis_intf.tlast) orig_tx++;
    if (vr_broken_i.m_axis_intf.tvalid & vr_broken_i.m_axis_intf.tlast) brk_tx++;
    if (vr_fix_i.m_axis_intf.tvalid & vr_fix_i.m_axis_intf.tlast) fix_tx++;
  end
endmodule