`timescale 1ns/1ps
import eth_pkg::*;
// udp_checksum backpressure stress:
//  - continuous back-to-back frames, first output ready held low to fill input FIFO
//  - then random/periodic output stalls causing input dfifo/sfifo pfull
//  - checks output frame count/bytes and UDP checksum by post checker
module tb_udp_csum_bp;
    reg clk = 0;
    always #5 clk = ~clk;
    reg rst_n = 0;

    mac_user_intf #(.DW(128), .UW(VLAN_INFO_BW)) in_if();
    mac_user_intf #(.DW(128), .UW(VLAN_INFO_BW)) out_if();

    udp_checksum #(.DMA_DW(128), .DMA_DBW(16), .USER_W(VLAN_INFO_BW), .BUF_DEPTH(256)) dut (
        .clk(clk), .rst_n(rst_n),
        .s_axis_tready(in_if.tready), .s_axis_tvalid(in_if.tvalid), .s_axis_tdata(in_if.tdata),
        .s_axis_tkeep(in_if.tkeep), .s_axis_tuser(in_if.tuser), .s_axis_tlast(in_if.tlast),
        .m_axis_tready(out_if.tready), .m_axis_tvalid(out_if.tvalid), .m_axis_tdata(out_if.tdata),
        .m_axis_tkeep(out_if.tkeep), .m_axis_tuser(out_if.tuser), .m_axis_tlast(out_if.tlast)
    );

    localparam [VLAN_INFO_BW-1:0] TUSER = {4'b0011, 16'h0023, 12'd2};

    byte unsigned fb[$];
    task automatic build(input int plen, input int seed, input [31:0] sip, input [31:0] dip);
        int i;
        begin
            fb.delete();
            for (i = 0; i < 42 + plen; i++) fb.push_back(0);
            fb[0]=8'h66; fb[1]=8'h55; fb[2]=8'h44; fb[3]=8'h33; fb[4]=8'h12; fb[5]=8'h34;
            fb[6]=8'h11; fb[7]=8'h22; fb[8]=8'h33; fb[9]=8'h44; fb[10]=8'h56; fb[11]=8'h78;
            fb[12]=8'h08; fb[13]=8'h00;
            fb[14]=8'h45; fb[15]=8'h14;
            fb[16]=((20+8+plen)>>8)&8'hff; fb[17]=(20+8+plen)&8'hff;
            fb[18]=8'h12; fb[19]=(8'h34+seed)&8'hff;
            fb[20]=8'h40; fb[21]=8'h00;
            fb[22]=8'hff; fb[23]=8'h11;
            fb[24]=8'h00; fb[25]=8'h00;
            fb[26]=sip[31:24]; fb[27]=sip[23:16]; fb[28]=sip[15:8]; fb[29]=sip[7:0];
            fb[30]=dip[31:24]; fb[31]=dip[23:16]; fb[32]=dip[15:8]; fb[33]=dip[7:0];
            fb[34]=8'h80; fb[35]=seed&8'hff;
            fb[36]=8'h00; fb[37]=8'h02;
            fb[38]=((8+plen)>>8)&8'hff; fb[39]=(8+plen)&8'hff;
            fb[40]=8'h00; fb[41]=8'h00;
            for (i = 0; i < plen; i++) fb[42+i] = (8'h10 + i + seed) & 8'hff;
        end
    endtask

    task automatic send_frame(input [VLAN_INFO_BW-1:0] tuser);
        int idx, b;
        reg [127:0] d;
        reg [15:0] k;
        begin
            idx = 0;
            while (idx < fb.size()) begin
                d = '0; k = '0;
                for (b = 0; b < 16; b++) begin
                    if (idx < fb.size()) begin
                        d[8*(15-b) +: 8] = fb[idx];
                        k[15-b] = 1;
                        idx++;
                    end
                end
                @(negedge clk);
                in_if.tvalid = 1;
                in_if.tdata  = d;
                in_if.tkeep  = k;
                in_if.tlast  = (idx >= fb.size());
                in_if.tuser  = tuser;
                @(posedge clk);
                while (!in_if.tready) @(posedge clk);
            end
            @(negedge clk);
            in_if.tvalid = 0; in_if.tlast = 0; in_if.tkeep = 0; in_if.tdata = 0;
        end
    endtask

    integer plen [0:11];
    integer seed [0:11];

    // Output capture
    integer fd;
    integer fcnt = 0;
    always @(posedge clk) begin
        if (!rst_n) begin
            fcnt <= 0;
        end else begin
            if (out_if.tvalid && out_if.tready) begin
                $fwrite(fd, "%0d %0d %04h %032h\n", fcnt, out_if.tlast, out_if.tkeep, out_if.tdata);
                if (out_if.tlast) fcnt <= fcnt + 1;
            end
        end
    end

    // AXI stability assertion on output
    reg        stall_d = 0;
    reg [127:0] stall_data = 0;
    reg [15:0]  stall_keep = 0;
    reg [VLAN_INFO_BW-1:0] stall_user = 0;
    reg         stall_last = 0;
    integer     assert_err = 0;
    always @(posedge clk) begin
        if (!rst_n) begin
            stall_d <= 0;
        end else begin
            if (stall_d) begin
                if (!out_if.tvalid || out_if.tdata !== stall_data ||
                    out_if.tkeep !== stall_keep || out_if.tuser !== stall_user ||
                    out_if.tlast !== stall_last) begin
                    $display("FAIL output AXI stability t=%0t v=%b data=%032h/%032h keep=%04h/%04h user=%08h/%08h last=%b/%b rdy=%b",
                             $time, out_if.tvalid, out_if.tdata, stall_data, out_if.tkeep, stall_keep, out_if.tuser, stall_user, out_if.tlast, stall_last, out_if.tready);
                    assert_err <= assert_err + 1;
                end
            end
            stall_d <= out_if.tvalid && !out_if.tready;
            if (out_if.tvalid && !out_if.tready) begin
                stall_data <= out_if.tdata;
                stall_keep <= out_if.tkeep;
                stall_user <= out_if.tuser;
                stall_last <= out_if.tlast;
            end
        end
    end

    // counters
    integer in_stall_cycles = 0;
    integer out_stall_cycles = 0;
    integer pfull_cycles = 0;
    always @(posedge clk) begin
        if (rst_n) begin
            if (in_if.tvalid && !in_if.tready) in_stall_cycles <= in_stall_cycles + 1;
            if (out_if.tvalid && !out_if.tready) out_stall_cycles <= out_stall_cycles + 1;
            if (dut.dfifo_pful) pfull_cycles <= pfull_cycles + 1;
        end
    end

    // Output ready controller
    integer rc = 0;
    initial begin
        out_if.tready = 1'b0;
        repeat (400) @(negedge clk);
        out_if.tready = 1'b1;
        forever begin
            @(negedge clk);
            rc = rc + 1;
            out_if.tready = ((rc % 13) < 8); // 5/13 low -> strong output backpressure
        end
    end

    integer mfd, i;
    initial begin
        fd = $fopen("out_csum_bp.txt", "w");
        mfd = $fopen("csum_bp_manifest.txt", "w");
        plen[0]=1472; seed[0]=1;
        plen[1]=1;    seed[1]=2;
        plen[2]=3;    seed[2]=3;
        plen[3]=17;   seed[3]=4;
        plen[4]=1472; seed[4]=5;
        plen[5]=21;   seed[5]=6;
        plen[6]=1472; seed[6]=7;
        plen[7]=5;    seed[7]=8;
        plen[8]=100;  seed[8]=9;
        plen[9]=1472; seed[9]=10;
        plen[10]=7;   seed[10]=11;
        plen[11]=64;  seed[11]=12;
        for (i = 0; i < 12; i = i + 1)
            $fwrite(mfd, "%0d %0d %08h %08h\n", plen[i], seed[i],
                    32'hc0a80000 + seed[i], 32'hc0a90100 + seed[i]);
        $fclose(mfd);

        in_if.tvalid = 0; in_if.tlast = 0; in_if.tkeep = 0; in_if.tdata = 0; in_if.tuser = 0;
        repeat (5) @(posedge clk);
        rst_n = 1;
        repeat (5) @(posedge clk);

        for (i = 0; i < 12; i = i + 1) begin
            build(plen[i], seed[i], 32'hc0a80000 + seed[i], 32'hc0a90100 + seed[i]);
            send_frame(TUSER);
        end

        wait (fcnt >= 12);
        repeat (100) @(posedge clk);
        $display("DONE frames=%0d in_stall=%0d out_stall=%0d pfull=%0d assert_err=%0d",
                 fcnt, in_stall_cycles, out_stall_cycles, pfull_cycles, assert_err);
        if (in_stall_cycles == 0 || out_stall_cycles == 0 || pfull_cycles == 0)
            $display("FAIL backpressure not fully exercised");
        if (assert_err == 0)
            $display("UDP_CSUM_BP_AXI_PASS");
        else
            $display("UDP_CSUM_BP_AXI_FAIL err=%0d", assert_err);
        $fclose(fd);
        $finish;
    end

    initial begin
        #5000000;
        $display("TIMEOUT frames=%0d in_stall=%0d out_stall=%0d pfull=%0d",
                 fcnt, in_stall_cycles, out_stall_cycles, pfull_cycles);
        $fclose(fd);
        $finish;
    end
endmodule
