// *********************************************************************************/
// Project Name : 
// Author       : fuwei
// Email        : 
// Creat Time   : 2019/8/1 9:58:45
// File Name    : 
// Module Name  : 
// Called By    : 
// Abstract     : 
//
// CopyRight(c) 2019, UESTCOC Co., Ltd.. 
// All Rights Reserved
//
// *********************************************************************************/
// Modification History:
// 1. initial v1.0
// *********************************************************************************/
// *************************
// MODULE DEFINITION
// *************************
//=================================
//-this is an annotation
//================================
`timescale 1 ns / 1 ns
module monitor_7s(
input                               clk,//100M
input                               rst_n,
//output
output  wire    [15:0]              year,
output  reg     [7:0]               month,
output  reg     [7:0]               day,
output  reg     [7:0]               hour,
output  reg     [7:0]               minute,
output  reg     [7:0]               second,
output  reg     [11:0]              device_temp,
output  reg     [11:0]              device_vccint,
output  reg     [11:0]              device_vccaux,
output  reg     [11:0]              device_vccbram,
output  reg                         ecc_error,
output  reg     [56:0]              fpga_id
);
localparam                      U_DLY = 1;

//******************************************************************************//
//                               timestamp                                      //
//******************************************************************************//
reg             [7:0]               year_l;
wire            [31:0]              ts_w;
//=================================
//-运行时间提取
//================================
USR_ACCESSE2 u_USR_ACCESSE2 (
    .CFGCLK                     (                           ),
    .DATA                       (ts_w                       ),
    .DATAVALID                  (                           )
   );
//================================
//year
//================================
assign year = {8'h20,year_l};
//================================
//年份转换
//================================
always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        year_l <= 8'h00;
    else
        begin
            if(ts_w[22:17] >= 6'd60)
                begin
                    year_l[7:4] <=  4'h6;
                    year_l[3:0] <=  ts_w[22:17] - 6'd60;
                end
            else if(ts_w[22:17] >= 6'd50)
                begin
                    year_l[7:4] <=  4'h5;
                    year_l[3:0] <=  ts_w[22:17] - 6'd50;
                end
            else if(ts_w[22:17] >= 6'd40)
                begin
                    year_l[7:4] <=  4'h4;
                    year_l[3:0] <=  ts_w[22:17] - 6'd40;
                end
            else if(ts_w[22:17] >= 6'd30)
                begin
                    year_l[7:4] <=  4'h3;
                    year_l[3:0] <=  ts_w[22:17] - 6'd30;
                end
            else if(ts_w[22:17] >= 6'd20)
                begin
                    year_l[7:4] <=  4'h2;
                    year_l[3:0] <=  ts_w[22:17] - 6'd20;
                end
            else if(ts_w[22:17] >= 6'd10)
                begin
                    year_l[7:4] <=  4'h1;
                    year_l[3:0] <=  ts_w[22:17] - 6'd10;
                end
            else
                begin
                    year_l[7:4] <=  4'h0;
                    year_l[3:0] <=  ts_w[20:17];
                end
        end
end
//================================
//月份转换
//================================
always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        month <= 8'd0;
    else
        begin
            if(ts_w[26:23] >= 4'd10)
                begin
                    month[7:4] <=  4'h1;
                    month[3:0] <=  ts_w[26:23] - 4'd10;
                end
            else
                begin
                    month[7:4] <=  4'h0;
                    month[3:0] <=  ts_w[26:23];
                end
        end
end
//================================
//日期转换
//================================
always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        day <= 8'd0;
    else
        begin
            if(ts_w[31:27] >= 5'd30)
                begin
                    day[7:4] <=  4'h3;
                    day[3:0] <=  ts_w[31:27] - 5'd30;
                end
            else if(ts_w[31:27] >= 5'd20)
                begin
                    day[7:4] <=  4'h2;
                    day[3:0] <=  ts_w[31:27] - 5'd20;
                end
            else if(ts_w[31:27] >= 5'd10)
                begin
                    day[7:4] <=  4'h1;
                    day[3:0] <=  ts_w[31:27] - 5'd10;
                end
            else
                begin
                    day[7:4] <=  4'h0;
                    day[3:0] <=  ts_w[30:27];
                end
        end
end
//================================
//小时转换
//================================
always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        hour <= 8'd0;
    else
        begin
            if(ts_w[16:12] >= 5'd20)
                begin
                    hour[7:4] <=  4'h2;
                    hour[3:0] <=  ts_w[16:12] - 5'd20;
                end
            else if(ts_w[16:12] >= 5'd10)
                begin
                    hour[7:4] <=  4'h1;
                    hour[3:0] <=  ts_w[16:12] - 5'd10;
                end
            else
                begin
                    hour[7:4] <=  4'h0;
                    hour[3:0] <=  ts_w[15:12];
                end
        end
end
//================================
//分转换
//================================
always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        minute <= 8'h00;
    else
        begin
            if(ts_w[11:6] >= 6'd60)
                begin
                    minute[7:4] <=  4'h6;
                    minute[3:0] <=  ts_w[11:6] - 6'd60;
                end
            else if(ts_w[11:6] >= 6'd50)
                begin
                    minute[7:4] <=  4'h5;
                    minute[3:0] <=  ts_w[11:6] - 6'd50;
                end
            else if(ts_w[11:6] >= 6'd40)
                begin
                    minute[7:4] <=  4'h4;
                    minute[3:0] <=  ts_w[11:6] - 6'd40;
                end
            else if(ts_w[11:6] >= 6'd30)
                begin
                    minute[7:4] <=  4'h3;
                    minute[3:0] <=  ts_w[11:6] - 6'd30;
                end
            else if(ts_w[11:6] >= 6'd20)
                begin
                    minute[7:4] <=  4'h2;
                    minute[3:0] <=  ts_w[11:6] - 6'd20;
                end
            else if(ts_w[11:6] >= 6'd10)
                begin
                    minute[7:4] <=  4'h1;
                    minute[3:0] <=  ts_w[11:6] - 6'd10;
                end
            else
                begin
                    minute[7:4] <=  4'h0;
                    minute[3:0] <=  ts_w[9:6];
                end
        end
end
//================================
//秒转换
//================================
always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        second <= 8'h00;
    else
        begin
            if(ts_w[5:0] >= 6'd60)
                begin
                    second[7:4] <=  4'h6;
                    second[3:0] <=  ts_w[5:0] - 6'd60;
                end
            else if(ts_w[5:0] >= 6'd50)
                begin
                    second[7:4] <=  4'h5;
                    second[3:0] <=  ts_w[5:0] - 6'd50;
                end
            else if(ts_w[5:0] >= 6'd40)
                begin
                    second[7:4] <=  4'h4;
                    second[3:0] <=  ts_w[5:0] - 6'd40;
                end
            else if(ts_w[5:0] >= 6'd30)
                begin
                    second[7:4] <=  4'h3;
                    second[3:0] <=  ts_w[5:0] - 6'd30;
                end
            else if(ts_w[5:0] >= 6'd20)
                begin
                    second[7:4] <=  4'h2;
                    second[3:0] <=  ts_w[5:0] - 6'd20;
                end
            else if(ts_w[5:0] >= 6'd10)
                begin
                    second[7:4] <=  4'h1;
                    second[3:0] <=  ts_w[5:0] - 6'd10;
                end
            else
                begin
                    second[7:4] <=  4'h0;
                    second[3:0] <=  ts_w[3:0];
                end
        end
end



//******************************************************************************//
//                               XADC                                           //
//******************************************************************************//
localparam                          IDLE = 5'b0_0001;
localparam                          TEMP = 5'b0_0010;
localparam                          VCCINT = 5'b0_0100;
localparam                          VCCAUX = 5'b0_1000;
localparam                          VCCBRAM = 5'b1_0000;

wire            [7:0]               xadc_alm;
reg             [6:0]               xadc_addr;
reg                                 xadc_den;
reg                                 cnt_s_r1;
wire                                s1_ind;
reg             [4:0]               xadc_cur_st_dly; 
(* fsm_safe_state = "reset_state" *)reg             [4:0]               xadc_cur_st/* synthesis syn_encoding="safe,onehot" */;
reg             [4:0]               xadc_next_st;
(* keep="true" *)reg             [26:0]              cnt_s;
(* keep="true" *)wire            [15:0]              xadc_do;   
always @(posedge clk or negedge rst_n)
begin
    if (rst_n == 1'b0)
        cnt_s <=  'd0;
    else if(cnt_s >= 'd100000000)
        cnt_s <=  'd0;
    else
        cnt_s <=  cnt_s + 'b1;
end

always @(posedge clk or negedge rst_n)
begin
    if (rst_n == 1'b0)
        cnt_s_r1 <=  1'b0;
    else
        cnt_s_r1 <=  cnt_s[26];
end
assign s1_ind = ~cnt_s_r1 & cnt_s[26];


XADC #(
        .INIT_40(16'h8000), // config reg 0
        .INIT_41(16'h3e01), // config reg 1
        .INIT_42(16'h0400), // config reg 2
        // INIT_48 - INIT_4F: Sequence Registers
        .INIT_48(16'h0100), // Sequencer channel selection
        .INIT_49(16'h0000), // Sequencer channel selection
        .INIT_4A(16'h0000), // Sequencer Average selection
        .INIT_4B(16'h0000), // Sequencer Average selection
        .INIT_4C(16'h0000), // Sequencer Bipolar selection
        .INIT_4D(16'h0000), // Sequencer Bipolar selection
        .INIT_4E(16'h0000), // Sequencer Acq time selection
        .INIT_4F(16'h0000), // Sequencer Acq time selection
        // INIT_50 - INIT_58, INIT5C: Alarm Limit Registers
        .INIT_50(16'hc2a0), // Temp alarm trigger                    //110
        .INIT_51(16'h57e4), // Vccint upper alarm limit              //1.03V
        .INIT_52(16'ha147), // Vccaux upper alarm limit              //1.89
        .INIT_53(16'hca33), // Temp alarm OT upper                   //125C
        .INIT_54(16'hb362), // Temp alarm reset                      //80
        .INIT_55(16'h52c6), // Vccint lower alarm limit              //0.97V
        .INIT_56(16'h91f5), // Vccaux lower alarm limit              //1.71V
        .INIT_57(16'hae4e), // Temp alarm OT reset                   //69.8C
        .INIT_58(16'h57e4), // VBRAM upper alarm limit               //1.03V
        .INIT_5C(16'h52c6), //  VBRAM lower alarm limit              //0.97V
        // Simulation attributes: Set for proepr simulation behavior
        .SIM_DEVICE("7SERIES")  // Select target device (values)
)
u_XADC(
        // ALARMS: 8-bit (each) output: ALM, OT
    .ALM                        (xadc_alm                   ),//
    .OT                         (                           ),//
        // Dynamic Reconfiguration Port (DRP): 16-bit (each) output: Dynamic Reconfiguration Ports
    .DO                         (xadc_do                    ),//
    .DRDY                       (xadc_drdy                  ),//
        // STATUS: 1-bit (each) output: XADC status ports
    .BUSY                       (                           ),//
    .CHANNEL                    (                           ),//
    .EOC                        (                           ),//
    .EOS                        (                           ),//
    .JTAGBUSY                   (                           ),//
    .JTAGLOCKED                 (                           ),//
    .JTAGMODIFIED               (                           ),//
    .MUXADDR                    (                           ),//
        // Auxiliary Analog-Input Pairs: 16-bit (each) input: VAUXP[15:0], VAUXN[15:0]
    .VAUXN                      (16'b0                      ),//
    .VAUXP                      (16'b0                      ),//
        // CONTROL and CLOCK: 1-bit (each) input: Reset, conversion start and clock inputs
    .CONVST                     (1'b0                       ),//
    .CONVSTCLK                  (1'b0                       ),//
    .RESET                      (1'b0                       ),//
        // Dedicated Analog Input Pair: 1-bit (each) input: VP/VN
    .VN                         (1'b0                       ),//
    .VP                         (1'b0                       ),//
        // Dynamic Reconfiguration Port (DRP): 7-bit (each) input: Dynamic Reconfiguration Ports
    .DADDR                      (xadc_addr                  ),//
    .DCLK                       (clk                        ),//
    .DEN                        (xadc_den                   ),//
    .DI                         (16'd0                      ),//
    .DWE                        (1'b0                       ) //
);
//================================
//电压
//温度提取
//================================
always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        begin
            xadc_addr <= 7'd0;
            xadc_den <= 1'b0;
        end
    else
        begin
            if(xadc_cur_st_dly == IDLE && xadc_cur_st == TEMP)
                xadc_addr <=  7'h00;
            else if(xadc_cur_st_dly == TEMP && xadc_cur_st == VCCINT)
                xadc_addr <=  7'h01;
            else if(xadc_cur_st_dly == VCCINT && xadc_cur_st == VCCAUX)
                xadc_addr <=  7'h02;
            else if(xadc_cur_st_dly == VCCAUX && xadc_cur_st == VCCBRAM)
                xadc_addr <=  7'h06;
            else;

            if(xadc_den == 1'b1)
                xadc_den <=  1'b0;
            else if((xadc_cur_st_dly == IDLE && xadc_cur_st == TEMP) || (xadc_cur_st_dly == TEMP && xadc_cur_st == VCCINT)
                 || (xadc_cur_st_dly == VCCINT && xadc_cur_st == VCCAUX) || (xadc_cur_st_dly == VCCAUX && xadc_cur_st == VCCBRAM))
                xadc_den <=  1'b1;
            else;
        end
end

always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        xadc_cur_st_dly <= 5'd0;
    else
        xadc_cur_st_dly <=  xadc_cur_st;
end

always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        xadc_cur_st <= IDLE;
    else
        xadc_cur_st <=  xadc_next_st;
end
//================================
//电压
//温度提取
//状态跳转
//================================
always @(*)
begin
    case(xadc_cur_st)
        IDLE:begin
            if(s1_ind == 1'b1)
                xadc_next_st = TEMP;
            else
                xadc_next_st = IDLE;end
        TEMP:begin
            if(xadc_drdy == 1'b1)
                xadc_next_st = VCCINT;
            else
                xadc_next_st = TEMP;end
        VCCINT:begin
            if(xadc_drdy == 1'b1)
                xadc_next_st = VCCAUX;
            else
                xadc_next_st = VCCINT;end
        VCCAUX:begin
            if(xadc_drdy == 1'b1)
                xadc_next_st = VCCBRAM;
            else
                xadc_next_st = VCCAUX;end
        VCCBRAM:begin
            if(xadc_drdy == 1'b1)
                xadc_next_st = IDLE;
            else
                xadc_next_st = VCCBRAM;end
        default:xadc_next_st = IDLE;
    endcase
end
//================================
//电压
//温度提取
//状态机
//================================
always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        begin
            device_temp <= 12'd0;
            device_vccint <= 12'd0;
            device_vccaux <= 12'd0;
            device_vccbram <= 12'd0;
        end
    else
        begin
            if(xadc_cur_st == TEMP && xadc_drdy == 1'b1)
                device_temp <=  xadc_do[15:4];
            else;

            if(xadc_cur_st == VCCINT && xadc_drdy == 1'b1)
                device_vccint <=  xadc_do[15:4];
            else;

            if(xadc_cur_st == VCCAUX && xadc_drdy == 1'b1)
                device_vccaux <=  xadc_do[15:4];
            else;

            if(xadc_cur_st == VCCBRAM && xadc_drdy == 1'b1)
                device_vccbram <=  xadc_do[15:4];
            else;
        end
end
//******************************************************************************//
//                               FPGA ID                                        //
//******************************************************************************//
reg                                 power_up_1s;
reg             [2:0]               dna_st/* synthesis syn_encoding="safe,onehot" */;
reg             [2:0]               dna_next_st;
reg                                 dna_read;
reg                                 dna_shift;
reg             [5:0]               dna_shift_cnt;
reg                                 dna_shift_done;
wire                                dna_dout;

localparam                          DNA_IDLE = 3'b001;
localparam                          DNA_READ = 3'b010;
localparam                          DNA_SHIFT = 3'b100;

always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        power_up_1s <= 1'b1;
    else if(s1_ind == 1'b1)
        power_up_1s <=  1'b0;
end
always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        dna_st <= DNA_IDLE;
    else
        dna_st <=  dna_next_st;
end
//================================
//fpga id
//状态跳转
//================================
always @(*)
begin
    case(dna_st)
        DNA_IDLE:begin
            if(s1_ind == 1'b1 && power_up_1s == 1'b1)
                dna_next_st = DNA_READ;
            else
                dna_next_st = DNA_IDLE;end
        DNA_READ:dna_next_st = DNA_SHIFT;
        DNA_SHIFT:begin
            if(dna_shift_done == 1'b1)
                dna_next_st = DNA_IDLE;
            else
                dna_next_st = DNA_SHIFT;end
        default:dna_next_st = DNA_IDLE;
    endcase
end
//================================
//fpga id
//状态机
//================================
always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        begin
            dna_read <= 1'b0;
            dna_shift <= 1'b0;
        end
    else
        begin
            if(dna_st == DNA_READ)
                dna_read <=  1'b1;
            else
                dna_read <=  1'b0;

            if(dna_shift_done == 1'b1)
                dna_shift <=  1'b0;
            else if(dna_read == 1'b1)
                dna_shift <=  1'b1;
            else;
        end
end

always @(posedge clk or negedge rst_n)
begin
    if(rst_n == 1'b0)
        begin
            dna_shift_cnt <= 6'd0;
            dna_shift_done <= 1'b0;
            fpga_id <= 57'd0;
        end
    else
        begin
            if(dna_read == 1'b1)
                dna_shift_cnt <=  'd0;
            else if(dna_shift == 1'b1)
                dna_shift_cnt <=  dna_shift_cnt + 'd1;
            else;

            if(dna_shift_done == 1'b1)
                dna_shift_done <=  1'b0;
            else if(dna_shift == 1'b1 && dna_shift_cnt == 'd55)
                dna_shift_done <=  1'b1;
            else;

            if(dna_read == 1'b1)
                fpga_id <=  'd0;
            else if(dna_shift == 1'b1)
                fpga_id <=  {fpga_id[55:0],dna_dout};
            else;
        end
end
 
DNA_PORT #(
    .SIM_DNA_VALUE              (57'd0                      )
          )
u_dna_port(
    .DOUT                       (dna_dout                   ),//
    .CLK                        (clk                        ),//
    .DIN                        (1'b0                       ),//
    .READ                       (dna_read                   ),//
    .SHIFT                      (dna_shift                  ) //
);

//******************************************************************************//
//                               SEU                                            //
//******************************************************************************//
FRAME_ECCE2 #(
    .FARSRC                     ("EFAR"                     ),
    .FRAME_RBT_IN_FILENAME      ("None"                     )
   )
u_FRAME_ECCE2(
    .CRCERROR                   (crc_err                    ),//
    .ECCERROR                   (ecc_err                    ),//
    .ECCERRORSINGLE             (ecc_err_single             ),//
    .FAR                        (                           ),//
    .SYNBIT                     (                           ),//
    .SYNDROME                   (                           ),//
    .SYNDROMEVALID              (                           ) //
   );
always @(posedge clk or negedge rst_n)begin
    if(rst_n == 1'b0)
        ecc_error <=  1'b0;
    else if(crc_err == 1'b1 || ecc_err == 1'b1 || ecc_err_single == 1'b1)
        ecc_error <=  1'b1;
end
  
endmodule
