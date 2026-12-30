`timescale 1ns/1ps
// Coverage/regression TB for udp_tx_ctrl S5 wait2 tail-shortcut payload path.
// Covers tail lengths 1..6 in three chunk alignments (single fragment, after 1 full fragment,
// and after 7 full fragments with dlen=136 final chunk). Payload pattern is unique per byte
// so using lock_up_tdata instead of i_ram_rdata is detected.
module tb_tx_tail_cover;
    localparam integer M = 3000;

    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;

    // ---------------- DMA manager (channel 2 = Q5) ----------------
    reg  [2:0]  dma_ch = 3'd2;
    reg         dma_rreq = 0;
    reg         dma_rbusy = 0;
    reg  [63:0] dma_raddr = 0;
    reg  [31:0] dma_rsize = 0;
    reg  [127:0] dma_rdata = 0;
    reg         dma_rvalid = 0;
    reg         first_req = 0, last_req = 0;

    wire [4:0]  mgr_tready;
    wire [4:0]  mgr_sfifo_empty;
    wire [4:0]  mgr_sfifo_ren;
    wire [24:0] mgr_sfifo_rdata [0:4];
    wire [127:0] mgr_ram_rdata [0:4];
    wire [11:0] mgr_ram_raddr [0:4];
    wire [63:0] clrw0_addr;
    wire clrw0_empty;

    dma_cache_manager #(.CH_NUM(5), .RAM_DEPTH(4096), .RAM_AW(12)) u_mgr (
        .i_sys_clk(clk), .i_sys_rst(rst),
        .o_tready(mgr_tready),
        .i_ch(dma_ch),
        .i5_last_req(last_req),
        .i5_first_req(first_req),
        .i_fdma_raddr(dma_raddr), .i_fdma_rreq(dma_rreq), .i_fdma_rsize(dma_rsize),
        .i_fdma_rbusy(dma_rbusy), .i_fdma_rdata(dma_rdata), .i_fdma_rvalid(dma_rvalid),
        .i_fdma_rready(1'b1),
        .i_clrw0_ren(1'b0), .o_clrw0_addr(clrw0_addr), .o_clrw0_empty(clrw0_empty),
        .o_sfifo_empty(mgr_sfifo_empty), .i_sfifo_ren(mgr_sfifo_ren),
        .o_sfifo_rdata(mgr_sfifo_rdata), .o_ram_rdata(mgr_ram_rdata),
        .i_ram_raddr(mgr_ram_raddr)
    );

    // ---------------- arbiter ----------------
    wire [2:0]   arb_ch;
    wire         arb_sfifo_empty;
    wire         arb_sfifo_ren;
    wire [24:0]  arb_sfifo_rdata;
    wire [127:0] arb_ram_rdata;
    wire [11:0]  arb_ram_raddr;
    wire         ctrl_txdone;
    wire         ctrl_sfifo_empty;
    wire         ctrl_sfifo_ren;

    udp_tx_arbit #(.CH_NUM(5), .RAM_DEPTH(4096), .RAM_AW(12)) u_arb (
        .i_sys_clk(clk), .i_sys_rst(rst),
        .i_tready_cb(8'hff),
        .i_txdone(ctrl_txdone),
        .i_sfifo_empty(mgr_sfifo_empty), .o_sfifo_ren(mgr_sfifo_ren),
        .i_sfifo_rdata(mgr_sfifo_rdata), .i_ram_rdata(mgr_ram_rdata),
        .o_ram_raddr(mgr_ram_raddr),
        .o_ch(arb_ch), .o_sfifo_empty(arb_sfifo_empty),
        .i_sfifo_ren(ctrl_sfifo_ren), .o_sfifo_rdata(arb_sfifo_rdata),
        .o_ram_rdata(arb_ram_rdata), .i_ram_raddr(arb_ram_raddr)
    );

    // ---------------- udp_tx_ctrl ----------------
    wire         m_valid, m_last;
    wire [127:0] m_data;
    wire [15:0]  m_keep;
    wire [15:0]  m_user;
    count_en_intf count_en();

    udp_tx_ctrl #(.RAM_DEPTH(4096), .RAM_AW(12)) u_ctrl (
        .i_sys_clk(clk), .i_sys_rst(rst),
        .i_smac(48'h112233445566), .i_dmac(48'h665544332211),
        .i_h16_ip(16'hc0a8), .i_txlist_rst(1'b0), .i_txport_en(2'b11), .i_udp_dport(16'd4000),
        .count_en(count_en),
        .i_sfifo_empty(arb_sfifo_empty), .o_sfifo_ren(ctrl_sfifo_ren),
        .i_sfifo_rdata(arb_sfifo_rdata), .i_ram_rdata(arb_ram_rdata),
        .o_ram_raddr(arb_ram_raddr), .o_txbuf_done(ctrl_txdone),
        .i5_tready(1'b1),
        .m_axis_tready(1'b1), .m_axis_tvalid(m_valid), .m_axis_tdata(m_data),
        .m_axis_tkeep(m_keep), .m_axis_tuser(m_user), .m_axis_tlast(m_last)
    );

    // ---------------- host memory model: build 16B-word stream ----------------
    integer pat_ofs = 0;
    function automatic [7:0] payload_byte(input integer j);
        begin
            // unique, non-zero payload per byte; pat_ofs differs per message so stale lock_up_tdata is detected
            payload_byte = ((j * 13) + 8'h5A + pat_ofs) & 8'hff;
        end
    endfunction

    reg [127:0] host_words [0:2047];
    integer words_dma, nchunks, w, j, c, dlen_c, word_idx;
    reg [31:0] w0, w1, w2, w3;

    task automatic build_mem(input integer M, input bit sop_v, input bit eop_v);
        begin
            for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
            w0 = (sop_v ? 32'h80000000 : 32'h0) | (eop_v ? 32'h40000000 : 32'h0) | (32'd5 << 21) | (M & 32'h1ffff);
            w1 = {16'h1234, 16'h5678};
            w2 = M & 32'h1fffff;
            w3 = 32'd0;
            host_words[0] = {w0, w1, w2, w3};
            for (j = 0; j < M; j = j + 1) begin
                w = 1 + (j / 16);
                host_words[w][8*(15 - (j % 16)) +: 8] = payload_byte(j);
            end
            words_dma = ((M + 16 + 127) / 128) * 8;
            nchunks = (words_dma + 255) / 256;
        end
    endtask

    task automatic dma_chunk(input integer nwords, input reg is_first, input reg is_last);
        integer i;
        begin
            @(negedge clk);
            first_req = is_first; last_req = is_last;
            dma_rreq = 1;
            @(posedge clk);
            dma_rbusy <= 1;
            @(posedge clk);
            dma_rreq <= 0;
            repeat (4) @(posedge clk);
            for (i = 0; i < nwords; i = i + 1) begin
                @(negedge clk);
                dma_rvalid = 1;
                dma_rdata = host_words[word_idx];
                word_idx = word_idx + 1;
            end
            @(negedge clk);
            dma_rvalid = 0;
            repeat (2) @(posedge clk);
            dma_rbusy <= 0;
            repeat (4) @(posedge clk);
            first_req = 0; last_req = 0;
        end
    endtask

    task automatic send_msg(input integer M, input bit sop_v, input bit eop_v);
        begin
            build_mem(M, sop_v, eop_v);
            word_idx = 0;
            for (c = 0; c < nchunks; c = c + 1) begin
                dlen_c = ((words_dma - c*256) >= 256) ? 256 : (words_dma - c*256);
                dma_chunk(dlen_c, c == 0, c == nchunks - 1);
            end
            wait (ctrl_txdone === 1'b1);
            @(posedge clk);
            while (ctrl_txdone === 1'b1) @(posedge clk);
            repeat (200) @(posedge clk);
        end
    endtask

    integer mi, base, tlen;
    integer fd;
    integer beat_cnt = 0, frame_cnt = 0;
    integer msg_tag = 0;
    // ---------------- coverage counters for line 668 tail shortcut ----------------
    integer cov_tail_shortcut = 0;
    integer cov_diff = 0;
    integer cov_iram_match = 0;
    integer cov_iram_mismatch = 0;
    integer cov_exp_base = 0;
    integer cov_exp_len = 1;
    integer cov_kk;
    reg cov_ok_tmp;
    integer cov_len [1:6];
    reg [5:0] cov_len_mask = 6'b0;
    integer cov_idx;
    initial begin
        $display("Tail-shortcut coverage TB start");
        for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
        repeat (5) @(posedge clk);
        rst <= 0;
        wait (!rst);
        @(posedge clk);
        // Single-fragment short tail (M = 1..6)
        for (tlen = 1; tlen <= 6; tlen = tlen + 1) begin
            $fwrite(fd, "#MSG %0d %0d\n", msg_tag, tlen);
            pat_ofs = ((msg_tag * 19) + 3) & 8'hff;
            cov_exp_base = 0; cov_exp_len = tlen;
            send_msg(tlen, 1'b1, 1'b1);
            msg_tag = msg_tag + 1;
        end
        // Tail after 1 full 1472-byte fragment (M = 1473..1478)
        base = 1472;
        for (tlen = 1; tlen <= 6; tlen = tlen + 1) begin
            $fwrite(fd, "#MSG %0d %0d\n", msg_tag, base + tlen);
            pat_ofs = ((msg_tag * 19) + 3) & 8'hff;
            cov_exp_base = base; cov_exp_len = tlen;
            send_msg(base + tlen, 1'b1, 1'b1);
            msg_tag = msg_tag + 1;
        end
        // Tail after 7 full fragments, final chunk dlen=136 (M = 10305..10310)
        base = 1472 * 7;
        for (tlen = 1; tlen <= 6; tlen = tlen + 1) begin
            $fwrite(fd, "#MSG %0d %0d\n", msg_tag, base + tlen);
            pat_ofs = ((msg_tag * 19) + 3) & 8'hff;
            cov_exp_base = base; cov_exp_len = tlen;
            send_msg(base + tlen, 1'b1, 1'b1);
            msg_tag = msg_tag + 1;
        end
        repeat (500) @(posedge clk);
        $display("COV_SUMMARY tail_shortcut=%0d tail_len_mask=%b diff_iram_vs_lockup=%0d iram_match=%0d iram_mismatch=%0d len1=%0d len2=%0d len3=%0d len4=%0d len5=%0d len6=%0d",
                 cov_tail_shortcut, cov_len_mask, cov_diff, cov_iram_match, cov_iram_mismatch,
                 cov_len[1], cov_len[2], cov_len[3], cov_len[4], cov_len[5], cov_len[6]);
        $display("[%0t] TEST_DONE messages=%0d frames=%0d", $time, msg_tag, frame_cnt);
        $fclose(fd);
        $finish;
    end

    initial begin
        cov_len[1]=0; cov_len[2]=0; cov_len[3]=0;
        cov_len[4]=0; cov_len[5]=0; cov_len[6]=0;
    end
    always @(posedge clk) begin
        if (!rst && u_ctrl.st == 5'd5 && u_ctrl.wait_cnt == 2'd2 && u_ctrl.txlen == 12'd1) begin
            cov_tail_shortcut = cov_tail_shortcut + 1;
            cov_idx = u_ctrl.buf_remain;
            if (cov_idx >= 1 && cov_idx <= 6) begin
                cov_len[cov_idx] = cov_len[cov_idx] + 1;
                cov_len_mask[cov_idx-1] = 1'b1;
            end
            if (u_ctrl.i_ram_rdata[127:80] != u_ctrl.lock_up_tdata[127:80])
                cov_diff = cov_diff + 1;
            cov_ok_tmp = 1'b1;
            for (cov_kk = 0; cov_kk < 6; cov_kk = cov_kk + 1) begin
                if (cov_kk < cov_exp_len) begin
                    if (u_ctrl.i_ram_rdata[127 - 8*cov_kk -: 8] != payload_byte(cov_exp_base + cov_kk))
                        cov_ok_tmp = 1'b0;
                end
            end
            if (cov_ok_tmp) cov_iram_match = cov_iram_match + 1;
            else cov_iram_mismatch = cov_iram_mismatch + 1;
        end
    end

    // debug monitors
    always @(posedge clk) begin
        if (!rst && u_mgr.sfifo_wen[2])
            $display("[%0t] MGR PUSH saddr=%0d dlen=%0d sop=%0d eop=%0d q_waddr=%0d",
                $time, u_mgr.info[2].saddr, u_mgr.info[2].dlen, u_mgr.info[2].sop, u_mgr.info[2].eop, u_mgr.q_waddr[2]);
        if (!rst && u_ctrl.st == 4'd1)
            $display("[%0t] CTRL S1 head: sop=%b eop=%b dscp=%0d buf_len=%0d msg_len=%0d ram=%032h",
                $time, u_ctrl.i_ram_rdata[127], u_ctrl.i_ram_rdata[126], u_ctrl.i_ram_rdata[122:117],
                u_ctrl.i_ram_rdata[112:96], u_ctrl.i_ram_rdata[52:32], u_ctrl.i_ram_rdata);
        if (!rst && m_valid)
            $display("[%0t] OUT beat last=%b keep=%04h data=%032h", $time, m_last, m_keep, m_data);
    end

    // output capture
    initial fd = $fopen("out_tail_cover.txt", "w");
    always @(posedge clk) begin
        if (!rst && m_valid) begin
            $fwrite(fd, "%0d %0d %04h %032h\n", frame_cnt, m_last, m_keep, m_data);
            beat_cnt = beat_cnt + 1;
            if (m_last) frame_cnt = frame_cnt + 1;
        end
    end

    initial begin
        #20000000;
        $display("TIMEOUT beats=%0d frames=%0d", beat_cnt, frame_cnt);
        $fclose(fd);
        $finish;
    end
endmodule
