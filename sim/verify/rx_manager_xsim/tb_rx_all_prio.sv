`timescale 1ns/1ps
import pci_pkg::*;
// RX all-priority arbitrary-length cross test, fast and slow modes.
// Runs two phases with reset between them:
//   phase 0: back-to-back frames (max rate)
//   phase 1: 150-cycle gap after every frame (slow)
// Each phase: Q5 >32K (66000B, 45 frags, 3 buffers) + Q5 <=32K (9682B,
// 14 arbitrary non-16B frags, 1 buffer) interleaved with Q6/Q7/Q3/Q0 frames
// of arbitrary lengths. Host memory captured and verified byte-by-byte.
module tb_rx_all_prio;
    localparam integer MAC_UW    = 21;
    localparam integer Q5_BASE   = 0;
    localparam integer Q3_BASE   = 32'h40000;
    localparam integer Q6_BASE   = 32'h48000;
    localparam integer Q7_BASE   = 32'h50000;
    localparam integer Q0_BASE   = 32'h58000;
    localparam integer MEM_SIZE  = 32'h60000;
    localparam integer Q5_BUF_SZ = 32768;
    localparam integer OTH_BUF_SZ= 4096;

    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;

    reg [7:0] host_mem [0:MEM_SIZE-1];
    integer errors = 0;
    integer allowed_q5_bufs = 4;
    integer allowed_oth_bufs = 6;
    integer slow_phase = 0;

    // DUT interfaces
    mac_user_intf #(.DW(DMA_DW), .UW(MAC_UW)) mac_tx_intf();
    count_en_intf cen();
    ext_reg dut_ext;
    ext_reg tb_ext;
    reg [12:0] rbuf0=0, rbuf3=0, rbuf5=0, rbuf6=0, rbuf7=0;
    reg rv0=0, rv3=0, rv5=0, rv6=0, rv7=0;

    wire [DMA_AW-1:0] fdma_waddr;
    wire fdma_wreq;
    wire [31:0] fdma_wsize;
    wire [DMA_DW-1:0] fdma_wdata;
    wire fdma_wready;
    reg fdma_wbusy=0, fdma_wvalid=0;
    integer dm_state=0, dm_beat=0, dm_beats=0;
    reg [63:0] dm_addr=0;
    integer dm_req_cnt=0, dm_done_cnt=0;

    rx_manager dut (
        .i_sys_clk(clk), .i_sys_rst(rst), .i_rxlist_rst(1'b0),
        .i_timeout(10'h3ff), .count_en(cen),
        .o_ext_reg(dut_ext), .i_ext_reg(tb_ext),
        .o_clrw0_ren(), .i_clrw0_addr(64'd0), .i_clrw0_empty(1'b1),
        .o_buf_full_timeout_dispen(),
        .i0_rbuf_num(rbuf0), .i0_rbuf_num_valid(rv0),
        .i3_rbuf_num(rbuf3), .i3_rbuf_num_valid(rv3),
        .i5_rbuf_num(rbuf5), .i5_rbuf_num_valid(rv5),
        .i6_rbuf_num(rbuf6), .i6_rbuf_num_valid(rv6),
        .i7_rbuf_num(rbuf7), .i7_rbuf_num_valid(rv7),
        .o_fdma_waddr(fdma_waddr), .o_fdma_wreq(fdma_wreq),
        .o_fdma_wsize(fdma_wsize), .i_fdma_wbusy(fdma_wbusy),
        .o_fdma_wdata(fdma_wdata), .i_fdma_wvalid(fdma_wvalid),
        .o_fdma_wready(fdma_wready),
        .mac_user_tx_intf(mac_tx_intf)
    );

    // ------------------------------------------------------------------
    // patterns
    // ------------------------------------------------------------------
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

    function automatic addr_allowed(input integer a);
        integer off;
        begin
            addr_allowed = 0;
            if (a >= Q5_BASE && a < Q5_BASE + allowed_q5_bufs * Q5_BUF_SZ)
                addr_allowed = 1;
            if (a >= Q3_BASE && a < Q3_BASE + allowed_oth_bufs * OTH_BUF_SZ)
                addr_allowed = 1;
            if (a >= Q6_BASE && a < Q6_BASE + allowed_oth_bufs * OTH_BUF_SZ)
                addr_allowed = 1;
            if (a >= Q7_BASE && a < Q7_BASE + allowed_oth_bufs * OTH_BUF_SZ)
                addr_allowed = 1;
            if (a >= Q0_BASE && a < Q0_BASE + allowed_oth_bufs * OTH_BUF_SZ)
                addr_allowed = 1;
        end
    endfunction

    // ------------------------------------------------------------------
    // frame builder / sender
    // ------------------------------------------------------------------
    byte unsigned fb[$];

    task automatic build_udp_frame(input integer plen, input [15:0] sp,
                                   input integer mid, input integer ptn_off);
        integer i, total;
        reg [15:0] iplen, ulen;
        begin
            total = 42 + plen;
            fb.delete();
            for (i = 0; i < total; i = i + 1) fb.push_back(8'h00);
            fb[0]=8'h66; fb[1]=8'h55; fb[2]=8'h44; fb[3]=8'h33; fb[4]=8'h12; fb[5]=8'h34;
            fb[6]=8'h11; fb[7]=8'h22; fb[8]=8'h33; fb[9]=8'h44; fb[10]=8'h56; fb[11]=8'h78;
            fb[12]=8'h08; fb[13]=8'h00;
            fb[14]=8'h45; fb[15]=8'h00;
            iplen = plen + 28; ulen = plen + 8;
            fb[16]=iplen[15:8]; fb[17]=iplen[7:0];
            fb[18]=8'h00; fb[19]=8'h01; fb[20]=8'h40; fb[21]=8'h00;
            fb[22]=8'hff; fb[23]=8'h11; fb[24]=8'h12; fb[25]=8'h34;
            fb[26]=8'hc0; fb[27]=8'ha8; fb[28]=8'h11; fb[29]=8'h11;
            fb[30]=8'hc0; fb[31]=8'ha8; fb[32]=8'h22; fb[33]=8'h22;
            fb[34]=sp[15:8]; fb[35]=sp[7:0];
            fb[36]=8'h0f; fb[37]=8'ha0;
            fb[38]=ulen[15:8]; fb[39]=ulen[7:0];
            fb[40]=8'h00; fb[41]=8'h00;
            for (i = 0; i < plen; i = i + 1)
                fb[42+i] = pay_byte(mid, ptn_off + i);
        end
    endtask

    task automatic build_raw_frame(input integer rawlen, input integer mid);
        integer i;
        begin
            fb.delete();
            for (i = 0; i < rawlen; i = i + 1)
                fb.push_back(raw_byte(mid, i));
        end
    endtask

    task automatic send_fb(input [20:0] tuser_v);
        integer idx, b;
        reg [127:0] d;
        reg [15:0] k;
        begin
            idx = 0;
            while (idx < fb.size()) begin
                d = 128'd0; k = 16'd0;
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
            if (slow_phase) begin
                @(negedge clk);
                mac_tx_intf.tvalid = 1'b0;
                mac_tx_intf.tlast  = 1'b0;
                mac_tx_intf.tkeep  = 16'd0;
                mac_tx_intf.tdata  = 128'd0;
                repeat (150) @(posedge clk);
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

    task automatic send_raw(input integer rawlen, input integer mid,
                            input [12:0] fkey);
        begin
            build_raw_frame(rawlen, mid);
            send_fb({1'b1, fkey, 6'd0, 1'b0});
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
    // config / buffer IDs
    // ------------------------------------------------------------------
    task automatic ext_write(input [16:0] a, input [31:0] d);
        begin
            @(negedge clk);
            tb_ext = '0;
            tb_ext.exte_reg_wr = 1'b1;
            tb_ext.exte_reg_send = 1'b1;
            tb_ext.exte_reg_addr = a;
            tb_ext.exte_reg_data = d;
            tb_ext.exte_addr_valid = 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk);
            tb_ext = '0;
            @(posedge clk);
        end
    endtask

    task automatic cfg_buf(input [16:0] bl, input [16:0] bh,
                           input integer id, input [63:0] addr);
        begin
            ext_write(bl + id, addr[31:0]);
            ext_write(bh + id, addr[63:32]);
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
            rv0=0; rv3=0; rv5=0; rv6=0; rv7=0;
            @(posedge clk);
        end
    endtask

    task automatic cfg_and_prefill;
        integer id;
        begin
            for (id = 0; id < 8; id = id + 1)
                cfg_buf(RXBUF_BASE_L5, RXBUF_BASE_H5, id, Q5_BASE + id * Q5_BUF_SZ);
            for (id = 0; id < 8; id = id + 1) begin
                cfg_buf(RXBUF_BASE_L3, RXBUF_BASE_H3, id, Q3_BASE + id * OTH_BUF_SZ);
                cfg_buf(RXBUF_BASE_L6, RXBUF_BASE_H6, id, Q6_BASE + id * OTH_BUF_SZ);
                cfg_buf(RXBUF_BASE_L7, RXBUF_BASE_H7, id, Q7_BASE + id * OTH_BUF_SZ);
                cfg_buf(RXBUF_BASE_L0, RXBUF_BASE_H0, id, Q0_BASE + id * OTH_BUF_SZ);
            end
            for (id = 0; id < 8; id = id + 1)
                push_id(2, id); // Q5
            for (id = 0; id < 8; id = id + 1) begin
                push_id(0, id);
                push_id(1, id);
                push_id(3, id);
                push_id(4, id);
            end
        end
    endtask

    // ------------------------------------------------------------------
    // FDMA write slave
    // ------------------------------------------------------------------
    integer dk, da;
    reg [7:0] db;
    always @(posedge clk) begin
        if (rst) begin
            dm_state <= 0; dm_beat <= 0; dm_beats <= 0;
            fdma_wbusy <= 0; fdma_wvalid <= 0;
        end else begin
            case (dm_state)
                0: begin
                    fdma_wvalid <= 0;
                    if (fdma_wreq && fdma_wready) begin
                        dm_addr <= fdma_waddr;
                        dm_beats <= (fdma_wsize + 15) >> 4;
                        dm_beat <= 0;
                        fdma_wbusy <= 1;
                        dm_req_cnt <= dm_req_cnt + 1;
                        dm_state <= 1;
                    end
                end
                1: begin
                    fdma_wvalid <= 1;
                    dm_state <= 2;
                end
                default: begin
                    for (dk = 0; dk < 16; dk = dk + 1) begin
                        da = dm_addr + dm_beat * 16 + dk;
                        db = fdma_wdata[127 - 8*dk -: 8];
                        if (da >= 0 && da < MEM_SIZE) begin
                            host_mem[da] = db;
                            if (!addr_allowed(da)) begin
                                if (errors < 20)
                                    $display("FAIL write to disallowed addr=%0h", da);
                                errors = errors + 1;
                            end
                        end else begin
                            $display("FAIL write addr OOB %0h", da);
                            errors = errors + 1;
                        end
                    end
                    if (dm_beat == dm_beats - 1) begin
                        fdma_wbusy <= 0;
                        fdma_wvalid <= 0;
                        dm_done_cnt <= dm_done_cnt + 1;
                        dm_state <= 0;
                    end else begin
                        dm_beat <= dm_beat + 1;
                    end
                end
            endcase
        end
    end

    // ------------------------------------------------------------------
    // verification helpers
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

    task automatic verify_q5_head(input integer id, input reg sop, input reg eop,
                                  input [16:0] mlen, input [12:0] flowid);
        integer base, k;
        reg [127:0] w;
        begin
            base = Q5_BASE + id * Q5_BUF_SZ;
            w = {sop, eop, 3'b000, 6'd5, 4'd0, mlen,
                 16'h1111, 16'h2222, 19'd0, flowid, 32'd0};
            for (k = 0; k < 16; k = k + 1)
                chk_byte(base + k, w[127 - 8*k -: 8], "Q5 head");
        end
    endtask

    task automatic verify_q5_payload(input integer id, input integer buf_off,
                                     input integer mid, input integer global_off,
                                     input integer len);
        integer j, base;
        begin
            base = Q5_BASE + id * Q5_BUF_SZ + 16 + buf_off;
            for (j = 0; j < len; j = j + 1)
                chk_byte(base + j, pay_byte(mid, global_off + j), "Q5 payload");
        end
    endtask

    task automatic verify_oth_head(input [5:0] dscp, input integer region,
                                   input integer id, input [16:0] mlen,
                                   input [12:0] flowid);
        integer base, k;
        reg [127:0] w;
        begin
            base = region + id * OTH_BUF_SZ;
            w = {1'b1, 1'b1, 3'b000, dscp, 4'd0, mlen,
                 16'h2222, 16'h1111, 19'd0, flowid, 32'd0};
            for (k = 0; k < 16; k = k + 1)
                chk_byte(base + k, w[127 - 8*k -: 8], "OTH head");
        end
    endtask

    task automatic verify_oth_payload(input integer region, input integer id,
                                      input integer mid, input integer len);
        integer j, base;
        begin
            base = region + id * OTH_BUF_SZ + 16;
            for (j = 0; j < len; j = j + 1)
                chk_byte(base + j, pay_byte(mid, j), "OTH payload");
        end
    endtask

    task automatic verify_q0_head(input integer id, input integer rawlen,
                                  input integer mid, input [12:0] flowid);
        integer base, k;
        reg [127:0] w;
        reg [15:0] sipv, dipv;
        begin
            base = Q0_BASE + id * OTH_BUF_SZ;
            sipv = {raw_byte(mid, 28), raw_byte(mid, 29)};
            dipv = {raw_byte(mid, 32), raw_byte(mid, 33)};
            w = {1'b1, 1'b1, 3'b100, 6'd0, 4'd0, rawlen[16:0],
                 dipv, sipv, 19'd0, flowid, 32'd0};
            for (k = 0; k < 16; k = k + 1)
                chk_byte(base + k, w[127 - 8*k -: 8], "Q0 head");
        end
    endtask

    task automatic verify_q0_payload(input integer id, input integer rawlen,
                                     input integer mid);
        integer j, base;
        begin
            base = Q0_BASE + id * OTH_BUF_SZ + 16;
            for (j = 0; j < rawlen; j = j + 1)
                chk_byte(base + j, raw_byte(mid, j), "Q0 payload");
        end
    endtask

    // ------------------------------------------------------------------
    // Traffic
    // ------------------------------------------------------------------
    integer big_len [0:44];
    integer small_len [0:13];
    integer q6_len [0:4];
    integer q7_len [0:4];
    integer q3_len [0:3];
    integer q0_len [0:5];
    integer q6_mid [0:4];
    integer q7_mid [0:4];
    integer q3_mid [0:3];
    integer q0_mid [0:5];

    task automatic init_len_tables;
        integer i;
        begin
            for (i = 0; i < 44; i = i + 1) big_len[i] = 1472;
            big_len[44] = 1232;
            small_len[0]=1; small_len[1]=5; small_len[2]=6; small_len[3]=7;
            small_len[4]=15; small_len[5]=16; small_len[6]=17; small_len[7]=367;
            small_len[8]=368; small_len[9]=369; small_len[10]=1232;
            small_len[11]=1470; small_len[12]=1471; small_len[13]=1472;
            q6_len[0]=1; q6_len[1]=5; q6_len[2]=16; q6_len[3]=367; q6_len[4]=1472;
            q7_len[0]=6; q7_len[1]=17; q7_len[2]=368; q7_len[3]=1471; q7_len[4]=1472;
            q3_len[0]=1; q3_len[1]=16; q3_len[2]=369; q3_len[3]=1472;
            q0_len[0]=64; q0_len[1]=367; q0_len[2]=368; q0_len[3]=369;
            q0_len[4]=96; q0_len[5]=1514;
            for (i = 0; i < 5; i = i + 1) begin
                q6_mid[i] = 410 + i;
                q7_mid[i] = 420 + i;
            end
            for (i = 0; i < 4; i = i + 1) q3_mid[i] = 430 + i;
            for (i = 0; i < 6; i = i + 1) q0_mid[i] = 440 + i;
        end
    endtask

    task automatic send_q5_big_frame(input integer idx);
        integer off, flen;
        reg [15:0] sp;
        begin
            flen = big_len[idx];
            off = (idx < 44) ? idx * 1472 : 44 * 1472;
            sp = {(idx == 0), (idx == 44), 4'd0, idx[9:0]};
            send_udp(flen, sp, 6'd5, 13'h0123, 20, off);
        end
    endtask

    task automatic send_q5_small_frame(input integer idx);
        integer off, flen;
        reg [15:0] sp;
        begin
            flen = small_len[idx];
            off = 0;
            if (idx > 0) begin : calc_off
                integer j;
                off = 0;
                for (j = 0; j < idx; j = j + 1) off = off + small_len[j];
            end
            sp = {(idx == 0), (idx == 13), 4'd0, idx[9:0]};
            send_udp(flen, sp, 6'd5, 13'h0456, 21, off);
        end
    endtask

    task automatic send_other(input integer oi);
        begin
            case (oi)
                0: send_udp(q6_len[0], 16'hC000, 6'd6, 13'h0606, q6_mid[0], 0);
                1: send_udp(q7_len[0], 16'hC000, 6'd7, 13'h0707, q7_mid[0], 0);
                2: send_udp(q3_len[0], 16'hC000, 6'd3, 13'h0303, q3_mid[0], 0);
                3: send_raw(q0_len[0], q0_mid[0], 13'h0505);
                4: send_udp(q6_len[1], 16'hC000, 6'd6, 13'h0606, q6_mid[1], 0);
                5: send_udp(q7_len[1], 16'hC000, 6'd7, 13'h0707, q7_mid[1], 0);
                6: send_udp(q3_len[1], 16'hC000, 6'd3, 13'h0303, q3_mid[1], 0);
                7: send_raw(q0_len[1], q0_mid[1], 13'h0505);
                8: send_udp(q6_len[2], 16'hC000, 6'd6, 13'h0606, q6_mid[2], 0);
                9: send_udp(q7_len[2], 16'hC000, 6'd7, 13'h0707, q7_mid[2], 0);
                10: send_udp(q3_len[2], 16'hC000, 6'd3, 13'h0303, q3_mid[2], 0);
                11: send_raw(q0_len[2], q0_mid[2], 13'h0505);
                12: send_udp(q6_len[3], 16'hC000, 6'd6, 13'h0606, q6_mid[3], 0);
                13: send_udp(q7_len[3], 16'hC000, 6'd7, 13'h0707, q7_mid[3], 0);
                14: send_udp(q3_len[3], 16'hC000, 6'd3, 13'h0303, q3_mid[3], 0);
                15: send_raw(q0_len[3], q0_mid[3], 13'h0505);
                16: send_udp(q6_len[4], 16'hC000, 6'd6, 13'h0606, q6_mid[4], 0);
                17: send_udp(q7_len[4], 16'hC000, 6'd7, 13'h0707, q7_mid[4], 0);
                18: send_raw(q0_len[4], q0_mid[4], 13'h0505);
                default: send_raw(q0_len[5], q0_mid[5], 13'h0505);
            endcase
        end
    endtask

    task automatic verify_phase;
        integer i, j, off;
        begin
            // Q5 big 66000B: buffers id0,1,2
            verify_q5_head(0, 1'b1, 1'b0, 17'd32384, 13'd0);
            verify_q5_payload(0, 0, 20, 0, 32384);
            verify_q5_head(1, 1'b0, 1'b0, 17'd32384, 13'd0);
            verify_q5_payload(1, 0, 20, 32384, 32384);
            verify_q5_head(2, 1'b0, 1'b1, 17'd1232, 13'd0);
            verify_q5_payload(2, 0, 20, 64768, 1232);

            // Q5 small 6816B: buffer id3
            verify_q5_head(3, 1'b1, 1'b1, 17'd6816, 13'd1);
            verify_q5_payload(3, 0, 21, 0, 6816);

            // Q6 5 frames ids0..4
            for (i = 0; i < 5; i = i + 1) begin
                verify_oth_head(6'd6, Q6_BASE, i, q6_len[i][16:0], 13'h0606);
                verify_oth_payload(Q6_BASE, i, q6_mid[i], q6_len[i]);
            end
            // Q7 ids0..4
            for (i = 0; i < 5; i = i + 1) begin
                verify_oth_head(6'd7, Q7_BASE, i, q7_len[i][16:0], 13'h0707);
                verify_oth_payload(Q7_BASE, i, q7_mid[i], q7_len[i]);
            end
            // Q3 ids0..3
            for (i = 0; i < 4; i = i + 1) begin
                verify_oth_head(6'd3, Q3_BASE, i, q3_len[i][16:0], 13'h0303);
                verify_oth_payload(Q3_BASE, i, q3_mid[i], q3_len[i]);
            end
            // Q0 ids0..5
            for (i = 0; i < 6; i = i + 1) begin
                verify_q0_head(i, q0_len[i], q0_mid[i], 13'h0505);
                verify_q0_payload(i, q0_len[i], q0_mid[i]);
            end
        end
    endtask

    task automatic run_phase(input integer slow_v);
        integer i, oi;
        begin
            slow_phase = slow_v;
            // reset DUT and clear host model
            rst = 1'b1;
            tb_ext = '0;
            bus_idle();
            repeat (6) @(posedge clk);
            for (i = 0; i < MEM_SIZE; i = i + 1) host_mem[i] = 8'hEE;
            dm_req_cnt = 0; dm_done_cnt = 0;
            errors = 0;
            allowed_q5_bufs = 4;
            allowed_oth_bufs = 6;
            repeat (20) @(posedge clk);
            @(negedge clk);
            rst = 1'b0;
            repeat (20) @(posedge clk);
            cfg_and_prefill();
            repeat (8500) @(posedge clk);

            $display("[%0t] RX_ALL phase start slow=%0d", $time, slow_phase);
            oi = 0;
            for (i = 0; i < 45; i = i + 1) begin
                send_q5_big_frame(i);
                if ((i % 3) == 2 && oi < 20) begin
                    send_other(oi);
                    oi = oi + 1;
                end
            end
            for (i = 0; i < 14; i = i + 1) begin
                send_q5_small_frame(i);
                if (oi < 20) begin
                    send_other(oi);
                    oi = oi + 1;
                end
            end
            bus_idle();
            wait (dm_done_cnt >= 103);
            repeat (500) @(posedge clk);
            verify_phase();
            $display("[%0t] RX_ALL phase done slow=%0d req=%0d done=%0d errors=%0d",
                     $time, slow_phase, dm_req_cnt, dm_done_cnt, errors);
            if (dm_req_cnt != 103 || dm_done_cnt != 103) begin
                $display("FAIL phase slow=%0d txn req=%0d done=%0d",
                         slow_phase, dm_req_cnt, dm_done_cnt);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        tb_ext = '0;
        mac_tx_intf.tdata = 0; mac_tx_intf.tkeep = 0;
        mac_tx_intf.tvalid = 0; mac_tx_intf.tlast = 0; mac_tx_intf.tuser = 0;
        init_len_tables();
`ifdef SLOW_TEST
        run_phase(1);
        if (errors == 0) $display("RX_ALL_SLOW_PASS");
        else $display("RX_ALL_SLOW_FAIL errors=%0d", errors);
`else
        run_phase(0);
        if (errors == 0) $display("RX_ALL_FAST_PASS");
        else $display("RX_ALL_FAST_FAIL errors=%0d", errors);
`endif
        $finish;
    end

    initial begin
        #5000000;
        $display("TIMEOUT phase=%0d slow=%0d done=%0d req=%0d errors=%0d",
                 slow_phase, slow_phase, dm_done_cnt, dm_req_cnt, errors);
        $finish;
    end
endmodule
