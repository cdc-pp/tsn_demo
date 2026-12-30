
`timescale 1ns / 1ps
/*
1. 仅支持 IHL=5（20 字节标准头，最常用）；如果后续要支持带选项变长头，需要改成多周期；
2. 输入是完整 20 字节 IP 头，**校验和字段位置预先置 0**；
3. 算法：16bit 反码求和、进位回卷，最后按位取反输出校验和；
4. 纯组合逻辑，无时钟延迟，一拍出结果。
*/
module ipv4_hdr_checksum_parallel
#(
    parameter HDR_WORD_CNT = 10  // 20字节 = 10 * 16bit
)(
    input  [15:0] hdr_word[0:HDR_WORD_CNT-1], // 10个16bit，校验和位置填0
    output [15:0] hdr_checksum                // 输出计算好的校验和
);

    logic [16:0] sum0, sum1, sum2, sum3, sum4;
    logic [16:0] sum5, sum6, sum7, sum8;
    logic [16:0] total_sum;

    // 第一级加法
    assign sum0 = {1'b0, hdr_word[0]} + {1'b0, hdr_word[1]};
    assign sum1 = {1'b0, hdr_word[2]} + {1'b0, hdr_word[3]};
    assign sum2 = {1'b0, hdr_word[4]} + {1'b0, hdr_word[5]};
    assign sum3 = {1'b0, hdr_word[6]} + {1'b0, hdr_word[7]};
    assign sum4 = {1'b0, hdr_word[8]} + {1'b0, hdr_word[9]};

    // 第二级加法
    assign sum5 = sum0[15:0] + sum0[16] + sum1[15:0] + sum1[16];
    assign sum6 = sum2[15:0] + sum2[16] + sum3[15:0] + sum3[16];
    assign sum7 = sum4[15:0] + sum4[16];

    // 第三级加法
    assign sum8 = sum5[15:0] + sum5[16] + sum6[15:0] + sum6[16];

    // 最终总和 + 进位折叠
    assign total_sum = sum8[15:0] + sum8[16] + sum7[15:0] + sum7[16];

    // 进位回卷：把最高位carry加到低16bit
    logic [15:0] sum_final;
    assign sum_final = total_sum[15:0] + total_sum[16];

    // 反码取反得到校验和
    assign hdr_checksum = ~sum_final;

endmodule
