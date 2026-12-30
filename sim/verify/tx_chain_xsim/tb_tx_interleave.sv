`timescale 1ns/1ps
// Integration TB for Q5 message spanning multiple 32K buffers:
//   dma_cache_manager -> udp_tx_arbit -> udp_tx_ctrl
// Message of M bytes is split into BUFLEN-sized host buffers; each buffer is
// DMA'd in 4K chunks and stored in the 2048-word RAM (reused per buffer).
module tb_tx_interleave;
    localparam integer M        = 40000;   // total Q5 message payload length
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

    task automatic build_buffer(input integer payload_len, input reg sop, input reg eop, input integer base_off,
                                input [15:0] sip_v, input [15:0] dip_v, input [20:0] msg_total);
        integer w, kk;
        begin
            for (w = 0; w < 2048; w = w + 1) host_words[w] = 128'd0;
            w0 = {sop, eop, 3'd0, 6'd5, 4'd0, payload_len[16:0]};
            w1 = {dip_v, sip_v};
            w2 = msg_total;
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

    // driver: A1 (stream A buffer1) -> B1 (stream B msg) -> A2 (stream A buffer2) -> B2 (stream B next msg)
    task automatic send_buffer(input integer payload_len, input reg sop, input reg eop, input integer base_off,
                               input [15:0] sip_v, input [15:0] dip_v, input [20:0] msg_total);
        integer cc, dl;
        begin
            build_buffer(payload_len, sop, eop, base_off, sip_v, dip_v, msg_total);
            word_idx = 0;
            for (cc = 0; cc < nchunks_b; cc = cc + 1) begin
                dl = ((words_dma_b - cc*256) >= 256) ? 256 : (words_dma_b - cc*256);
                dma_chunk(dl, cc == 0, cc == nchunks_b - 1);
            end
        end
    endtask
    initial begin
        $display("INTERLEAVE TB start");
        word_idx = 0;
        repeat (5) @(posedge clk);
        rst <= 0;
        @(posedge clk);
        // A1: stream A, 32752 bytes, sop=1 eop=0
        $display("DBG: A1");
        send_buffer(32752, 1'b1, 1'b0, 0, 16'h0001, 16'h1234, 21'd40000);
        wait (txdone_seen >= 1); @(posedge clk);
        // B1: stream B, 3000 bytes, complete single-buffer message
        $display("DBG: B1");
        send_buffer(3000, 1'b1, 1'b1, 0, 16'h0002, 16'h2abc, 21'd3000);
        wait (txdone_seen >= 2); @(posedge clk);
        // A2: stream A continuation, 7248 bytes, sop=0 eop=1
        $display("DBG: A2");
        send_buffer(7248, 1'b0, 1'b1, 32752, 16'h0001, 16'h1234, 21'd40000);
        wait (txdone_seen >= 3); @(posedge clk);
        // B2: stream B next message, 1000 bytes, single-buffer
        $display("DBG: B2");
        send_buffer(1000, 1'b1, 1'b1, 0, 16'h0002, 16'h2abc, 21'd1000);
        wait (txdone_seen >= 4);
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
                    $time, u_ctrl.flow_id_valid, u_ctrl.udp_ram_rinfo.msg_seq, u_ctrl.udp_ram_rinfo.frag_seq,
                    u_ctrl.long_ip_head.offset_8byte, u_ctrl.udp_ram_winfo.msg_seq, u_ctrl.udp_ram_winfo.frag_seq,
                    u_ctrl.udp_raddr, u_ctrl.udp_wen);
            if (u_ctrl.udp_wen)
                $display("[%0t] RAMWR addr=%0d fid=%0d off=%0d", $time, u_ctrl.udp_waddr,
                    u_ctrl.udp_ram_winfo.msg_seq, u_ctrl.udp_ram_winfo.frag_seq);
            if (u_ctrl.st == 4'd7)
                $display("[%0t] S7 buf_rem=%0d eop_head=%b long_udp.eop=%b rinfo.off=%0d winfo.off=%0d",
                    $time, u_ctrl.buf_remain, u_ctrl.lock_head.eop, u_ctrl.long_udp_head.eop,
                    u_ctrl.udp_ram_rinfo.frag_seq, u_ctrl.udp_ram_winfo.frag_seq);
        end
    end

    // ---------------- output capture ----------------
    initial fd = $fopen("out_tx_interleave.txt", "w");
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
