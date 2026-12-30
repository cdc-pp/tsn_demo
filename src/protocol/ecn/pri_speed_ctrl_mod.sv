`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/04/11 10:20:00
// Design Name:
// Module Name: pri_speed_ctrl_mod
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

module pri_speed_ctrl_mod#(
    parameter                       CHNL        = 256   ,
    parameter                       CHNL_DW     = 8     ,
    parameter                       ILA_ENA     = 0
)(
    input                           sys_clk             ,
    input                           sys_rst             ,

    input                           tx_vld              ,
    input           [CHNL_DW-1:0]   tx_chnl             ,
    input           [2:0]           tx_pri              ,

    input                           cfg_port_wren       ,
    input           [CHNL_DW-1:0]   cfg_port_addr       ,
    input                           cfg_port_write_port ,

    input           [7:0]           sch_pri_tready      ,
    input           [CHNL-1:0]      sch_txcnt_vld       ,
    input           [CHNL-1:0]      sch_queue_tready    ,
    output  logic   [CHNL-1:0]      sch_queue_txen
);

logic           [CHNL-1:0][2:0]     ecn_tx_pri          ;
logic           [CHNL-1:0]          ecn_tx_porten       ;
logic           [7:0][CHNL-1:0]     chnl_pri_en         ;

logic           [7:0]               pri_vld             ;
logic           [CHNL-1:0]          pri_pcie_txen       ;


//每个通道的优先级配置
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        ecn_tx_pri              <= {CHNL{3'b0}};
    else if(tx_vld)
        ecn_tx_pri[tx_chnl]     <= tx_pri;
end

always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        ecn_tx_porten               <= 1'b1;
    else if(cfg_port_wren)
        ecn_tx_porten[cfg_port_addr]<= cfg_port_write_port;
end

//前级优先级发送使能
generate for(genvar aa = 0; aa < 8; aa = aa + 1)begin
    for(genvar ii = 0; ii < CHNL; ii = ii + 1) begin
        // assign chnl_pri_en[aa][ii] = (ecn_tx_pri[ii] == aa) ? (sch_txcnt_vld[ii] & sch_queue_tready[ii] & ecn_tx_porten[ii]) : 1'b0;
        always @(posedge sys_clk , posedge sys_rst) begin
            if(sys_rst)
                chnl_pri_en[aa][ii] <= 1'b0;
            else if(ecn_tx_pri[ii] == aa)
                chnl_pri_en[aa][ii] <= sch_txcnt_vld[ii] & sch_queue_tready[ii] & ecn_tx_porten[ii];
            else 
                chnl_pri_en[aa][ii] <= 1'b0;
        end 
    end
end
endgenerate

//根据后级的反压与前级发送使能得出0-7优先级的最高优先级的发送使能
always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)
        pri_vld     <= 8'b0000_0000;
    else if(chnl_pri_en[7] && sch_pri_tready[7])
        pri_vld     <= 8'b1000_0000;
    else if(chnl_pri_en[6] && sch_pri_tready[6])
        pri_vld     <= 8'b0100_0000;
    else if(chnl_pri_en[5] && sch_pri_tready[5])
        pri_vld     <= 8'b0010_0000;
    else if(chnl_pri_en[4] && sch_pri_tready[4])
        pri_vld     <= 8'b0001_0000;
    else if(chnl_pri_en[3] && sch_pri_tready[3])
        pri_vld     <= 8'b0000_1000;
    else if(chnl_pri_en[2] && sch_pri_tready[2])
        pri_vld     <= 8'b0000_0100;
    else if(chnl_pri_en[1] && sch_pri_tready[1])
        pri_vld     <= 8'b0000_0010;
    else if(chnl_pri_en[0] && sch_pri_tready[0])
        pri_vld     <= 8'b0000_0001;
    else
        pri_vld     <= 8'b0000_0000;
end


//根据优先级SP调度重新使能每个端口的DMA使能

//assign sch_queue_txen = pri_pcie_txen & ecn_tx_porten;

always @(posedge sys_clk , posedge sys_rst) begin
    if(sys_rst)begin
		sch_queue_txen <= {CHNL{1'b0}};
	end
	else begin
		sch_queue_txen <= pri_pcie_txen & ecn_tx_porten;
	end
end

generate for(genvar ii = 0; ii < CHNL; ii = ii + 1) begin
    always @(posedge sys_clk , posedge sys_rst) begin
        if(sys_rst)
            pri_pcie_txen[ii]    <= 1'b0;
        else if(pri_vld[ecn_tx_pri[ii]])
            pri_pcie_txen[ii]    <= 1'b1;
        else
            pri_pcie_txen[ii]    <= 1'b0;
    end
end
endgenerate

endmodule
