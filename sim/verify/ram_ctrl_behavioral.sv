`timescale 1ns / 1ps
// Behavioral dual-port RAM used ONLY for simulation verification.
// Replaces the XPM-based ram_ctrl_mod so the XPM library is not needed.
// This does not model the real state machine / sequential auto-increment
// write behavior; it writes at addra when wea[0] and reads at addrb with a
// 1-cycle read latency, matching the read-after-write intent the module relies
// on. All three module variants (orig / broken / opt) use the same model, so
// the ram_wren / decision-logic comparison stays fair.

module ram_ctrl_mod#(
	parameter CLOCKING_MODE   = "common_clock",
	parameter RAM_STYLE       = "block",
	parameter WWIDTH          = 32,
	parameter RWIDTH          = 32,
	parameter DEPTH           = 2048,
	parameter SBYTE_WE        = 0,
	parameter READ_LATENCY_B  = 1,
	parameter ADDR_WIDTH_A    = $clog2(DEPTH),
	parameter ADDR_WIDTH_B    = $clog2(DEPTH*WWIDTH/RWIDTH)
)(
	input                 rst ,
	input                 clka,
	input   [WWIDTH/8-1:0] wea ,
	input   [ADDR_WIDTH_A-1:0] addra,
	input   [WWIDTH-1:0]   dina,
	input                 clkb,
	input   [ADDR_WIDTH_B-1:0] addrb,
	output  [RWIDTH-1:0]   doutb
);
	reg [WWIDTH-1:0] mem [0:DEPTH-1];

	// write port (registered write, gated by first byte-enable bit)
	always @(posedge clka or posedge rst) begin
		if (rst)
			;
		else if (wea[0])
			mem[addra] = dina;
	end

	// read port: registered 1-cycle read latency, returns RAM[addrb]
	reg [RWIDTH-1:0] doutb_r;
	always @(posedge clkb or posedge rst) begin
		if (rst)
			doutb_r = {RWIDTH{1'b0}};
		else
			doutb_r = mem[addrb];
	end

	assign doutb = doutb_r;
endmodule