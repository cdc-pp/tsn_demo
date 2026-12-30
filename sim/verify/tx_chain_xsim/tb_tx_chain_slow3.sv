`timescale 1ns/1ps
// Integration TB for Q5 message spanning multiple 32K buffers:
//   dma_cache_manager -> udp_tx_arbit -> udp_tx_ctrl
// Message of M bytes is split into BUFLEN-sized host buffers; each buffer is
// DMA'd in 4K chunks and stored in the 2048-word RAM (reused per buffer).
module tb_tx_chain_slow3;
    localparam integer M        = 32752;   // total Q5 message payload length
    localparam integer BUFLEN   = 32752;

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

    // ---------------- host memory: one buffer at a time ----------------
    function automatic [7:0] payload_byte(input integer j);
        integer v, k;
        begin
            v = 4 + (j / 4);
            k = j % 4;
            payload_byte = (v >> (24 - 8*k)) & 8'hff;
        end
    endfunction

    reg [127:0] host_words [0:2047];
    integer words_dma_b, nchunks_b, word_idx;
    reg [31:0] w0, w1, w2, w3;

    integer nbuf, buf_size[0:15], b, j, c, dlen_c;
    integer txdone_seen = 0;
    integer fd;
    integer beat_cnt = 0, frame_cnt = 0;

    task automatic build_buffer(input integer payload_len, input reg sop, input reg eop, input integer base_off);
        integer w, kk;
        begin
            for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
            w0 = {sop, eop, 3'd0, 6'd5, 4'd0, payload_len[16:0]};
            w1 = {16'h1234, 16'h5678};
            w2 = M[20:0];              // full message length in every buffer's W2
            w3 = 32'd0;
            host_words[0] = {w0, w1, w2, w3};
            for (j = 0; j < payload_len; j = j + 1) begin
                w = 1 + (j / 16);
                kk = 15 - (j % 16);
                host_words[w][8*kk +: 8] = payload_byte(base_off + j);
            end
            words_dma_b = ((16 + payload_len + 127) / 128) * 8;
            nchunks_b = (words_dma_b + 255) / 256;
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

    // driver: one buffer at a time, wait for its consumption before next
    initial begin
        // compute buffer split
        nbuf = M / BUFLEN + ((M % BUFLEN) ? 1 : 0);
        for (b = 0; b < nbuf; b = b + 1) begin
            buf_size[b] = (b == nbuf - 1) ? (M - b*BUFLEN) : BUFLEN;
        end
        $display("MULTI TB start: M=%0d nbuf=%0d sizes=%0d,%0d,%0d", M, nbuf,
                 buf_size[0], (nbuf>1?buf_size[1]:0), (nbuf>2?buf_size[2]:0));
        word_idx = 0;
        repeat (5) @(posedge clk);
        rst <= 0;
        @(posedge clk);
        for (b = 0; b < nbuf; b = b + 1) begin
            if (b > 0) begin
                wait (txdone_seen >= b);
                @(posedge clk);
            end
            $display("DBG: building buffer %0d", b);
            build_buffer(buf_size[b], (b==0), (b==nbuf-1), b*BUFLEN);
            $display("DBG: built buffer %0d", b);
            $display("[%0t] buffer %0d: payload=%0d words=%0d chunks=%0d", $time, b, buf_size[b], words_dma_b, nchunks_b);
            word_idx = 0;
            for (c = 0; c < nchunks_b; c = c + 1) begin
                dlen_c = ((words_dma_b - c*256) >= 256) ? 256 : (words_dma_b - c*256);
                if (c > 0) repeat (2000) @(posedge clk);   // slow DMA: force wait states
                wait (mgr_tready[2]);
                @(posedge clk);
                dma_chunk(dlen_c, c == 0, c == nchunks_b - 1);
            end
        end
        // wait for the last buffer to be fully consumed
        wait (txdone_seen >= nbuf);
        repeat (200) @(posedge clk);
        $display("[%0t] DONE frames=%0d beats=%0d txdone_seen=%0d", $time, frame_cnt, beat_cnt, txdone_seen);
        $fclose(fd);
        $finish;
    end

    always @(posedge ctrl_txdone) txdone_seen = txdone_seen + 1;


    always @(posedge clk) begin
        if (!rst) begin
            if (u_ctrl.st == 4'd5 && u_ctrl.wait_cnt == 2'd0)
                $display("[%0t] S5w0 fid_valid=%b rinfo(fid=%0d off=%0d) long_ip.off=%0d winfo(fid=%0d off=%0d) udp_raddr=%0d udp_wen=%b",
                    $time, u_ctrl.flow_id_valid, u_ctrl.udp_ram_rinfo.frame_id, u_ctrl.udp_ram_rinfo.offset_8byte,
                    u_ctrl.long_ip_head.offset_8byte, u_ctrl.udp_ram_winfo.frame_id, u_ctrl.udp_ram_winfo.offset_8byte,
                    u_ctrl.udp_raddr, u_ctrl.udp_wen);
            if (u_ctrl.udp_wen)
                $display("[%0t] RAMWR addr=%0d fid=%0d off=%0d", $time, u_ctrl.udp_waddr,
                    u_ctrl.udp_ram_winfo.frame_id, u_ctrl.udp_ram_winfo.offset_8byte);
            if (u_ctrl.st == 4'd7)
                $display("[%0t] S7 buf_rem=%0d eop_head=%b long_udp.eop=%b rinfo.off=%0d winfo.off=%0d",
                    $time, u_ctrl.buf_remain, u_ctrl.lock_head.eop, u_ctrl.long_udp_head.eop,
                    u_ctrl.udp_ram_rinfo.offset_8byte, u_ctrl.udp_ram_winfo.offset_8byte);
        end
    end


    integer dbg_n = 0;
    always @(posedge clk) begin
        if (!rst && u_ctrl.st==4'd6 && dbg_n < 80 && (u_ctrl.wait_cnt != 0 || (u_ctrl.txlen <= 6 && u_ctrl.buf_remain==0))) begin
            $display("[%0t] S6 wc=%0d dly=%0d rcnt=%0d txlen=%0d raddr=%0d mv=%b md=%032h mk=%04h ml=%b empty=%b lock_dlen=%0d",
                $time, u_ctrl.wait_cnt, u_ctrl.dly_cnt, u_ctrl.rcnt, u_ctrl.txlen, u_ctrl.o_ram_raddr,
                u_ctrl.m_axis_tvalid, u_ctrl.m_axis_tdata, u_ctrl.m_axis_tkeep, u_ctrl.m_axis_tlast,
                u_ctrl.i_sfifo_empty, u_ctrl.lock_ram_info.dlen);
            dbg_n = dbg_n + 1;
        end
        if (!rst && dbg_n>0 && dbg_n<80 && !(u_ctrl.st==4'd6 && (u_ctrl.wait_cnt!=0 || (u_ctrl.txlen<=6 && u_ctrl.buf_remain==0)))) begin
            $display("[%0t] OTHER st=%0d wc=%0d dly=%0d rcnt=%0d txlen=%0d raddr=%0d mv=%b empty=%b",
                $time, u_ctrl.st, u_ctrl.wait_cnt, u_ctrl.dly_cnt, u_ctrl.rcnt, u_ctrl.txlen, u_ctrl.o_ram_raddr,
                u_ctrl.m_axis_tvalid, u_ctrl.i_sfifo_empty);
            dbg_n = dbg_n + 1;
        end
    end

    // ---------------- output capture ----------------
    initial fd = $fopen("out_slow_dbg3.txt", "w");
    always @(posedge clk) begin
        if (!rst && m_valid) begin
            $fwrite(fd, "%0d %0d %04h %032h\n", frame_cnt, m_last, m_keep, m_data);
            beat_cnt = beat_cnt + 1;
            if (m_last) frame_cnt = frame_cnt + 1;
        end
    end

    initial begin
        #500000;
        $display("TIMEOUT beats=%0d frames=%0d | ctrl st=%0d wc=%0d dly=%0d rcnt=%0d txlen=%0d raddr=%0d buf_rem=%0d sfifo_empty=%b lock_dlen=%0d lock_saddr=%0d | txdone=%b",
            beat_cnt, frame_cnt, u_ctrl.st, u_ctrl.wait_cnt, u_ctrl.dly_cnt, u_ctrl.rcnt, u_ctrl.txlen,
            u_ctrl.o_ram_raddr, u_ctrl.buf_remain, u_ctrl.i_sfifo_empty, u_ctrl.lock_ram_info.dlen,
            u_ctrl.lock_ram_info.saddr, ctrl_txdone);
        $fclose(fd);
        $finish;
    end
endmodule
