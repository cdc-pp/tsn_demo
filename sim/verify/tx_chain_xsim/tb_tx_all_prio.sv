`timescale 1ns/1ps
// TX all-priority arbitrary-length cross test.
// Compile with +define+SLOW_TEST for slow chunk/message gaps.
// Outputs: out_tx_all_fast.txt / out_tx_all_slow.txt and tx_all_manifest.txt
module tb_tx_all_prio;
`ifdef SLOW_TEST
    localparam integer SLOW_MODE = 1;
`else
    localparam integer SLOW_MODE = 0;
`endif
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

    // ---------------- patterns ----------------
    function automatic [7:0] pay_byte(input integer mid, input integer j);
        integer v;
        begin
            v = mid * 29 + j * 7 + (j >> 4) * 11 + 8'h31;
            pay_byte = v[7:0];
        end
    endfunction

    function automatic [7:0] raw_byte(input integer mid, input integer j);
        integer v;
        begin
            v = mid * 43 + j * 13 + (j >> 3) * 5 + 8'h5a;
            raw_byte = v[7:0];
        end
    endfunction

    // ---------------- message tables ----------------
    localparam integer MAX_MSG = 24;
    localparam integer NUM_PRI = 5;
    integer pri_dscp [0:NUM_PRI-1];
    integer pri_cnt  [0:NUM_PRI-1];
    integer pri_len  [0:NUM_PRI-1][0:MAX_MSG-1];
    integer pri_next [0:NUM_PRI-1];
    integer pri_issued [0:NUM_PRI-1];
    integer pri_done [0:NUM_PRI-1];

    task automatic add_len(input integer p, input integer len);
        begin
            pri_len[p][pri_cnt[p]] = len;
            pri_cnt[p] = pri_cnt[p] + 1;
        end
    endtask

    // ---------------- DMA model ----------------
    reg [127:0] host_words [0:2047];
    integer words_dma_b, nchunks_b, word_idx;

    task automatic build_host(input integer dscp, input integer mid,
                              input integer msg_len,
                              input [15:0] sip_low, input [15:0] dip_low);
        integer w, j, kk;
        reg [31:0] w0, w1, w2, w3;
        begin
            for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
            w0 = {1'b1, 1'b1, 3'd0, dscp[5:0], 4'd0, msg_len[16:0]};
            w1 = {dip_low, sip_low};
            w2 = msg_len[20:0];
            w3 = 32'd0;
            host_words[0] = {w0, w1, w2, w3};
            for (j = 0; j < msg_len; j = j + 1) begin
                w = 1 + (j / 16);
                kk = 15 - (j % 16);
                if (dscp == 0)
                    host_words[w][8*kk +: 8] = raw_byte(mid, j);
                else
                    host_words[w][8*kk +: 8] = pay_byte(mid, j);
            end
            words_dma_b = ((16 + msg_len + 127) / 128) * 8;
            nchunks_b   = (words_dma_b + 255) / 256;
        end
    endtask

    task automatic dma_chunk(input [2:0] ch, input integer nwords,
                             input reg is_first, input reg is_last);
        integer i, g;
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
            if (SLOW_MODE) begin
                repeat (250) @(posedge clk);
            end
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
    integer total_done = 0;
    integer total_msgs = 0;
    always @(posedge clk) begin
        if (!rst && ctrl_txdone) begin
            total_done <= total_done + 1;
            if (arb_ch < 3'd5) begin
                pri_done[arb_ch] <= pri_done[arb_ch] + 1;
            end
        end
    end

    // ---------------- output capture ----------------
    integer fd;
    integer beat_cnt = 0, frame_cnt = 0;
    initial begin
        if (SLOW_MODE)
            fd = $fopen("out_tx_all_slow.txt", "w");
        else
            fd = $fopen("out_tx_all_fast.txt", "w");
    end
    always @(posedge clk) begin
        if (!rst && m_valid) begin
            $fwrite(fd, "%0d %0d %04h %032h\n", frame_cnt, m_last, m_keep, m_data);
            beat_cnt = beat_cnt + 1;
            if (m_last) frame_cnt = frame_cnt + 1;
        end
    end

    // ---------------- manifest + driver ----------------
    integer mfd;
    integer p, n, mid, k, picked, rr, total_chunks;
    task automatic issue_message(input integer pidx, input integer nidx);
        integer mid_v, len_v;
        reg [15:0] sip_low, dip_low;
        begin
            mid_v = pidx * 100 + nidx + 1;
            len_v = pri_len[pidx][nidx];
            sip_low = 16'h0100 + (nidx + 1);
            dip_low = 16'h0200 + ((nidx + 1) << 8);
            build_host(pri_dscp[pidx], mid_v, len_v, sip_low, dip_low);
            dma_send_buf(pidx[2:0]);
            if (SLOW_MODE) begin
                repeat (80) @(posedge clk);
            end
        end
    endtask

    initial begin
        pri_dscp[0] = 0; pri_dscp[1] = 3; pri_dscp[2] = 5; pri_dscp[3] = 6; pri_dscp[4] = 7;
        for (p = 0; p < NUM_PRI; p = p + 1) begin
            pri_cnt[p] = 0; pri_next[p] = 0; pri_issued[p] = 0; pri_done[p] = 0;
        end

        // Q0 raw arbitrary lengths
        add_len(0, 1); add_len(0, 5); add_len(0, 15); add_len(0, 16); add_len(0, 17);
        add_len(0, 64); add_len(0, 367); add_len(0, 368); add_len(0, 369); add_len(0, 1514);
        // Q3 arbitrary lengths (short + >1472 long)
        add_len(1, 1); add_len(1, 5); add_len(1, 6); add_len(1, 7); add_len(1, 15);
        add_len(1, 16); add_len(1, 17); add_len(1, 367); add_len(1, 368);
        add_len(1, 1471); add_len(1, 1472); add_len(1, 1473); add_len(1, 2048);
        // Q5 arbitrary lengths (always long path)
        add_len(2, 1); add_len(2, 3); add_len(2, 5); add_len(2, 6); add_len(2, 7);
        add_len(2, 15); add_len(2, 16); add_len(2, 17); add_len(2, 368); add_len(2, 369);
        add_len(2, 1471); add_len(2, 1472); add_len(2, 1473); add_len(2, 4095);
        add_len(2, 4096); add_len(2, 4097); add_len(2, 10451); add_len(2, 32752);
        // Q6 arbitrary lengths
        add_len(3, 1); add_len(3, 5); add_len(3, 6); add_len(3, 7); add_len(3, 15);
        add_len(3, 16); add_len(3, 17); add_len(3, 256); add_len(3, 367);
        add_len(3, 368); add_len(3, 1471); add_len(3, 1472); add_len(3, 1473); add_len(3, 2048);
        // Q7 arbitrary lengths
        add_len(4, 1); add_len(4, 5); add_len(4, 6); add_len(4, 7); add_len(4, 15);
        add_len(4, 16); add_len(4, 17); add_len(4, 256); add_len(4, 367);
        add_len(4, 368); add_len(4, 1471); add_len(4, 1472); add_len(4, 1473); add_len(4, 2048);

        for (p = 0; p < NUM_PRI; p = p + 1)
            total_msgs = total_msgs + pri_cnt[p];

        // write manifest
        mfd = $fopen("tx_all_manifest.txt", "w");
        for (p = 0; p < NUM_PRI; p = p + 1) begin
            for (n = 0; n < pri_cnt[p]; n = n + 1) begin
                mid = p * 100 + n + 1;
                $fwrite(mfd, "%0d %0d %0d %0d %04h %04h\n",
                        p, mid, pri_len[p][n], pri_dscp[p],
                        16'h0100 + (n + 1),
                        16'h0200 + ((n + 1) << 8));
            end
        end
        $fclose(mfd);
        $display("TX_ALL start: slow=%0d total_msgs=%0d", SLOW_MODE, total_msgs);

        repeat (5) @(posedge clk);
        rst <= 0;
        @(posedge clk);

        rr = 0;
        while (1) begin
            picked = 0;
            for (k = 0; k < NUM_PRI; k = k + 1) begin
                p = (rr + k) % NUM_PRI;
                if (!picked && pri_next[p] < pri_cnt[p] &&
                    (pri_issued[p] - pri_done[p] < 2)) begin
                    issue_message(p, pri_next[p]);
                    pri_next[p] = pri_next[p] + 1;
                    pri_issued[p] = pri_issued[p] + 1;
                    rr = (p + 1) % NUM_PRI;
                    picked = 1;
                end
            end
            if (!picked) begin
                if (pri_next[0] >= pri_cnt[0] && pri_next[1] >= pri_cnt[1] &&
                    pri_next[2] >= pri_cnt[2] && pri_next[3] >= pri_cnt[3] &&
                    pri_next[4] >= pri_cnt[4])
                    break;
                @(posedge clk);
            end
        end

        wait (total_done >= total_msgs);
        repeat (500) @(posedge clk);
        $display("[%0t] TX_ALL DONE slow=%0d msgs=%0d frames=%0d beats=%0d",
                 $time, SLOW_MODE, total_done, frame_cnt, beat_cnt);
        $fclose(fd);
        $finish;
    end

    initial begin
        #50000000;
        $display("TIMEOUT slow=%0d done=%0d/%0d frames=%0d",
                 SLOW_MODE, total_done, total_msgs, frame_cnt);
        $fclose(fd);
        $finish;
    end
endmodule
