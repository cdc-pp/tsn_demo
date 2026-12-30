`timescale 1ns/1ps
// Fast cross-priority stress test, total output frames = 500:
//   Q5 long message (20 buffers: 19x32752 + 30917 = 653205B -> 459 fragments)
//   21 x Q5 short messages (1..1472B, dynamic MsgSeq wrap mod 16, same short TxKey)
//   5 x Q7 + 5 x Q6 + 5 x Q3 short messages + 5 x Q0 passthrough frames
//   459 + 21 + 20 = 500 frames
// Q5 long buffers, Q5 short frames and other priorities are interleaved at
// 32K-cache / buffer boundaries using fast back-to-back DMA with 2-buffer credit.
module tb_tx_cross_prio_500;
    localparam integer Q5_LONG_LEN = 653205; // 19*32752 + (21*1472+5)
    localparam integer BUFLEN      = 32752;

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

    function automatic integer q5s_len(input integer i);
        begin
            case (i)
                0: q5s_len = 1;
                1: q5s_len = 2;
                2: q5s_len = 3;
                3: q5s_len = 4;
                4: q5s_len = 5;
                5: q5s_len = 6;
                6: q5s_len = 7;
                7: q5s_len = 10;
                8: q5s_len = 33;
                9: q5s_len = 64;
                10: q5s_len = 96;
                11: q5s_len = 128;
                12: q5s_len = 200;
                13: q5s_len = 256;
                14: q5s_len = 368;
                15: q5s_len = 512;
                16: q5s_len = 700;
                17: q5s_len = 1000;
                18: q5s_len = 1200;
                19: q5s_len = 1471;
                default: q5s_len = 1472;
            endcase
        end
    endfunction

    reg [127:0] host_words [0:2047];
    integer words_dma_b, nchunks_b, word_idx;
    reg [31:0] w0, w1, w2, w3;

    task automatic build_q5_long(input integer payload_len, input integer base_off);
        integer w, j, kk;
        begin
            for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
            // per-buffer SOP/EOP=1 worst-case; W2 carries total message length
            w0 = {1'b1, 1'b1, 3'd0, 6'd5, 4'd0, payload_len[16:0]};
            w1 = {16'h1234, 16'h5678};
            w2 = Q5_LONG_LEN[20:0];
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

    task automatic build_q5_short(input integer payload_len, input integer msg_id);
        integer w, j, kk;
        begin
            for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
            w0 = {1'b1, 1'b1, 3'd0, 6'd5, 4'd0, payload_len[16:0]};
            w1 = {16'h2468, 16'h1357}; // separate TxKey from long flow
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

    task automatic build_msg(input integer dscp, input integer payload_len, input integer msg_id);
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

    task automatic dma_chunk(input [2:0] ch, input integer nwords,
                             input reg is_first, input reg is_last);
        integer i;
        begin
            @(negedge clk);
            dma_ch    = ch;
            first_req = is_first;
            last_req  = is_last;
            dma_rreq  = 1;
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

    // ---------------- per-channel credit / txdone accounting ----------------
    integer txdone_ch_cnt [0:4];
    integer ch_written    [0:4];
    integer total_txdone = 0;
    integer ii;

    always @(posedge clk) begin
        if (!rst && ctrl_txdone) begin
            total_txdone <= total_txdone + 1;
            if (arb_ch < 3'd5)
                txdone_ch_cnt[arb_ch] <= txdone_ch_cnt[arb_ch] + 1;
        end
    end

    task automatic send_buf_ch(input [2:0] ch);
        integer j;
        begin
            j = ch_written[ch];
            if (j >= 2) begin
                wait (txdone_ch_cnt[ch] >= j - 1);
                @(posedge clk);
            end
            dma_send_buf(ch);
            ch_written[ch] = ch_written[ch] + 1;
        end
    endtask

    // ---------------- output capture ----------------
    integer fd;
    integer beat_cnt = 0, frame_cnt = 0;
    initial fd = $fopen("out_cross_prio_500.txt", "w");
    always @(posedge clk) begin
        if (!rst && m_valid) begin
            $fwrite(fd, "%0d %0d %04h %032h\n", frame_cnt, m_last, m_keep, m_data);
            beat_cnt = beat_cnt + 1;
            if (m_last) frame_cnt = frame_cnt + 1;
        end
    end

    // ---------------- driver ----------------
    integer k, plen, r, dscp, mlen, mid;
    reg [2:0] och;
    initial begin
        for (ii = 0; ii < 5; ii = ii + 1) begin
            txdone_ch_cnt[ii] = 0;
            ch_written[ii]    = 0;
        end
        word_idx = 0;
        repeat (5) @(posedge clk);
        rst <= 0;
        @(posedge clk);

        for (k = 0; k < 20; k = k + 1) begin
            // 1) Q5 long buffer k
            plen = (k < 19) ? 32752 : 30917;
            build_q5_long(plen, k * 32752);
            send_buf_ch(3'd2);

            // 2) Q5 short message S_k (ids 1..20)
            build_q5_short(q5s_len(k), k + 1);
            send_buf_ch(3'd2);

            // 3) rotate other priorities: Q7,Q6,Q3,Q0
            case (k % 4)
                0: begin dscp = 7; och = 3'd4; r = k / 4; mlen = 40  + 40  * r; mid = 22 + r; end
                1: begin dscp = 6; och = 3'd3; r = k / 4; mlen = 100 + 200 * r; mid = 27 + r; end
                2: begin dscp = 3; och = 3'd1; r = k / 4; mlen = 60  + 60  * r; mid = 32 + r; end
                default: begin dscp = 0; och = 3'd0; r = k / 4; mlen = 50 + 10 * r; mid = 37 + r; end
            endcase
            build_msg(dscp, mlen, mid);
            send_buf_ch(och);

            if ((k % 4) == 0)
                $display("[%0t] round %0d Q5 buf done-loading; total_txdone=%0d", $time, k, total_txdone);
        end

        // extra 21st Q5 short message (id=21, 1472B)
        build_q5_short(q5s_len(20), 21);
        send_buf_ch(3'd2);

        // 20 Q5 long + 21 Q5 short + 20 other = 61 buffers, 500 frames
        wait (total_txdone >= 61);
        repeat (200) @(posedge clk);
        $display("[%0t] DONE frames=%0d beats=%0d total_txdone=%0d ch2=%0d ch3=%0d ch4=%0d ch1=%0d ch0=%0d",
                 $time, frame_cnt, beat_cnt, total_txdone,
                 txdone_ch_cnt[2], txdone_ch_cnt[3], txdone_ch_cnt[4],
                 txdone_ch_cnt[1], txdone_ch_cnt[0]);
        $fclose(fd);
        $finish;
    end

    initial begin
        #50000000;
        $display("TIMEOUT beats=%0d frames=%0d total_txdone=%0d", beat_cnt, frame_cnt, total_txdone);
        $fclose(fd);
        $finish;
    end
endmodule
