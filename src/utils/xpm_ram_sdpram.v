`timescale 1ns / 100ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 		 
// Engineer: 		CHY
// 
// Create Date:     2024年9月11日  10:49:04  
// Design Name:     
// Module Name:     xpm_memory_spram 
// Project Name: 
// Target Devices: 
// Tool versions: 
// Description: 
//
// Dependencies:
/*
xpm_ram_sdpram#(
    .VIVADO_VERSION         ("2017.4"      ),//"2017.4"
    .ADDR_WIDTH_A           (6             ),//Range: 1 - 20. Default value = 6.
    .ADDR_WIDTH_B           (6             ),//Range: 1 - 20. Default value = 6.
    .CLOCKING_MODE          ("common_clock"),//Allowed values: common_clock, independent_clock. Default value = common_clock.
    .MEMORY_PRIMITIVE       ("auto"        ),//Allowed values: auto, block, distributed, ultra. Default value = auto.
    .READ_DATA_WIDTH_B      (32            ),//Range: 1 - 4608. Default value = 32.
    .READ_LATENCY_B         (2             ),//Range: 0 - 100. Default value = 2.
    .WRITE_DATA_WIDTH_A     (32            ),//Range: 1 - 4608. Default value = 32.
    .WRITE_MODE_B           ("read_first"  ) //Allowed values: read_first, no_change, write_first. Default value = read_first.
   
)u_xpm_ram_sdpram(
    .i_wrclk               (),
    .i_ena                 (),
    .i_wen                 (),
    .i_wraddra             (),
    .i_wrdataa             (),
    .i_rdclk               (),
    .i_enb                 (),
    .i_rdaddrb             (),
    .o_rddatab             ()
);
*/

module xpm_ram_sdpram#(
    parameter                                   VIVADO_VERSION      = "2017.4"      ,//"2017.4"
    parameter                                   ADDR_WIDTH_A        = 6             ,//Range: 1 - 20. Default value = 6.
    parameter                                   ADDR_WIDTH_B        = 6             ,//Range: 1 - 20. Default value = 6.
    parameter                                   CLOCKING_MODE       = "common_clock",//Allowed values: common_clock, independent_clock. Default value = common_clock.
    parameter                                   MEMORY_PRIMITIVE    = "auto"        ,//Allowed values: auto, block, distributed, ultra. Default value = auto.
    parameter                                   READ_DATA_WIDTH_B   = 32            ,//Range: 1 - 4608. Default value = 32.
    parameter                                   READ_LATENCY_B      = 2             ,//Range: 0 - 100. Default value = 2.
    parameter                                   WRITE_DATA_WIDTH_A  = 32            ,//Range: 1 - 4608. Default value = 32.
    parameter                                   WRITE_MODE_B        = "read_first"   //Allowed values: read_first, no_change, write_first. Default value = read_first.
   
)(
    input                                       i_wrclk                             ,
    input                                       i_wen                               ,
    input                                       i_ena                               ,
    input   [ADDR_WIDTH_A-1:0]                  i_wraddra                           ,
    input   [WRITE_DATA_WIDTH_A-1:0]            i_wrdataa                           ,
    input                                       i_rdclk                             ,
    input                                       i_enb                               ,
    input   [ADDR_WIDTH_B-1:0]                  i_rdaddrb                           ,
    output  [READ_DATA_WIDTH_B-1:0]             o_rddatab                       
);
generate
    if(VIVADO_VERSION == "2017.4") begin 
        xpm_memory_sdpram #(
            .ADDR_WIDTH_A         (ADDR_WIDTH_A),// DECIMAL
            .ADDR_WIDTH_B         (ADDR_WIDTH_B),// DECIMAL
            .AUTO_SLEEP_TIME      (0),// DECIMAL
            .BYTE_WRITE_WIDTH_A   (WRITE_DATA_WIDTH_A),// DECIMAL
            .CLOCKING_MODE        (CLOCKING_MODE),// String
            .ECC_MODE             ("no_ecc"),// String
            .MEMORY_INIT_FILE     ("none"),// String
            .MEMORY_INIT_PARAM    ("0"),// String
            .MEMORY_OPTIMIZATION  ("true"),// String
            .MEMORY_PRIMITIVE     (MEMORY_PRIMITIVE),// String
            .MEMORY_SIZE          (WRITE_DATA_WIDTH_A*(1<<ADDR_WIDTH_A)),             // DECIMAL
            .MESSAGE_CONTROL      (0),// DECIMAL
            .READ_DATA_WIDTH_B    (READ_DATA_WIDTH_B),// DECIMAL
            .READ_LATENCY_B       (READ_LATENCY_B),// DECIMAL
            .READ_RESET_VALUE_B   ("0"),// String
            // .RST_MODE_A           ("SYNC"),// String
            // .RST_MODE_B           ("SYNC"),// String
            .USE_EMBEDDED_CONSTRAINT(0),// DECIMAL
            .USE_MEM_INIT         (1),// DECIMAL
            .WAKEUP_TIME          ("disable_sleep"),// String
            .WRITE_DATA_WIDTH_A   (WRITE_DATA_WIDTH_A),// DECIMAL
            .WRITE_MODE_B         (WRITE_MODE_B)// String
         )
         xpm_memory_sdpram_inst (
            .dbiterrb(    ),             // 1-bit output: Status signal to indicate double bit error occurrence
                                         // on the data output of port B.
      
            .doutb(o_rddatab),           // READ_DATA_WIDTH_B-bit output: Data output for port B read operations.
            .sbiterrb(    ),             // 1-bit output: Status signal to indicate single bit error occurrence
                                         // on the data output of port B.
      
            .addra(i_wraddra),           // ADDR_WIDTH_A-bit input: Address for port A write operations.
            .addrb(i_rdaddrb),           // ADDR_WIDTH_B-bit input: Address for port B read operations.
            .clka(i_wrclk),              // 1-bit input: Clock signal for port A. Also clocks port B when
                                         // parameter CLOCKING_MODE is "common_clock".
      
            .clkb(i_rdclk),              // 1-bit input: Clock signal for port B when parameter CLOCKING_MODE is
                                         // "independent_clock". Unused when parameter CLOCKING_MODE is
                                         // "common_clock".
      
            .dina(i_wrdataa),                     // WRITE_DATA_WIDTH_A-bit input: Data input for port A write operations.
            .ena(i_ena),                       // 1-bit input: Memory enable signal for port A. Must be high on clock
                                             // cycles when write operations are initiated. Pipelined internally.
      
            .enb(i_enb),                       // 1-bit input: Memory enable signal for port B. Must be high on clock
                                             // cycles when read operations are initiated. Pipelined internally.
      
            .injectdbiterra(0), // 1-bit input: Controls double bit error injection on input data when
                                             // ECC enabled (Error injection capability is not available in
                                             // "decode_only" mode).
      
            .injectsbiterra(0), // 1-bit input: Controls single bit error injection on input data when
                                             // ECC enabled (Error injection capability is not available in
                                             // "decode_only" mode).
      
            .regceb(1),                 // 1-bit input: Clock Enable for the last register stage on the output
                                             // data path.
      
            .rstb(0),                     // 1-bit input: Reset signal for the final port B output register stage.
                                             // Synchronously resets output port doutb to the value specified by
                                             // parameter READ_RESET_VALUE_B.
      
            .sleep(0),                   // 1-bit input: sleep signal to enable the dynamic power saving feature.
            .wea(i_wen)                        // WRITE_DATA_WIDTH_A-bit input: Write enable vector for port A input
                                             // data port dina. 1 bit wide when word-wide writes are used. In
                                             // byte-wide write configurations, each bit controls the writing one
                                             // byte of dina to address addra. For example, to synchronously write
                                             // only bits [15-8] of dina when WRITE_DATA_WIDTH_A is 32, wea would be
                                             // 4'b0010.
      
         );
    end else begin 
        xpm_memory_sdpram #(
            .ADDR_WIDTH_A         (ADDR_WIDTH_A),// DECIMAL
            .ADDR_WIDTH_B         (ADDR_WIDTH_B),// DECIMAL
            .AUTO_SLEEP_TIME      (0),// DECIMAL
            .BYTE_WRITE_WIDTH_A   (WRITE_DATA_WIDTH_A),// DECIMAL
            .CLOCKING_MODE        (CLOCKING_MODE),// String
            .ECC_MODE             ("no_ecc"),// String
            .MEMORY_INIT_FILE     ("none"),// String
            .MEMORY_INIT_PARAM    ("0"),// String
            .MEMORY_OPTIMIZATION  ("true"),// String
            .MEMORY_PRIMITIVE     (MEMORY_PRIMITIVE),// String
            .MEMORY_SIZE          (WRITE_DATA_WIDTH_A*(1<<ADDR_WIDTH_A)),             // DECIMAL
            .MESSAGE_CONTROL      (0),// DECIMAL
            .READ_DATA_WIDTH_B    (READ_DATA_WIDTH_B),// DECIMAL
            .READ_LATENCY_B       (READ_LATENCY_B),// DECIMAL
            .READ_RESET_VALUE_B   ("0"),// String
            // .RST_MODE_A           ("SYNC"),// String
            // .RST_MODE_B           ("SYNC"),// String
            .USE_EMBEDDED_CONSTRAINT(0),// DECIMAL
            .USE_MEM_INIT         (1),// DECIMAL
            .WAKEUP_TIME          ("disable_sleep"),// String
            .WRITE_DATA_WIDTH_A   (WRITE_DATA_WIDTH_A),// DECIMAL
            .WRITE_MODE_B         (WRITE_MODE_B)// String
         )
         xpm_memory_sdpram_inst (
            .dbiterrb(    ),             // 1-bit output: Status signal to indicate double bit error occurrence
                                         // on the data output of port B.
      
            .doutb(o_rddatab),           // READ_DATA_WIDTH_B-bit output: Data output for port B read operations.
            .sbiterrb(    ),             // 1-bit output: Status signal to indicate single bit error occurrence
                                         // on the data output of port B.
      
            .addra(i_wraddra),           // ADDR_WIDTH_A-bit input: Address for port A write operations.
            .addrb(i_rdaddrb),           // ADDR_WIDTH_B-bit input: Address for port B read operations.
            .clka(i_wrclk),              // 1-bit input: Clock signal for port A. Also clocks port B when
                                         // parameter CLOCKING_MODE is "common_clock".
      
            .clkb(i_rdclk),              // 1-bit input: Clock signal for port B when parameter CLOCKING_MODE is
                                         // "independent_clock". Unused when parameter CLOCKING_MODE is
                                         // "common_clock".
      
            .dina(i_wrdataa),                     // WRITE_DATA_WIDTH_A-bit input: Data input for port A write operations.
            .ena(i_ena),                       // 1-bit input: Memory enable signal for port A. Must be high on clock
                                             // cycles when write operations are initiated. Pipelined internally.
      
            .enb(i_enb),                       // 1-bit input: Memory enable signal for port B. Must be high on clock
                                             // cycles when read operations are initiated. Pipelined internally.
      
            .injectdbiterra(0), // 1-bit input: Controls double bit error injection on input data when
                                             // ECC enabled (Error injection capability is not available in
                                             // "decode_only" mode).
      
            .injectsbiterra(0), // 1-bit input: Controls single bit error injection on input data when
                                             // ECC enabled (Error injection capability is not available in
                                             // "decode_only" mode).
      
            .regceb(1),                 // 1-bit input: Clock Enable for the last register stage on the output
                                             // data path.
      
            .rstb(0),                     // 1-bit input: Reset signal for the final port B output register stage.
                                             // Synchronously resets output port doutb to the value specified by
                                             // parameter READ_RESET_VALUE_B.
      
            .sleep(0),                   // 1-bit input: sleep signal to enable the dynamic power saving feature.
            .wea(i_wen)                        // WRITE_DATA_WIDTH_A-bit input: Write enable vector for port A input
                                             // data port dina. 1 bit wide when word-wide writes are used. In
                                             // byte-wide write configurations, each bit controls the writing one
                                             // byte of dina to address addra. For example, to synchronously write
                                             // only bits [15-8] of dina when WRITE_DATA_WIDTH_A is 32, wea would be
                                             // 4'b0010.
      
         );
    end 
    
endgenerate

endmodule