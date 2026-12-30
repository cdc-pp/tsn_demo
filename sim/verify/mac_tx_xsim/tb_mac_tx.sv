`timescale 1ns/1ps
// Standalone MAC TX-path testbench:
//   vlan_append_mod -> rtag_add_wrapper -> pri_tas_cbs_top -> frame_replication_wrapper
// Checks final frame layout on phy_tx0 / phy_tx1 for Q5, Q6(VLAN only), Q0(passthrough) frames.
import eth_pkg::*;

module tb_mac_tx;
    reg clk = 0;
    always #5 clk = ~clk;   // 100MHz (sys_clk == net_clk in this TB)

    reg rst = 1;

    // ---------------- interfaces ----------------
    mac_user_intf#(.DW(128),.UW(VLAN_INFO_BW)) tx_in();
    mac_user_intf#(.UW(RTAG_INFO_BW))          vlan_data();
    mac_user_intf#(.UW(PRI_INFO_BW))           rtag_data();
    mac_user_intf#(.DW(64),.UW(REP_INFO_BW))   pri_data();
    phy_user_intf#(.DW(64),.UW(1))   phy_tx0();
    phy_user_intf#(.DW(64),.UW(1))   phy_tx1();

    // ---------------- TX modules ----------------
    logic [11:0] net_vlan_id_chnl;
    logic [7:0][63:0] vlan_pritx_count;
    logic [63:0] rtag_pritx_count;
    logic [63:0] mac0_tx_cnt, mac1_tx_cnt;

    vlan_append_mod #(.ILA_ENA(0)) u_vlan (
        .wr_clk             (clk),
        .rd_clk             (clk),
        .wr_rst             (rst),
        .rd_rst             (rst),
        .cnt_rst            (1'b0),
        .dscp_pri_flag      (1'b0),
        .net_vlan_id_chnl   (net_vlan_id_chnl),
        .net_vlan_id        (12'h123),
        .vlan_pritx_count   (vlan_pritx_count),
        .s_axis_tready      (tx_in.tready),
        .s_axis_tvalid      (tx_in.tvalid),
        .s_axis_tdata       (tx_in.tdata),
        .s_axis_tkeep       (tx_in.tkeep),
        .s_axis_tuser       (tx_in.tuser),
        .s_axis_tlast       (tx_in.tlast),
        .m_axis_sch_tready  (vlan_data.tready),
        .m_axis_sch_tvalid  (vlan_data.tvalid),
        .m_axis_sch_tdata   (vlan_data.tdata),
        .m_axis_sch_tkeep   (vlan_data.tkeep),
        .m_axis_sch_tuser   (vlan_data.tuser),
        .m_axis_sch_tlast   (vlan_data.tlast)
    );

    rtag_add_wrapper #(.ILA_ENA(0)) u_rtag (
        .sys_clk            (clk),
        .sys_rst            (rst),
        .cnt_rst            (1'b0),
        .rtag_pritx_count   (rtag_pritx_count),
        .s_axis_intf        (vlan_data),
        .m_axis_intf        (rtag_data)
    );

    pri_tas_cbs_top #(.ILA_ENA(0)) u_pri (
        .sys_clk            (clk),
        .sys_rst            (rst),
        .eth_mod            (1'b0),
        .eth_mod_cfg        (1'b0),
        .sch_tx_en          (),
        .sch_mac_wren       (1'b0),
        .lb_mac_waddr       (12'd0),
        .lb_mac_wdata       (32'd0),
        .sch_mac_rden       (1'b0),
        .lb_mac_raddr       (12'd0),
        .sch_mac_rdata      (),
        .sch_mac_rvld       (),
        .switch             (),
        .gptp_lock          (1'b0),
        .gptp_rtc           (80'd0),
        .s_axis_intf        (rtag_data),
        .m_axis_intf        (pri_data)
    );

    frame_replication_wrapper #(.ILA_ENA(0)) u_rep (
        .sys_clk                (clk),
        .sys_rst                (rst),
        .cnt_rst                (1'b0),
        .local_mac_porta        (48'h0011_2233_4455),
        .local_mac_portb        (48'h0011_2233_4477),
        .local_mac_porta_mask   (48'hFFFF_FFFF_FFFF),
        .local_mac_portb_mask   (48'hFFFF_FFFF_FFFF),
        .net_phy_link           (2'b11),
        .cfg_txen               (2'b11),
        .mac0_tx_cnt            (mac0_tx_cnt),
        .mac1_tx_cnt            (mac1_tx_cnt),
        .s_axis_mac_intf        (pri_data),
        .m_axis_c0_intf         (phy_tx0),
        .m_axis_c1_intf         (phy_tx1)
    );

    // ---------------- output capture ----------------
    integer fd;
    always @(posedge clk) begin
        phy_tx0.tready <= 1'b1;
        phy_tx1.tready <= 1'b1;
        if (!rst) begin
            if (phy_tx0.tvalid && phy_tx0.tready)
                $fwrite(fd, "0 %0d %02h %016h\n", phy_tx0.tlast, phy_tx0.tkeep, phy_tx0.tdata);
            if (phy_tx1.tvalid && phy_tx1.tready)
                $fwrite(fd, "1 %0d %02h %016h\n", phy_tx1.tlast, phy_tx1.tkeep, phy_tx1.tdata);
        end
    end

    // ---------------- frame builder & stimulus ----------------
    byte unsigned fb[];
    task automatic build_frame(input byte unsigned dscp);
        int i;
        begin
            fb = new[62];
            // DMAC 6
            fb[0]=8'h66; fb[1]=8'h55; fb[2]=8'h44; fb[3]=8'h33; fb[4]=8'h12; fb[5]=8'h34;
            // SMAC 6
            fb[6]=8'h11; fb[7]=8'h22; fb[8]=8'h33; fb[9]=8'h44; fb[10]=8'h56; fb[11]=8'h78;
            // EtherType
            fb[12]=8'h08; fb[13]=8'h00;
            // IPv4 header 20 bytes (14..33)
            fb[14]=8'h45; fb[15]={dscp[5:0],2'b00};
            fb[16]=8'h00; fb[17]=8'h30; // total_len=48
            fb[18]=8'h00; fb[19]=8'h01;
            fb[20]=8'h40; fb[21]=8'h00;
            fb[22]=8'hff; fb[23]=8'h11;
            fb[24]=8'h12; fb[25]=8'h34; // checksum dummy
            fb[26]=8'hc0; fb[27]=8'ha8; fb[28]=8'h00; fb[29]=8'h01;
            fb[30]=8'hc0; fb[31]=8'ha8; fb[32]=8'h00; fb[33]=8'h02;
            // UDP header 8 bytes (34..41)
            fb[34]=8'h00; fb[35]=8'h01; fb[36]=8'h00; fb[37]=8'h02;
            fb[38]=8'h00; fb[39]=8'h1c; fb[40]=8'h00; fb[41]=8'h00;
            // payload 20 bytes (42..61): 0x10,0x11,...
            for (i=0;i<20;i=i+1) fb[42+i]=8'h10+i;
        end
    endtask

    task automatic send_frame(input bit[31:0] tuser);
        int len, idx, b;
        bit [127:0] d;
        bit [15:0]  k;
        begin
            len = fb.size();
            idx = 0;
            while (idx < len) begin
                d = '0; k = '0;
                for (b=0; b<16; b=b+1) begin
                    if (idx < len) begin
                        d[8*(15-b) +: 8] = fb[idx];
                        k[15-b] = 1'b1;
                        idx = idx + 1;
                    end
                end
                @(negedge clk);
                tx_in.tdata  = d;
                tx_in.tkeep  = k;
                tx_in.tuser  = tuser;
                tx_in.tlast  = (idx >= len);
                tx_in.tvalid = 1'b1;
                @(posedge clk);
                while (!tx_in.tready) @(posedge clk);
            end
            @(negedge clk);
            tx_in.tvalid = 1'b0;
            tx_in.tlast  = 1'b0;
            tx_in.tkeep  = '0;
            tx_in.tdata  = '0;
        end
    endtask

    // tuser = {port_inf[3:0], stream_id[15:0], dma_chnl[11:0]}
    // port_inf = {rtag_en,port1_en,port0_en,vlan_en}
    initial begin
        fd = $fopen("mac_tx_beats.txt", "w");
        tx_in.tvalid = 0; tx_in.tlast = 0; tx_in.tkeep = 0; tx_in.tdata = 0; tx_in.tuser = 0;
        phy_tx0.tready = 1; phy_tx1.tready = 1;
        repeat (5) @(posedge clk);
        rst <= 0;
        // wait for rtag_generate_mod's ram_ctrl_mod zero-init (DEPTH=256) + pipeline settle
        repeat (600) @(posedge clk);

        // Frame 1: Q5 / VLAN + R-TAG, dual port, dscp=5, dma_chnl=2, stream_id=0x0023
        $display("=== Frame 1: Q5 VLAN+RTAG dual port ===");
        build_frame(6'd5);
        send_frame({4'b1111, 16'h0023, 12'd2});
        repeat (300) @(posedge clk);

        // Frame 1b: second Q5 frame, same stream_id, to check R-TAG seq increment
        $display("=== Frame 1b: second Q5 VLAN+RTAG dual port ===");
        build_frame(6'd5);
        send_frame({4'b1111, 16'h0023, 12'd2});
        repeat (300) @(posedge clk);

        // Frame 2: Q6 / VLAN only, port0, dscp=6, dma_chnl=3, stream_id=0x0045
        $display("=== Frame 2: Q6 VLAN only port0 ===");
        build_frame(6'd6);
        send_frame({4'b0011, 16'h0045, 12'd3});
        repeat (300) @(posedge clk);

        // Frame 3: Q0 passthrough (no VLAN, no RTAG), port0, dscp=0, dma_chnl=0
        $display("=== Frame 3: Q0 passthrough port0 ===");
        build_frame(6'd0);
        send_frame({4'b0010, 16'h0000, 12'd0});
        repeat (500) @(posedge clk);

        $fclose(fd);
        $display("DONE mac_tx_cnt0=%0d mac_tx_cnt1=%0d", mac0_tx_cnt, mac1_tx_cnt);
        $finish;
    end

    initial begin
        #200000;
        $display("TIMEOUT");
        $fclose(fd);
        $finish;
    end
endmodule
