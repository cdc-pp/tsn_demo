`timescale 1ns/1ps
// Standalone testbench for udp_tx_ctrl long-packet (Q5) fragmentation.
// Emulates the dma_cache_manager RAM (1-cycle read latency) + 4K-chunk sfifo (FWFT).
module tb_udp_tx_ctrl;
    localparam integer M = __MSG_LEN__;   // payload length of the Q5 message (single DMA buffer)

    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;

    // ---------------- source RAM model: 128-bit words, 1-cycle read latency ----------------
    logic [127:0] mem [0:2047];
    logic [127:0] ram_rdata = 0;
    wire  [11:0]  ram_raddr;
    always @(posedge clk) ram_rdata <= mem[ram_raddr];

    // ---------------- sfifo model (FWFT) of 4K chunk descriptors ----------------
    localparam integer INFO_W = 25;
    logic [INFO_W-1:0] fifo_mem [0:15];
    integer f_rd = 0;
    integer fcnt = 0;
    wire empty = (fcnt == 0);
    wire [INFO_W-1:0] sfifo_rdata = fifo_mem[f_rd];
    wire sfifo_ren;

    // ---------------- DUT ----------------
    wire        o_txbuf_done;
    wire        m_axis_tvalid, m_axis_tlast;
    wire [127:0] m_axis_tdata;
    wire [15:0]  m_axis_tkeep;
    wire [15:0]  m_axis_tuser;
    reg         m_axis_tready = 1;

    count_en_intf count_en();

    udp_tx_ctrl #(.RAM_DEPTH(4096), .RAM_AW(12)) dut (
        .i_sys_clk      (clk),
        .i_sys_rst      (rst),
        .i_smac         (48'h112233445566),
        .i_dmac         (48'h665544332211),
        .i_h16_ip       (16'hc0a8),
        .i_txlist_rst   (1'b0),
        .i_txport_en    (2'b11),
        .i_udp_dport    (16'd4000),
        .count_en       (count_en),
        .i_sfifo_empty  (empty),
        .o_sfifo_ren    (sfifo_ren),
        .i_sfifo_rdata  (sfifo_rdata),
        .i_ram_rdata    (ram_rdata),
        .o_ram_raddr    (ram_raddr),
        .o_txbuf_done   (o_txbuf_done),
        .i5_tready      (1'b1),
        .m_axis_tready  (m_axis_tready),
        .m_axis_tvalid  (m_axis_tvalid),
        .m_axis_tdata   (m_axis_tdata),
        .m_axis_tkeep   (m_axis_tkeep),
        .m_axis_tuser   (m_axis_tuser),
        .m_axis_tlast   (m_axis_tlast)
    );

    // FIFO pop
    always @(posedge clk) begin
        if (!rst && sfifo_ren && fcnt > 0) begin
            f_rd <= f_rd + 1;
            fcnt <= fcnt - 1;
        end
    end

    // ---------------- build TX buffer contents (same pattern as sim_tb_top dma_tx_buffer::pack_buf) ----------------
    function automatic [7:0] payload_byte(input integer j);
        integer v, k;
        begin
            v = 4 + (j / 4);
            k = j % 4;
            payload_byte = (v >> (24 - 8*k)) & 8'hff;
        end
    endfunction

    integer words_dma, nchunks, w, j, k, c, addr_c, dlen_c;
    reg [31:0] w0, w1, w2, w3;
    initial begin
        $display("TB start: M=%0d", M);
        for (w = 0; w < 2048; w = w + 1) mem[w] = 128'd0;
        w0 = 32'hC0000000 | (32'd5 << 21) | (M & 32'h1ffff);
        w1 = {16'h1234, 16'h5678};
        w2 = M & 32'h1fffff;
        w3 = 32'd0;
        mem[0] = {w0, w1, w2, w3};
        for (j = 0; j < M; j = j + 1) begin
            w = 1 + (j / 16);
            k = 15 - (j % 16);
            mem[w][8*k +: 8] = payload_byte(j);
        end

        words_dma = ((M + 16 + 127) / 128) * 8;
        nchunks = (words_dma + 255) / 256;
        $display("words_dma=%0d nchunks=%0d", words_dma, nchunks);
        for (c = 0; c < nchunks; c = c + 1) begin
            addr_c = (c * 256) % 2048;
            dlen_c = ((words_dma - c*256) >= 256) ? 256 : (words_dma - c*256);
            fifo_mem[c] = { (c==0), (c==nchunks-1), 3'd2, addr_c[10:0], dlen_c[8:0] };
            $display(" entry[%0d]: saddr=%0d dlen=%0d sop=%0d eop=%0d", c, addr_c, dlen_c, c==0, c==nchunks-1);
        end
        fcnt = nchunks;
        repeat (5) @(posedge clk);
        rst <= 0;
    end

    // ---------------- output capture ----------------
    integer fd;
    integer beat_cnt = 0, frame_cnt = 0;
    initial begin
        fd = $fopen("__OUTFILE__", "w");
    end
    always @(posedge clk) begin
        if (!rst) begin
            if (m_axis_tvalid && m_axis_tready) begin
                $fwrite(fd, "%0d %0d %04h %032h\n", frame_cnt, m_axis_tlast, m_axis_tkeep, m_axis_tdata);
                beat_cnt = beat_cnt + 1;
                if (m_axis_tlast) frame_cnt = frame_cnt + 1;
            end
        end
    end

    // timeout
    initial begin
        #20000000;
        $display("TIMEOUT: beats=%0d frames=%0d", beat_cnt, frame_cnt);
        $fclose(fd);
        $finish;
    end
    always @(posedge o_txbuf_done) begin
        $display("o_txbuf_done pulse at %0t, frames=%0d beats=%0d", $time, frame_cnt, beat_cnt);
        repeat (50) @(posedge clk);
        $fclose(fd);
        $finish;
    end
endmodule
