
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/22 16:14:18
// Design Name: 
// Module Name: lkup_id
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
//---------------------------------------------------------------------------------------
// sip - 3bit / dip - 8bit / pri - 2bit
//---------------------------------------------------------------------------------------
// import pci_pkg::*;

module rx_lkup_id#(
    parameter                           AW                         = 13,
    parameter                           FLOW_NUM                   = 512
)(
    input                               i_sys_clk                  ,
    input                               i_sys_rst                  ,
    input                               i_txlist_rst               ,
    
    input                               i_lkup_en                  ,
    input        [AW-1:0]               i_lkup_id                  ,
    output logic                        o_lkup_ready               ,
    output logic                        o_flow_id_valid            ,
    output logic [$clog2(FLOW_NUM)-1:0] o_flow_id                   //id 号，用于流消息
);



typedef struct packed {
    logic                       flag;     //1 - 已激活 0 - 未激活 
    logic [$clog2(FLOW_NUM)-1:0]flow_id;  //流消息的id号
} list_content;

    localparam                          RAM_DW                     = $bits(list_content);
    localparam                          RAM_DP                     = 8192;


typedef enum bit [2:0] { 
    S0_INIT,
    S1_IDLE,
    S2_LKUP,
    S3_WAIT,
    S4_UPDATA
} lkup_st;

lkup_st st;
list_content winfo;
list_content rinfo;

logic                           lkup_wen=0;
logic [AW-1:0]                  lkup_waddr=0;
logic [RAM_DW-1:0]              lkup_wdata=0;
logic [AW-1:0]                  lkup_raddr;
logic [AW-1:0]                  lock_lkup_raddr;
logic [RAM_DW-1:0]              lkup_rdata;
// logic [AW-1:0]                  lock_lkup_id=0;

logic [15:0]                    rst_cnt=0;
logic                           rst_st;

initial begin
    winfo.flow_id   = 0;
    winfo.flag      = 0;
end

assign lkup_raddr       = i_lkup_en ? i_lkup_id : lkup_waddr;

assign o_flow_id        = rinfo.flag==0 ? winfo.flow_id : rinfo.flow_id;
assign o_flow_id_valid  = st == S3_WAIT;
assign o_lkup_ready     = (st == S1_IDLE);
//---------------------------------------------------------------------------------------
// 查表维护                                                                                    
//---------------------------------------------------------------------------------------
`ifndef SIM_MOD
always@(posedge i_sys_clk) begin
    rst_cnt                             <= rst_cnt[15] ? rst_cnt : rst_cnt + 'd1;
    rst_st                              <= rst_cnt[15] ? 'd0 : 'd1;
end
`else 
always@(posedge i_sys_clk) begin
    rst_cnt                             <= rst_cnt[2] ? rst_cnt : rst_cnt + 'd1;
    rst_st                              <= rst_cnt[2] ? 'd0 : 'd1;
end
`endif
assign rinfo = lkup_rdata;
// assign winfo.flag = st == S3_WAIT && rinfo.flag==0 ? 'd1 : rinfo.flag;

always@(posedge i_sys_clk) begin
    if (rst_st) begin
        st                              <= S0_INIT;  
    end else if(i_txlist_rst) begin
        st                              <= S0_INIT;
        lkup_wen                        <= 'd0;
        lkup_waddr                      <= 'd0;
        lkup_wdata                      <= 'd0;
        winfo.flow_id                   <= 'd0;
    end else begin
        case (st)
            S0_INIT:begin 
                st                      <= lkup_wen && lkup_waddr == (RAM_DP - 'd1) ? S1_IDLE : S0_INIT ;
                lkup_wen                <= lkup_wen && lkup_waddr == (RAM_DP - 'd1) ? 'd0 : 'd1;
                lkup_waddr              <= lkup_wen ? lkup_waddr + 'd1 : lkup_waddr;
            end 
            S1_IDLE:begin 
                st                      <= i_lkup_en ? S3_WAIT : S1_IDLE;
                lock_lkup_raddr         <= i_lkup_id;
                lkup_wen                <= 'd0;
            end 
            S3_WAIT:begin 
                st                      <= rinfo.flag==0 ? S4_UPDATA : S1_IDLE;

                lkup_wen                <= rinfo.flag==0 ? 'd1 : 'd0;
                lkup_waddr              <= lock_lkup_raddr;
                lkup_wdata              <= {1'b1,winfo.flow_id};

                winfo.flow_id           <= rinfo.flag==0 ? winfo.flow_id + 'd1 : winfo.flow_id;
            end 
            S4_UPDATA:begin //更新表
                st                      <= S1_IDLE;
                lkup_wen                <= 'd0;
                // o_flow_id_valid         <= 'd0;
            end 
            default: st                 <= S0_INIT;
        endcase
    end
end


xpm_ram_sdpram#(
    .VIVADO_VERSION                     ("2022.2"                  ),//"2017.4"
    .ADDR_WIDTH_A                       (AW                        ),//Range: 1 - 20. Default value = 6.
    .ADDR_WIDTH_B                       (AW                        ),//Range: 1 - 20. Default value = 6.
    .CLOCKING_MODE                      ("common_clock"            ),//Allowed values: common_clock, independent_clock. Default value = common_clock.
    .MEMORY_PRIMITIVE                   ("block"                   ),//Allowed values: auto, block, distributed, ultra. Default value = auto.
    .READ_DATA_WIDTH_B                  (RAM_DW                    ),//Range: 1 - 4608. Default value = 32.
    .READ_LATENCY_B                     (1                         ),//Range: 0 - 100. Default value = 2.
    .WRITE_DATA_WIDTH_A                 (RAM_DW                    ),//Range: 1 - 4608. Default value = 32.
    .WRITE_MODE_B                       ("read_first"              ) //Allowed values: read_first, no_change, write_first. Default value = read_first.
   
)txlist_lkup(
    .i_wrclk                            (i_sys_clk                 ),
    .i_ena                              (1'b1                      ),
    .i_wen                              (lkup_wen                  ),
    .i_wraddra                          (lkup_waddr                ),
    .i_wrdataa                          (lkup_wdata                ),
    .i_rdclk                            (i_sys_clk                 ),
    .i_enb                              (1'b1                      ),
    .i_rdaddrb                          (lkup_raddr                ),
    .o_rddatab                          (lkup_rdata                ) 
);



endmodule
