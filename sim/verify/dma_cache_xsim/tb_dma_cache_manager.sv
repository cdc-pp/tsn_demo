`timescale 1ns/1ps
// Standalone testbench for dma_cache_manager write-address behavior
module tb_dma_cache_manager;
    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 1;

    reg [2:0]  ch = 3'd2;
    reg        rreq = 0;
    reg        rbusy = 0;
    reg [63:0] raddr = 0;
    reg [31:0] rsize = 0;
    reg [127:0] rdata = 0;
    reg        rvalid = 0;
    wire       rready;
    reg        first_req = 0, last_req = 0;

    wire [4:0] tready;
    wire [4:0] sfifo_empty;
    reg  [4:0] sfifo_ren = 0;
    wire [24:0] sfifo_rdata [0:4];
    wire [127:0] ram_rdata [0:4];
    reg  [11:0] ram_raddr [0:4];

    logic [63:0] clrw0_addr;
    wire clrw0_empty;

    dma_cache_manager #(.CH_NUM(5), .RAM_DEPTH(4096), .RAM_AW(12)) dut (
        .i_sys_clk(clk),
        .i_sys_rst(rst),
        .o_tready(tready),
        .i_ch(ch),
        .i5_last_req(last_req),
        .i5_first_req(first_req),
        .i_fdma_raddr(raddr),
        .i_fdma_rreq(rreq),
        .i_fdma_rsize(rsize),
        .i_fdma_rbusy(rbusy),
        .i_fdma_rdata(rdata),
        .i_fdma_rvalid(rvalid),
        .i_fdma_rready(rready),
        .i_clrw0_ren(1'b0),
        .o_clrw0_addr(clrw0_addr),
        .o_clrw0_empty(clrw0_empty),
        .o_sfifo_empty(sfifo_empty),
        .i_sfifo_ren(sfifo_ren),
        .o_sfifo_rdata(sfifo_rdata),
        .o_ram_rdata(ram_rdata),
        .i_ram_raddr(ram_raddr)
    );

    integer k;
    initial begin
        for (k = 0; k < 5; k = k + 1) ram_raddr[k] = 0;
    end

    // push monitor
    always @(posedge clk) begin
        if (!rst && dut.sfifo_wen[2]) begin
            $display("[%0t] PUSH ch2: saddr=%0d dlen=%0d sop=%0d eop=%0d | q_waddr[2]=%0d lock_saddr[2]=%0d",
                $time, dut.info[2].saddr, dut.info[2].dlen, dut.info[2].sop, dut.info[2].eop,
                dut.q_waddr[2], dut.lock_saddr[2]);
        end
    end

    // emulate arbiter rreq (assert once, clear on rising rbusy) + axi_read_master (rbusy rises 1 cycle after rreq) + data
    task do_transfer(input integer nwords, input reg is_first, input reg is_last);
        integer i;
        begin
            @(negedge clk);
            first_req = is_first; last_req = is_last;
            rreq = 1;
            // cycle 1: manager S0->S1, axi_read_master raises rbusy at the same edge
            @(posedge clk);
            rbusy <= 1;
            @(posedge clk);
            rreq <= 0;   // arbiter sees dma_ack (rising rbusy) and clears rreq
            // wait a few cycles then stream data
            repeat (5) @(posedge clk);
            for (i = 0; i < nwords; i = i + 1) begin
                @(negedge clk);
                rvalid = 1;
                rdata = {32'hAAAA0000 + i, 32'hBBBB0000 + i, 32'hCCCC0000 + i, 32'hDDDD0000 + i};
            end
            @(negedge clk);
            rvalid = 0;
            repeat (2) @(posedge clk);
            rbusy <= 0;
            repeat (5) @(posedge clk);
            first_req = 0; last_req = 0;
        end
    endtask

    initial begin
        repeat (5) @(posedge clk);
        rst <= 0;
        repeat (2) @(posedge clk);
        $display("--- transfer 1: 8 words (chunk1) ---");
        do_transfer(8, 1, 0);
        $display("after t1: q_waddr[2]=%0d lock_saddr[2]=%0d sfifo_empty=%b", dut.q_waddr[2], dut.lock_saddr[2], sfifo_empty[2]);
        // pop sfifo entry
        @(negedge clk); sfifo_ren[2] = 1; @(negedge clk); sfifo_ren[2] = 0;
        $display("--- transfer 2: 8 words (chunk2) ---");
        do_transfer(8, 0, 0);
        $display("after t2: q_waddr[2]=%0d lock_saddr[2]=%0d sfifo_empty=%b", dut.q_waddr[2], dut.lock_saddr[2], sfifo_empty[2]);
        // read first few words of ram for channel 2 at addresses 0..15
        for (k = 0; k < 16; k = k + 1) begin
            ram_raddr[2] = k;
            @(posedge clk); @(negedge clk);
            $display("ram2[%0d] = %032h", k, ram_rdata[2]);
        end
        $finish;
    end
endmodule
