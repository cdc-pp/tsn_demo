`timescale 1ns/1ps
// Behavioral stand-in for xpm_ram_sdpram:
//  - READ_LATENCY_B == 0 : combinational (distributed, used by udp_tx_ctrl flow table)
//  - READ_LATENCY_B == 1 : registered output (block, used by dma_cache_manager data RAM)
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
    integer ini;
    initial for (ini = 0; ini < (1<<ADDR_WIDTH_A); ini = ini + 1) mem[ini] = '0;
    generate
        if (READ_LATENCY_B == 0) begin : g_lat0
            assign o_rddatab = mem[i_rdaddrb];
        end else begin : g_lat1
            logic [READ_DATA_WIDTH_B-1:0] q;
            always @(posedge i_rdclk) q <= mem[i_rdaddrb];
            assign o_rddatab = q;
        end
    endgenerate
    always @(posedge i_wrclk) begin
        if (i_wen) mem[i_wraddra] <= i_wrdataa;
    end
endmodule
