`timescale 1ns/1ps
// Integration TB: dma_cache_manager -> udp_tx_arbit -> udp_tx_ctrl
// Emulates Q5 4K-chunk DMA requests with realistic rreq/rbusy/data timing.
module tb_tx_c64mon2;
    integer M = 1475;   // runtime via +M=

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
    function automatic [7:0] payload_byte(input integer j);
        integer v, k;
        begin
            v = 4 + (j / 4);
            k = j % 4;
            payload_byte = (v >> (24 - 8*k)) & 8'hff;
        end
    endfunction

    reg [127:0] host_words [0:2047];
    integer words_dma, nchunks, w, j, c, addr_c, dlen_c, word_idx;
    reg [31:0] w0, w1, w2, w3;

    initial begin
        if (!$value$plusargs("M=%d", M)) M = 1475;
        $display("Chain TB start: M=%0d", M);
        for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
        w0 = 32'hC0000000 | (32'd5 << 21) | (M & 32'h1ffff);
        w1 = {16'h1234, 16'h5678};
        w2 = M & 32'h1fffff;
        w3 = 32'd0;
        host_words[0] = {w0, w1, w2, w3};
        for (j = 0; j < M; j = j + 1) begin
            w = 1 + (j / 16);
            host_words[w][8*(15 - (j % 16)) +: 8] = payload_byte(j);
        end
        words_dma = ((M + 16 + 127) / 128) * 8;
        nchunks = (words_dma + 63) / 64;
        $display("words_dma=%0d nchunks=%0d", words_dma, nchunks);
        repeat (5) @(posedge clk);
        rst <= 0;
    end

    task automatic dma_chunk(input integer nwords, input reg is_first, input reg is_last);
        integer i;
        begin
            // emulate arbiter rreq + axi_read_master rbusy timing
            @(negedge clk);
            first_req = is_first; last_req = is_last;
            dma_rreq = 1;
            @(posedge clk);
            dma_rbusy <= 1;          // axi_read_master raises rbusy at the same edge manager enters S1_WRITE
            @(posedge clk);
            dma_rreq <= 0;           // arbiter sees dma_ack (rising rbusy)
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

    // drive chunks sequentially
    initial begin
        word_idx = 0;
        wait (!rst);
        @(posedge clk);
        for (c = 0; c < nchunks; c = c + 1) begin
            dlen_c = ((words_dma - c*64) >= 64) ? 64 : (words_dma - c*64);
            $display("[%0t] issue chunk %0d: words=%0d", $time, c, dlen_c);
            dma_chunk(dlen_c, c == 0, c == nchunks - 1);
        end
    end


    integer popcnt=0, pushcnt=0;
    reg prev_cp=0;
    always @(posedge clk) begin
        if (!rst) begin
            if (u_mgr.sfifo_wen[2]) pushcnt = pushcnt + 1;
            if (u_ctrl.o_sfifo_ren) $display("[%0t] REN st=%0d wait=%0d txlen=%0d rcnt=%0d dlen=%0d eop=%b cp=%b empty=%b", $time, u_ctrl.st, u_ctrl.wait_cnt, u_ctrl.txlen, u_ctrl.rcnt, u_ctrl.lock_ram_info.dlen, u_ctrl.lock_ram_info.eop, u_ctrl.chunk_popped, u_ctrl.i_sfifo_empty);
            if (u_ctrl.chunk_popped && !prev_cp) $display("[%0t] CP_SET st=%0d wait=%0d txlen=%0d rcnt=%0d dlen=%0d eop=%b empty=%b", $time, u_ctrl.st, u_ctrl.wait_cnt, u_ctrl.txlen, u_ctrl.rcnt, u_ctrl.lock_ram_info.dlen, u_ctrl.lock_ram_info.eop, u_ctrl.i_sfifo_empty);
            if (!u_ctrl.chunk_popped && prev_cp) $display("[%0t] CP_CLR st=%0d wait=%0d txlen=%0d rcnt=%0d dlen=%0d eop=%b empty=%b", $time, u_ctrl.st, u_ctrl.wait_cnt, u_ctrl.txlen, u_ctrl.rcnt, u_ctrl.lock_ram_info.dlen, u_ctrl.lock_ram_info.eop, u_ctrl.i_sfifo_empty);
            prev_cp = u_ctrl.chunk_popped;
        end
    end
    always @(posedge clk) begin
        if (!rst && u_ctrl.st == 5'd5 && u_ctrl.wait_cnt != 0 &&
            (u_ctrl.rcnt >= u_ctrl.lock_ram_info.dlen - 3 || u_ctrl.o_sfifo_ren))
            $display("[%0t] S5W w=%0d rcnt=%0d dlen=%0d eop=%b cp=%b ren=%b empty=%b raddr=%0d txlen=%0d",
                $time, u_ctrl.wait_cnt, u_ctrl.rcnt, u_ctrl.lock_ram_info.dlen, u_ctrl.lock_ram_info.eop,
                u_ctrl.chunk_popped, u_ctrl.o_sfifo_ren, u_ctrl.i_sfifo_empty, u_ctrl.o_ram_raddr, u_ctrl.txlen);
        if (!rst && u_ctrl.st == 4'd6 && u_ctrl.wait_cnt == 0 && u_ctrl.rcnt == u_ctrl.lock_ram_info.dlen - 2)
            $display("[%0t] S6 dlen-2 rcnt=%0d dlen=%0d cp=%b empty=%b txlen=%0d", $time, u_ctrl.rcnt, u_ctrl.lock_ram_info.dlen, u_ctrl.chunk_popped, u_ctrl.i_sfifo_empty, u_ctrl.txlen);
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
    integer fd;
    integer beat_cnt = 0, frame_cnt = 0;
    initial fd = $fopen("out_c64m.txt", "w");
    always @(posedge clk) begin
        if (!rst && m_valid) begin
            $fwrite(fd, "%0d %0d %04h %032h\n", frame_cnt, m_last, m_keep, m_data);
            beat_cnt = beat_cnt + 1;
            if (m_last) frame_cnt = frame_cnt + 1;
        end
    end

    // finish on txdone + settle
    always @(posedge ctrl_txdone) begin
        $display("[%0t] txdone pulse, frames=%0d beats=%0d", $time, frame_cnt, beat_cnt);
        repeat (100) @(posedge clk);
        $fclose(fd);
        $finish;
    end
    initial begin
        #5000000;
        $display("TIMEOUT beats=%0d frames=%0d", beat_cnt, frame_cnt);
        $fclose(fd);
        $finish;
    end
endmodule
