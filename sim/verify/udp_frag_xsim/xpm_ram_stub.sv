`timescale 1ns/1ps
// Behavioral stand-in for xpm_ram_sdpram (only what udp_tx_ctrl needs:
// distributed RAM, read latency 0, single write port).
module xpm_ram_sdpram#(
    parameter VIVADO_VERSION   = "2022.2",
    parameter ADDR_WIDTH_A     = 6,
    parameter ADDR_WIDTH_B     = 6,
    parameter CLOCKING_MODE    = "common_clock",
    parameter MEMORY_PRIMITIVE = "distributed",
    parameter READ_DATA_WIDTH_B= 32,
    parameter READ_LATENCY_B   = 0,
    parameter WRITE_DATA_WIDTH_A = 32,
    parameter WRITE_MODE_B     = "read_first"
)(
    input  i_wrclk,
    input  i_wen,
    input  i_ena,
    input  [ADDR_WIDTH_A-1:0] i_wraddra,
    input  [WRITE_DATA_WIDTH_A-1:0] i_wrdataa,
    input  i_rdclk,
    input  i_enb,
    input  [ADDR_WIDTH_B-1:0] i_rdaddrb,
    output [READ_DATA_WIDTH_B-1:0] o_rddatab
);
    logic [WRITE_DATA_WIDTH_A-1:0] mem [0:(1<<ADDR_WIDTH_A)-1];
    assign o_rddatab = mem[i_rdaddrb];
    always @(posedge i_wrclk) begin
        if (i_wen) mem[i_wraddra] <= i_wrdataa;
    end
endmodule
