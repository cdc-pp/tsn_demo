`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: lkup_seqcnt
// Description:
//   Per-flow RX fragment sequence / message number validator.
//   UDP source port fields: {SOP, EOP, MsgSeq[3:0], FragSeq[9:0]}.
//   Table entry (16 bit): {discard, active, msg_seq[3:0], frag_seq[9:0]}.
//   Rules:
//     - A record is created by SOP=1; the expected next FragSeq is
//       (received FragSeq + 1). FragSeq is not required to be 0 on SOP.
//     - Continuation fragments must keep the same MsgSeq and have the
//       expected next FragSeq.
//     - Max 1024 fragments per message (FragSeq 0..1023, no wrap).
//       Fragment 1023 is only legal when EOP=1.
//     - After any error, the flow stays in discard state until the next
//       valid SOP=1 frame.
//////////////////////////////////////////////////////////////////////////////////

module lkup_seqcnt#(
    parameter                           RAM_DW                     = 16    ,
    parameter                           RAM_DP                     = 8192  )
(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,

    input [$clog2(RAM_DP)-1:0]          i_lkup_addr                ,
    input [3:0]                         i_lkup_msgseq              ,
    input [9:0]                         i_lkup_fragseq             ,
    input                               i_lkup_sop                 ,
    input                               i_lkup_eop                 ,
    input                               i_lkup_seqcnt_valid        ,

    output logic                        o_seq_cnt_err
);
typedef enum bit [1:0] {
    S0_INIT,
    S1_IDLE,
    S2_LKUP,
    S3_WRITE
} state_st;
state_st st;

localparam AW = $clog2(RAM_DP);

logic [AW-1:0]                          lkup_waddr;
logic [RAM_DW-1:0]                      lkup_wdata;
logic                                   lkup_wen;

// 分布式RAM为组合读(READ_LATENCY_B=0)：在S1_IDLE且有效时直接把地址切到
// i_lkup_addr，使本拍内即可完成查表/判决，并在下一个时钟沿寄存输出。
wire [AW-1:0]                           lkup_raddr = (st == S1_IDLE) ? i_lkup_addr : lkup_waddr;
logic [RAM_DW-1:0]                      lkup_seqcnt;

wire                                    entry_discard = lkup_seqcnt[15];
wire                                    entry_active  = lkup_seqcnt[14];
wire [3:0]                              entry_msgseq  = lkup_seqcnt[13:10];
wire [9:0]                              entry_fragseq = lkup_seqcnt[9:0];

// Only evaluate during the one-cycle lookup window; keep frame_ok quiet otherwise
wire                                    check_en = (st == S1_IDLE) && i_lkup_seqcnt_valid;
wire                                    sop_ok = check_en && i_lkup_sop &&
                                                   !((i_lkup_fragseq == 10'd1023) && (!i_lkup_eop));
wire                                    cont_ok = check_en && (!i_lkup_sop) && (!entry_discard) && entry_active &&
                                                   (i_lkup_msgseq == entry_msgseq) &&
                                                   (i_lkup_fragseq == entry_fragseq) &&
                                                   !((i_lkup_fragseq == 10'd1023) && (!i_lkup_eop));
wire                                    frame_ok = check_en && (sop_ok || cont_ok);

logic [15:0]                            next_entry = 16'd0;
always @(*) begin
    next_entry = 16'd0;
    if (check_en) begin
        if (sop_ok) begin
            if (i_lkup_eop)
                next_entry = {1'b0, 1'b0, i_lkup_msgseq, 10'd0}; // single-fragment message complete
            else
                next_entry = {1'b0, 1'b1, i_lkup_msgseq, i_lkup_fragseq + 10'd1}; // expect next FragSeq
        end else if (cont_ok) begin
            if (i_lkup_eop)
                next_entry = {1'b0, 1'b0, i_lkup_msgseq, 10'd0}; // message complete
            else
                next_entry = {1'b0, 1'b1, i_lkup_msgseq, i_lkup_fragseq + 10'd1};
        end else begin
            // Invalid fragment: discard this message until next valid SOP=1/FragSeq=0
            next_entry = {1'b1, 1'b0, entry_msgseq, 10'd0};
        end
    end
end

always @(posedge i_sys_clk) begin
    if (i_sys_rst) begin
        st              <= S0_INIT;
        lkup_wen        <= 1'b0;
        lkup_waddr      <= 'd0;
        lkup_wdata      <= 'd0;
        o_seq_cnt_err   <= 1'b0;
    end else begin
        case (st)
            S0_INIT: begin
                st          <= lkup_waddr == RAM_DP - 'd1 ? S1_IDLE : S0_INIT;
                lkup_wen    <= lkup_waddr == RAM_DP - 'd1 ? 1'b0 : 1'b1;
                lkup_waddr  <= lkup_wen ? lkup_waddr + 'd1 : lkup_waddr;
                lkup_wdata  <= 'd0;
            end
            S1_IDLE: begin
                lkup_wen    <= 1'b0;
                if (i_lkup_seqcnt_valid) begin
                    // 本拍组合查表完成判决，下一拍起输出为寄存值，无组合毛刺
                    o_seq_cnt_err <= !frame_ok;
                    lkup_waddr    <= i_lkup_addr;
                    lkup_wdata    <= next_entry;
                    lkup_wen      <= 1'b1;
                    st            <= S2_LKUP;
                end
            end
            S2_LKUP: begin
                // 本拍lkup_wen=1，RAM在下一个沿完成写回
                lkup_wen    <= 1'b0;
                st          <= S1_IDLE;
            end
            S3_WRITE: begin
                st          <= S1_IDLE;
                lkup_wen    <= 1'b0;
            end
            default: begin
                st          <= S1_IDLE;
            end
        endcase
    end
end

xpm_ram_sdpram#(
    .VIVADO_VERSION                     ("2022.2"                  ),
    .ADDR_WIDTH_A                       ($clog2(RAM_DP)            ),
    .ADDR_WIDTH_B                       ($clog2(RAM_DP)            ),
    .CLOCKING_MODE                      ("common_clock"            ),
    .MEMORY_PRIMITIVE                   ("distributed"             ),
    .READ_DATA_WIDTH_B                  (RAM_DW                    ),
    .READ_LATENCY_B                     (0                         ),
    .WRITE_DATA_WIDTH_A                 (RAM_DW                    ),
    .WRITE_MODE_B                       ("read_first"              )
)u_lkup_seqcnt(
    .i_wrclk                            (i_sys_clk                 ),
    .i_ena                              (1'b1                      ),
    .i_wen                              (lkup_wen                  ),
    .i_wraddra                          (lkup_waddr                ),
    .i_wrdataa                          (lkup_wdata                ),
    .i_rdclk                            (i_sys_clk                 ),
    .i_enb                              (1'b1                      ),
    .i_rdaddrb                          (lkup_raddr                ),
    .o_rddatab                          (lkup_seqcnt               )
);

endmodule
