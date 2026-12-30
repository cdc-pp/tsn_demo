`timescale 1ns/1ps
// Fast cross-priority TX test:
//   Q5 70000B message (3 x 32K buffers) interleaved with Q7/Q6/Q3 short
//   messages and Q0 passthrough frames.  All DMA chunks are issued back-to-back
//   without waiting for txdone; the arbiter round-robins at buffer/message
//   boundaries while Q5 is streaming continuously.
module tb_tx_cross_prio_fast_bp;
    // Long message split across 3 x 32K buffers; the last buffer is only 5 bytes
    // so the long message also emits short frames: 368B at each 32K boundary and
    // a 5B final frame (hits the <=6B tail-shortcut path).
    localparam integer Q5_LEN   = 65509;
    localparam integer BUFLEN   = 32752;

    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;
    reg m_ready = 1;
    reg i5_ready = 1;
    integer bp_cnt = 0;
    always @(negedge clk) begin
        bp_cnt <= bp_cnt + 1;
        if (rst) begin m_ready <= 1'b0; i5_ready <= 1'b0; end
        else begin
            m_ready <= !((bp_cnt % 17) >= 10);
            i5_ready <= !((bp_cnt % 23) >= 16);
        end
    end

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
        .i5_tready(i5_ready),
        .m_axis_tready(m_ready), .m_axis_tvalid(m_valid), .m_axis_tdata(m_data),
        .m_axis_tkeep(m_keep), .m_axis_tuser(m_user), .m_axis_tlast(m_last)
    );

    // ---------------- payload patterns ----------------
    function automatic [7:0] q5_byte(input integer j);
        integer v;
        begin
            v = j + (j >> 8) * 3 + (j >> 16) * 5 + 8'h21;
            q5_byte = v & 8'hff;
        end
    endfunction

    function automatic [7:0] msg_byte(input integer id, input integer j);
        integer v;
        begin
            v = id * 37 + j * 5 + (j >> 4) * 7 + 8'h11;
            msg_byte = v & 8'hff;
        end
    endfunction

    reg [127:0] host_words [0:2047];
    integer words_dma_b, nchunks_b, word_idx;
    reg [31:0] w0, w1, w2, w3;

    task automatic build_q5_buffer(input integer payload_len, input integer base_off,
                                   input reg sop, input reg eop);
        integer w, j, kk;
        begin
            for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
            // per-buffer SOP/EOP=1 worst-case descriptor; msg_len carries total message length
            w0 = {sop, eop, 3'd0, 6'd5, 4'd0, payload_len[16:0]};
            w1 = {16'h1234, 16'h5678};
            w2 = Q5_LEN[20:0];
            w3 = 32'd0;
            host_words[0] = {w0, w1, w2, w3};
            for (j = 0; j < payload_len; j = j + 1) begin
                w = 1 + (j / 16);
                kk = 15 - (j % 16);
                host_words[w][8*kk +: 8] = q5_byte(base_off + j);
            end
            words_dma_b = ((16 + payload_len + 127) / 128) * 8;
            nchunks_b   = (words_dma_b + 255) / 256;
        end
    endtask

    task automatic build_msg(input integer dscp, input integer payload_len,
                             input integer msg_id, input reg raw_frame);
        integer w, j, kk;
        begin
            for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
            w0 = {1'b1, 1'b1, 3'd0, dscp[5:0], 4'd0, payload_len[16:0]};
            w1 = {16'h1234, 16'h5678};
            w2 = payload_len[20:0];
            w3 = 32'd0;
            host_words[0] = {w0, w1, w2, w3};
            for (j = 0; j < payload_len; j = j + 1) begin
                w = 1 + (j / 16);
                kk = 15 - (j % 16);
                host_words[w][8*kk +: 8] = msg_byte(msg_id, j);
            end
            words_dma_b = ((16 + payload_len + 127) / 128) * 8;
            nchunks_b   = (words_dma_b + 255) / 256;
        end
    endtask

    // Q5 short message (<=1472B): still goes through udp_tx_ctrl long path,
    // single fragment SOP=1/EOP=1/FragSeq=0 on an independent TxKey.
    task automatic build_q5_short(input integer payload_len, input integer msg_id,
                                  input [15:0] sip_v, input [15:0] dip_v);
        integer w, j, kk;
        begin
            for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
            w0 = {1'b1, 1'b1, 3'd0, 6'd5, 4'd0, payload_len[16:0]};
            w1 = {dip_v, sip_v};
            w2 = payload_len[20:0];
            w3 = 32'd0;
            host_words[0] = {w0, w1, w2, w3};
            for (j = 0; j < payload_len; j = j + 1) begin
                w = 1 + (j / 16);
                kk = 15 - (j % 16);
                host_words[w][8*kk +: 8] = msg_byte(msg_id, j);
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

    // ---------------- txdone accounting ----------------
    integer txdone_ch_cnt [0:4];
    integer total_txdone = 0;
    integer after_buf0_other = 0; // count non-Q5 txdone between Q5 buf0 and buf1
    reg     q5_buf0_done = 0;
    reg     q5_buf1_done = 0;
    integer other_between = 0;
    integer other_after_buf1 = 0;
    integer q5_done_total = 0;
    integer other_done_total = 0;
    integer ii;

    always @(posedge clk) begin
        if (!rst && ctrl_txdone) begin
            total_txdone <= total_txdone + 1;
            if (arb_ch < 3'd5) begin
                txdone_ch_cnt[arb_ch] <= txdone_ch_cnt[arb_ch] + 1;
            end
            if (arb_ch == 3'd2) begin
                q5_done_total <= q5_done_total + 1;
                if (q5_done_total == 0) q5_buf0_done <= 1;
                if (q5_done_total == 1) q5_buf1_done <= 1;
            end else begin
                other_done_total <= other_done_total + 1;
                if (q5_buf0_done && !q5_buf1_done) other_between <= other_between + 1;
                if (q5_buf1_done) other_after_buf1 <= other_after_buf1 + 1;
            end
        end
    end

    // ---------------- AXI stability / internal freeze assertions ----------------
    reg        hold_d = 0;
    reg [127:0] hold_data = 0;
    reg [15:0]  hold_keep = 0;
    reg [15:0]  hold_user = 0;
    reg        hold_last = 0;
    integer    hold_err = 0;
    always @(posedge clk) begin
        if (rst) begin
            hold_d <= 0;
        end else begin
            if (hold_d) begin
                if (!m_valid || m_data !== hold_data || m_keep !== hold_keep ||
                    m_user !== hold_user || m_last !== hold_last) begin
                    $display("FAIL AXI stability under backpressure t=%0t", $time);
                    hold_err <= hold_err + 1;
                end
            end
            hold_d <= m_valid && !m_ready;
            if (m_valid && !m_ready) begin
                hold_data <= m_data;
                hold_keep <= m_keep;
                hold_user <= m_user;
                hold_last <= m_last;
                if (u_ctrl.o_ram_raddr !== u_ctrl.last_sampled_addr) begin
                    $display("FAIL RAM addr not held under backpressure t=%0t port=%0d hold=%0d",
                             $time, u_ctrl.o_ram_raddr, u_ctrl.last_sampled_addr);
                    hold_err <= hold_err + 1;
                end
            end
        end
    end

    // ---------------- output capture ----------------
    integer fd;
    integer beat_cnt = 0, frame_cnt = 0;
    initial fd = $fopen("out_cross_prio_fast.txt", "w");
    always @(posedge clk) begin
        if (!rst && m_valid && m_ready) begin
            $fwrite(fd, "%0d %0d %04h %032h\n", frame_cnt, m_last, m_keep, m_data);
            beat_cnt = beat_cnt + 1;
            if (m_last) frame_cnt = frame_cnt + 1;
        end
    end

    // ---------------- driver ----------------
    initial begin
        for (ii = 0; ii < 5; ii = ii + 1) txdone_ch_cnt[ii] = 0;
        word_idx = 0;
        repeat (5) @(posedge clk);
        rst <= 0;
        @(posedge clk);

        // 1) Q5 buffer 0 (32752B) fast load
        $display("[%0t] DMA Q5 buf0", $time);
        build_q5_buffer(32752, 0, 1'b1, 1'b1);
        dma_send_buf(3'd2);

        // 2) batch1 other priorities while Q5 buf0 is transmitting
        $display("[%0t] DMA batch1 others (Q7,Q6,Q3,Q0)", $time);
        build_msg(7, 80, 1, 1'b0);  dma_send_buf(3'd4);
        build_msg(6, 300, 2, 1'b0); dma_send_buf(3'd3);
        build_msg(3, 120, 3, 1'b0); dma_send_buf(3'd1);
        build_msg(0, 60, 4, 1'b1);  dma_send_buf(3'd0);

        // 3) Q5 buffer 1 (32752B) into bank1
        $display("[%0t] DMA Q5 buf1", $time);
        build_q5_buffer(32752, 32752, 1'b1, 1'b1);
        dma_send_buf(3'd2);

        // 4) batch2 other priorities
        $display("[%0t] DMA batch2 others (Q7,Q6,Q3,Q0)", $time);
        build_msg(7, 150, 5, 1'b0); dma_send_buf(3'd4);
        build_msg(6, 460, 6, 1'b0); dma_send_buf(3'd3);
        build_msg(3, 180, 7, 1'b0); dma_send_buf(3'd1);
        build_msg(0, 70, 8, 1'b1);  dma_send_buf(3'd0);

        // 5) Q5 short message S1 (256B, separate TxKey), bank0 after L0 done
        wait (txdone_ch_cnt[2] >= 1);
        @(posedge clk);
        $display("[%0t] DMA Q5 short S1 (256B)", $time);
        build_q5_short(256, 9, 16'h1357, 16'h2468);
        dma_send_buf(3'd2);

        // 6) Q5 long buffer 2 (5B short tail) into bank1 only after buffer1 txdone
        wait (txdone_ch_cnt[2] >= 2);
        @(posedge clk);
        $display("[%0t] DMA Q5 buf2 (5B short tail)", $time);
        build_q5_buffer(5, 65504, 1'b1, 1'b1);
        dma_send_buf(3'd2);

        // 7) Q5 short message S2 (96B, same short-flow TxKey -> MsgSeq=1), bank0 after S1 done
        wait (txdone_ch_cnt[2] >= 3);
        @(posedge clk);
        $display("[%0t] DMA Q5 short S2 (96B)", $time);
        build_q5_short(96, 10, 16'h1357, 16'h2468);
        dma_send_buf(3'd2);

        // total: Q5 3 long buffers + 2 short messages + 8 other messages
        wait (total_txdone >= 13);
        repeat (200) @(posedge clk);
        $display("[%0t] ASSERT hold_err=%0d", $time, hold_err);
        $display("[%0t] DONE frames=%0d beats=%0d total_txdone=%0d q5_done=%0d other_done=%0d ch2=%0d ch3=%0d ch4=%0d ch1=%0d ch0=%0d other_between=%0d other_after_buf1=%0d",
                 $time, frame_cnt, beat_cnt, total_txdone, q5_done_total, other_done_total,
                 txdone_ch_cnt[2], txdone_ch_cnt[3], txdone_ch_cnt[4], txdone_ch_cnt[1], txdone_ch_cnt[0],
                 other_between, other_after_buf1);
        $fclose(fd);
        $finish;
    end

    initial begin
        #20000000;
        $display("TIMEOUT beats=%0d frames=%0d total_txdone=%0d", beat_cnt, frame_cnt, total_txdone);
        $fclose(fd);
        $finish;
    end
endmodule
