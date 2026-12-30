`timescale 1ns/1ps
// Verify dma_cache_manager q_waddr reset behavior:
//   - Q0 (ch=0): q_waddr resets to 0 after every packet -> saddr always 0
//   - Q5 (ch=2): q_waddr held across chunks, reset only on last chunk
module tb_dma_reset;
    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;

    reg [2:0]  ch = 3'd0;
    reg        rreq = 0, rbusy = 0;
    reg [63:0] raddr = 0;
    reg [31:0] rsize = 0;
    reg [127:0] rdata = 0;
    reg        rvalid = 0;
    reg        first_req = 0, last_req = 0;

    wire [4:0] tready;
    wire [4:0] sfifo_empty;
    reg  [4:0] sfifo_ren = 0;
    wire [24:0] sfifo_rdata [0:4];
    wire [127:0] ram_rdata [0:4];
    reg  [11:0] ram_raddr [0:4];
    wire [63:0] clrw0_addr;
    wire clrw0_empty;

    dma_cache_manager #(.CH_NUM(5), .RAM_DEPTH(4096), .RAM_AW(12)) dut (
        .i_sys_clk(clk), .i_sys_rst(rst),
        .o_tready(tready),
        .i_ch(ch), .i5_last_req(last_req), .i5_first_req(first_req),
        .i_fdma_raddr(raddr), .i_fdma_rreq(rreq), .i_fdma_rsize(rsize),
        .i_fdma_rbusy(rbusy), .i_fdma_rdata(rdata), .i_fdma_rvalid(rvalid),
        .i_fdma_rready(1'b1),
        .i_clrw0_ren(1'b0), .o_clrw0_addr(clrw0_addr), .o_clrw0_empty(clrw0_empty),
        .o_sfifo_empty(sfifo_empty), .i_sfifo_ren(sfifo_ren),
        .o_sfifo_rdata(sfifo_rdata), .o_ram_rdata(ram_rdata), .i_ram_raddr(ram_raddr)
    );

    always @(posedge clk) begin
        if (!rst && dut.sfifo_wen[dut.lock_ch]) begin
            $display("[%0t] PUSH ch%0d: saddr=%0d dlen=%0d sop=%0d eop=%0d | q_waddr=%0d",
                $time, dut.lock_ch, dut.info[dut.lock_ch].saddr, dut.info[dut.lock_ch].dlen,
                dut.info[dut.lock_ch].sop, dut.info[dut.lock_ch].eop, dut.q_waddr[dut.lock_ch]);
        end
    end

    task automatic xfer(input integer nwords);
        integer i;
        begin
            @(negedge clk);
            rreq = 1;
            @(posedge clk);
            rbusy <= 1;
            @(posedge clk);
            rreq <= 0;
            repeat (4) @(posedge clk);
            for (i = 0; i < nwords; i = i + 1) begin
                @(negedge clk);
                rvalid = 1; rdata = 128'h0000000D;
            end
            @(negedge clk);
            rvalid = 0;
            repeat (2) @(posedge clk);
            rbusy <= 0;
            repeat (5) @(posedge clk);
        end
    endtask

    integer err = 0;
    task check_saddr(input integer exp);
        begin
            @(negedge clk);
            if (dut.info[dut.lock_ch].saddr !== exp || dut.q_waddr[dut.lock_ch] !== 0) begin
                $display("FAIL: ch%0d saddr=%0d (exp %0d) q_waddr=%0d (exp 0)",
                    dut.lock_ch, dut.info[dut.lock_ch].saddr, exp, dut.q_waddr[dut.lock_ch]);
                err = err + 1;
            end else
                $display("OK  : ch%0d saddr=%0d q_waddr reset", dut.lock_ch, exp);
        end
    endtask

    initial begin
        repeat (5) @(posedge clk);
        rst <= 0;
        repeat (2) @(posedge clk);

        $display("=== Q0: two packets, expect saddr=0 both, q_waddr reset each time ===");
        ch = 3'd0; first_req = 1; last_req = 0;
        xfer(8);  check_saddr(0);
        xfer(8);  check_saddr(0);

        $display("=== Q5: two chunks, expect saddr=0 then 8, q_waddr reset on last ===");
        ch = 3'd2;
        first_req = 1; last_req = 0;
        xfer(8);   // chunk 0
        @(negedge clk);
        if (dut.q_waddr[2] !== 8) begin $display("FAIL chunk0 hold q_waddr=%0d exp 8", dut.q_waddr[2]); err=err+1; end
        else $display("OK  : chunk0 q_waddr=%0d (held)", dut.q_waddr[2]);
        first_req = 0; last_req = 1;
        xfer(8);   // last chunk
        check_saddr(8);

        $display("=== Q3 (ch=1): two packets ===");
        ch = 3'd1; first_req = 1; last_req = 0;
        xfer(8); check_saddr(0);
        xfer(8); check_saddr(0);

        $display(err == 0 ? "ALL PASS" : "HAS FAILURES");
        $finish;
    end
endmodule
