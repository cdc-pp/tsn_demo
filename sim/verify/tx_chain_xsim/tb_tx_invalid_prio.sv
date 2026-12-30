`timescale 1ns/1ps
// TX invalid priority test:
//  1) Q5 32K multi-chunk buffer with dscp=1 -> must be dropped, all chunk
//     descriptors drained, exactly one txdone for the whole buffer, no output.
//  2) single-chunk short message with dscp=1 -> dropped, one txdone, no output.
//  3) valid Q3 short message -> still transmitted correctly afterwards.
//  4) valid Q5 32752B long message -> 23 fragments transmitted, one txdone.
module tb_tx_invalid_prio;
    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;

    // ---------------- DMA manager ----------------
    reg  [2:0]  dma_ch = 3'd2;
    reg         dma_rreq = 0, dma_rbusy = 0;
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
        .i_ch(dma_ch), .i5_last_req(last_req), .i5_first_req(first_req),
        .i_fdma_raddr(dma_raddr), .i_fdma_rreq(dma_rreq), .i_fdma_rsize(dma_rsize),
        .i_fdma_rbusy(dma_rbusy), .i_fdma_rdata(dma_rdata), .i_fdma_rvalid(dma_rvalid),
        .i_fdma_rready(1'b1),
        .i_clrw0_ren(1'b0), .o_clrw0_addr(clrw0_addr), .o_clrw0_empty(clrw0_empty),
        .o_sfifo_empty(mgr_sfifo_empty), .i_sfifo_ren(mgr_sfifo_ren),
        .o_sfifo_rdata(mgr_sfifo_rdata), .o_ram_rdata(mgr_ram_rdata), .i_ram_raddr(mgr_ram_raddr)
    );

    // ---------------- arbiter ----------------
    wire [2:0]   arb_ch;
    wire         arb_sfifo_empty;
    wire         arb_sfifo_ren;
    wire [24:0]  arb_sfifo_rdata;
    wire [127:0] arb_ram_rdata;
    wire [11:0]  arb_ram_raddr;
    wire         ctrl_txdone;
    wire         u_ctrl_sfifo_ren;

    udp_tx_arbit #(.CH_NUM(5), .RAM_DEPTH(4096), .RAM_AW(12)) u_arb (
        .i_sys_clk(clk), .i_sys_rst(rst),
        .i_tready_cb(8'hff), .i_txdone(ctrl_txdone),
        .i_sfifo_empty(mgr_sfifo_empty), .o_sfifo_ren(mgr_sfifo_ren),
        .i_sfifo_rdata(mgr_sfifo_rdata), .i_ram_rdata(mgr_ram_rdata), .o_ram_raddr(mgr_ram_raddr),
        .o_ch(arb_ch), .o_sfifo_empty(arb_sfifo_empty), .i_sfifo_ren(u_ctrl_sfifo_ren),
        .o_sfifo_rdata(arb_sfifo_rdata), .o_ram_rdata(arb_ram_rdata), .i_ram_raddr(arb_ram_raddr)
    );

    // ---------------- udp_tx_ctrl ----------------
    wire         m_valid, m_last;
    wire [127:0] m_data;
    wire [15:0]  m_keep, m_user;
    count_en_intf count_en();

    udp_tx_ctrl #(.RAM_DEPTH(4096), .RAM_AW(12)) u_ctrl (
        .i_sys_clk(clk), .i_sys_rst(rst),
        .i_smac(48'h112233445566), .i_dmac(48'h665544332211),
        .i_h16_ip(16'hc0a8), .i_txlist_rst(1'b0), .i_txport_en(2'b11), .i_udp_dport(16'd4000),
        .count_en(count_en),
        .i_sfifo_empty(arb_sfifo_empty), .o_sfifo_ren(u_ctrl_sfifo_ren),
        .i_sfifo_rdata(arb_sfifo_rdata), .i_ram_rdata(arb_ram_rdata),
        .o_ram_raddr(arb_ram_raddr), .o_txbuf_done(ctrl_txdone),
        .i5_tready(1'b1),
        .m_axis_tready(1'b1), .m_axis_tvalid(m_valid), .m_axis_tdata(m_data),
        .m_axis_tkeep(m_keep), .m_axis_tuser(m_user), .m_axis_tlast(m_last)
    );

    // ---------------- data builders ----------------
    reg [127:0] host_words [0:2047];
    integer words_dma_b, nchunks_b, word_idx;

    function automatic [7:0] pat_byte(input integer j);
        integer v;
        begin
            v = j + (j >> 8) * 3 + (j >> 16) * 5 + 8'h21;
            pat_byte = v & 8'hff;
        end
    endfunction

    task automatic build_buf(input integer dscp, input integer payload_len,
                             input reg sop, input reg eop);
        integer w, j, kk;
        reg [31:0] w0, w1, w2, w3;
        begin
            for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
            w0 = {sop, eop, 3'd0, dscp[5:0], 4'd0, payload_len[16:0]};
            w1 = {16'h1234, 16'h5678};
            w2 = payload_len[20:0];
            w3 = 32'd0;
            host_words[0] = {w0, w1, w2, w3};
            for (j = 0; j < payload_len; j = j + 1) begin
                w = 1 + (j / 16);
                kk = 15 - (j % 16);
                host_words[w][8*kk +: 8] = pat_byte(j);
            end
            words_dma_b = ((16 + payload_len + 127) / 128) * 8;
            nchunks_b   = (words_dma_b + 255) / 256;
        end
    endtask

    task automatic dma_chunk(input [2:0] ch, input integer nwords,
                             input reg is_first, input reg is_last);
        integer i;
        begin
            @(negedge clk);
            dma_ch     = ch;
            first_req  = is_first;
            last_req   = is_last;
            dma_rreq   = 1;
            @(posedge clk);
            dma_rbusy <= 1;
            @(posedge clk);
            dma_rreq  <= 0;
            for (i = 0; i < nwords; i = i + 1) begin
                @(negedge clk);
                dma_rvalid = 1;
                dma_rdata  = host_words[word_idx];
                word_idx   = word_idx + 1;
            end
            @(negedge clk);
            dma_rvalid = 0;
            @(posedge clk);
            dma_rbusy <= 0;
            @(posedge clk);
            @(posedge clk);
            first_req = 0;
            last_req  = 0;
        end
    endtask

    task automatic dma_send_buf(input [2:0] ch);
        integer cc, dl;
        begin
            word_idx = 0;
            for (cc = 0; cc < nchunks_b; cc = cc + 1) begin
                dl = ((words_dma_b - cc * 256) >= 256) ? 256 : (words_dma_b - cc * 256);
                dma_chunk(ch, dl, cc == 0, cc == nchunks_b - 1);
            end
        end
    endtask

    // ---------------- monitors ----------------
    integer txdone_ch_cnt [0:4];
    integer total_txdone = 0;
    always @(posedge clk) begin
        if (!rst && ctrl_txdone) begin
            total_txdone <= total_txdone + 1;
            if (arb_ch < 3'd5)
                txdone_ch_cnt[arb_ch] <= txdone_ch_cnt[arb_ch] + 1;
        end
    end

    integer frame_cnt = 0, beat_cnt = 0;
    integer cur_dscp = 0;
    integer bad_dscp_frames = 0;
    reg in_frame = 0;
    always @(posedge clk) begin
        if (!rst && m_valid) begin
            if (!in_frame) begin
                cur_dscp <= m_data[7:2];
                if (!(m_data[7:2] == 6'd0 || m_data[7:2] == 6'd3 ||
                      m_data[7:2] == 6'd5 || m_data[7:2] == 6'd6 ||
                      m_data[7:2] == 6'd7))
                    bad_dscp_frames <= bad_dscp_frames + 1;
                in_frame <= !m_last;
            end else if (m_last) begin
                in_frame <= 0;
            end
            beat_cnt <= beat_cnt + 1;
            if (m_last)
                frame_cnt <= frame_cnt + 1;
        end
    end

    integer frames_before, i;
    initial begin
        for (i = 0; i < 5; i = i + 1) txdone_ch_cnt[i] = 0;
        word_idx = 0;
        repeat (5) @(posedge clk);
        rst <= 0;
        @(posedge clk);

        // 1) invalid priority=1, Q5 32K buffer (8 DMA chunks -> multi descriptor drop)
        $display("[%0t] TEST1: Q5 32752B dscp=1 invalid -> expect drop + 1 txdone", $time);
        build_buf(1, 32752, 1'b1, 1'b1);
        dma_send_buf(3'd2);
        wait (txdone_ch_cnt[2] >= 1);
        repeat (100) @(posedge clk);
        $display("[%0t] TEST1 result: frames=%0d beats=%0d txdone_ch2=%0d sfifo_empty2=%0d",
                 $time, frame_cnt, beat_cnt, txdone_ch_cnt[2], mgr_sfifo_empty[2]);
        if (frame_cnt != 0 || beat_cnt != 0 || txdone_ch_cnt[2] != 1) begin
            $display("INVALID_PRIO_FAIL test1");
            $finish;
        end

        // 2) invalid priority=1, single-chunk short via Q3 channel
        $display("[%0t] TEST2: 80B dscp=1 invalid -> expect drop + 1 txdone", $time);
        build_buf(1, 80, 1'b1, 1'b1);
        dma_send_buf(3'd1);
        wait (txdone_ch_cnt[1] >= 1);
        repeat (50) @(posedge clk);
        $display("[%0t] TEST2 result: frames=%0d beats=%0d txdone_ch1=%0d",
                 $time, frame_cnt, beat_cnt, txdone_ch_cnt[1]);
        if (frame_cnt != 0 || beat_cnt != 0 || txdone_ch_cnt[1] != 1) begin
            $display("INVALID_PRIO_FAIL test2");
            $finish;
        end

        // 3) valid Q3 short after invalid drops
        $display("[%0t] TEST3: 120B dscp=3 valid -> expect 1 frame", $time);
        frames_before = frame_cnt;
        build_buf(3, 120, 1'b1, 1'b1);
        dma_send_buf(3'd1);
        wait (txdone_ch_cnt[1] >= 2);
        repeat (100) @(posedge clk);
        $display("[%0t] TEST3 result: frames_delta=%0d txdone_ch1=%0d",
                 $time, frame_cnt - frames_before, txdone_ch_cnt[1]);
        if ((frame_cnt - frames_before) != 1 || txdone_ch_cnt[1] != 2) begin
            $display("INVALID_PRIO_FAIL test3");
            $finish;
        end

        // 4) valid Q5 long message after invalid Q5 drop; 32752B -> 23 fragments
        $display("[%0t] TEST4: Q5 32752B dscp=5 valid -> expect 23 frames", $time);
        frames_before = frame_cnt;
        build_buf(5, 32752, 1'b1, 1'b1);
        dma_send_buf(3'd2);
        wait (txdone_ch_cnt[2] >= 2);
        repeat (500) @(posedge clk);
        $display("[%0t] TEST4 result: frames_delta=%0d txdone_ch2=%0d sfifo_empty2=%0d",
                 $time, frame_cnt - frames_before, txdone_ch_cnt[2], mgr_sfifo_empty[2]);
        if ((frame_cnt - frames_before) != 23 || txdone_ch_cnt[2] != 2) begin
            $display("INVALID_PRIO_FAIL test4");
            $finish;
        end

        if (bad_dscp_frames != 0) begin
            $display("INVALID_PRIO_FAIL bad_dscp_frames=%0d", bad_dscp_frames);
            $finish;
        end
        $display("INVALID_PRIO_PASS total_txdone=%0d frames=%0d beats=%0d",
                 total_txdone, frame_cnt, beat_cnt);
        $finish;
    end

    initial begin
        #20000000;
        $display("TIMEOUT frames=%0d beats=%0d total_txdone=%0d txdone_ch1=%0d txdone_ch2=%0d",
                 frame_cnt, beat_cnt, total_txdone, txdone_ch_cnt[1], txdone_ch_cnt[2]);
        $finish;
    end
endmodule
