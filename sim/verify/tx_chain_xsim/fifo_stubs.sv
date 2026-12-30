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

// Simple stub for xpm_fifo_gen used only for the clrw0 FIFO in dma_cache_manager
module xpm_fifo_gen #(
    parameter FIFO_TYPE = "sync",
    parameter W_WIDTH = 32,
    parameter R_WIDTH = 32,
    parameter DEPTH = 16,
    parameter READ_MODE = "fwft",
    parameter FIFO_MEMORY_TYPE = "distributed",
    parameter READ_LATENCY = 0,
    parameter PROG_FULL = 10,
    parameter PROG_EMPTY = 10
)(
    input i_reset_n,
    input i_wr_clk,
    input i_wr_en,
    input [W_WIDTH-1:0] i_din,
    input i_rd_clk,
    input i_rd_en,
    output [R_WIDTH-1:0] o_dout,
    output o_full,
    output o_empty,
    output o_prog_full,
    output o_prog_empty,
    output o_al_empty,
    output o_al_full,
    output [15:0] o_rd_count
);
    reg [W_WIDTH-1:0] mem [0:15];
    integer wp = 0, rp = 0, cnt = 0;
    assign o_dout = mem[rp % 16];
    assign o_empty = (cnt == 0);
    assign o_full = (cnt == 16);
    assign o_prog_full = 0;
    assign o_prog_empty = 0;
    assign o_al_empty = 0;
    assign o_al_full = 0;
    assign o_rd_count = cnt;
    always @(posedge i_wr_clk) begin
        if (!i_reset_n) begin wp <= 0; rp <= 0; cnt <= 0; end
        else begin
            if (i_wr_en) begin mem[wp % 16] <= i_din; wp <= wp + 1; end
            if (i_rd_en && cnt > 0) rp <= rp + 1;
            cnt <= cnt + (i_wr_en ? 1 : 0) - ((i_rd_en && cnt > 0) ? 1 : 0);
        end
    end
endmodule
