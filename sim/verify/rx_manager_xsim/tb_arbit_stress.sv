`timescale 1ns/1ps
import pci_pkg::*;
// arbit_dma_wreq stress test:
//  - 5 RX channels continuously requesting (30 transactions each, 1..4 beats)
//  - clrw0 FIFO continuously pending (40 entries)
//  - Q5 head FIFO continuously pending (20 entries)
//  - FDMA slave with pseudo-random wait gaps, valid bubbles and busy tail
// Checks: no loss/dup, all address/size/data match, side alternation (clrw0 vs
// Q5 head) while both pending, fairness / completion of all transactions.
module tb_arbit_stress;
    localparam integer CLRW0_N   = 40;
    localparam integer HEAD_N    = 20;
    localparam integer RX_PER_CH = 30;
    localparam integer NUM       = 5;

    localparam [63:0] CLRW0_BASE = 64'h0000_0001_0000_0000;
    localparam [63:0] HEAD_BASE  = 64'h0000_0002_0000_0000;
    localparam [63:0] RX_BASE    = 64'h0000_0003_0000_0000;

    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;

    count_en_intf cen();

    // side source models
    reg  [5:0]  clr_idx = 0;
    reg  [4:0]  head_idx = 0;
    wire [DMA_AW-1:0] clr_addr = CLRW0_BASE + clr_idx * 16;
    wire              clr_empty = (clr_idx >= CLRW0_N);
    reg  [DMA_AW-1:0] pending_clr_addr = 0;

    function automatic [127:0] head_word(input integer idx);
        reg [127:0] w;
        begin
            w = {1'b1, 1'b0, 3'b000, 6'd5, 4'd0, 17'd16,
                 16'h1111, 16'h2222, 19'd0, 13'd5, idx[31:0]};
            head_word = w;
        end
    endfunction

    wire [127:0] head_data = head_word(head_idx);
    wire [DMA_AW-1:0] head_addr = HEAD_BASE + head_idx * 16;
    wire head_empty = (head_idx >= HEAD_N);
    reg  [DMA_AW-1:0] pending_head_addr = 0;
    reg  [127:0]      pending_head_data = 0;

    // RX channel source models
    reg [31:0] seq [0:NUM-1];
    reg [7:0]  beat_idx [0:NUM-1];
    reg [DMA_AW-1:0] ch_addr [0:NUM-1];
    reg [31:0]       ch_size [0:NUM-1];
    reg [127:0]      ch_data [0:NUM-1];
    reg              ch_req [0:NUM-1];
    reg              prev_obusy [0:NUM-1];
    wire             o_fdma_wbusy [0:NUM-1];
    wire             o_fdma_wvalid [0:NUM-1];
    wire              ch_wready [0:NUM-1];
    genvar gw;
    generate
        for (gw = 0; gw < NUM; gw = gw + 1) begin : g_wready
            assign ch_wready[gw] = 1'b1;
        end
    endgenerate
    wire [DMA_AW-1:0] o_waddr_ch [0:NUM-1];
    wire [31:0]       o_wsize_ch [0:NUM-1];
    wire [DMA_DW-1:0] o_wdata_ch [0:NUM-1];

    function automatic [127:0] rx_word(input integer ch, input integer sq, input integer bt);
        reg [31:0] v;
        begin
            v = {ch[7:0], sq[15:0], bt[7:0]};
            rx_word = {v, v, v, v};
        end
    endfunction

    // FDMA slave signals
    reg ext_busy = 0;
    reg ext_valid = 0;
    wire [DMA_AW-1:0] ext_addr;
    wire ext_req;
    wire [31:0] ext_size;
    wire [DMA_DW-1:0] ext_data;
    wire ext_ready;

    // arbitration ren outputs
    wire o_clrw0_ren;
    wire o5_dma_head_ren;

    arbit_dma_wreq #(.NUM(NUM)) dut (
        .i_sys_clk          (clk),
        .i_sys_rst          (rst),
        .count_en           (cen),
        .o_clrw0_ren        (o_clrw0_ren),
        .i_clrw0_addr       (clr_addr),
        .i_clrw0_empty      (clr_empty),
        .o5_dma_head_ren    (o5_dma_head_ren),
        .i5_dma_head_empty  (head_empty),
        .i5_dma_head_data   (head_data),
        .i5_dma_head_addr   (head_addr),
        .i_last_frame       ({NUM{1'b0}}),
        .i_fdma_waddr       (ch_addr),
        .i_fdma_wreq        (ch_req),
        .i_fdma_wsize       (ch_size),
        .o_fdma_wbusy       (o_fdma_wbusy),
        .i_fdma_wdata       (ch_data),
        .o_fdma_wvalid      (o_fdma_wvalid),
        .i_fdma_wready      (ch_wready),
        .o_fdma_waddr       (ext_addr),
        .o_fdma_wreq        (ext_req),
        .o_fdma_wsize       (ext_size),
        .i_fdma_wbusy       (ext_busy),
        .o_fdma_wdata       (ext_data),
        .i_fdma_wvalid      (ext_valid),
        .o_fdma_wready      (ext_ready)
    );

    integer errors = 0;
    integer txn_done = 0, txn_req = 0;
    integer clr_done = 0, head_done = 0;
    integer rx_done [0:NUM-1];
    integer rx_started [0:NUM-1];
    integer total_rx_done = 0;
    integer last_side_kind = -1;
    integer side_alternations = 0;
    integer side_count = 0;

    // ------------------------------------------------------------------
    // LFSR pseudo-random
    // ------------------------------------------------------------------
    reg [15:0] lfsr = 16'hACE1;
    always @(posedge clk) begin
        if (!rst)
            lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
    end

    // ------------------------------------------------------------------
    // Side FIFO pop capture
    // ------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            clr_idx <= 0;
            head_idx <= 0;
        end else begin
            if (o_clrw0_ren) begin
                pending_clr_addr <= clr_addr;
                clr_idx <= clr_idx + 1;
            end
            if (o5_dma_head_ren) begin
                pending_head_addr <= head_addr;
                pending_head_data <= head_data;
                head_idx <= head_idx + 1;
            end
        end
    end

    // ------------------------------------------------------------------
    // RX source arrays and beat/complete accounting
    // ------------------------------------------------------------------
    integer ch;
    always @(*) begin
        for (ch = 0; ch < NUM; ch = ch + 1) begin
            ch_addr[ch] = RX_BASE + ch * 64'h1000_0000 + seq[ch] * 64'h100;
            ch_size[ch] = 16 * (1 + ((seq[ch] + ch) % 4));
            ch_data[ch] = rx_word(ch, seq[ch], beat_idx[ch]);
            ch_req[ch]  = (seq[ch] < RX_PER_CH);
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            for (ch = 0; ch < NUM; ch = ch + 1) begin
                seq[ch]      <= 0;
                beat_idx[ch] <= 0;
                rx_done[ch]  <= 0;
                rx_started[ch] <= 0;
                prev_obusy[ch] <= 1'b0;
            end
        end else begin
            for (ch = 0; ch < NUM; ch = ch + 1) begin
                prev_obusy[ch] <= o_fdma_wbusy[ch];
                if (o_fdma_wvalid[ch])
                    beat_idx[ch] <= beat_idx[ch] + 1;
                if (prev_obusy[ch] && !o_fdma_wbusy[ch]) begin
                    if (seq[ch] < RX_PER_CH) begin
                        seq[ch]      <= seq[ch] + 1;
                        beat_idx[ch] <= 0;
                        rx_done[ch]  <= rx_done[ch] + 1;
                        total_rx_done <= total_rx_done + 1;
                    end
                end
            end
        end
    end

    // ------------------------------------------------------------------
    // FDMA slave with random backpressure
    // ------------------------------------------------------------------
    localparam DM_IDLE = 0, DM_WAIT = 1, DM_SEND = 2, DM_GAP = 3;
    integer dm_state = DM_IDLE;
    integer pre_delay = 0, gap_cnt = 0;
    integer cur_kind = -1; // 0 clrw0, 1 Q5 head, 2 RX
    integer cur_ch = 0;
    integer cur_seq = 0;
    integer cur_beats = 0;
    integer cur_beat = 0;
    integer cur_size = 0;
    reg [DMA_AW-1:0] cur_addr = 0;
    reg [127:0] cur_head_data = 0;
    reg [DMA_AW-1:0] cur_head_addr = 0;
    integer k;

    task automatic fail(input [255:0] msg);
        begin
            if (errors < 30)
                $display("FAIL %0s t=%0t kind=%0d ch=%0d seq=%0d beat=%0d",
                         msg, $time, cur_kind, cur_ch, cur_seq, cur_beat);
            errors = errors + 1;
        end
    endtask

    always @(posedge clk) begin
        if (rst) begin
            dm_state    <= DM_IDLE;
            ext_busy    <= 1'b0;
            ext_valid   <= 1'b0;
            pre_delay   <= 0;
            gap_cnt     <= 0;
            cur_beat    <= 0;
            cur_beats   <= 0;
            txn_req     <= 0;
            txn_done    <= 0;
            clr_done    <= 0;
            head_done   <= 0;
            last_side_kind <= -1;
            side_count  <= 0;
            side_alternations <= 0;
        end else begin
            case (dm_state)
                DM_IDLE: begin
                    ext_valid <= 1'b0;
                    if (ext_req && ext_ready) begin
                        cur_addr <= ext_addr;
                        cur_size <= ext_size;
                        cur_beats <= (ext_size + 15) >> 4;
                        cur_beat <= 0;
                        pre_delay <= lfsr[2:0];
                        ext_busy <= 1'b1;
                        txn_req <= txn_req + 1;
                        if (dut.st == 3'd2) begin // S2_CLR_W0W1
                            cur_kind <= 0;
                            if (ext_addr !== pending_clr_addr) fail("clrw0 addr mismatch");
                            if (ext_size !== 32'd16) fail("clrw0 size mismatch");
                            // both sides pending while this clrw0 is served?
                            if ((HEAD_N - head_idx) > 0 && last_side_kind == 0)
                                fail("clrw0 did not alternate with Q5 head");
                            if ((HEAD_N - head_idx) > 0 && last_side_kind == 1)
                                side_alternations <= side_alternations + 1;
                            last_side_kind <= 0;
                            side_count <= side_count + 1;
                            cur_head_data <= '0;
                        end else if (dut.st == 3'd6) begin // S6_Q5_HEAD
                            cur_kind <= 1;
                            if (ext_addr !== pending_head_addr) fail("Q5 head addr mismatch");
                            if (ext_size !== 32'd16) fail("Q5 head size mismatch");
                            if ((CLRW0_N - clr_idx) > 0 && last_side_kind == 1)
                                fail("Q5 head did not alternate with clrw0");
                            if ((CLRW0_N - clr_idx) > 0 && last_side_kind == 0)
                                side_alternations <= side_alternations + 1;
                            last_side_kind <= 1;
                            side_count <= side_count + 1;
                            cur_head_data <= pending_head_data;
                        end else begin // S3_WDMA
                            cur_kind <= 2;
                            cur_ch   <= dut.ch;
                            cur_seq  <= seq[dut.ch];
                            if (ext_addr !== ch_addr[dut.ch]) fail("RX addr mismatch");
                            if (ext_size !== ch_size[dut.ch]) fail("RX size mismatch");
                            if (seq[dut.ch] >= RX_PER_CH) fail("extra RX req after target");
                            rx_started[dut.ch] <= rx_started[dut.ch] + 1;
                        end
                        dm_state <= DM_WAIT;
                    end
                end
                DM_WAIT: begin
                    ext_valid <= 1'b0;
                    if (pre_delay != 0)
                        pre_delay <= pre_delay - 1;
                    else begin
                        ext_valid <= 1'b1;
                        dm_state  <= DM_SEND;
                    end
                end
                DM_SEND: begin
                    if (ext_valid) begin
                        // capture and verify current beat
                        if (cur_kind == 0) begin
                            if (ext_data !== 128'd0) fail("clrw0 data mismatch");
                        end else if (cur_kind == 1) begin
                            if (ext_data !== cur_head_data) fail("Q5 head data mismatch");
                        end else begin
                            if (ext_data !== rx_word(cur_ch, cur_seq, cur_beat))
                                fail("RX data mismatch");
                        end
                        if (cur_beat == cur_beats - 1) begin
                            ext_valid <= 1'b0;
                            gap_cnt   <= lfsr[1:0];
                            dm_state  <= DM_GAP;
                            txn_done  <= txn_done + 1;
                            if (cur_kind == 0) clr_done <= clr_done + 1;
                            if (cur_kind == 1) head_done <= head_done + 1;
                        end else begin
                            cur_beat  <= cur_beat + 1;
                            ext_valid <= lfsr[0] | lfsr[1]; // random bubble
                        end
                    end else begin
                        ext_valid <= lfsr[0] | lfsr[1];
                    end
                end
                DM_GAP: begin
                    ext_valid <= 1'b0;
                    if (gap_cnt != 0)
                        gap_cnt <= gap_cnt - 1;
                    else begin
                        ext_busy <= 1'b0;
                        dm_state <= DM_IDLE;
                    end
                end
            endcase
        end
    end

    // drive continuous assign helper arrays into dut: create real arrays?
    // SystemVerilog port connections to unpacked arrays need nets/regs; use direct arrays above.

    // ------------------------------------------------------------------
    // Main
    // ------------------------------------------------------------------
    integer expected_total = CLRW0_N + HEAD_N + NUM * RX_PER_CH;
    integer t;
    initial begin
        for (ch = 0; ch < NUM; ch = ch + 1) begin
            rx_done[ch] = 0;
            rx_started[ch] = 0;
        end
        repeat (5) @(posedge clk);
        rst <= 1'b0;
        repeat (20) @(posedge clk);

        wait (txn_done >= expected_total);
        repeat (300) @(posedge clk);

        $display("[%0t] DONE txn_req=%0d txn_done=%0d clr=%0d head=%0d rx_total=%0d side=%0d alt=%0d errors=%0d",
                 $time, txn_req, txn_done, clr_done, head_done, total_rx_done,
                 side_count, side_alternations, errors);
        for (t = 0; t < NUM; t = t + 1)
            $display("  RX ch%0d started=%0d done=%0d", t, rx_started[t], rx_done[t]);

        if (txn_req != expected_total) begin
            $display("FAIL txn_req=%0d exp=%0d", txn_req, expected_total);
            errors = errors + 1;
        end
        if (txn_done != expected_total) begin
            $display("FAIL txn_done=%0d exp=%0d", txn_done, expected_total);
            errors = errors + 1;
        end
        if (clr_done != CLRW0_N) begin
            $display("FAIL clr_done=%0d exp=%0d", clr_done, CLRW0_N);
            errors = errors + 1;
        end
        if (head_done != HEAD_N) begin
            $display("FAIL head_done=%0d exp=%0d", head_done, HEAD_N);
            errors = errors + 1;
        end
        if (total_rx_done != NUM * RX_PER_CH) begin
            $display("FAIL rx_total=%0d exp=%0d", total_rx_done, NUM * RX_PER_CH);
            errors = errors + 1;
        end
        for (t = 0; t < NUM; t = t + 1) begin
            if (rx_started[t] != RX_PER_CH || rx_done[t] != RX_PER_CH) begin
                $display("FAIL RX ch%0d started=%0d done=%0d exp=%0d",
                         t, rx_started[t], rx_done[t], RX_PER_CH);
                errors = errors + 1;
            end
        end

        if (errors == 0)
            $display("ARBIT_STRESS_PASS txns=%0d clrw0=%0d q5head=%0d rx=%0d side_alt=%0d",
                     txn_done, clr_done, head_done, total_rx_done, side_alternations);
        else
            $display("ARBIT_STRESS_FAIL errors=%0d", errors);
        $finish;
    end

    initial begin
        #5000000;
        $display("TIMEOUT txn_req=%0d txn_done=%0d clr=%0d head=%0d rx=%0d state=%0d",
                 txn_req, txn_done, clr_done, head_done, total_rx_done, dm_state);
        $finish;
    end
endmodule
