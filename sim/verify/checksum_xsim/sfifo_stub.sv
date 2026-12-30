`timescale 1ns/1ps
// Simple FWFT synchronous FIFO stub for sfifo_w25_d16 (used by dma_cache_manager)
module sfifo_w25_d16(
    input            clk,
    input            rst,
    input  [24:0]    din,
    input            wr_en,
    input            rd_en,
    output [24:0]    dout,
    output           full,
    output           empty,
    output [3:0]     data_count
);
    reg [24:0] mem [0:15];
    integer wp = 0, rp = 0, cnt = 0;
    assign dout = mem[rp % 16];
    assign empty = (cnt == 0);
    assign full = (cnt == 16);
    assign data_count = cnt[3:0];
    always @(posedge clk) begin
        if (rst) begin
            wp <= 0; rp <= 0; cnt <= 0;
        end else begin
            if (wr_en) begin mem[wp % 16] <= din; wp <= wp + 1; end
            if (rd_en && cnt > 0) rp <= rp + 1;
            cnt <= cnt + (wr_en ? 1 : 0) - ((rd_en && cnt > 0) ? 1 : 0);
        end
    end
endmodule

