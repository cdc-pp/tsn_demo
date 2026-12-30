`timescale 1ns/1ps
import pci_pkg::*;
// RX Q5 edge tests:
//   T1: non-16B aligned fragment lengths (1,5,17,368) in one buffer
//   T2: exact 32752B capacity in one buffer (22*1472 + 368)
//   T3: 32753B split: buffer0=32752B, buffer1=1B
//   T4: 32752B with non-16B tail (last fragment 1B at payload offset32751)
//   T5: 1MiB message = 713 fragments = 33 buffers (32 full + last 12288B)
// Host memory is modeled as a byte array and verified after each test.
module tb_rx_q5_edge;
    localparam integer MAC_UW    = 21;
    localparam integer BUF_NUM   = 40;
    localparam integer BUF_SIZE  = 32768;
    localparam integer MEM_SIZE  = BUF_NUM * BUF_SIZE;

    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;

    reg [7:0] host_mem [0:MEM_SIZE-1];
    reg [BUF_NUM-1:0] allowed_mask = '0;
    integer errors = 0;

    mac_user_intf #(.DW(DMA_DW), .UW(MAC_UW)) mac_tx_intf();
    count_en_intf cen();
    ext_reg dut_ext;
    reg [12:0] rbuf5 = 0;
    reg        rv5 = 0;
    ext_reg    tb_ext;

    wire [DMA_AW-1:0] fdma_waddr;
    wire              fdma_wreq;
    wire [31:0]       fdma_wsize;
    wire [DMA_DW-1:0] fdma_wdata;
    wire              fdma_wready;

    reg               fdma_wbusy = 0;
    reg               fdma_wvalid = 0;
    integer           dm_state = 0;
    integer           dm_beat = 0;
    integer           dm_beats = 0;
    reg  [63:0]       dm_addr = 0;
    reg  [31:0]       dm_size = 0;
    integer           dm_req_cnt = 0;
    integer           dm_done_cnt = 0;

    rx_manager dut (
        .i_sys_clk                  (clk),
        .i_sys_rst                  (rst),
        .i_rxlist_rst               (1'b0),
        .i_timeout                  (10'h3ff),
        .count_en                   (cen),
        .o_ext_reg                  (dut_ext),
        .i_ext_reg                  (tb_ext),
        .o_clrw0_ren                (),
        .i_clrw0_addr               (64'd0),
        .i_clrw0_empty              (1'b1),
        .o_buf_full_timeout_dispen  (),
        .i0_rbuf_num                (13'd0), .i0_rbuf_num_valid(1'b0),
        .i3_rbuf_num                (13'd0), .i3_rbuf_num_valid(1'b0),
        .i5_rbuf_num                (rbuf5), .i5_rbuf_num_valid(rv5),
        .i6_rbuf_num                (13'd0), .i6_rbuf_num_valid(1'b0),
        .i7_rbuf_num                (13'd0), .i7_rbuf_num_valid(1'b0),
        .o_fdma_waddr               (fdma_waddr),
        .o_fdma_wreq                (fdma_wreq),
        .o_fdma_wsize               (fdma_wsize),
        .i_fdma_wbusy               (fdma_wbusy),
        .o_fdma_wdata               (fdma_wdata),
        .i_fdma_wvalid              (fdma_wvalid),
        .o_fdma_wready              (fdma_wready),
        .mac_user_tx_intf           (mac_tx_intf)
    );

    // ------------------------------------------------------------------
    // Patterns
    // ------------------------------------------------------------------
    function automatic [7:0] pay_byte(input integer mid, input integer j);
        integer v;
        begin
            v = mid * 29 + j * 7 + (j >> 4) * 11 + 8'h31;
            pay_byte = v[7:0];
        end
    endfunction

    // ------------------------------------------------------------------
    // Frame builder / sender
    // ------------------------------------------------------------------
    byte unsigned fb[$];

    task automatic build_udp_frame(input integer plen, input [15:0] sp,
                                   input integer mid, input integer ptn_off);
        integer i, total;
        reg [15:0] iplen, ulen;
        begin
            total = 42 + plen;
            fb.delete();
            for (i = 0; i < total; i = i + 1)
                fb.push_back(8'h00);
            fb[0] = 8'h66; fb[1] = 8'h55; fb[2] = 8'h44;
            fb[3] = 8'h33; fb[4] = 8'h12; fb[5] = 8'h34;
            fb[6] = 8'h11; fb[7] = 8'h22; fb[8] = 8'h33;
            fb[9] = 8'h44; fb[10] = 8'h56; fb[11] = 8'h78;
            fb[12] = 8'h08; fb[13] = 8'h00;
            fb[14] = 8'h45; fb[15] = 8'h00;
            iplen = plen + 28;
            ulen  = plen + 8;
            fb[16] = iplen[15:8]; fb[17] = iplen[7:0];
            fb[18] = 8'h00; fb[19] = 8'h01;
            fb[20] = 8'h40; fb[21] = 8'h00;
            fb[22] = 8'hff; fb[23] = 8'h11;
            fb[24] = 8'h12; fb[25] = 8'h34;
            fb[26] = 8'hc0; fb[27] = 8'ha8;
            fb[28] = 8'h11; fb[29] = 8'h11;
            fb[30] = 8'hc0; fb[31] = 8'ha8;
            fb[32] = 8'h22; fb[33] = 8'h22;
            fb[34] = sp[15:8]; fb[35] = sp[7:0];
            fb[36] = 8'h0f; fb[37] = 8'ha0;
            fb[38] = ulen[15:8]; fb[39] = ulen[7:0];
            fb[40] = 8'h00; fb[41] = 8'h00;
            for (i = 0; i < plen; i = i + 1)
                fb[42+i] = pay_byte(mid, ptn_off + i);
        end
    endtask

    task automatic send_fb(input [20:0] tuser_v);
        integer idx, b;
        reg [127:0] d;
        reg [15:0]  k;
        begin
            idx = 0;
            while (idx < fb.size()) begin
                d = 128'd0;
                k = 16'd0;
                for (b = 0; b < 16; b = b + 1) begin
                    if (idx < fb.size()) begin
                        d[8*(15-b) +: 8] = fb[idx];
                        k[15-b] = 1'b1;
                        idx = idx + 1;
                    end
                end
                @(negedge clk);
                mac_tx_intf.tdata  = d;
                mac_tx_intf.tkeep  = k;
                mac_tx_intf.tvalid = 1'b1;
                mac_tx_intf.tlast  = (idx >= fb.size());
                mac_tx_intf.tuser  = tuser_v;
                @(posedge clk);
                while (!mac_tx_intf.tready) @(posedge clk);
            end
        end
    endtask

    task automatic send_q5_frame(input integer plen, input [15:0] sp,
                                 input [12:0] fkey, input integer mid,
                                 input integer ptn_off);
        begin
            build_udp_frame(plen, sp, mid, ptn_off);
            send_fb({1'b0, fkey, 6'd5, 1'b0});
        end
    endtask

    task automatic bus_idle;
        begin
            @(negedge clk);
            mac_tx_intf.tvalid = 1'b0;
            mac_tx_intf.tlast  = 1'b0;
            mac_tx_intf.tkeep  = 16'd0;
            mac_tx_intf.tdata  = 128'd0;
        end
    endtask

    // ------------------------------------------------------------------
    // Indirect addr config + buffer IDs
    // ------------------------------------------------------------------
    task automatic ext_write(input [16:0] a, input [31:0] d);
        begin
            @(negedge clk);
            tb_ext = '0;
            tb_ext.exte_reg_wr     = 1'b1;
            tb_ext.exte_reg_send   = 1'b1;
            tb_ext.exte_reg_addr   = a;
            tb_ext.exte_reg_data   = d;
            tb_ext.exte_addr_valid = 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk);
            tb_ext = '0;
            @(posedge clk);
        end
    endtask

    task automatic cfg_buf(input integer id, input [63:0] addr);
        begin
            ext_write(RXBUF_BASE_L5 + id, addr[31:0]);
            ext_write(RXBUF_BASE_H5 + id, addr[63:32]);
        end
    endtask

    task automatic push_q5_id(input integer id);
        begin
            @(negedge clk);
            rbuf5 = id[12:0];
            rv5   = 1'b1;
            @(posedge clk);
            @(negedge clk);
            rv5   = 1'b0;
            @(posedge clk);
        end
    endtask

    // ------------------------------------------------------------------
    // FDMA write model: store to host_mem, check phase allowed buffer mask
    // ------------------------------------------------------------------
    integer dk, da, bid;
    reg [7:0] db;
    always @(posedge clk) begin
        if (rst) begin
            dm_state    <= 0;
            dm_beat     <= 0;
            dm_beats    <= 0;
            fdma_wbusy  <= 1'b0;
            fdma_wvalid <= 1'b0;
        end else begin
            case (dm_state)
                0: begin
                    fdma_wvalid <= 1'b0;
                    if (fdma_wreq && fdma_wready) begin
                        dm_addr      <= fdma_waddr;
                        dm_size      <= fdma_wsize;
                        dm_beats     <= (fdma_wsize + 15) >> 4;
                        dm_beat      <= 0;
                        fdma_wbusy   <= 1'b1;
                        dm_req_cnt   <= dm_req_cnt + 1;
                        dm_state     <= 1;
                    end
                end
                1: begin
                    fdma_wvalid <= 1'b1;
                    dm_state    <= 2;
                end
                default: begin
                    for (dk = 0; dk < 16; dk = dk + 1) begin
                        da = dm_addr + dm_beat * 16 + dk;
                        db = fdma_wdata[127 - 8*dk -: 8];
                        if (da >= 0 && da < MEM_SIZE) begin
                            host_mem[da] = db;
                            bid = da / BUF_SIZE;
                            if (!allowed_mask[bid]) begin
                                if (errors < 20)
                                    $display("FAIL write outside allowed buffers: addr=%0h buf_id=%0d data=%02x",
                                             da, bid, db);
                                errors = errors + 1;
                            end
                        end else begin
                            $display("FAIL write addr out of memory %0h", da);
                            errors = errors + 1;
                        end
                    end
                    if (dm_beat == dm_beats - 1) begin
                        fdma_wbusy  <= 1'b0;
                        fdma_wvalid <= 1'b0;
                        dm_done_cnt <= dm_done_cnt + 1;
                        dm_state    <= 0;
                    end else begin
                        dm_beat <= dm_beat + 1;
                    end
                end
            endcase
        end
    end

    // ------------------------------------------------------------------
    // Verification helpers
    // ------------------------------------------------------------------
    task automatic chk_byte(input integer a, input [7:0] exp, input [255:0] what);
        begin
            if (host_mem[a] !== exp) begin
                if (errors < 20)
                    $display("FAIL %0s addr=%0h got=%02x exp=%02x",
                             what, a, host_mem[a], exp);
                errors = errors + 1;
            end
        end
    endtask

    task automatic verify_head(input integer id, input reg sop, input reg eop,
                               input [2:0] fstate, input [16:0] mlen,
                               input [12:0] flowid);
        integer base, k;
        reg [127:0] w;
        begin
            base = id * BUF_SIZE;
            w = {sop, eop, fstate, 6'd5, 4'd0, mlen,
                 16'h1111, 16'h2222, 19'd0, flowid, 32'd0};
            for (k = 0; k < 16; k = k + 1)
                chk_byte(base + k, w[127 - 8*k -: 8], "Q5 head");
        end
    endtask

    // check payload segment inside one buffer: buf_off = offset in buffer payload
    task automatic verify_payload(input integer id, input integer buf_off,
                                  input integer mid, input integer global_off,
                                  input integer len);
        integer j, base;
        begin
            base = id * BUF_SIZE + 16 + buf_off;
            for (j = 0; j < len; j = j + 1)
                chk_byte(base + j, pay_byte(mid, global_off + j), "Q5 payload");
        end
    endtask

    // ------------------------------------------------------------------
    // Tests
    // ------------------------------------------------------------------
    integer i, j, off, flen, bidx, buf_off, buf_msg_len, total, remaining;
    integer base;
    integer tgt_done;

    initial begin
        for (i = 0; i < MEM_SIZE; i = i + 1)
            host_mem[i] = 8'h00;
        tb_ext = '0;
        mac_tx_intf.tdata  = 128'd0;
        mac_tx_intf.tkeep  = 16'd0;
        mac_tx_intf.tvalid = 1'b0;
        mac_tx_intf.tlast  = 1'b0;
        mac_tx_intf.tuser  = 21'd0;

        repeat (5) @(posedge clk);
        rst <= 1'b0;
        repeat (20) @(posedge clk);

        for (i = 0; i < BUF_NUM; i = i + 1)
            cfg_buf(i, 64'h0 + i * BUF_SIZE);
        for (i = 0; i < BUF_NUM; i = i + 1)
            push_q5_id(i);

        repeat (8500) @(posedge clk);

        // ================= T1: non-16B lengths in one buffer =================
        // 1 + 5 + 17 + 368 = 391B, buffer id0, flow id0
        $display("[%0t] T1 non-16B lengths start", $time);
        allowed_mask = 40'b1 << 0;
        off = 0;
        send_q5_frame(1,   {1'b1, 1'b0, 4'd0, 10'd0}, 13'h0011, 10, 0);  off = 1;
        send_q5_frame(5,   {1'b0, 1'b0, 4'd0, 10'd1}, 13'h0011, 10, 1);  off = 6;
        send_q5_frame(17,  {1'b0, 1'b0, 4'd0, 10'd2}, 13'h0011, 10, 6);  off = 23;
        send_q5_frame(368, {1'b0, 1'b1, 4'd0, 10'd3}, 13'h0011, 10, 23); off = 391;
        bus_idle();
        wait (dm_done_cnt >= 5);
        repeat (100) @(posedge clk);
        verify_head(0, 1'b1, 1'b1, 3'b000, 17'd391, 13'd0);
        verify_payload(0, 0, 10, 0, 391);
        $display("[%0t] T1 done: done=%0d errors=%0d", $time, dm_done_cnt, errors);

        // ================= T2: exact 32752B single buffer =================
        // 22*1472 + 368 = 32752B, buffer id1, flow id1, pattern mid11
        $display("[%0t] T2 exact 32752B start", $time);
        allowed_mask = 40'b1 << 1;
        for (i = 0; i < 22; i = i + 1) begin
            if (i == 0)
                send_q5_frame(1472, {1'b1, 1'b0, 4'd0, i[9:0]}, 13'h0022, 11, i*1472);
            else
                send_q5_frame(1472, {1'b0, 1'b0, 4'd0, i[9:0]}, 13'h0022, 11, i*1472);
        end
        send_q5_frame(368, {1'b0, 1'b1, 4'd0, 10'd22}, 13'h0022, 11, 22*1472);
        bus_idle();
        wait (dm_done_cnt >= 29);
        repeat (100) @(posedge clk);
        verify_head(1, 1'b1, 1'b1, 3'b000, 17'd32752, 13'd1);
        verify_payload(1, 0, 11, 0, 32752);
        $display("[%0t] T2 done: done=%0d errors=%0d", $time, dm_done_cnt, errors);

        // ================= T3: 32753B split into 32752 + 1 =================
        // buffer id2 (32752B, sop=1 eop=0), buffer id3 (1B, sop=0 eop=1)
        $display("[%0t] T3 32753B split start", $time);
        allowed_mask = (40'b1 << 2) | (40'b1 << 3);
        for (i = 0; i < 22; i = i + 1) begin
            if (i == 0)
                send_q5_frame(1472, {1'b1, 1'b0, 4'd0, i[9:0]}, 13'h0033, 12, i*1472);
            else
                send_q5_frame(1472, {1'b0, 1'b0, 4'd0, i[9:0]}, 13'h0033, 12, i*1472);
        end
        send_q5_frame(368, {1'b0, 1'b0, 4'd0, 10'd22}, 13'h0033, 12, 22*1472);
        send_q5_frame(1,   {1'b0, 1'b1, 4'd0, 10'd23}, 13'h0033, 12, 32752);
        bus_idle();
        wait (dm_done_cnt >= 55);
        repeat (100) @(posedge clk);
        verify_head(2, 1'b1, 1'b0, 3'b000, 17'd32752, 13'd2);
        verify_payload(2, 0, 12, 0, 32752);
        verify_head(3, 1'b0, 1'b1, 3'b000, 17'd1, 13'd2);
        verify_payload(3, 0, 12, 32752, 1);
        $display("[%0t] T3 done: done=%0d errors=%0d", $time, dm_done_cnt, errors);

        // ================= T4: non-16B tail near buffer end ============
        // 22*1472 + 367 + 1 = 32752B logically; with 16B-aligned DMA writes
        // 367B frame occupies 368B. buffer0=32751B (sop=1,eop=0),
        // buffer1=1B (sop=0,eop=1), no write may cross 32KB buffer boundary.
        $display("[%0t] T4 non-16B tail at buffer end start", $time);
        allowed_mask = (40'b1 << 4) | (40'b1 << 5);
        for (i = 0; i < 22; i = i + 1) begin
            if (i == 0)
                send_q5_frame(1472, {1'b1, 1'b0, 4'd0, i[9:0]}, 13'h0044, 13, i*1472);
            else
                send_q5_frame(1472, {1'b0, 1'b0, 4'd0, i[9:0]}, 13'h0044, 13, i*1472);
        end
        send_q5_frame(367, {1'b0, 1'b0, 4'd0, 10'd22}, 13'h0044, 13, 22*1472);
        send_q5_frame(1,   {1'b0, 1'b1, 4'd0, 10'd23}, 13'h0044, 13, 32751);
        bus_idle();
        wait (dm_done_cnt >= 81);
        repeat (100) @(posedge clk);
        verify_head(4, 1'b1, 1'b0, 3'b000, 17'd32751, 13'd3);
        verify_payload(4, 0, 13, 0, 32751);
        verify_head(5, 1'b0, 1'b1, 3'b000, 17'd1, 13'd3);
        verify_payload(5, 0, 13, 32751, 1);
        $display("[%0t] T4 done: done=%0d errors=%0d", $time, dm_done_cnt, errors);
        if (errors != 0) begin
            $display("RX_Q5_EDGE_FAIL T1-T4 errors=%0d", errors);
            $finish;
        end

        // ================= T5: 1MiB message =================
        // 712*1472 + 512 = 1048576B, 713 fragments, 33 buffers ids6..38
        // first 32 buffers: 22*1472=32384B each; last: 8*1472+512=12288B
        $display("[%0t] T5 1MiB start", $time);
        allowed_mask = 40'h0; // only ids6..38
        for (i = 6; i <= 38; i = i + 1)
            allowed_mask[i] = 1'b1;
        for (i = 0; i < 712; i = i + 1) begin
            if (i == 0)
                send_q5_frame(1472, {1'b1, 1'b0, 4'd0, i[9:0]}, 13'h0055, 14, i*1472);
            else
                send_q5_frame(1472, {1'b0, 1'b0, 4'd0, i[9:0]}, 13'h0055, 14, i*1472);
        end
        send_q5_frame(512, {1'b0, 1'b1, 4'd0, 10'd712}, 13'h0055, 14, 712*1472);
        bus_idle();
        wait (dm_done_cnt >= 827);
        repeat (200) @(posedge clk);

        // Verify all 33 buffer heads and payload contents
        for (i = 0; i < 32; i = i + 1) begin
            bidx = 6 + i;
            verify_head(bidx, (i == 0), 1'b0, 3'b000, 17'd32384, 13'd4);
            verify_payload(bidx, 0, 14, i * 32384, 32384);
        end
        verify_head(38, 1'b0, 1'b1, 3'b000, 17'd12288, 13'd4);
        verify_payload(38, 0, 14, 32 * 32384, 12288);

        $display("[%0t] FINAL: dm_req=%0d dm_done=%0d errors=%0d",
                 $time, dm_req_cnt, dm_done_cnt, errors);
        if (errors == 0 && dm_req_cnt == 827 && dm_done_cnt == 827)
            $display("RX_Q5_EDGE_PASS bytes=%0d writes=%0d", 1179976, dm_done_cnt);
        else
            $display("RX_Q5_EDGE_FAIL errors=%0d req=%0d done=%0d",
                     errors, dm_req_cnt, dm_done_cnt);
        $finish;
    end

    initial begin
        #5000000;
        $display("TIMEOUT done=%0d req=%0d errors=%0d", dm_done_cnt, dm_req_cnt, errors);
        $finish;
    end
endmodule
