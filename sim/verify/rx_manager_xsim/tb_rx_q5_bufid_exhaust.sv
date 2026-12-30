`timescale 1ns/1ps
import pci_pkg::*;
// RX Q5 buffer-ID FIFO exhaust / backpressure test:
//  Only 2 buffer IDs are supplied initially for two active flows A/B.
//  While ID FIFO is empty, 80 continuation frames are sent; Q5_packet stalls in
//  S1_IDLE and Q5 cache SFIFO fills (sfifo_full), blocking the input stream.
//  One new ID is then supplied; all queued frames process without loss, A/B
//  close in buffers id0/id1, and a new flow C uses id2.
module tb_rx_q5_bufid_exhaust;
    localparam integer MAC_UW=21;
    localparam integer BUF_SZ=32768;
    localparam integer BUF_NUM=8;
    localparam integer MEM_SIZE=BUF_NUM*BUF_SZ;
    reg clk=0; always #5 clk=~clk;
    reg rst=1;
    reg [7:0] host_mem[0:MEM_SIZE-1];
    integer errors=0, allowed_bufs=3;

    mac_user_intf #(.DW(DMA_DW),.UW(MAC_UW)) mac_tx_intf();
    count_en_intf cen();
    ext_reg dut_ext,tb_ext;
    reg [12:0] rbuf5=0; reg rv5=0;
    wire [DMA_AW-1:0] fdma_waddr;
    wire fdma_wreq;
    wire [31:0] fdma_wsize;
    wire [DMA_DW-1:0] fdma_wdata;
    wire fdma_wready;
    reg fdma_wbusy=0,fdma_wvalid=0;
    integer dm_state=0,dm_beat=0,dm_beats=0;
    reg [63:0] dm_addr=0;
    integer dm_req_cnt=0,dm_done_cnt=0;
    integer stall_cycles=0;
    integer sfifo_full_seen=0;

    rx_manager dut(
        .i_sys_clk(clk),.i_sys_rst(rst),.i_rxlist_rst(1'b0),
        .i_timeout(10'h3ff),.count_en(cen),
        .o_ext_reg(dut_ext),.i_ext_reg(tb_ext),
        .o_clrw0_ren(),.i_clrw0_addr(64'd0),.i_clrw0_empty(1'b1),
        .o_buf_full_timeout_dispen(),
        .i0_rbuf_num(13'd0),.i0_rbuf_num_valid(1'b0),
        .i3_rbuf_num(13'd0),.i3_rbuf_num_valid(1'b0),
        .i5_rbuf_num(rbuf5),.i5_rbuf_num_valid(rv5),
        .i6_rbuf_num(13'd0),.i6_rbuf_num_valid(1'b0),
        .i7_rbuf_num(13'd0),.i7_rbuf_num_valid(1'b0),
        .o_fdma_waddr(fdma_waddr),.o_fdma_wreq(fdma_wreq),
        .o_fdma_wsize(fdma_wsize),.i_fdma_wbusy(fdma_wbusy),
        .o_fdma_wdata(fdma_wdata),.i_fdma_wvalid(fdma_wvalid),
        .o_fdma_wready(fdma_wready),
        .mac_user_tx_intf(mac_tx_intf)
    );

    function automatic [7:0] pay_byte(input integer mid,input integer j);
        integer v; begin v=mid*29+j*7+(j>>4)*11+8'h31; pay_byte=v[7:0]; end
    endfunction

    always @(posedge clk) begin
        if(!rst) begin
            if(dut.Q5_wrapper_inst.Q5_packet_inst.fifo_buf_empty &&
               !dut.Q5_wrapper_inst.Q5_packet_inst.i_sfifo_empty)
                stall_cycles <= stall_cycles + 1;
            if(dut.Q5_wrapper_inst.Q5_rxdata_cache_inst.sfifo_full)
                sfifo_full_seen <= 1;
        end
    end

    byte unsigned fb[$];
    task automatic build_udp_frame(input integer plen,input [15:0] sp,
                                   input integer mid,input integer off);
        integer i,total; reg [15:0] iplen,ulen;
        begin
            total=42+plen; fb.delete();
            for(i=0;i<total;i=i+1) fb.push_back(0);
            fb[0]=8'h66;fb[1]=8'h55;fb[2]=8'h44;fb[3]=8'h33;fb[4]=8'h12;fb[5]=8'h34;
            fb[6]=8'h11;fb[7]=8'h22;fb[8]=8'h33;fb[9]=8'h44;fb[10]=8'h56;fb[11]=8'h78;
            fb[12]=8'h08;fb[13]=8'h00;fb[14]=8'h45;fb[15]=8'h00;
            iplen=plen+28;ulen=plen+8;
            fb[16]=iplen[15:8];fb[17]=iplen[7:0];
            fb[18]=0;fb[19]=1;fb[20]=8'h40;fb[21]=0;fb[22]=8'hff;fb[23]=8'h11;
            fb[24]=8'h12;fb[25]=8'h34;
            fb[26]=8'hc0;fb[27]=8'ha8;fb[28]=8'h11;fb[29]=8'h11;
            fb[30]=8'hc0;fb[31]=8'ha8;fb[32]=8'h22;fb[33]=8'h22;
            fb[34]=sp[15:8];fb[35]=sp[7:0];fb[36]=8'h0f;fb[37]=8'ha0;
            fb[38]=ulen[15:8];fb[39]=ulen[7:0];fb[40]=0;fb[41]=0;
            for(i=0;i<plen;i=i+1) fb[42+i]=pay_byte(mid,off+i);
        end
    endtask

    task automatic send_fb(input [20:0] tu);
        integer idx,b; reg [127:0] d; reg [15:0] k;
        begin
            idx=0;
            while(idx<fb.size()) begin
                d=0;k=0;
                for(b=0;b<16;b=b+1) if(idx<fb.size()) begin
                    d[8*(15-b)+:8]=fb[idx]; k[15-b]=1; idx=idx+1;
                end
                @(negedge clk);
                mac_tx_intf.tdata=d;mac_tx_intf.tkeep=k;mac_tx_intf.tvalid=1;
                mac_tx_intf.tlast=(idx>=fb.size());mac_tx_intf.tuser=tu;
                @(posedge clk);
                while(!mac_tx_intf.tready) @(posedge clk);
            end
        end
    endtask

    task automatic send_q5(input integer plen,input [15:0] sp,
                           input [12:0] key,input integer mid,input integer off);
        begin build_udp_frame(plen,sp,mid,off); send_fb({1'b0,key,6'd5,1'b0}); end
    endtask

    task automatic ext_write(input [16:0] a,input [31:0] d);
        begin
            @(negedge clk);tb_ext='0;
            tb_ext.exte_reg_wr=1;tb_ext.exte_reg_send=1;
            tb_ext.exte_reg_addr=a;tb_ext.exte_reg_data=d;tb_ext.exte_addr_valid=1;
            repeat(2) @(posedge clk);
            @(negedge clk);tb_ext='0;
            @(posedge clk);
        end
    endtask

    task automatic cfg_buf(input integer id,input [63:0] addr);
        begin ext_write(RXBUF_BASE_L5+id,addr[31:0]);ext_write(RXBUF_BASE_H5+id,addr[63:32]); end
    endtask

    task automatic push_q5_id(input integer id);
        begin
            @(negedge clk);rbuf5=id[12:0];rv5=1;
            @(posedge clk);
            @(negedge clk);rv5=0;
            @(posedge clk);
        end
    endtask

    integer dk,da; reg [7:0] db;
    always @(posedge clk) begin
        if(rst) begin
            dm_state<=0;dm_beat<=0;dm_beats<=0;fdma_wbusy<=0;fdma_wvalid<=0;
        end else case(dm_state)
            0: begin
                fdma_wvalid<=0;
                if(fdma_wreq&&fdma_wready) begin
                    dm_addr<=fdma_waddr;dm_beats<=(fdma_wsize+15)>>4;
                    dm_beat<=0;fdma_wbusy<=1;dm_req_cnt<=dm_req_cnt+1;dm_state<=1;
                end
            end
            1: begin fdma_wvalid<=1;dm_state<=2; end
            default: begin
                for(dk=0;dk<16;dk=dk+1) begin
                    da=dm_addr+dm_beat*16+dk;db=fdma_wdata[127-8*dk -: 8];
                    if(da>=0&&da<MEM_SIZE) begin
                        host_mem[da]=db;
                        if(da>=allowed_bufs*BUF_SZ) begin
                            if(errors<20)$display("FAIL disallowed addr=%0h",da);
                            errors=errors+1;
                        end
                    end else begin
                        if(errors<20)$display("FAIL OOB addr=%0h",da);
                        errors=errors+1;
                    end
                end
                if(dm_beat==dm_beats-1) begin
                    fdma_wbusy<=0;fdma_wvalid<=0;dm_done_cnt<=dm_done_cnt+1;dm_state<=0;
                end else dm_beat<=dm_beat+1;
            end
        endcase
    end

    task automatic chk_byte(input integer a,input [7:0] e,input [255:0] w);
        begin
            if(host_mem[a]!==e) begin
                if(errors<30)$display("FAIL %0s addr=%0h got=%02x exp=%02x",w,a,host_mem[a],e);
                errors=errors+1;
            end
        end
    endtask

    task automatic verify_head(input integer id,input reg sop,input reg eop,
                               input [2:0] st,input [16:0] ml,input [12:0] fl);
        integer base,k; reg [127:0] w;
        begin
            base=id*BUF_SZ;
            w={sop,eop,st,6'd5,4'd0,ml,16'h1111,16'h2222,19'd0,fl,32'd0};
            for(k=0;k<16;k=k+1) chk_byte(base+k,w[127-8*k -: 8],"head");
        end
    endtask

    task automatic verify_payload(input integer id,input integer mid,input integer len);
        integer j,base;
        begin
            base=id*BUF_SZ+16;
            for(j=0;j<len;j=j+1) chk_byte(base+j,pay_byte(mid,j),"payload");
        end
    endtask

    integer i,k;
    initial begin
        for(i=0;i<MEM_SIZE;i=i+1) host_mem[i]=8'hEE;
        tb_ext='0;
        mac_tx_intf.tdata=0;mac_tx_intf.tkeep=0;mac_tx_intf.tvalid=0;
        mac_tx_intf.tlast=0;mac_tx_intf.tuser=0;
        repeat(5) @(posedge clk); rst<=0; repeat(20) @(posedge clk);
        for(i=0;i<BUF_NUM;i=i+1) cfg_buf(i,64'h0+i*BUF_SZ);
        // only 2 buffer IDs initially
        push_q5_id(0);
        push_q5_id(1);
        repeat(8500) @(posedge clk);
        $display("[%0t] BUFID_EXHAUST start",$time);

        // A0/B0 start buffers id0/id1
        send_q5(512, 16'h8000, 13'h0A11, 40, 0);
        send_q5(512, 16'h8000, 13'h0B22, 41, 0);
        @(negedge clk);
        mac_tx_intf.tvalid=0;mac_tx_intf.tlast=0;mac_tx_intf.tkeep=0;mac_tx_intf.tdata=0;
        wait(dm_done_cnt>=2);
        repeat(100) @(posedge clk);

        fork
            begin
                // 80 continuation frames: A1,B1..A40,B40, A/B last frame eop
                for(k=1;k<=40;k=k+1) begin
                    send_q5(16, {1'b0, (k==40), 4'd0, k[9:0]}, 13'h0A11, 40, 512+(k-1)*16);
                    send_q5(16, {1'b0, (k==40), 4'd0, k[9:0]}, 13'h0B22, 41, 512+(k-1)*16);
                end
                @(negedge clk);
                mac_tx_intf.tvalid=0;mac_tx_intf.tlast=0;mac_tx_intf.tkeep=0;mac_tx_intf.tdata=0;
            end
            begin
                wait(sfifo_full_seen==1);
                repeat(50) @(posedge clk);
                if(dm_done_cnt!=2) begin
                    $display("FAIL unexpected DMA writes during ID-empty stall: done=%0d",dm_done_cnt);
                    errors=errors+1;
                end
                $display("[%0t] ID FIFO empty stall: stall_cycles=%0d done=%0d sfifo_full=%0d",
                         $time,stall_cycles,dm_done_cnt,sfifo_full_seen);
                push_q5_id(2);
            end
        join

        // New flow C single frame uses id2
        send_q5(256, 16'hC000, 13'h0C33, 42, 0);
        @(negedge clk);
        mac_tx_intf.tvalid=0;mac_tx_intf.tlast=0;mac_tx_intf.tkeep=0;mac_tx_intf.tdata=0;

        wait(dm_done_cnt>=86);
        repeat(400) @(posedge clk);

        verify_head(0,1'b1,1'b1,3'b000,17'd1152,13'd0);
        verify_payload(0,40,1152);
        verify_head(1,1'b1,1'b1,3'b000,17'd1152,13'd1);
        verify_payload(1,41,1152);
        verify_head(2,1'b1,1'b1,3'b000,17'd256,13'd2);
        verify_payload(2,42,256);

        if(stall_cycles==0 || sfifo_full_seen==0) begin
            $display("FAIL exhaustion path not exercised: stall=%0d sfifo_full=%0d",
                     stall_cycles,sfifo_full_seen);
            errors=errors+1;
        end
        $display("[%0t] BUFID_EXHAUST done req=%0d done=%0d stall=%0d errors=%0d",
                 $time,dm_req_cnt,dm_done_cnt,stall_cycles,errors);
        if(errors==0&&dm_req_cnt==86&&dm_done_cnt==86)
            $display("Q5_BUFID_EXHAUST_PASS");
        else
            $display("Q5_BUFID_EXHAUST_FAIL errors=%0d req=%0d done=%0d",
                     errors,dm_req_cnt,dm_done_cnt);
        $finish;
    end
    initial begin
        #5000000;
        $display("TIMEOUT stall=%0d req=%0d done=%0d errors=%0d",
                 stall_cycles,dm_req_cnt,dm_done_cnt,errors);
        $finish;
    end
endmodule
