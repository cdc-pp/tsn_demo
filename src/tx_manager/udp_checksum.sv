//==============================================================================
// udp_checksum.sv
//
// 功能: 128-bit AXI4-Stream 接口的 UDP 校验和计算/回写模块
//
// 器件 : Xilinx Kintex-7 xc7k410tfbg900-2
// 时钟 : 125 MHz, 异步低电平复位 rst_n
//
// 帧格式 (网络字节序 / 大端, 字节偏移从帧首 DMAC 起算):
//   字节  0.. 5 : DMAC (6B)
//   字节  6..11 : SMAC (6B)
//   字节 12..13 : EtherType (2B)
//   字节 14..33 : IP 首部 (20B)
//   字节 34..41 : UDP 首部 (8B)
//   字节 42..   : UDP payload (最大 1472B)
//
// UDP 校验和 (RFC 768, IPv4) = 伪首部 + UDP 首部(校验和字段置0) + UDP 数据
//   伪首部(12B): 源IP(4B) + 目的IP(4B) + 0x00 + 协议(17) + UDP长度(2B)
//   算法: 16-bit 反码求和 (ones' complement sum), 进位回卷, 最后按位取反;
//         奇数字节末尾补 0; 若结果为 0x0000 则保持 0x0000 (IPv4 可选校验和惯例)。
//
// 说明:
//   * 校验和在帧末才能算出, 而需要回写帧前部 UDP 首部的校验和字段(字节40..41),
//     因此内部采用双缓冲(乒乓)整帧缓存: 输入侧写缓冲并同时累加, 帧末完成
//     校验和; 输出侧从缓冲读出并把校验和写入 m_axis_tdata 对应字段。
//   * 支持背靠背 AXIS 帧; tuser/tkeep/tlast 原样透传。
//   * 接口位宽由 DMA_DW 参数配置, 默认 128 bit。
//==============================================================================
`timescale 1ns / 1ps
import eth_pkg::*;
module udp_checksum #(
    parameter int DMA_DW      = 128,
    parameter int DMA_DBW     = DMA_DW / 8,
    parameter int USER_W      = 16,
    parameter int BUF_DEPTH   = 128    // 每缓冲拍数, 128*16=2048B > 最大帧 1514B
)(
    // 时钟 / 复位
    input  logic                  clk,
    input  logic                  rst_n,

    // ---------- Slave AXIS (输入) ----------
    output logic                  s_axis_tready,
    input                         s_axis_tvalid,
    input         [DMA_DW-1:0]    s_axis_tdata,
    input         [DMA_DBW-1:0]   s_axis_tkeep,
    input         [USER_W-1:0]    s_axis_tuser,
    input                         s_axis_tlast,

    // ---------- Master AXIS (输出) ----------
    input                         m_axis_tready,
    output logic                  m_axis_tvalid,
    output logic  [DMA_DW-1:0]    m_axis_tdata,
    output logic  [DMA_DBW-1:0]   m_axis_tkeep,
    output logic  [USER_W-1:0]    m_axis_tuser,
    output logic                  m_axis_tlast
);

logic           dfifo_empty;
logic           dfifo_pful;
logic [15:0]    udp_csum,rd_udp_csum;
logic           udp_csum_valid;
logic           sfifo_empty;
logic           sfifo_pful;
logic [1:0]     checksum_cnt;
logic [DMA_DW-1:0]axis_tdata;
vlan_info       vlan_info;//后级VLAN 模块的结构体


assign vlan_info = m_axis_tuser;

wire in_fire  = s_axis_tvalid && s_axis_tready;
wire out_fire = m_axis_tvalid && m_axis_tready;

always@(posedge clk) begin
    if(!rst_n) begin
        checksum_cnt                    <= 'd0;
    end else if(out_fire && m_axis_tlast) begin
        checksum_cnt                    <= 'd0;
    end else if(out_fire) begin
        checksum_cnt                    <= checksum_cnt == 'd3 ? checksum_cnt : checksum_cnt + 'd1;
    end
end

always@(*) begin
    if(vlan_info.port_inf.rtag_en == 0 && vlan_info.port_inf.vlan_en==0) begin 
        m_axis_tdata                    <= axis_tdata;
    end else if(checksum_cnt == 2) begin
        m_axis_tdata                    <= {axis_tdata[127:64],rd_udp_csum,axis_tdata[47:0]};
    end else begin
        m_axis_tdata                    <= axis_tdata;
    end
end

//---------------------------------------------------------------------------------------
//缓存数据                                                                                    
//---------------------------------------------------------------------------------------
logic st=0;
assign m_axis_tvalid = st == 'd1 && !dfifo_empty && !sfifo_empty;
always@(posedge clk) begin
    if(rst_n==0) begin 
        st                              <= 'd0;
    end else begin
        case (st)
            'd0:begin
                st                      <= m_axis_tready ? 'd1 : 'd0;
            end 
            'd1:begin
                st                      <= (out_fire && m_axis_tlast) ? 'd0 : 'd1;
            end 
            default: st                 <= 'd0;
        endcase
    end
end
assign s_axis_tready = !dfifo_pful && !sfifo_pful;
xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (DMA_DW + DMA_DBW + USER_W + 1),//32 ,
    .R_WIDTH                            (DMA_DW + DMA_DBW + USER_W + 1),//32 ,
    .DEPTH                              (256                       ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("block"                   ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (150                       ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_xpm_fifo_gen(
    .i_reset_n                          (rst_n                     ),
    .i_wr_clk                           (clk                       ),
    .i_wr_en                            (in_fire                   ),
    .i_din                              ({s_axis_tlast,s_axis_tuser,s_axis_tkeep,s_axis_tdata}),
    .i_rd_clk                           (clk                       ),
    .i_rd_en                            (out_fire                  ),
    .o_dout                             ({m_axis_tlast,m_axis_tuser,m_axis_tkeep,axis_tdata}),
    .o_full                             (                          ),
    .o_empty                            (dfifo_empty               ),
    .o_prog_full                        (dfifo_pful                ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);

xpm_fifo_gen #(
    .FIFO_TYPE                          ("sync"                    ),// sync or async
    .W_WIDTH                            (16                        ),//32 ,
    .R_WIDTH                            (16                        ),//32 ,
    .DEPTH                              (16                        ),//512,
    .READ_MODE                          ("fwft"                    ),// std or fwft;
    .FIFO_MEMORY_TYPE                   ("distributed"             ),//auto, block, distributed, or ultra(sync);
    .READ_LATENCY                       (0                         ),
    .PROG_FULL                          (10                        ),//DEPTH/4*3,
    .PROG_EMPTY                         (10                        ) //DEPTH/4,
)u_xpm_sfifo_gen(
    .i_reset_n                          (rst_n                     ),
    .i_wr_clk                           (clk                       ),
    .i_wr_en                            (udp_csum_valid            ),
    .i_din                              (udp_csum                  ),
    .i_rd_clk                           (clk                       ),
    .i_rd_en                            (out_fire && m_axis_tlast),
    .o_dout                             (rd_udp_csum               ),
    .o_full                             (                          ),
    .o_empty                            (sfifo_empty               ),
    .o_prog_full                        (sfifo_pful                ),
    .o_prog_empty                       (                          ),
    .o_al_empty                         (                          ),
    .o_al_full                          (                          ),
    .o_rd_count                         (                          ) 
);

//---------------------------------------------------------------------------------------
// 计算校验和                                                                                    
//---------------------------------------------------------------------------------------
udp_calc #(
    .DMA_DW                             (DMA_DW                    ),
    .DMA_DBW                            (DMA_DBW                   ),
    .USER_W                             (USER_W                    ) 
)u_udp_calc(
    .clk                                (clk                       ),
    .rst_n                              (rst_n                     ),
    // ---------- AXIS 输入 (被动监听) ----------
    .s_axis_tready                      (s_axis_tready             ),
    .s_axis_tvalid                      (s_axis_tvalid             ),
    .s_axis_tdata                       (s_axis_tdata              ),
    .s_axis_tkeep                       (s_axis_tkeep              ),
    .s_axis_tuser                       (s_axis_tuser              ),
    .s_axis_tlast                       (s_axis_tlast              ),

    // ---------- 校验和输出 ----------
    .o_csum                             (udp_csum                  ),
    .o_csum_valid                       (udp_csum_valid            ),// 一拍脉冲, tlast 后一拍
    .o_csum_user                        (                          ) 
);

endmodule

//==============================================================================
// udp_calc.sv
//
// 旁路 UDP 校验和计算模块 (纯计算, 不做帧缓存 / 不做回写)
//
// 用途: 被动监听 AXI4-Stream 输入流, 边收边按 RFC 768 累加, 帧末(tlast)
//       算出本帧 UDP 校验和, 经两级 fold 流水后脉冲输出; 帧的缓存、回写、
//       下游处理由外部逻辑(FIFO/状态机)完成。
//
// 时钟: 125 MHz, 异步低电平复位 rst_n
//
// 时序流水 (切断 tdata/tlast -> o_csum 的长组合路径):
//   末拍    : 累加和 + 伪首部字段锁存 (acc_latch / 字段寄存器)
//   A 级    : 字段稳定后, acc_latch + 伪首部 -> sum_A 寄存器
//   B 级    : sum_A 第一次进位回卷 -> sum_B 寄存器
//   输出级  : sum_B 第二次回卷 + 取反 -> o_csum 寄存器
//   valid/user 随流水三级同步移位。
//   注: 伪首部字段(目的IP低半/长度)在末拍才到, 必须延后一拍合成,
//       不能在末拍同拍组合读取寄存器(非阻塞赋值竞态)。
//
// 帧格式 (网络字节序 / 大端, 偏移从帧首 DMAC 起算):
//   字节  0.. 5 : DMAC (6B)
//   字节  6..11 : SMAC (6B)
//   字节 12..13 : EtherType (2B)
//   字节 14..33 : IP 首部 (20B)
//   字节 34..41 : UDP 首部 (8B)
//   字节 42..   : UDP payload
//
// 校验和 = 伪首部 + UDP 首部(校验和字段置0) + UDP 数据; 16-bit 反码求和,
//          进位回卷, 末位取反; 奇数字节末尾补 0; 结果为 0 时保持 0。
//
// 输出对齐:
//   * o_csum_valid 为一拍脉冲, 出现在该帧 s_axis_tlast 之后第 3 个时钟沿;
//   * o_csum      为该帧最终 UDP 校验和;
//   * o_csum_user 为该帧 tuser, 便于外部把校验和与对应帧/缓存条目对齐。
//
// 注意:
//   * 输入 FIFO 接近满时通过 s_axis_tready 反压上游; 下游 m_axis_tready 为低时
//     输出 FIFO/状态机保持, 不丢拍/不重复累加。
//   * 假设帧间至少有 1 拍间隙; 输入帧严格符合上述固定布局(无 VLAN/IP选项)。
//==============================================================================
`timescale 1ns / 1ps

module udp_calc #(
    parameter int DMA_DW  = 128,
    parameter int DMA_DBW = DMA_DW / 8,
    parameter int USER_W  = 16
)(
    input  logic                  clk,
    input  logic                  rst_n,

    // ---------- AXIS 输入 (被动监听) ----------
    input  logic                  s_axis_tready,
    input  logic                  s_axis_tvalid,
    input  logic [DMA_DW-1:0]     s_axis_tdata,
    input  logic [DMA_DBW-1:0]   s_axis_tkeep,
    input  logic [USER_W-1:0]     s_axis_tuser,
    input  logic                  s_axis_tlast,

    // ---------- 校验和输出 ----------
    output logic [15:0]           o_csum,
    output logic                  o_csum_valid,   // 一拍脉冲, tlast 后第 3 拍
    output logic [USER_W-1:0]     o_csum_user
);

//------------------------------------------------------------------------------
// 帧内字节偏移 (大端网络序)
//------------------------------------------------------------------------------
localparam int IP_OFF       = 14;
localparam int IP_PROTO_OFF = IP_OFF + 9;    // 23
localparam int IP_SRC_OFF   = IP_OFF + 12;   // 26
localparam int IP_DST_OFF   = IP_OFF + 16;   // 30
localparam int UDP_OFF      = 34;
localparam int UDP_LEN_OFF  = UDP_OFF + 4;  // 38
localparam int UDP_CSUM_OFF = UDP_OFF + 6;  // 40 (校验和字段, 2B)

// 取帧内第 k 个字节 (大端 bit-lane: 帧首字节在 tdata 最高字节通道, 第 k 字节从高位向低位取)
function automatic logic [7:0] get_byte(input logic [DMA_DW-1:0] d, input int k);
    get_byte = d[DMA_DW-8*k-1 -: 8];
endfunction

//------------------------------------------------------------------------------
// 接收级寄存器
//------------------------------------------------------------------------------
logic              rx_active;      // 帧进行中
logic [7:0]        beat_cnt;        // 帧内拍索引
logic [7:0]        proto;
logic [7:0]        src_b [0:3];     // 源 IP 4 字节 (大端)
logic [7:0]        dst_b [0:3];     // 目的 IP 4 字节 (大端)
logic [15:0]       udp_len;
logic [31:0]       acc_sum;          // 反码累加和 (未 fold)
logic [31:0]       acc_latch;        // 末拍锁存的累加和

// 字节数组拼成大端 IP 字 (组合, 便于伪首部读取)
logic [31:0]       src_ip;
logic [31:0]       dst_ip;
assign src_ip = {src_b[0], src_b[1], src_b[2], src_b[3]};
assign dst_ip = {dst_b[0], dst_b[1], dst_b[2], dst_b[3]};

logic              fire;
assign fire = s_axis_tvalid && s_axis_tready;

//------------------------------------------------------------------------------
// 流水级 A / B / C / 输出级寄存器
//   末拍: 累加和 + 字段锁存 (valid_A)
//   A 级: 字段已稳定, acc_latch + 伪首部 -> sum_A (valid_B)
//   B 级: 第一次进位回卷 -> sum_B (valid_C)
//   输出级: 第二次回卷 + 取反 -> o_csum
//------------------------------------------------------------------------------
logic [31:0]       sum_A;            // A 级: 完整未 fold 和
logic [USER_W-1:0] user_A;
logic              valid_A;

logic [16:0]       sum_B;            // B 级: 第一次进位回卷后
logic [USER_W-1:0] user_B;
logic              valid_B;

logic [USER_W-1:0] user_C;
logic              valid_C;

//------------------------------------------------------------------------------
// 单拍 8 个 16-bit 字提取
//------------------------------------------------------------------------------
logic [15:0] word_add [8];
logic [19:0] beat_sum;

genvar gv;
generate
    for (gv = 0; gv < 8; gv++) begin : g_word
        int e_byte;
        int o_byte;
        logic keep_e;
        logic keep_o;
        logic [7:0] be;
        logic [7:0] bo;

        assign e_byte = beat_cnt*16 + 2*gv;
        assign o_byte = e_byte + 1;

        // 非末拍 tkeep 全 1; 末拍按 tkeep 屏蔽无效字节 (奇数长度补 0)
        // tkeep 与 tdata 同序: 帧首在最高 bit lane, 故索引反向
        assign keep_e = s_axis_tlast ? s_axis_tkeep[DMA_DBW-1-2*gv]      : 1'b1;
        assign keep_o = s_axis_tlast ? s_axis_tkeep[DMA_DBW-1-(2*gv+1)] : 1'b1;

        // 仅累加 UDP 首部 + payload (字节 >= UDP_OFF)
        assign be = (e_byte >= UDP_OFF) ? get_byte(s_axis_tdata, 2*gv)   : 8'h00;
        assign bo = (o_byte >= UDP_OFF) ? get_byte(s_axis_tdata, 2*gv+1) : 8'h00;

        // UDP 校验和字段(字节40..41)按 0 参与计算
        assign word_add[gv] = {
            (e_byte == UDP_CSUM_OFF     ) ? 8'h00 : (keep_e ? be : 8'h00),
            (o_byte == UDP_CSUM_OFF + 1 ) ? 8'h00 : (keep_o ? bo : 8'h00)
        };
    end
endgenerate

// 8 输入两级加法树
always_comb begin
    logic [17:0] lvl1 [4];
    logic [18:0] lvl2 [2];
    lvl1[0] = word_add[0] + word_add[1];
    lvl1[1] = word_add[2] + word_add[3];
    lvl1[2] = word_add[4] + word_add[5];
    lvl1[3] = word_add[6] + word_add[7];
    lvl2[0] = lvl1[0] + lvl1[1];
    lvl2[1] = lvl1[2] + lvl1[3];
    beat_sum = lvl2[0] + lvl2[1];
end

// 伪首部 6 字之和 (两级加法, 字段均为寄存器)
logic [16:0] pseudo_a, pseudo_b, pseudo_c;
logic [31:0] pseudo_sum;
assign pseudo_a = src_ip[31:16] + src_ip[15:0];
assign pseudo_b = dst_ip[31:16] + dst_ip[15:0];
assign pseudo_c = {8'h00, proto} + udp_len;
assign pseudo_sum = (pseudo_a + pseudo_b) + pseudo_c;

// 首拍累加器清 0, 非首拍沿用旧和
logic [31:0] acc_next;
assign acc_next = (rx_active ? acc_sum : 32'd0) + beat_sum;

//------------------------------------------------------------------------------
// 接收级时序逻辑: 字段锁存 / 累加 / 帧末打入 A 级
//------------------------------------------------------------------------------
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        rx_active   <= 1'b0;
        beat_cnt    <= '0;
        proto       <= 8'h00;
        udp_len     <= 16'h0;
        acc_sum     <= 32'h0;
        acc_latch   <= 32'h0;
        valid_A     <= 1'b0;
        user_A      <= '0;
        for (int i = 0; i < 4; i++) begin
            src_b[i] <= 8'h00;
            dst_b[i] <= 8'h00;
        end
    end else begin
        valid_A <= 1'b0;

        if (fire) begin
            // ---- 新帧首拍: 清伪首部字段与累加状态 ----
            if (!rx_active) begin
                proto   <= 8'h00;
                udp_len <= 16'h0;
                for (int i = 0; i < 4; i++) begin
                    src_b[i] <= 8'h00;
                    dst_b[i] <= 8'h00;
                end
            end

            // ---- 伪首部字段逐有效字节锁存 ----
            for (int k = 0; k < DMA_DBW; k++) begin
                int g;
                logic [7:0] b;
                g = beat_cnt*16 + k;
                b = get_byte(s_axis_tdata, k);
                if (s_axis_tlast && !s_axis_tkeep[DMA_DBW-1-k]) continue;

                if (g == IP_PROTO_OFF)
                    proto <= b;
                else if (g >= IP_SRC_OFF && g <= IP_SRC_OFF+3)
                    src_b[g - IP_SRC_OFF] <= b;
                else if (g >= IP_DST_OFF && g <= IP_DST_OFF+3)
                    dst_b[g - IP_DST_OFF] <= b;
                else if (g == UDP_LEN_OFF)
                    udp_len[15:8] <= b;
                else if (g == UDP_LEN_OFF+1)
                    udp_len[7:0]  <= b;
            end

            if (s_axis_tlast) begin
                // 末拍: 累加和与字段先锁存; 伪首部下一拍待寄存器稳定后再合成
                acc_latch <= acc_next;
                user_A    <= s_axis_tuser;
                valid_A   <= 1'b1;
                rx_active <= 1'b0;
                acc_sum   <= 32'h0;
                beat_cnt  <= '0;
            end else begin
                acc_sum  <= acc_next;
                rx_active<= 1'b1;
                beat_cnt <= beat_cnt + 8'd1;
            end
        end
    end
end

//------------------------------------------------------------------------------
// A 级: 字段寄存器已稳定, 累加和 + 伪首部 -> sum_A
//------------------------------------------------------------------------------
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        valid_B <= 1'b0;
        sum_A   <= 32'h0;
        user_B  <= '0;
    end else begin
        valid_B <= valid_A;
        user_B  <= user_A;
        sum_A   <= acc_latch + pseudo_sum;
    end
end

//------------------------------------------------------------------------------
// B 级: 第一次进位回卷 (sum_A 寄存器 -> 一级加法 -> sum_B 寄存器)
//------------------------------------------------------------------------------
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        valid_C <= 1'b0;
        sum_B   <= 17'h0;
        user_C  <= '0;
    end else begin
        valid_C <= valid_B;
        user_C  <= user_B;
        sum_B   <= sum_A[15:0] + sum_A[31:16];
    end
end

//------------------------------------------------------------------------------
// 输出级: 第二次回卷 + 取反 (sum_B 寄存器 -> 一级加法 -> o_csum 寄存器)
//------------------------------------------------------------------------------
logic [16:0]       fold2;
logic [16:0]       fold3;
logic [15:0]      csum_next;

assign fold2 = sum_B[15:0] + sum_B[16];
assign fold3 = fold2[15:0] + fold2[16];       // 残余进位再折一次
assign csum_next = ~fold3[15:0];
// 结果为 0x0000 时保持 0 (IPv4 可选校验和惯例)

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        o_csum_valid <= 1'b0;
        o_csum       <= 16'h0;
        o_csum_user  <= '0;
    end else begin
        o_csum_valid <= valid_C;
        o_csum_user  <= user_C;
        o_csum       <= (csum_next == 16'h0000) ? 16'h0000 : csum_next;
    end
end

endmodule