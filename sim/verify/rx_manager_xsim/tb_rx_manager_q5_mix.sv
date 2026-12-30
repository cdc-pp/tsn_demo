`timescale 1ns/1ps
import pci_pkg::*;
// RX manager integration test:
//  Phase A: Q5 >32K message (66000B, 3 buffers, 45 fragments) interleaved with
//           Q6/Q7/Q3/Q0 short frames.
//  Phase B: Q5 <=32K message (20000B, 1 buffer, 14 fragments) interleaved with
//           Q6/Q7/Q3/Q0 short frames.
//  Phase C: Q5 seq_err: active buffer + skipped FragSeq -> seq_err frame is
//           dropped, active buffer descriptor is closed with seq_err flag,
//           then a new SOP message recovers on the same flow key.
//  Phase D: Q5 timeout: open a partial message and wait for timeout manager to
//           close the active buffer and emit a timeout head descriptor, then
//           verify a new Q5 message recovers.
// The test models the FDMA write slave handshake (data beats = ceil(wsize/16))
// and checks every written byte (Q5 data, Q5 head descriptors, other-priority
// data + dma_rx_dsc_head) against expected host memory contents.
module tb_rx_manager_q5_mix;
    localparam integer MAC_UW   = 21;
    localparam integer MEM_SIZE = 393216; // 0x60000

    localparam integer Q5_BASE = 0;        // 8 x 0x8000 = 0x40000
    localparam integer Q3_BASE = 32'h40000;// 8 x 0x1000 = 0x08000
    localparam integer Q6_BASE = 32'h48000;
    localparam integer Q7_BASE = 32'h50000;
    localparam integer Q0_BASE = 32'h58000;

    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;

    // ------------------------------------------------------------------
    // Expected memory map
    // ------------------------------------------------------------------
    reg [7:0] exp_mem  [0:MEM_SIZE-1];
    reg       exp_vld  [0:MEM_SIZE-1];
    reg       exp_seen [0:MEM_SIZE-1];
    integer   exp_total = 0;
    integer   seen_total = 0;
    integer   errors = 0;

    // ------------------------------------------------------------------
    // DUT interfaces
    // ------------------------------------------------------------------
    mac_user_intf #(.DW(DMA_DW), .UW(MAC_UW)) mac_tx_intf();
    count_en_intf cen();
    ext_reg dut_ext;

    reg  [12:0] rbuf0 = 0, rbuf3 = 0, rbuf5 = 0, rbuf6 = 0, rbuf7 = 0;
    reg         rv0 = 0, rv3 = 0, rv5 = 0, rv6 = 0, rv7 = 0;
    reg  [9:0]  timeout_cfg = 10'h3ff;
    ext_reg     tb_ext;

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
        .i_timeout                  (timeout_cfg),
        .count_en                   (cen),
        .o_ext_reg                  (dut_ext),
        .i_ext_reg                  (tb_ext),
        .o_clrw0_ren                (),
        .i_clrw0_addr               (64'd0),
        .i_clrw0_empty              (1'b1),
        .o_buf_full_timeout_dispen  (),
        .i0_rbuf_num                (rbuf0),
        .i0_rbuf_num_valid          (rv0),
        .i3_rbuf_num                (rbuf3),
        .i3_rbuf_num_valid          (rv3),
        .i5_rbuf_num                (rbuf5),
        .i5_rbuf_num_valid          (rv5),
        .i6_rbuf_num                (rbuf6),
        .i6_rbuf_num_valid          (rv6),
        .i7_rbuf_num                (rbuf7),
        .i7_rbuf_num_valid          (rv7),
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
    // Data patterns
    // ------------------------------------------------------------------
    function automatic [7:0] pay_byte(input integer mid, input integer j);
        integer v;
        begin
            v = mid * 29 + j * 7 + (j >> 4) * 11 + 8'h31;
            pay_byte = v[7:0];
        end
    endfunction

    function automatic [7:0] raw_byte(input integer rid, input integer j);
        integer v;
        begin
            v = rid * 43 + j * 13 + (j >> 3) * 5 + 8'h5a;
            raw_byte = v[7:0];
        end
    endfunction

    // ------------------------------------------------------------------
    // Expected-memory helpers
    // ------------------------------------------------------------------
    task automatic set_exp(input integer a, input [7:0] b);
        begin
            if (a < 0 || a >= MEM_SIZE) begin
                $display("FAIL exp addr out of range: %0d", a);
                errors = errors + 1;
            end else if (!exp_vld[a]) begin
                exp_vld[a]  = 1'b1;
                exp_mem[a]  = b;
                exp_seen[a] = 1'b0;
                exp_total   = exp_total + 1;
            end else if (exp_mem[a] !== b) begin
                $display("FAIL exp conflict addr=%0h old=%02x new=%02x",
                         a, exp_mem[a], b);
                errors = errors + 1;
            end
        end
    endtask

    task automatic set_exp_word(input integer base, input [127:0] w);
        integer k;
        begin
            for (k = 0; k < 16; k = k + 1)
                set_exp(base + k, w[127 - 8*k -: 8]);
        end
    endtask

    task automatic check_byte(input integer a, input [7:0] b);
        begin
            if (a < 0 || a >= MEM_SIZE) begin
                if (errors < 20)
                    $display("FAIL unexpected write addr=%0h data=%02x", a, b);
                errors = errors + 1;
            end else if (!exp_vld[a]) begin
                if (errors < 20)
                    $display("FAIL write to un-expected addr=%0h data=%02x", a, b);
                errors = errors + 1;
            end else begin
                if (!exp_seen[a]) begin
                    exp_seen[a] = 1'b1;
                    seen_total  = seen_total + 1;
                end
                if (exp_mem[a] !== b) begin
                    if (errors < 20)
                        $display("FAIL data mismatch addr=%0h got=%02x exp=%02x",
                                 a, b, exp_mem[a]);
                    errors = errors + 1;
                end
            end
        end
    endtask

    // Q5 head descriptor and data expectation for a whole message.
    task automatic prep_q5_msg(input integer mid, input integer total_len,
                               input integer flowid_exp, input integer first_buf_id);
        integer remaining, off_global, buf_id, buf_off, buf_msg_len;
        integer flen, j, base;
        reg     sopb;
        reg [127:0] hw;
        begin
            remaining   = total_len;
            off_global  = 0;
            buf_id      = first_buf_id;
            buf_off     = 0;
            buf_msg_len = 0;
            sopb        = 1'b1;
            while (remaining > 0) begin
                flen = (remaining > 1472) ? 1472 : remaining;
                if (buf_off + flen > 32752) begin
                    base = Q5_BASE + buf_id * 32768;
                    hw = {sopb, 1'b0, 3'd0, 6'd5, 4'd0,
                          buf_msg_len[16:0], 16'h1111, 16'h2222,
                          19'd0, flowid_exp[12:0], 32'd0};
                    set_exp_word(base, hw);
                    buf_id      = buf_id + 1;
                    buf_off     = 0;
                    buf_msg_len = 0;
                    sopb        = 1'b0;
                end
                base = Q5_BASE + buf_id * 32768;
                for (j = 0; j < flen; j = j + 1)
                    set_exp(base + 16 + buf_off + j, pay_byte(mid, off_global + j));
                buf_off     = buf_off + flen;
                buf_msg_len = buf_msg_len + flen;
                off_global  = off_global + flen;
                remaining   = remaining - flen;
            end
            base = Q5_BASE + buf_id * 32768;
            hw = {sopb, 1'b1, 3'd0, 6'd5, 4'd0,
                  buf_msg_len[16:0], 16'h1111, 16'h2222,
                  19'd0, flowid_exp[12:0], 32'd0};
            set_exp_word(base, hw);
        end
    endtask

    task automatic prep_other_udp(input [5:0] dscp, input integer region_base,
                                  input integer buf_id, input integer plen,
                                  input integer mid, input [12:0] flowkey);
        integer base, j;
        reg [127:0] hw;
        begin
            base = region_base + buf_id * 4096;
            for (j = 0; j < plen; j = j + 1)
                set_exp(base + 16 + j, pay_byte(mid, j));
            hw = {1'b1, 1'b1, 3'b000, dscp, 4'd0, plen[16:0],
                  16'h2222, 16'h1111, 19'd0, flowkey, 32'd0};
            set_exp_word(base, hw);
        end
    endtask

    task automatic prep_other_raw(input integer region_base, input integer buf_id,
                                  input integer rawlen, input integer rid,
                                  input [12:0] flowkey);
        integer base, j;
        reg [127:0] hw;
        reg [15:0]  sipv, dipv;
        begin
            base = region_base + buf_id * 4096;
            for (j = 0; j < rawlen; j = j + 1)
                set_exp(base + 16 + j, raw_byte(rid, j));
            sipv = {raw_byte(rid, 28), raw_byte(rid, 29)};
            dipv = {raw_byte(rid, 32), raw_byte(rid, 33)};
            hw = {1'b1, 1'b1, 3'b100, 6'd0, 4'd0, rawlen[16:0],
                  dipv, sipv, 19'd0, flowkey, 32'd0};
            set_exp_word(base, hw);
        end
    endtask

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
            // SIP low16 bytes 28/29 = 0x1111, DIP low16 bytes 32/33 = 0x2222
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

    task automatic build_raw_frame(input integer rawlen, input integer rid);
        integer i;
        begin
            fb.delete();
            for (i = 0; i < rawlen; i = i + 1)
                fb.push_back(raw_byte(rid, i));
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

    task automatic send_udp(input integer plen, input [15:0] sp,
                            input [5:0] dscp, input [12:0] fkey,
                            input integer mid, input integer ptn_off);
        begin
            build_udp_frame(plen, sp, mid, ptn_off);
            send_fb({1'b0, fkey, dscp, 1'b0});
        end
    endtask

    task automatic send_raw(input integer rawlen, input integer rid,
                            input [12:0] fkey);
        begin
            build_raw_frame(rawlen, rid);
            send_fb({1'b1, fkey, 6'd0, 1'b0});
        end
    endtask

    // Q5 big message: 66000B = 44*1472 + 1232, 45 fragments
    task automatic send_q5_big_frame(input integer idx);
        integer flen, off;
        reg [15:0] sp;
        begin
            if (idx < 44) begin
                flen = 1472;
                off  = idx * 1472;
            end else begin
                flen = 1232;
                off  = 44 * 1472;
            end
            sp = {(idx == 0), (idx == 44), 4'd0, idx[9:0]};
            send_udp(flen, sp, 6'd5, 13'h0123, 1, off);
        end
    endtask

    // Q5 small message: 20000B = 13*1472 + 864, 14 fragments
    task automatic send_q5_small_frame(input integer idx);
        integer flen, off;
        reg [15:0] sp;
        begin
            if (idx < 13) begin
                flen = 1472;
                off  = idx * 1472;
            end else begin
                flen = 864;
                off  = 13 * 1472;
            end
            sp = {(idx == 0), (idx == 13), 4'd0, idx[9:0]};
            send_udp(flen, sp, 6'd5, 13'h0456, 2, off);
        end
    endtask

    task automatic prep_phaseA;
        begin
            prep_q5_msg(1, 66000, 0, 0); // Q5 buffer ids 0,1,2
            prep_other_udp(6'd6, Q6_BASE, 0, 320, 11, 13'h0606);
            prep_other_udp(6'd6, Q6_BASE, 1, 512, 12, 13'h0606);
            prep_other_udp(6'd6, Q6_BASE, 2, 160, 13, 13'h0606);
            prep_other_udp(6'd7, Q7_BASE, 0, 448, 21, 13'h0707);
            prep_other_udp(6'd7, Q7_BASE, 1, 192, 22, 13'h0707);
            prep_other_udp(6'd3, Q3_BASE, 0, 256, 31, 13'h0303);
            prep_other_udp(6'd3, Q3_BASE, 1, 384, 32, 13'h0303);
            prep_other_udp(6'd3, Q3_BASE, 2, 128, 33, 13'h0303);
            prep_other_raw(Q0_BASE, 0, 160, 41, 13'h0505);
            prep_other_raw(Q0_BASE, 1, 224, 42, 13'h0505);
        end
    endtask

    task automatic send_other_A(input integer oi);
        begin
            case (oi)
                0: send_udp(320, 16'hC000, 6'd6, 13'h0606, 11, 0);
                1: send_udp(512, 16'hC000, 6'd6, 13'h0606, 12, 0);
                2: send_udp(160, 16'hC000, 6'd6, 13'h0606, 13, 0);
                3: send_udp(448, 16'hC000, 6'd7, 13'h0707, 21, 0);
                4: send_udp(192, 16'hC000, 6'd7, 13'h0707, 22, 0);
                5: send_udp(256, 16'hC000, 6'd3, 13'h0303, 31, 0);
                6: send_udp(384, 16'hC000, 6'd3, 13'h0303, 32, 0);
                7: send_udp(128, 16'hC000, 6'd3, 13'h0303, 33, 0);
                8: send_raw(160, 41, 13'h0505);
                default: send_raw(224, 42, 13'h0505);
            endcase
        end
    endtask

    task automatic prep_phaseB;
        begin
            prep_q5_msg(2, 20000, 1, 3); // Q5 buffer id 3
            prep_other_udp(6'd6, Q6_BASE, 3, 384, 14, 13'h0606);
            prep_other_udp(6'd6, Q6_BASE, 4, 256, 15, 13'h0606);
            prep_other_udp(6'd7, Q7_BASE, 2, 320, 23, 13'h0707);
            prep_other_udp(6'd7, Q7_BASE, 3, 512, 24, 13'h0707);
            prep_other_udp(6'd7, Q7_BASE, 4, 96,  25, 13'h0707);
            prep_other_udp(6'd3, Q3_BASE, 3, 480, 34, 13'h0303);
            prep_other_udp(6'd3, Q3_BASE, 4, 160, 35, 13'h0303);
            prep_other_raw(Q0_BASE, 2, 288, 43, 13'h0505);
            prep_other_raw(Q0_BASE, 3, 192, 44, 13'h0505);
        end
    endtask

    task automatic send_other_B(input integer oi);
        begin
            case (oi)
                0: send_udp(384, 16'hC000, 6'd6, 13'h0606, 14, 0);
                1: send_udp(256, 16'hC000, 6'd6, 13'h0606, 15, 0);
                2: send_udp(320, 16'hC000, 6'd7, 13'h0707, 23, 0);
                3: send_udp(512, 16'hC000, 6'd7, 13'h0707, 24, 0);
                4: send_udp(96,  16'hC000, 6'd7, 13'h0707, 25, 0);
                5: send_udp(480, 16'hC000, 6'd3, 13'h0303, 34, 0);
                6: send_udp(160, 16'hC000, 6'd3, 13'h0303, 35, 0);
                7: send_raw(288, 43, 13'h0505);
                default: send_raw(192, 44, 13'h0505);
            endcase
        end
    endtask

    // ------------------------------------------------------------------
    // Phase C: Q5 seq_err abnormal drop
    // ------------------------------------------------------------------
    task automatic prep_phaseC;
        integer base, j;
        reg [127:0] hw;
        begin
            // Q5 buffer id4: good first fragment (1024B), then closed by seq_err
            base = Q5_BASE + 4 * 32768;
            for (j = 0; j < 1024; j = j + 1)
                set_exp(base + 16 + j, pay_byte(3, j));
            hw = {1'b1, 1'b0, 3'b001, 6'd5, 4'd0, 17'd1024,
                  16'h1111, 16'h2222, 19'd0, 13'd2, 32'd0};
            set_exp_word(base, hw);

            // Q5 buffer id5: recovery message on same flow id2 (256B, single frame)
            base = Q5_BASE + 5 * 32768;
            for (j = 0; j < 256; j = j + 1)
                set_exp(base + 16 + j, pay_byte(4, j));
            hw = {1'b1, 1'b1, 3'b000, 6'd5, 4'd0, 17'd256,
                  16'h1111, 16'h2222, 19'd0, 13'd2, 32'd0};
            set_exp_word(base, hw);
        end
    endtask

    task automatic send_phaseC;
        begin
            // good SOP fragment frag0 (flow key 0x0AAA -> flow_id 2)
            send_udp(1024, 16'h8000, 6'd5, 13'h0AAA, 3, 0);
            // invalid continuation: expects frag1, receive frag2 -> seq_err
            send_udp(256, 16'h0002, 6'd5, 13'h0AAA, 99, 0);
            // valid SOP single-frame message on the same flow key recovers
            send_udp(256, 16'hC000, 6'd5, 13'h0AAA, 4, 0);
        end
    endtask

    // ------------------------------------------------------------------
    // Phase D: Q5 timeout close + recovery
    // ------------------------------------------------------------------
    task automatic prep_phaseD;
        integer base, j;
        reg [127:0] hw;
        begin
            // Q5 buffer id6: partial message, closed by timeout manager
            base = Q5_BASE + 6 * 32768;
            for (j = 0; j < 1024; j = j + 1)
                set_exp(base + 16 + j, pay_byte(5, j));
            for (j = 0; j < 512; j = j + 1)
                set_exp(base + 16 + 1024 + j, pay_byte(5, 1024 + j));
            hw = {1'b1, 1'b0, 3'b100, 6'd5, 4'd0, 17'd1536,
                  16'h1111, 16'h2222, 19'd0, 13'd3, 32'd0};
            set_exp_word(base, hw);

            // Q5 buffer id7: recovery message on a new flow key
            base = Q5_BASE + 7 * 32768;
            for (j = 0; j < 256; j = j + 1)
                set_exp(base + 16 + j, pay_byte(6, j));
            hw = {1'b1, 1'b1, 3'b000, 6'd5, 4'd0, 17'd256,
                  16'h1111, 16'h2222, 19'd0, 13'd4, 32'd0};
            set_exp_word(base, hw);
        end
    endtask

    task automatic send_phaseD_partial;
        begin
            // flow key 0x0BBB -> flow_id 3; no EOP, keep buffer active
            send_udp(1024, 16'h8000, 6'd5, 13'h0BBB, 5, 0);
            send_udp(512,  16'h0001, 6'd5, 13'h0BBB, 5, 1024);
        end
    endtask

    task automatic send_phaseD_recovery;
        begin
            // new key 0x0CCC -> flow_id 4, single-frame complete message
            send_udp(256, 16'hC000, 6'd5, 13'h0CCC, 6, 0);
        end
    endtask

    // ------------------------------------------------------------------
    // Indirect register configuration (buffer DMA addresses)
    // ------------------------------------------------------------------
    task automatic ext_write(input [16:0] a, input [31:0] d);
        begin
            @(negedge clk);
            tb_ext = '0;
            tb_ext.exte_reg_wr    = 1'b1;
            tb_ext.exte_reg_send  = 1'b1;
            tb_ext.exte_reg_addr  = a;
            tb_ext.exte_reg_data  = d;
            tb_ext.exte_addr_valid= 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk);
            tb_ext = '0;
            @(posedge clk);
        end
    endtask

    task automatic cfg_buf(input [16:0] base_l, input [16:0] base_h,
                           input integer id, input [63:0] addr);
        begin
            ext_write(base_l + id, addr[31:0]);
            ext_write(base_h + id, addr[63:32]);
        end
    endtask

    task automatic cfg_all_bufs;
        integer id;
        begin
            for (id = 0; id < 8; id = id + 1)
                cfg_buf(RXBUF_BASE_L5, RXBUF_BASE_H5, id,
                        64'h00000000_00000000 + Q5_BASE + id * 32768);
            for (id = 0; id < 6; id = id + 1) begin
                cfg_buf(RXBUF_BASE_L3, RXBUF_BASE_H3, id,
                        64'h0 + Q3_BASE + id * 4096);
                cfg_buf(RXBUF_BASE_L6, RXBUF_BASE_H6, id,
                        64'h0 + Q6_BASE + id * 4096);
                cfg_buf(RXBUF_BASE_L7, RXBUF_BASE_H7, id,
                        64'h0 + Q7_BASE + id * 4096);
                cfg_buf(RXBUF_BASE_L0, RXBUF_BASE_H0, id,
                        64'h0 + Q0_BASE + id * 4096);
            end
        end
    endtask

    task automatic push_id(input integer pri, input integer id);
        begin
            @(negedge clk);
            case (pri)
                0: begin rbuf0 = id[12:0]; rv0 = 1'b1; end
                1: begin rbuf3 = id[12:0]; rv3 = 1'b1; end
                2: begin rbuf5 = id[12:0]; rv5 = 1'b1; end
                3: begin rbuf6 = id[12:0]; rv6 = 1'b1; end
                default: begin rbuf7 = id[12:0]; rv7 = 1'b1; end
            endcase
            @(posedge clk);
            @(negedge clk);
            rv0 = 1'b0; rv3 = 1'b0; rv5 = 1'b0; rv6 = 1'b0; rv7 = 1'b0;
            @(posedge clk);
        end
    endtask

    task automatic prefill_all_ids;
        integer id;
        begin
            for (id = 0; id < 8; id = id + 1)
                push_id(2, id); // Q5
            for (id = 0; id < 6; id = id + 1) begin
                push_id(0, id); // Q0
                push_id(1, id); // Q3
                push_id(3, id); // Q6
                push_id(4, id); // Q7
            end
        end
    endtask

    // ------------------------------------------------------------------
    // FDMA write slave model + byte checker
    // ------------------------------------------------------------------
    integer dk, da;
    reg [7:0] db;
    always @(posedge clk) begin
        if (rst) begin
            dm_state     <= 0;
            dm_beat      <= 0;
            dm_beats     <= 0;
            fdma_wbusy   <= 1'b0;
            fdma_wvalid  <= 1'b0;
        end else begin
            case (dm_state)
                0: begin // IDLE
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
                1: begin // WAIT: busy high for one cycle before first data beat
                    fdma_wvalid <= 1'b1;
                    dm_state    <= 2;
                end
                default: begin // SEND beats
                    for (dk = 0; dk < 16; dk = dk + 1) begin
                        da = dm_addr + dm_beat * 16 + dk;
                        db = fdma_wdata[127 - 8*dk -: 8];
                        check_byte(da, db);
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

    // optional backpressure monitor (fifo_pfull is prog_full, not overflow)
    integer pfull_cycles = 0;
    always @(posedge clk) begin
        if (!rst) begin
            if (dut.Q5_wrapper_inst.Q5_rxdata_cache_inst.fifo_pfull ||
                dut.Q6_rxdma.rx_data_cache_inst.fifo_pfull ||
                dut.Q7_rxdma.rx_data_cache_inst.fifo_pfull ||
                dut.Q3_rxdma.rx_data_cache_inst.fifo_pfull ||
                dut.Q0_rxdma.rx_data_cache_inst.fifo_pfull)
                pfull_cycles <= pfull_cycles + 1;
        end
    end

    // ------------------------------------------------------------------
    // Main
    // ------------------------------------------------------------------
    integer i, oi, phaseA_target, phaseC_target, base_tmo;
    initial begin
        for (i = 0; i < MEM_SIZE; i = i + 1) begin
            exp_vld[i]  = 1'b0;
            exp_seen[i] = 1'b0;
            exp_mem[i]  = 8'h00;
        end
        tb_ext = '0;
        mac_tx_intf.tdata  = 128'd0;
        mac_tx_intf.tkeep  = 16'd0;
        mac_tx_intf.tvalid = 1'b0;
        mac_tx_intf.tlast  = 1'b0;
        mac_tx_intf.tuser  = 21'd0;

        repeat (5) @(posedge clk);
        rst <= 1'b0;
        repeat (20) @(posedge clk);

        cfg_all_bufs();
        prefill_all_ids();

        // wait rx_lkup_id RAM init (8192 cycles) and Q5_packet RAM init (1024)
        repeat (8500) @(posedge clk);

        // ================= Phase A: Q5 >32K + others =================
        prep_phaseA();
        phaseA_target = exp_total;
        $display("[%0t] PHASE A start: exp_bytes=%0d", $time, phaseA_target);

        oi = 0;
        for (i = 0; i < 45; i = i + 1) begin
            send_q5_big_frame(i);
            if ((i % 4) == 3 && oi < 10) begin
                send_other_A(oi);
                oi = oi + 1;
            end
        end
        while (oi < 10) begin
            send_other_A(oi);
            oi = oi + 1;
        end
        @(negedge clk);
        mac_tx_intf.tvalid = 1'b0;
        mac_tx_intf.tlast  = 1'b0;
        mac_tx_intf.tkeep  = 16'd0;
        mac_tx_intf.tdata  = 128'd0;

        wait (seen_total >= phaseA_target);
        repeat (300) @(posedge clk);
        $display("[%0t] PHASE A done: seen=%0d/%0d dm_req=%0d dm_done=%0d errors=%0d",
                 $time, seen_total, phaseA_target, dm_req_cnt, dm_done_cnt, errors);
        if (errors != 0) begin
            $display("RX_Q5_MIX_FAIL phaseA errors=%0d", errors);
            $finish;
        end

        // ================= Phase B: Q5 <=32K + others =================
        prep_phaseB();
        $display("[%0t] PHASE B start: total_exp_bytes=%0d", $time, exp_total);

        oi = 0;
        for (i = 0; i < 14; i = i + 1) begin
            send_q5_small_frame(i);
            if (oi < 9) begin
                send_other_B(oi);
                oi = oi + 1;
            end
        end
        while (oi < 9) begin
            send_other_B(oi);
            oi = oi + 1;
        end
        @(negedge clk);
        mac_tx_intf.tvalid = 1'b0;
        mac_tx_intf.tlast  = 1'b0;
        mac_tx_intf.tkeep  = 16'd0;
        mac_tx_intf.tdata  = 128'd0;

        wait (seen_total >= exp_total);
        wait (dm_done_cnt >= 101);
        repeat (300) @(posedge clk);
        $display("[%0t] PHASE B done: seen=%0d/%0d dm_req=%0d dm_done=%0d errors=%0d",
                 $time, seen_total, exp_total, dm_req_cnt, dm_done_cnt, errors);
        if (errors != 0) begin
            $display("RX_Q5_MIX_FAIL phaseB errors=%0d", errors);
            $finish;
        end

        // ================= Phase C: Q5 seq_err drop =================
        prep_phaseC();
        phaseC_target = exp_total;
        $display("[%0t] PHASE C start: total_exp_bytes=%0d", $time, phaseC_target);

        send_phaseC();
        @(negedge clk);
        mac_tx_intf.tvalid = 1'b0;
        mac_tx_intf.tlast  = 1'b0;
        mac_tx_intf.tkeep  = 16'd0;
        mac_tx_intf.tdata  = 128'd0;

        wait (seen_total >= phaseC_target);
        wait (dm_done_cnt >= 105);
        repeat (300) @(posedge clk);
        $display("[%0t] PHASE C done: seen=%0d/%0d dm_req=%0d dm_done=%0d errors=%0d",
                 $time, seen_total, phaseC_target, dm_req_cnt, dm_done_cnt, errors);
        if (errors != 0) begin
            $display("RX_Q5_MIX_FAIL phaseC errors=%0d", errors);
            $finish;
        end

        // ================= Phase D: Q5 timeout close =================
        prep_phaseD();
        base_tmo = Q5_BASE + 6 * 32768;
        timeout_cfg = 10'd2;
        $display("[%0t] PHASE D start: total_exp_bytes=%0d timeout_cfg=%0d",
                 $time, exp_total, timeout_cfg);

        send_phaseD_partial();
        @(negedge clk);
        mac_tx_intf.tvalid = 1'b0;
        mac_tx_intf.tlast  = 1'b0;
        mac_tx_intf.tkeep  = 16'd0;
        mac_tx_intf.tdata  = 128'd0;

        // timeout descriptor must not be written immediately after the partial frames
        repeat (300) @(posedge clk);
        if (exp_seen[base_tmo]) begin
            $display("FAIL timeout head written before timeout expired");
            errors = errors + 1;
        end

        wait (exp_seen[base_tmo] == 1'b1);
        repeat (200) @(posedge clk);
        $display("[%0t] PHASE D timeout head written: seen=%0d/%0d dm_req=%0d dm_done=%0d errors=%0d",
                 $time, seen_total, exp_total, dm_req_cnt, dm_done_cnt, errors);
        timeout_cfg = 10'h3ff;

        send_phaseD_recovery();
        @(negedge clk);
        mac_tx_intf.tvalid = 1'b0;
        mac_tx_intf.tlast  = 1'b0;
        mac_tx_intf.tkeep  = 16'd0;
        mac_tx_intf.tdata  = 128'd0;

        wait (seen_total >= exp_total);
        wait (dm_done_cnt >= 110);
        repeat (400) @(posedge clk);

        $display("[%0t] FINAL: seen=%0d/%0d dm_req=%0d dm_done=%0d errors=%0d pfull_cycles=%0d",
                 $time, seen_total, exp_total, dm_req_cnt, dm_done_cnt, errors, pfull_cycles);
        if (errors == 0 && seen_total == exp_total && dm_req_cnt == 110 && dm_done_cnt == 110)
            $display("RX_Q5_MIX_PASS exp_bytes=%0d writes=%0d", exp_total, dm_done_cnt);
        else
            $display("RX_Q5_MIX_FAIL errors=%0d seen=%0d/%0d req=%0d done=%0d",
                     errors, seen_total, exp_total, dm_req_cnt, dm_done_cnt);
        $finish;
    end

    initial begin
        #1000000;
        $display("TIMEOUT seen=%0d/%0d dm_req=%0d dm_done=%0d errors=%0d state=%0d",
                 seen_total, exp_total, dm_req_cnt, dm_done_cnt, errors, dm_state);
        $finish;
    end
endmodule
