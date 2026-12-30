`timescale 1ns/1ps
import pci_pkg::*;
// RX Q5 extended multi-flow interleave stress:
//  8 concurrent Q5 flows, 109 frames, interleaved round-robin, fast & slow.
//  Flows A..H with different sizes:
//   A 66000B (45f, 3 buffers), B 6818B (14f non16), C 256B (1f),
//   D 40000B (28f, 2 buffers), E 10000B (7f), F 4114B (12f non16),
//   G 5B (1f), H 368B (1f)
// Model computes expected buffer allocation/heads/final memory contents.
module tb_rx_q5_multiflow_ext;
`ifdef SLOW_TEST
    localparam integer SLOW_MODE = 1;
`else
    localparam integer SLOW_MODE = 0;
`endif
    localparam integer MAC_UW   = 21;
    localparam integer NF       = 8;
    localparam integer BUF_SZ   = 32768;
    localparam integer BUF_NUM  = 16;
    localparam integer MEM_SIZE = BUF_NUM * BUF_SZ;
    localparam integer MAX_SCH  = 160;

    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;

    reg [7:0] host_mem [0:MEM_SIZE-1];
    reg [7:0] exp_mem  [0:MEM_SIZE-1];
    reg       exp_vld  [0:MEM_SIZE-1];
    integer errors = 0;
    integer allowed_bufs = 0;

    mac_user_intf #(.DW(DMA_DW), .UW(MAC_UW)) mac_tx_intf();
    count_en_intf cen();
    ext_reg dut_ext, tb_ext;
    reg [12:0] rbuf5 = 0;
    reg rv5 = 0;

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
        .i0_rbuf_num(13'd0), .i0_rbuf_num_valid(1'b0),
        .i3_rbuf_num(13'd0), .i3_rbuf_num_valid(1'b0),
        .i5_rbuf_num(rbuf5), .i5_rbuf_num_valid(rv5),
        .i6_rbuf_num(13'd0), .i6_rbuf_num_valid(1'b0),
        .i7_rbuf_num(13'd0), .i7_rbuf_num_valid(1'b0),
        .o_fdma_waddr(fdma_waddr), .o_fdma_wreq(fdma_wreq),
        .o_fdma_wsize(fdma_wsize), .i_fdma_wbusy(fdma_wbusy),
        .o_fdma_wdata(fdma_wdata), .i_fdma_wvalid(fdma_wvalid),
        .o_fdma_wready(fdma_wready),
        .mac_user_tx_intf(mac_tx_intf)
    );

    function automatic [7:0] pay_byte(input integer mid, input integer j);
        integer v;
        begin
            v = mid * 29 + j * 7 + (j >> 4) * 11 + 8'h31;
            pay_byte = v[7:0];
        end
    endfunction

    function automatic addr_allowed(input integer a);
        begin
            addr_allowed = (a >= 0 && a < allowed_bufs * BUF_SZ);
        end
    endfunction

    // ---------------- frame builder/sender ----------------
    byte unsigned fb[$];
    task automatic build_udp_frame(input integer plen, input [15:0] sp,
                                   input integer mid, input integer ptn_off);
        integer i, total;
        reg [15:0] iplen, ulen;
        begin
            total = 42 + plen;
            fb.delete();
            for (i = 0; i < total; i = i + 1) fb.push_back(8'h00);
            fb[0]=8'h66;fb[1]=8'h55;fb[2]=8'h44;fb[3]=8'h33;fb[4]=8'h12;fb[5]=8'h34;
            fb[6]=8'h11;fb[7]=8'h22;fb[8]=8'h33;fb[9]=8'h44;fb[10]=8'h56;fb[11]=8'h78;
            fb[12]=8'h08;fb[13]=8'h00;
            fb[14]=8'h45;fb[15]=8'h00;
            iplen=plen+28; ulen=plen+8;
            fb[16]=iplen[15:8];fb[17]=iplen[7:0];
            fb[18]=8'h00;fb[19]=8'h01;fb[20]=8'h40;fb[21]=8'h00;
            fb[22]=8'hff;fb[23]=8'h11;fb[24]=8'h12;fb[25]=8'h34;
            fb[26]=8'hc0;fb[27]=8'ha8;fb[28]=8'h11;fb[29]=8'h11;
            fb[30]=8'hc0;fb[31]=8'ha8;fb[32]=8'h22;fb[33]=8'h22;
            fb[34]=sp[15:8];fb[35]=sp[7:0];
            fb[36]=8'h0f;fb[37]=8'ha0;
            fb[38]=ulen[15:8];fb[39]=ulen[7:0];
            fb[40]=8'h00;fb[41]=8'h00;
            for (i = 0; i < plen; i = i + 1)
                fb[42+i] = pay_byte(mid, ptn_off + i);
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
                mac_tx_intf.tdata = d; mac_tx_intf.tkeep = k;
                mac_tx_intf.tvalid = 1'b1; mac_tx_intf.tlast = (idx >= fb.size());
                mac_tx_intf.tuser = tuser_v;
                @(posedge clk);
                while (!mac_tx_intf.tready) @(posedge clk);
            end
            if (SLOW_MODE) begin
                @(negedge clk);
                mac_tx_intf.tvalid=0; mac_tx_intf.tlast=0;
                mac_tx_intf.tkeep=0; mac_tx_intf.tdata=0;
                repeat (150) @(posedge clk);
            end
        end
    endtask

    task automatic bus_idle;
        begin
            @(negedge clk);
            mac_tx_intf.tvalid=0; mac_tx_intf.tlast=0;
            mac_tx_intf.tkeep=0; mac_tx_intf.tdata=0;
        end
    endtask

    // ---------------- config/IDs ----------------
    task automatic ext_write(input [16:0] a, input [31:0] d);
        begin
            @(negedge clk);
            tb_ext = '0;
            tb_ext.exte_reg_wr=1; tb_ext.exte_reg_send=1;
            tb_ext.exte_reg_addr=a; tb_ext.exte_reg_data=d; tb_ext.exte_addr_valid=1;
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
            @(negedge clk); rbuf5=id[12:0]; rv5=1;
            @(posedge clk);
            @(negedge clk); rv5=0;
            @(posedge clk);
        end
    endtask

    // ---------------- FDMA slave ----------------
    integer dk, da;
    reg [7:0] db;
    always @(posedge clk) begin
        if (rst) begin
            dm_state<=0; dm_beat<=0; dm_beats<=0;
            fdma_wbusy<=0; fdma_wvalid<=0;
        end else begin
            case (dm_state)
                0: begin
                    fdma_wvalid<=0;
                    if (fdma_wreq && fdma_wready) begin
                        dm_addr<=fdma_waddr;
                        dm_beats<=(fdma_wsize+15)>>4;
                        dm_beat<=0; fdma_wbusy<=1;
                        dm_req_cnt<=dm_req_cnt+1;
                        dm_state<=1;
                    end
                end
                1: begin
                    fdma_wvalid<=1;
                    dm_state<=2;
                end
                default: begin
                    for (dk=0; dk<16; dk=dk+1) begin
                        da = dm_addr + dm_beat*16 + dk;
                        db = fdma_wdata[127-8*dk -: 8];
                        if (da>=0 && da<MEM_SIZE) begin
                            host_mem[da]=db;
                            if (!addr_allowed(da)) begin
                                if (errors<20)
                                    $display("FAIL disallowed write addr=%0h", da);
                                errors=errors+1;
                            end
                        end else begin
                            if (errors<20) $display("FAIL OOB write addr=%0h", da);
                            errors=errors+1;
                        end
                    end
                    if (dm_beat==dm_beats-1) begin
                        fdma_wbusy<=0; fdma_wvalid<=0;
                        dm_done_cnt<=dm_done_cnt+1;
                        dm_state<=0;
                    end else dm_beat<=dm_beat+1;
                end
            endcase
        end
    end

    // ---------------- flow tables ----------------
    integer f_cnt [0:NF-1];
    integer f_len [0:NF-1][0:44];
    integer f_off [0:NF-1][0:44];
    integer f_mid [0:NF-1];
    integer f_key [0:NF-1];
    integer f_flowid [0:NF-1];

    task automatic setup_flows;
        integer i, j, s;
        begin
            // A=0
            f_cnt[0]=45; for(i=0;i<45;i=i+1) f_len[0][i]=(i<44)?1472:1232;
            f_mid[0]=20; f_key[0]=13'h0111;
            // B=1
            f_cnt[1]=14;
            f_len[1][0]=1; f_len[1][1]=5; f_len[1][2]=6; f_len[1][3]=7;
            f_len[1][4]=15; f_len[1][5]=16; f_len[1][6]=17; f_len[1][7]=367;
            f_len[1][8]=368; f_len[1][9]=369; f_len[1][10]=1232;
            f_len[1][11]=1470; f_len[1][12]=1471; f_len[1][13]=1472;
            f_mid[1]=21; f_key[1]=13'h0222;
            // C=2
            f_cnt[2]=1; f_len[2][0]=256; f_mid[2]=22; f_key[2]=13'h0333;
            // D=3
            f_cnt[3]=28; for(i=0;i<28;i=i+1) f_len[3][i]=(i<27)?1472:256;
            f_mid[3]=23; f_key[3]=13'h0444;
            // E=4
            f_cnt[4]=7; for(i=0;i<7;i=i+1) f_len[4][i]=(i<6)?1472:1168;
            f_mid[4]=24; f_key[4]=13'h0555;
            // F=5
            f_cnt[5]=12;
            f_len[5][0]=1; f_len[5][1]=5; f_len[5][2]=6; f_len[5][3]=7;
            f_len[5][4]=15; f_len[5][5]=16; f_len[5][6]=17; f_len[5][7]=367;
            f_len[5][8]=368; f_len[5][9]=369; f_len[5][10]=1471; f_len[5][11]=1472;
            f_mid[5]=25; f_key[5]=13'h0666;
            // G=6
            f_cnt[6]=1; f_len[6][0]=5; f_mid[6]=26; f_key[6]=13'h0777;
            // H=7
            f_cnt[7]=1; f_len[7][0]=368; f_mid[7]=27; f_key[7]=13'h0888;
            for (i=0;i<NF;i=i+1) begin
                f_off[i][0]=0;
                for (j=1;j<f_cnt[i];j=j+1)
                    f_off[i][j]=f_off[i][j-1]+f_len[i][j-1];
            end
        end
    endtask

    // schedule
    integer sch_f [0:MAX_SCH-1];
    integer sch_i [0:MAX_SCH-1];
    integer sch_n = 0;
    task automatic add_sch(input integer f, input integer idx);
        begin
            sch_f[sch_n]=f; sch_i[sch_n]=idx; sch_n=sch_n+1;
        end
    endtask

    task automatic build_schedule;
        integer k;
        begin
            sch_n=0;
            add_sch(0,0); // A0
            add_sch(1,0); // B0
            add_sch(3,0); // D0
            add_sch(2,0); // C
            for (k=1;k<45;k=k+1) begin
                if (k < f_cnt[0]) add_sch(0,k);
                if (k < f_cnt[1]) add_sch(1,k);
                if (k < f_cnt[3]) add_sch(3,k);
                if (k >= 2 && (k-2) < f_cnt[4]) add_sch(4,k-2);
                if (k >= 3 && (k-3) < f_cnt[5]) add_sch(5,k-3);
                if (k == 2) add_sch(6,0);
                if (k == 6) add_sch(7,0);
            end
        end
    endtask

    // ---------------- expected model ----------------
    integer m_active [0:NF-1];
    integer m_bufid [0:NF-1];
    integer m_sop [0:NF-1];
    integer m_off [0:NF-1];
    integer m_next_buf;
    integer m_next_flowid;
    integer m_heads;
    integer m_frames;
    integer m_flow_seen [0:NF-1];

    task automatic set_exp(input integer a, input [7:0] b);
        begin
            if (a<0 || a>=MEM_SIZE) begin
                $display("FAIL model exp OOB %0d", a);
                errors=errors+1;
            end else if (!exp_vld[a]) begin
                exp_vld[a]=1; exp_mem[a]=b;
            end else if (exp_mem[a]!==b) begin
                $display("FAIL model exp conflict addr=%0h old=%02x new=%02x",
                         a, exp_mem[a], b);
                errors=errors+1;
            end
        end
    endtask

    task automatic model_new_buf(input integer f, input integer sop_v);
        begin
            m_active[f]=1;
            m_bufid[f]=m_next_buf;
            m_next_buf=m_next_buf+1;
            m_sop[f]=sop_v;
            m_off[f]=0;
        end
    endtask

    task automatic model_close(input integer f, input integer eop_v);
        integer base, k;
        reg [127:0] w;
        begin
            base = m_bufid[f]*BUF_SZ;
            w = {m_sop[f][0], eop_v[0], 3'b000, 6'd5, 4'd0, m_off[f][16:0],
                 16'h1111, 16'h2222, 19'd0, f_flowid[f][12:0], 32'd0};
            for (k=0;k<16;k=k+1)
                set_exp(base+k, w[127-8*k -: 8]);
            m_active[f]=0;
            m_heads=m_heads+1;
        end
    endtask

    task automatic build_model;
        integer k, f, idx, len, off, base, j, rounded, sopf, eopf;
        begin
            for (k=0;k<NF;k=k+1) begin
                m_active[k]=0; m_flow_seen[k]=0;
                f_flowid[k]=0; m_bufid[k]=0; m_sop[k]=0; m_off[k]=0;
            end
            m_next_buf=0; m_next_flowid=0; m_heads=0; m_frames=0;
            for (k=0;k<MEM_SIZE;k=k+1) begin
                exp_vld[k]=0; exp_mem[k]=0;
            end
            for (k=0;k<sch_n;k=k+1) begin
                f=sch_f[k]; idx=sch_i[k];
                len=f_len[f][idx]; off=f_off[f][idx];
                sopf=(idx==0); eopf=(idx==f_cnt[f]-1);
                if (!m_flow_seen[f]) begin
                    m_flow_seen[f]=1;
                    f_flowid[f]=m_next_flowid;
                    m_next_flowid=m_next_flowid+1;
                end
                if (!m_active[f]) begin
                    model_new_buf(f, sopf);
                end else begin
                    rounded = ((len + 15) / 16) * 16;
                    if (m_off[f] + rounded > 32752) begin
                        model_close(f, 0);
                        model_new_buf(f, 0);
                    end
                end
                base = m_bufid[f]*BUF_SZ + 16 + m_off[f];
                for (j=0;j<len;j=j+1)
                    set_exp(base+j, pay_byte(f_mid[f], off+j));
                m_off[f]=m_off[f]+len;
                m_frames=m_frames+1;
                if (eopf || m_off[f] >= 32752)
                    model_close(f, eopf);
            end
            allowed_bufs = m_next_buf;
        end
    endtask

    integer i, k, f, idx;
    integer base;
    task automatic send_schedule;
        integer j, len, off, sopf, eopf;
        reg [15:0] sp;
        begin
            for (j=0;j<sch_n;j=j+1) begin
                f=sch_f[j]; idx=sch_i[j];
                len=f_len[f][idx]; off=f_off[f][idx];
                sopf=(idx==0); eopf=(idx==f_cnt[f]-1);
                sp = {sopf[0], eopf[0], 4'd0, idx[9:0]};
                build_udp_frame(len, sp, f_mid[f], off);
                send_fb({1'b0, f_key[f][12:0], 6'd5, 1'b0});
            end
        end
    endtask

    task automatic verify_memory;
        integer a;
        begin
            for (a=0;a<MEM_SIZE;a=a+1) begin
                if (exp_vld[a] && host_mem[a] !== exp_mem[a]) begin
                    if (errors<30)
                        $display("FAIL mem addr=%0h got=%02x exp=%02x",
                                 a, host_mem[a], exp_mem[a]);
                    errors=errors+1;
                end
            end
        end
    endtask

    integer expected_txn;
    initial begin
        setup_flows();
        build_schedule();
        build_model();
        expected_txn = m_frames + m_heads;
        $display("EXT model: slow=%0d frames=%0d heads=%0d bufs=%0d flows=%0d txn=%0d",
                 SLOW_MODE, m_frames, m_heads, m_next_buf, m_next_flowid, expected_txn);
        for (k=0;k<MEM_SIZE;k=k+1) host_mem[k]=8'hEE;
        tb_ext = '0;
        mac_tx_intf.tdata=0; mac_tx_intf.tkeep=0;
        mac_tx_intf.tvalid=0; mac_tx_intf.tlast=0; mac_tx_intf.tuser=0;
        repeat (5) @(posedge clk);
        rst <= 1'b0;
        repeat (20) @(posedge clk);
        for (i=0;i<BUF_NUM;i=i+1)
            cfg_buf(i, 64'h0 + i*BUF_SZ);
        for (i=0;i<12;i=i+1)
            push_q5_id(i);
        repeat (8500) @(posedge clk);
        $display("[%0t] EXT start slow=%0d", $time, SLOW_MODE);
        send_schedule();
        bus_idle();
        wait (dm_done_cnt >= expected_txn);
        repeat (500) @(posedge clk);
        verify_memory();
        $display("[%0t] EXT done slow=%0d req=%0d done=%0d errors=%0d",
                 $time, SLOW_MODE, dm_req_cnt, dm_done_cnt, errors);
        if (errors==0 && dm_req_cnt==expected_txn && dm_done_cnt==expected_txn)
            $display("Q5_MULTIFLOW_EXT_PASS slow=%0d", SLOW_MODE);
        else
            $display("Q5_MULTIFLOW_EXT_FAIL slow=%0d errors=%0d req=%0d done=%0d exp=%0d",
                     SLOW_MODE, errors, dm_req_cnt, dm_done_cnt, expected_txn);
        $finish;
    end
    initial begin
        #5000000;
        $display("TIMEOUT slow=%0d req=%0d done=%0d errors=%0d",
                 SLOW_MODE, dm_req_cnt, dm_done_cnt, errors);
        $finish;
    end
endmodule
