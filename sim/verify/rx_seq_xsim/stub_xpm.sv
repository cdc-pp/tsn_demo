`timescale 1ns/1ps
// Behavioral stubs for XPM FIFO / RAM primitives used by MAC TX-path modules.
// Clocks are assumed synchronous (wr_clk == rd_clk in the testbench).

module xpm_fifo_sync #(
    parameter FIFO_MEMORY_TYPE = "auto",
    parameter ECC_MODE = "no_ecc",
    parameter FIFO_WRITE_DEPTH = 2048,
    parameter WRITE_DATA_WIDTH = 32,
    parameter READ_DATA_WIDTH = 32,
    parameter WR_DATA_COUNT_WIDTH = 8,
    parameter RD_DATA_COUNT_WIDTH = 8,
    parameter PROG_FULL_THRESH = 10,
    parameter PROG_EMPTY_THRESH = 10,
    parameter USE_ADV_FEATURES = "0707",
    parameter READ_MODE = "std",
    parameter FIFO_READ_LATENCY = 0,
    parameter DOUT_RESET_VALUE = "0",
    parameter FULL_RESET_VALUE = 0,
    parameter WAKEUP_TIME = 0
)(
    input  sleep,
    input  rst,
    input  wr_clk,
    input  wr_en,
    input  [WRITE_DATA_WIDTH-1:0] din,
    output full,
    output overflow,
    output prog_full,
    output [WR_DATA_COUNT_WIDTH-1:0] wr_data_count,
    output almost_full,
    output wr_ack,
    output wr_rst_busy,
    input  rd_en,
    output [READ_DATA_WIDTH-1:0] dout,
    output empty,
    output prog_empty,
    output [RD_DATA_COUNT_WIDTH-1:0] rd_data_count,
    output almost_empty,
    output data_valid,
    output underflow,
    output rd_rst_busy,
    input  injectsbiterr,
    input  injectdbiterr,
    output sbiterr,
    output dbiterr
);
    localparam integer DEPTH = FIFO_WRITE_DEPTH;
    reg [WRITE_DATA_WIDTH-1:0] mem [0:DEPTH-1];
    integer wp = 0, rp = 0, cnt = 0;
    reg [READ_DATA_WIDTH-1:0] dout_r = 0;
    wire do_wr = wr_en && (cnt < DEPTH);
    wire do_rd = rd_en && (cnt > 0);

    assign dout = (READ_MODE == "fwft") ? mem[rp] : dout_r;
    assign empty = (cnt == 0);
    assign full  = (cnt >= DEPTH);
    assign prog_full  = (cnt >= PROG_FULL_THRESH);
    assign prog_empty = (cnt <= PROG_EMPTY_THRESH);
    assign almost_full  = prog_full;
    assign almost_empty = prog_empty;
    assign wr_data_count = cnt;
    assign rd_data_count = cnt;
    assign overflow = 0; assign underflow = 0; assign wr_ack = 0;
    assign wr_rst_busy = 0; assign rd_rst_busy = 0;
    assign data_valid = (READ_MODE != "fwft") && (cnt > 0);
    assign sbiterr = 0; assign dbiterr = 0;

    always @(posedge wr_clk) begin
        if (rst) begin
            wp <= 0; rp <= 0; cnt <= 0; dout_r <= 0;
        end else begin
            if (do_wr) begin
                mem[wp] <= din;
                wp <= (wp == DEPTH-1) ? 0 : wp + 1;
            end
            if (READ_MODE != "fwft" && do_rd) begin
                dout_r <= mem[rp];
            end
            if (do_rd) rp <= (rp == DEPTH-1) ? 0 : rp + 1;
            if (do_wr && !do_rd) cnt <= cnt + 1;
            else if (!do_wr && do_rd) cnt <= cnt - 1;
        end
    end
endmodule

module xpm_fifo_async #(
    parameter FIFO_MEMORY_TYPE = "auto",
    parameter ECC_MODE = "no_ecc",
    parameter FIFO_WRITE_DEPTH = 2048,
    parameter WRITE_DATA_WIDTH = 32,
    parameter READ_DATA_WIDTH = 32,
    parameter WR_DATA_COUNT_WIDTH = 8,
    parameter RD_DATA_COUNT_WIDTH = 8,
    parameter PROG_FULL_THRESH = 10,
    parameter PROG_EMPTY_THRESH = 10,
    parameter USE_ADV_FEATURES = "0707",
    parameter READ_MODE = "std",
    parameter FIFO_READ_LATENCY = 0,
    parameter DOUT_RESET_VALUE = "0",
    parameter FULL_RESET_VALUE = 0,
    parameter RELATED_CLOCKS = 0,
    parameter CDC_SYNC_STAGES = 2,
    parameter WAKEUP_TIME = 0
)(
    input  sleep,
    input  rst,
    input  wr_clk,
    input  rd_clk,
    input  wr_en,
    input  [WRITE_DATA_WIDTH-1:0] din,
    output full,
    output overflow,
    output prog_full,
    output [WR_DATA_COUNT_WIDTH-1:0] wr_data_count,
    output almost_full,
    output wr_ack,
    output wr_rst_busy,
    input  rd_en,
    output [READ_DATA_WIDTH-1:0] dout,
    output empty,
    output prog_empty,
    output [RD_DATA_COUNT_WIDTH-1:0] rd_data_count,
    output almost_empty,
    output data_valid,
    output underflow,
    output rd_rst_busy,
    input  injectsbiterr,
    input  injectdbiterr,
    output sbiterr,
    output dbiterr
);
    localparam integer DEPTH = FIFO_WRITE_DEPTH;
    reg [WRITE_DATA_WIDTH-1:0] mem [0:DEPTH-1];
    integer wp = 0, rp = 0, cnt = 0;
    reg [READ_DATA_WIDTH-1:0] dout_r = 0;
    wire do_wr = wr_en && (cnt < DEPTH);
    wire do_rd = rd_en && (cnt > 0);

    assign dout = (READ_MODE == "fwft") ? mem[rp] : dout_r;
    assign empty = (cnt == 0);
    assign full  = (cnt >= DEPTH);
    assign prog_full  = (cnt >= PROG_FULL_THRESH);
    assign prog_empty = (cnt <= PROG_EMPTY_THRESH);
    assign almost_full  = prog_full;
    assign almost_empty = prog_empty;
    assign wr_data_count = cnt;
    assign rd_data_count = cnt;
    assign overflow = 0; assign underflow = 0; assign wr_ack = 0;
    assign wr_rst_busy = 0; assign rd_rst_busy = 0;
    assign data_valid = (READ_MODE != "fwft") && (cnt > 0);
    assign sbiterr = 0; assign dbiterr = 0;

    // synchronous clocks assumed; use wr_clk for both sides
    always @(posedge wr_clk) begin
        if (rst) begin
            wp <= 0; rp <= 0; cnt <= 0; dout_r <= 0;
        end else begin
            if (do_wr) begin
                mem[wp] <= din;
                wp <= (wp == DEPTH-1) ? 0 : wp + 1;
            end
            if (READ_MODE != "fwft" && do_rd) begin
                dout_r <= mem[rp];
            end
            if (do_rd) rp <= (rp == DEPTH-1) ? 0 : rp + 1;
            if (do_wr && !do_rd) cnt <= cnt + 1;
            else if (!do_wr && do_rd) cnt <= cnt - 1;
        end
    end
endmodule

module xpm_memory_sdpram #(
    parameter MEMORY_SIZE = 2048,
    parameter MEMORY_PRIMITIVE = "block",
    parameter CLOCKING_MODE = "common_clock",
    parameter ECC_MODE = "no_ecc",
    parameter MEMORY_INIT_FILE = "none",
    parameter MEMORY_INIT_PARAM = "0",
    parameter USE_MEM_INIT = 1,
    parameter USE_MEM_INIT_MMI = 0,
    parameter WAKEUP_TIME = "disable_sleep",
    parameter AUTO_SLEEP_TIME = 0,
    parameter MESSAGE_CONTROL = 0,
    parameter USE_EMBEDDED_CONSTRAINT = 0,
    parameter MEMORY_OPTIMIZATION = "true",
    parameter WRITE_DATA_WIDTH_A = 32,
    parameter BYTE_WRITE_WIDTH_A = 32,
    parameter ADDR_WIDTH_A = 6,
    parameter READ_DATA_WIDTH_B = 32,
    parameter ADDR_WIDTH_B = 6,
    parameter READ_RESET_VALUE_B = "0",
    parameter READ_LATENCY_B = 1,
    parameter WRITE_MODE_B = "read_first",
    parameter CASCADE_HEIGHT = 0,
    parameter WRITE_PROTECT = 1,
    parameter SIM_ASSERT_CHK = 0
)(
    input  clka,
    input  [WRITE_DATA_WIDTH_A-1:0] wea,
    input  [ADDR_WIDTH_A-1:0] addra,
    input  [WRITE_DATA_WIDTH_A-1:0] dina,
    input  clkb,
    input  [ADDR_WIDTH_B-1:0] addrb,
    output [READ_DATA_WIDTH_B-1:0] doutb,
    output dbiterrb,
    output sbiterrb,
    input  ena,
    input  enb,
    input  injectdbiterra,
    input  injectsbiterra,
    input  regceb,
    input  sleep,
    input  rstb
);
    reg [WRITE_DATA_WIDTH_A-1:0] mem [0:(1<<ADDR_WIDTH_A)-1];
    integer ii;
    initial for (ii = 0; ii < (1<<ADDR_WIDTH_A); ii = ii + 1) mem[ii] = 0;
    assign dbiterrb = 0; assign sbiterrb = 0;

    always @(posedge clka) if (ena) begin
        if (BYTE_WRITE_WIDTH_A == 8) begin
            for (ii = 0; ii < WRITE_DATA_WIDTH_A/8; ii = ii + 1)
                if (wea[ii]) mem[addra][ii*8 +: 8] <= dina[ii*8 +: 8];
        end else if (wea[0]) begin
            mem[addra] <= dina;
        end
    end

    generate
        if (READ_LATENCY_B == 0) begin : g_r0
            assign doutb = mem[addrb];
        end else begin : g_r1
            reg [READ_DATA_WIDTH_B-1:0] dout_r;
            integer k;
            always @(posedge clkb) begin
                if (rstb) dout_r <= 0;
                else if (enb) dout_r <= mem[addrb];
            end
            assign doutb = dout_r;
        end
    endgenerate
endmodule

module xpm_memory_dpdistram #(
    parameter MEMORY_SIZE = 2048,
    parameter MEMORY_PRIMITIVE = "distributed",
    parameter CLOCKING_MODE = "common_clock",
    parameter ECC_MODE = "no_ecc",
    parameter MEMORY_INIT_FILE = "none",
    parameter MEMORY_INIT_PARAM = "0",
    parameter USE_MEM_INIT = 1,
    parameter USE_MEM_INIT_MMI = 0,
    parameter MEMORY_OPTIMIZATION = "true",
    parameter MESSAGE_CONTROL = 0,
    parameter USE_EMBEDDED_CONSTRAINT = 0,
    parameter ADDR_WIDTH_A = 6,
    parameter ADDR_WIDTH_B = 6,
    parameter BYTE_WRITE_WIDTH_A = 8,
    parameter WRITE_DATA_WIDTH_A = 32,
    parameter READ_DATA_WIDTH_A = 32,
    parameter READ_DATA_WIDTH_B = 32,
    parameter READ_LATENCY_A = 0,
    parameter READ_LATENCY_B = 0,
    parameter READ_RESET_VALUE_A = "0",
    parameter READ_RESET_VALUE_B = "0",
    parameter SIM_ASSERT_CHK = 0
)(
    output [READ_DATA_WIDTH_A-1:0] douta,
    output [READ_DATA_WIDTH_B-1:0] doutb,
    input  [ADDR_WIDTH_A-1:0] addra,
    input  [ADDR_WIDTH_B-1:0] addrb,
    input  clka,
    input  clkb,
    input  [WRITE_DATA_WIDTH_A-1:0] dina,
    input  ena,
    input  enb,
    input  regcea,
    input  regceb,
    input  rsta,
    input  rstb,
    input  [WRITE_DATA_WIDTH_A-1:0] wea
);
    reg [WRITE_DATA_WIDTH_A-1:0] mem [0:(1<<ADDR_WIDTH_A)-1];
    integer ii;
    initial for (ii = 0; ii < (1<<ADDR_WIDTH_A); ii = ii + 1) mem[ii] = 0;
    assign douta = ena ? mem[addra] : {READ_DATA_WIDTH_A{1'b0}};
    assign doutb = enb ? mem[addrb] : {READ_DATA_WIDTH_B{1'b0}};
    always @(posedge clka) if (ena) begin
        if (BYTE_WRITE_WIDTH_A == 8) begin
            for (ii = 0; ii < WRITE_DATA_WIDTH_A/8; ii = ii + 1)
                if (wea[ii]) mem[addra][ii*8 +: 8] <= dina[ii*8 +: 8];
        end else if (wea[0]) begin
            mem[addra] <= dina;
        end
    end
endmodule

module xpm_memory_tdpram #(
    parameter MEMORY_SIZE = 2048,
    parameter MEMORY_PRIMITIVE = "block",
    parameter CLOCKING_MODE = "common_clock",
    parameter ECC_MODE = "no_ecc",
    parameter MEMORY_INIT_FILE = "none",
    parameter MEMORY_INIT_PARAM = "0",
    parameter USE_MEM_INIT = 1,
    parameter WAKEUP_TIME = "disable_sleep",
    parameter AUTO_SLEEP_TIME = 0,
    parameter MESSAGE_CONTROL = 0,
    parameter USE_EMBEDDED_CONSTRAINT = 0,
    parameter MEMORY_OPTIMIZATION = "true",
    parameter WRITE_DATA_WIDTH_A = 32,
    parameter READ_DATA_WIDTH_A = 32,
    parameter BYTE_WRITE_WIDTH_A = 32,
    parameter ADDR_WIDTH_A = 6,
    parameter READ_LATENCY_A = 1,
    parameter WRITE_MODE_A = "read_first",
    parameter READ_RESET_VALUE_A = "0",
    parameter WRITE_DATA_WIDTH_B = 32,
    parameter READ_DATA_WIDTH_B = 32,
    parameter BYTE_WRITE_WIDTH_B = 32,
    parameter ADDR_WIDTH_B = 6,
    parameter READ_LATENCY_B = 1,
    parameter WRITE_MODE_B = "read_first",
    parameter READ_RESET_VALUE_B = "0"
)(
    input  clka,
    input  rsta,
    input  wea,
    input  [ADDR_WIDTH_A-1:0] addra,
    input  [WRITE_DATA_WIDTH_A-1:0] dina,
    output [READ_DATA_WIDTH_A-1:0] douta,
    input  ena,
    input  injectdbiterra,
    input  injectsbiterra,
    output dbiterra,
    output sbiterra,
    input  regcea,
    input  clkb,
    input  rstb,
    input  web,
    input  [ADDR_WIDTH_B-1:0] addrb,
    input  [WRITE_DATA_WIDTH_B-1:0] dinb,
    output [READ_DATA_WIDTH_B-1:0] doutb,
    input  enb,
    input  injectdbiterrb,
    input  injectsbiterrb,
    output dbiterrb,
    output sbiterrb,
    input  regceb,
    input  sleep
);
    reg [WRITE_DATA_WIDTH_A-1:0] mem [0:(1<<ADDR_WIDTH_A)-1];
    reg [READ_DATA_WIDTH_A-1:0] douta_r = 0;
    reg [READ_DATA_WIDTH_B-1:0] doutb_r = 0;
    integer ii;
    initial for (ii = 0; ii < (1<<ADDR_WIDTH_A); ii = ii + 1) mem[ii] = 0;
    assign dbiterra = 0; assign sbiterra = 0; assign dbiterrb = 0; assign sbiterrb = 0;
    assign douta = (READ_LATENCY_A == 0) ? mem[addra] : douta_r;
    assign doutb = (READ_LATENCY_B == 0) ? mem[addrb] : doutb_r;

    always @(posedge clka) begin
        if (rsta) douta_r <= 0;
        else if (ena) begin
            if (READ_LATENCY_A > 0) douta_r <= mem[addra];
            if (wea) mem[addra] <= dina;
        end
    end
    always @(posedge clkb) begin
        if (rstb) doutb_r <= 0;
        else if (enb) begin
            if (READ_LATENCY_B > 0) doutb_r <= mem[addrb];
            if (web) mem[addrb] <= dinb;
        end
    end
endmodule

module axis_fifo_mod(
    output wr_rst_busy,
    output rd_rst_busy,
    input  s_aclk,
    input  s_aresetn,
    input  s_axis_tvalid,
    output s_axis_tready,
    input  [63:0] s_axis_tdata,
    input  [7:0]  s_axis_tkeep,
    input         s_axis_tlast,
    input  [10:0] s_axis_tuser,
    output m_axis_tvalid,
    input  m_axis_tready,
    output [63:0] m_axis_tdata,
    output [7:0]  m_axis_tkeep,
    output        m_axis_tlast,
    output [10:0] m_axis_tuser,
    output        axis_prog_full,
    output        axis_prog_empty
);
    localparam DEPTH = 4096;
    reg [83:0] mem [0:DEPTH-1];
    integer wp = 0, rp = 0, cnt = 0;
    wire do_wr = s_axis_tvalid && (cnt < DEPTH);
    wire do_rd = m_axis_tvalid && m_axis_tready;
    assign s_axis_tready = (cnt < DEPTH);
    assign m_axis_tvalid = (cnt > 0);
    assign m_axis_tdata  = mem[rp][63:0];
    assign m_axis_tkeep  = mem[rp][71:64];
    assign m_axis_tlast  = mem[rp][72];
    assign m_axis_tuser  = mem[rp][83:73];
    assign axis_prog_full  = (cnt >= DEPTH-256);
    assign axis_prog_empty = (cnt <= 16);
    assign wr_rst_busy = 0; assign rd_rst_busy = 0;
    always @(posedge s_aclk) begin
        if (!s_aresetn) begin
            wp <= 0; rp <= 0; cnt <= 0;
        end else begin
            if (do_wr) begin
                mem[wp] <= {s_axis_tuser, s_axis_tlast, s_axis_tkeep, s_axis_tdata};
                wp <= (wp == DEPTH-1) ? 0 : wp + 1;
            end
            if (do_rd) rp <= (rp == DEPTH-1) ? 0 : rp + 1;
            if (do_wr && !do_rd) cnt <= cnt + 1;
            else if (!do_wr && do_rd) cnt <= cnt - 1;
        end
    end
endmodule
