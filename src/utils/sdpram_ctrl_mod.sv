`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/02/11 15:01:18
// Design Name:
// Module Name: sdpram_ctrl_mod
// Project Name:
// Target Devices:
// Tool Versions:
// Description:
//
// Dependencies:
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////


module sdpram_ctrl_mod #(
parameter       CLOCKING_MODE   = "common_clock",
parameter       RAM_STYLE       = "block",
parameter       WWIDTH          = 32,
parameter       RWIDTH          = 32,
parameter       DEPTH           = 2048,
parameter       SBYTE_WE        = 0,
parameter       READ_LATENCY_B  = 1,
//parameter       ADDR_WIDTH_A    = calc_width(DEPTH)+1 ,
//parameter       ADDR_WIDTH_B    = calc_width(DEPTH*WWIDTH/RWIDTH) + 1
parameter       ADDR_WIDTH_A    = $clog2(DEPTH) ,
parameter       ADDR_WIDTH_B    = $clog2(DEPTH*WWIDTH/RWIDTH)
)(
input                           rst ,
input                           clka,
input   [WWIDTH/8-1:0]          wea ,
input   [ADDR_WIDTH_A-1:0]      addra,
input   [WWIDTH-1:0]            dina,

input                           clkb,
input   [ADDR_WIDTH_B-1:0]      addrb,
output  [RWIDTH-1:0]            doutb
);

wire [WWIDTH/8-1:0] wr_mask = SBYTE_WE ? wea : {32{wea[0]}};

generate
if( RAM_STYLE == "distributed") begin : GEN_DISRAM
xpm_memory_dpdistram #(
    .ADDR_WIDTH_A                       (ADDR_WIDTH_A                   ),
    .ADDR_WIDTH_B                       (ADDR_WIDTH_B                   ),
    .BYTE_WRITE_WIDTH_A                 (8                              ),
    .CLOCKING_MODE                      (CLOCKING_MODE                  ),
    .MEMORY_INIT_FILE                   ("none"                         ),
    .MEMORY_INIT_PARAM                  ("0"                            ),
    .MEMORY_OPTIMIZATION                ("true"                         ),
    .MEMORY_SIZE                        (WWIDTH * DEPTH                 ),
    .MESSAGE_CONTROL                    (0                              ),
    .READ_DATA_WIDTH_A                  (WWIDTH                         ),
    .READ_DATA_WIDTH_B                  (RWIDTH                         ),
    .READ_LATENCY_A                     (0                              ),
    .READ_LATENCY_B                     (0                              ),
    .READ_RESET_VALUE_A                 ("0"                            ),
    .READ_RESET_VALUE_B                 ("0"                            ),
    // .RST_MODE_A                         ("SYNC"                         ),
    // .RST_MODE_B                         ("SYNC"                         ),
    .SIM_ASSERT_CHK                     (0                              ),
    .USE_EMBEDDED_CONSTRAINT            (0                              ),
    .USE_MEM_INIT                       (1                              ),
    .USE_MEM_INIT_MMI                   (0                              ),
    .WRITE_DATA_WIDTH_A                 (WWIDTH                         )
) xpm_memory_dpdistram_inst (
    .douta                              (),
    .doutb                              (doutb                          ),
    .addra                              (addra                          ),
    .addrb                              (addrb                          ),
    .clka                               (clka                           ),
    .clkb                               (clkb                           ),
    .dina                               (dina                           ),
    .ena                                (1'b1                           ),
    .enb                                (1'b1                           ),
    .regcea                             (1'b1                           ),
    .regceb                             (1'b1                           ),
    .rsta                               (1'b0                           ),
    .rstb                               (rst                            ),
    .wea                                (wr_mask                        )
);
end
//########################################################################################################
else begin : GEN_BLOCK

xpm_memory_sdpram #(
    .MEMORY_SIZE                        (WWIDTH * DEPTH                 ),
    .MEMORY_PRIMITIVE                   (RAM_STYLE                      ),
    .CLOCKING_MODE                      (CLOCKING_MODE                  ),
    .ECC_MODE                           ("no_ecc"                       ),
    .MEMORY_INIT_FILE                   ("none"                         ),
    .MEMORY_INIT_PARAM                  ("0"                            ),
    .USE_MEM_INIT                       (1                              ),
    .WAKEUP_TIME                        ("disable_sleep"                ),
    .AUTO_SLEEP_TIME                    (0                              ),
    .MESSAGE_CONTROL                    (0                              ),
    .USE_EMBEDDED_CONSTRAINT            (0                              ),
    .MEMORY_OPTIMIZATION                ("true"                         ),

    .WRITE_DATA_WIDTH_A                 (WWIDTH                         ),
    .BYTE_WRITE_WIDTH_A                 (SBYTE_WE ? 8 :WWIDTH           ),      //BYTE_WRITE_WIDTH_A = WRITE_DATA_WIDTH_A,
    .ADDR_WIDTH_A                       (ADDR_WIDTH_A                   ),
    // .RST_MODE_A                         ("SYNC"                         ),

    .READ_DATA_WIDTH_B                  (RWIDTH                         ),
    .ADDR_WIDTH_B                       (ADDR_WIDTH_B                   ),
    .READ_RESET_VALUE_B                 ("0"                            ),
    .READ_LATENCY_B                     (READ_LATENCY_B                 ),
    .WRITE_MODE_B                       ("read_first"                   )
    // .RST_MODE_B                         ("SYNC"                         )
    //,
    //.CASCADE_HEIGHT                     (0                              ),
    //.SIM_ASSERT_CHK                     (0                              ),
    //.USE_MEM_INIT_MMI                   (0                              ),
    //.WRITE_PROTECT                      (1                              )
)xpm_memory_dprom_inst (
      .clka                             (clka                           ),
      .wea                              (wr_mask                        ),
      .addra                            (addra                          ),
      .dina                             (dina                           ),

      .clkb                             (clkb                           ),
      .addrb                            (addrb                          ),
      .doutb                            (doutb                          ),

      .dbiterrb                         (                               ),
      .sbiterrb                         (                               ),
      .ena                              (1'b1                           ),
      .enb                              (1'b1                           ),
      .injectdbiterra                   (1'b0                           ),
      .injectsbiterra                   (1'b0                           ),
      .regceb                           (1'b1                           ),
      .sleep                            (1'b0                           ),
      .rstb                             (rst                            )
);
end
endgenerate

function integer calc_width(input integer num);
    reg [31:0] t;
    begin
        calc_width = 0;
        t          = num;
        while(t > 0) begin
            t = t >> 1 ;
            calc_width = calc_width + 1;
        end
        calc_width = calc_width - 1;
    end
endfunction

endmodule
