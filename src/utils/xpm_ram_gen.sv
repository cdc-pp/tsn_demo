`timescale 1ns / 100ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 		
// Engineer: 		Deam
// 
// Create Date:     2024年1月31日  17:29:54  
// Design Name:     
// Module Name:     xpm_ram_gen 
// Project Name: 
// Target Devices: 
// Tool versions: 
// Description: 
//
// Dependencies: 
//
// Revision: 
// Revision 0.01 - File Created
// Additional Comments: 
//
//////////////////////////////////////////////////////////////////////////////////
module xpm_ram_gen #(
	parameter		RAM_STYLE		= "block" 			,//"auto", "block", "distributed", or "ultra"(sync);
	parameter		CLOCKING_MODE	= "common_clock"	,// "common_clock"  "independent_clock"
	parameter		WWIDTH			= 32				,
	parameter		RWIDTH			= 32				,
	parameter		DEPTH			= 2048				,
	parameter		SBYTE_WE		= 0					, // 
	parameter		ADDR_WIDTH_A 	= calc_width(DEPTH)+1 ,
	parameter		ADDR_WIDTH_B 	= calc_width(DEPTH*WWIDTH/RWIDTH) + 1
)(
	input							rst		,
	input							clka	,
	input	[WWIDTH/8-1:0]			wea		,
	input	[ADDR_WIDTH_A-1:0]		addra	,
	input	[WWIDTH-1:0]			dina	,	
	
	input							clkb	,
	input	[ADDR_WIDTH_B-1:0]		addrb	,
	output	[RWIDTH-1:0]			doutb	 
);


wire [WWIDTH/8-1:0] wr_mask = SBYTE_WE ? wea : {32{wea[0]}};

/* generate
	if( RAM_STYLE == "distributed") begin : GEN_DISRAM
//#################################################### ####################################################
xpm_memory_dpdistram #(
	.ADDR_WIDTH_A		(ADDR_WIDTH_A	), // DECIMAL
	.ADDR_WIDTH_B		(ADDR_WIDTH_B	), // DECIMAL
	.BYTE_WRITE_WIDTH_A	(8				), // DECIMAL
	.CLOCKING_MODE		(CLOCKING_MODE	), // String
	.MEMORY_INIT_FILE	("none"			), // String
	.MEMORY_INIT_PARAM	("0"			), // String
	.MEMORY_OPTIMIZATION("true"			), // String
	.MEMORY_SIZE		(WWIDTH * DEPTH	), // DECIMAL
	.MESSAGE_CONTROL	(0				), // DECIMAL
	.READ_DATA_WIDTH_A	(WWIDTH			), // DECIMAL
	.READ_DATA_WIDTH_B	(RWIDTH			), // DECIMAL
	.READ_LATENCY_A		(2				), // DECIMAL
	.READ_LATENCY_B		(2				), // DECIMAL
	.READ_RESET_VALUE_A	("0"			), // String
	.READ_RESET_VALUE_B	("0"			), // String
	.RST_MODE_A			("SYNC"			), // String
	.RST_MODE_B			("SYNC"			), // String
	.SIM_ASSERT_CHK		(0				), // DECIMAL; 0=disable simulation messages, 1=enable simulation messages
	.USE_EMBEDDED_CONSTRAINT(0			), // DECIMAL
	.USE_MEM_INIT		(1				), // DECIMAL
	.USE_MEM_INIT_MMI	(0				), // DECIMAL
	.WRITE_DATA_WIDTH_A (WWIDTH			)  // DECIMAL
) xpm_memory_dpdistram_inst (
	.douta				(douta			), // READ_DATA_WIDTH_A-bit output: Data output for port A read operations.
	.doutb				(doutb			), // READ_DATA_WIDTH_B-bit output: Data output for port B read operations.
	.addra				(addra			), // ADDR_WIDTH_A-bit input: Address for port A write and read operations.
	.addrb				(addrb			), // ADDR_WIDTH_B-bit input: Address for port B write and read operations.
	.clka 				(clka			), // 1-bit input: Clock signal for port A. Also clocks port B when parameter CLOCKING_MODE
	.clkb				(clkb			), // 1-bit input: Clock signal for port B when parameter CLOCKING_MODE is
	.dina				(dina			), // WRITE_DATA_WIDTH_A-bit input: Data input for port A write operations.
	.ena				(1'b1			), // 1-bit input: Memory enable signal for port A. Must be high on clock cycles when read
	.enb				(1'b1			), // 1-bit input: Memory enable signal for port B. Must be high on clock cycles when read
	.regcea				(1'b1			), // 1-bit input: Clock Enable for the last register stage on the output data path.
	.regceb				(1'b1			), // 1-bit input: Do not change from the provided value.
	.rsta				(1'b0			), // 1-bit input: Reset signal for the final port A output register stage. Synchronously
	.rstb				(rst			), // 1-bit input: Reset signal for the final port B output register stage. Synchronously
	.wea				(wr_mask		)  // WRITE_DATA_WIDTH_A/BYTE_WRITE_WIDTH_A-bit input: Write enable vector for port A input
);
//########################################################################################################
	end 
	else begin : GEN_BLOCK
//######################################################################################################## */
xpm_memory_sdpram #(
/* 	.ADDR_WIDTH_A		(ADDR_WIDTH_A	), // DECIMAL
	.ADDR_WIDTH_B		(ADDR_WIDTH_B	), // DECIMAL
	.AUTO_SLEEP_TIME	(0				), // DECIMAL
	.BYTE_WRITE_WIDTH_A	(SBYTE_WE ? 8 :WWIDTH), // DECIMAL
	// .CASCADE_HEIGHT		(0				), // DECIMAL
	.CLOCKING_MODE		(CLOCKING_MODE	), // String
	.ECC_MODE			("no_ecc"		), // String
	.MEMORY_INIT_FILE	("none"			), // String
	.MEMORY_INIT_PARAM	("0"			), // String
	.MEMORY_OPTIMIZATION("true"			), // String
	.MEMORY_PRIMITIVE	(RAM_STYLE		), // String
	.MEMORY_SIZE		(WWIDTH * DEPTH	), // DECIMAL
	.MESSAGE_CONTROL	(0				), // DECIMAL
	.WRITE_DATA_WIDTH_A	(WWIDTH			), // DECIMAL
	.READ_DATA_WIDTH_B	(RWIDTH			), // DECIMAL
	.READ_LATENCY_B		(2				), // DECIMAL
	.READ_RESET_VALUE_B	("0"			), // String
	.RST_MODE_A			("SYNC"			), // String
	.RST_MODE_B			("SYNC"			), // String
	.SIM_ASSERT_CHK		(0				), // DECIMAL; 0=disable simulation messages, 1=enable simulation messages
	.USE_MEM_INIT		(1				), // DECIMAL
	.USE_MEM_INIT_MMI	(0				), // DECIMAL
	.WAKEUP_TIME		("disable_sleep"), // String
	.USE_EMBEDDED_CONSTRAINT(0			),
	.WRITE_MODE_B		("read_first"	),
	.WRITE_PROTECT		(1				)  // DECIMAL
	 */

  // Common module parameters
  .MEMORY_SIZE             (WWIDTH * DEPTH	),	//positive integer
  .MEMORY_PRIMITIVE        (RAM_STYLE		),	//string; "auto", "distributed", "block" or "ultra";
  .CLOCKING_MODE           (CLOCKING_MODE	),  //string; "common_clock", "independent_clock" 
  .MEMORY_INIT_FILE        ("none"			),	//string; "none" or "<filename>.mem" 
  .MEMORY_INIT_PARAM       (""    			),	//string;
  .USE_MEM_INIT            (1				),	//integer; 0,1
  .WAKEUP_TIME             ("disable_sleep	"), //string; "disable_sleep" or "use_sleep_pin" 
  .MESSAGE_CONTROL         (0				),	//integer; 0,1
  .ECC_MODE                ("no_ecc"		),	//string; "no_ecc", "encode_only", "decode_only" or "both_encode_and_decode" 
  .AUTO_SLEEP_TIME         (0				),	//Do not Change
  .USE_EMBEDDED_CONSTRAINT (0				),	//integer: 0,1
  .MEMORY_OPTIMIZATION     ("true"			),	//string; "true", "false" 

  // Port A module parameters
  .WRITE_DATA_WIDTH_A      (WWIDTH			),	//positive integer
  .BYTE_WRITE_WIDTH_A      (SBYTE_WE ? 8 :WWIDTH	),	//integer; 8, 9, or WRITE_DATA_WIDTH_A value
  .ADDR_WIDTH_A            (ADDR_WIDTH_A	),	//positive integer

  // Port B module parameters
  .READ_DATA_WIDTH_B       (RWIDTH			),	//positive integer
  .ADDR_WIDTH_B            (ADDR_WIDTH_B	),	//positive integer
  .READ_RESET_VALUE_B      ("0"				),	//string
  .READ_LATENCY_B          (2				),	//non-negative integer
  .WRITE_MODE_B            ("read_first"	)	//string; "write_first", "read_first", "no_change" 
)xpm_memory_dprom_inst (
      .clka				(clka			),	// 1-bit input: Clock signal for port A. Also clocks port B when
      .wea				(wr_mask		),	// WRITE_DATA_WIDTH_A/BYTE_WRITE_WIDTH_A-bit input: Write enable vector
      .addra			(addra			),	// ADDR_WIDTH_A-bit input: Address for port A write operations.
      .dina				(dina			),	// WRITE_DATA_WIDTH_A-bit input: Data input for port A write operations.

      .clkb				(clkb			),	// 1-bit input: Clock signal for port B when parameter CLOCKING_MODE is
      .addrb			(addrb			),	// ADDR_WIDTH_B-bit input: Address for port B read operations.
      .doutb			(doutb			),	// READ_DATA_WIDTH_B-bit output: Data output for port B read operations.

      .dbiterrb			( 				),	// 1-bit output: Status signal to indicate double bit error occurrence
      .sbiterrb			( 				),	// 1-bit output: Status signal to indicate single bit error occurrence
      .ena				(1'b1			),	// 1-bit input: Memory enable signal for port A. Must be high on clock
      .enb				(1'b1			),	// 1-bit input: Memory enable signal for port B. Must be high on clock
      .injectdbiterra	(1'b0			),	// 1-bit input: Controls double bit error injection on input data when
      .injectsbiterra	(1'b0			),	// 1-bit input: Controls single bit error injection on input data when
      .regceb			(1'b1			),	// 1-bit input: Clock Enable for the last register stage on the output
      .sleep			(1'b0			),	// 1-bit input: sleep signal to enable the dynamic power saving feature.
      .rstb				(rst			) 	// 1-bit input: Reset signal for the final port B output register stage.
);
/* end
//########################################################################################################
endgenerate  */
	
function integer calc_width(input integer num);
	reg [31:0] t;
	begin
		calc_width = 0;
		t 		   = num;
		while(t > 0) begin
			t = t >> 1 ;
			calc_width = calc_width + 1;
		end
		calc_width = calc_width - 1;
	end
endfunction
	
endmodule
