`timescale 1ns/1ps
import pci_pkg::*;
// RX Q5 multi-flow error isolation test:
//  Flow X (key 0x0A11 -> flow_id 0): 2 good fragments, then bad frag (skip frag2,
//    send frag3) while Flow Y is active; X active buffer closes with seq_err flag,
//    bad frame dropped, then X recovers with a new SOP message.
//  Flow Y (key 0x0B22 -> flow_id 1): must not be disturbed, completes normally.
module tb_rx_q5_multiflow_err;
    localparam integer MAC_UW   = 21;
    localparam integer BUF_SZ   = 32768;
    localparam integer BUF_NUM  = 8;
    localparam integer MEM_SIZE = BUF_NUM * BUF_SZ;

    reg clk=0; always #5 clk=~clk;
    reg rst=1;
    reg [7:0] host_mem [0:MEM_SIZE-1];
    integer errors=0;
    integer allowed_bufs=3;

    mac_user_intf #(.DW(DMA_DW),.UW(MAC_UW)) mac_tx_intf();
    count_en_intf cen();
    ext_reg dut_ext, tb_ext;
    reg [12:0] rbuf5=0;
    reg rv5=0;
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

    byte unsigned fb[$];
    task automatic build_udp_frame(input integer plen, input [15:0] sp,
                                   input integer mid, input integer ptn_off);
        integer i, total;
        reg [15:0] iplen, ulen;
        begin
            total=42+plen; fb.delete();
            for(i=0;i<total;i=i+1) fb.push_back(8'h00);
            fb[0]=8'h66;fb[1]=8'h55;fb[2]=8'h44;fb[3]=8'h33;fb[4]=8'h12;fb[5]=8'h34;
            fb[6]=8'h11;fb[7]=8'h22;fb[8]=8'h33;fb[9]=8'h44;fb[10]=8'h56;fb[11]=8'h78;
            fb[12]=8'h08;fb[13]=8'h00; fb[14]=8'h45;fb[15]=8'h00;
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
            for(i=0;i<plen;i=i+1) fb[42+i]=pay_byte(mid,ptn_off+i);
        end
    endtask

    task automatic send_fb(input [20:0] tuser_v);
        integer idx,b;
        reg [127:0] d;
        reg [15:0] k;
        begin
            idx=0;
            while(idx<fb.size()) begin
                d=0;k=0;
                for(b=0;b<16;b=b+1) if(idx<fb.size()) begin
                    d[8*(15-b)+:8]=fb[idx]; k[15-b]=1; idx=idx+1;
                end
                @(negedge clk);
                mac_tx_intf.tdata=d; mac_tx_intf.tkeep=k;
                mac_tx_intf.tvalid=1; mac_tx_intf.tlast=(idx>=fb.size());
                mac_tx_intf.tuser=tuser_v;
                @(posedge clk);
                while(!mac_tx_intf.tready) @(posedge clk);
            end
        end
    endtask

    task automatic send_q5(input integer plen, input [15:0] sp,
                           input [12:0] key, input integer mid, input integer off);
        begin
            build_udp_frame(plen,sp,mid,off);
            send_fb({1'b0,key,6'd5,1'b0});
        end
    endtask

    task automatic ext_write(input [16:0] a, input [31:0] d);
        begin
            @(negedge clk);
            tb_ext='0; tb_ext.exte_reg_wr=1; tb_ext.exte_reg_send=1;
            tb_ext.exte_reg_addr=a; tb_ext.exte_reg_data=d; tb_ext.exte_addr_valid=1;
            repeat(2) @(posedge clk);
            @(negedge clk); tb_ext='0;
            @(posedge clk);
        end
    endtask

    task automatic cfg_buf(input integer id, input [63:0] addr);
        begin
            ext_write(RXBUF_BASE_L5+id,addr[31:0]);
            ext_write(RXBUF_BASE_H5+id,addr[63:32]);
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

    integer dk, da;
    reg [7:0] db;
    always @(posedge clk) begin
        if(rst) begin
            dm_state<=0; dm_beat<=0; dm_beats<=0; fdma_wbusy<=0; fdma_wvalid<=0;
        end else begin
            case(dm_state)
                0: begin
                    fdma_wvalid<=0;
                    if(fdma_wreq && fdma_wready) begin
                        dm_addr<=fdma_waddr; dm_beats<=(fdma_wsize+15)>>4;
                        dm_beat<=0; fdma_wbusy<=1; dm_req_cnt<=dm_req_cnt+1;
                        dm_state<=1;
                    end
                end
                1: begin fdma_wvalid<=1; dm_state<=2; end
                default: begin
                    for(dk=0;dk<16;dk=dk+1) begin
                        da=dm_addr+dm_beat*16+dk;
                        db=fdma_wdata[127-8*dk -: 8];
                        if(da>=0 && da<MEM_SIZE) begin
                            host_mem[da]=db;
                            if(da >= allowed_bufs*BUF_SZ) begin
                                if(errors<20) $display("FAIL disallowed write addr=%0h",da);
                                errors=errors+1;
                            end
                        end else begin
                            if(errors<20) $display("FAIL OOB write addr=%0h",da);
                            errors=errors+1;
                        end
                    end
                    if(dm_beat==dm_beats-1) begin
                        fdma_wbusy<=0; fdma_wvalid<=0; dm_done_cnt<=dm_done_cnt+1;
                        dm_state<=0;
                    end else dm_beat<=dm_beat+1;
                end
            endcase
        end
    end

    task automatic chk_byte(input integer a, input [7:0] exp, input [255:0] what);
        begin
            if(host_mem[a]!==exp) begin
                if(errors<30) $display("FAIL %0s addr=%0h got=%02x exp=%02x",what,a,host_mem[a],exp);
                errors=errors+1;
            end
        end
    endtask

    task automatic verify_head(input integer id, input reg sop, input reg eop,
                               input [2:0] fstate, input [16:0] mlen, input [12:0] flowid);
        integer base,k;
        reg [127:0] w;
        begin
            base=id*BUF_SZ;
            w={sop,eop,fstate,6'd5,4'd0,mlen,16'h1111,16'h2222,19'd0,flowid,32'd0};
            for(k=0;k<16;k=k+1) chk_byte(base+k,w[127-8*k -: 8],"head");
        end
    endtask

    task automatic verify_payload(input integer id, input integer mid, input integer off, input integer len);
        integer j,base;
        begin
            base=id*BUF_SZ+16;
            for(j=0;j<len;j=j+1) chk_byte(base+j,pay_byte(mid,off+j),"payload");
        end
    endtask

    integer i;
    initial begin
        for(i=0;i<MEM_SIZE;i=i+1) host_mem[i]=8'hEE;
        tb_ext='0;
        mac_tx_intf.tdata=0; mac_tx_intf.tkeep=0;
        mac_tx_intf.tvalid=0; mac_tx_intf.tlast=0; mac_tx_intf.tuser=0;
        repeat(5) @(posedge clk);
        rst<=0;
        repeat(20) @(posedge clk);
        for(i=0;i<BUF_NUM;i=i+1) cfg_buf(i,64'h0+i*BUF_SZ);
        for(i=0;i<4;i=i+1) push_q5_id(i);
        repeat(8500) @(posedge clk);
        $display("[%0t] MULTIFLOW_ERR start",$time);

        // X flow_id0 (first key 0A11) buffer id0
        send_q5(512, 16'h8000, 13'h0A11, 30, 0);   // frag0 sop1 eop0
        // Y flow_id1 (key 0B22) buffer id1
        send_q5(512, 16'h8000, 13'h0B22, 31, 0);   // frag0 sop1 eop0
        // X frag1 good
        send_q5(256, 16'h0001, 13'h0A11, 30, 512);
        // Y frag1 good
        send_q5(256, 16'h0001, 13'h0B22, 31, 512);
        // X bad frag3 (expects frag2) -> seq_err; bad payload len64, mid99
        send_q5(64,  16'h0003, 13'h0A11, 99, 0);
        // Y frag2 last -> Y completes buffer id1
        send_q5(128, 16'h4002, 13'h0B22, 31, 768);
        // X recovery new SOP single frame -> buffer id2
        send_q5(256, 16'hC000, 13'h0A11, 32, 0);

        @(negedge clk);
        mac_tx_intf.tvalid=0; mac_tx_intf.tlast=0; mac_tx_intf.tkeep=0; mac_tx_intf.tdata=0;
        wait(dm_done_cnt >= 9);
        repeat(300) @(posedge clk);

        // id0: X partial buffer closed with seq_err flag, msg_len 768
        verify_head(0, 1'b1, 1'b0, 3'b001, 17'd768, 13'd0);
        verify_payload(0, 30, 0, 768);
        // bad frame must not have been written after offset768
        if (host_mem[0 + 16 + 768] !== 8'hEE) begin
            $display("FAIL seq_err bad frame data written addr=%0h data=%02x",
                     0+16+768, host_mem[0+16+768]);
            errors=errors+1;
        end
        // id1: Y completed normally
        verify_head(1, 1'b1, 1'b1, 3'b000, 17'd896, 13'd1);
        verify_payload(1, 31, 0, 896);
        // id2: X recovery message
        verify_head(2, 1'b1, 1'b1, 3'b000, 17'd256, 13'd0);
        verify_payload(2, 32, 0, 256);

        $display("[%0t] MULTIFLOW_ERR done req=%0d done=%0d errors=%0d",
                 $time,dm_req_cnt,dm_done_cnt,errors);
        if(errors==0 && dm_req_cnt==9 && dm_done_cnt==9)
            $display("Q5_MULTIFLOW_ERR_PASS");
        else
            $display("Q5_MULTIFLOW_ERR_FAIL errors=%0d req=%0d done=%0d",
                     errors,dm_req_cnt,dm_done_cnt);
        $finish;
    end
    initial begin
        #5000000;
        $display("TIMEOUT req=%0d done=%0d errors=%0d",dm_req_cnt,dm_done_cnt,errors);
        $finish;
    end
endmodule
