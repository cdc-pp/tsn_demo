`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/02 17:41:35
// Design Name: 
// Module Name: disp_en_intf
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


interface count_en_intf;
    logic                          q0_tframe_cnt_en            ;
    logic                          q3_tframe_cnt_en            ;
    logic                          q5_tframe_cnt_en            ;
    logic                          q6_tframe_cnt_en            ;
    logic                          q7_tframe_cnt_en            ;
    logic                          tatol_tframe_cnt_en         ;//发送总帧统计
    logic                          q5_txiu_cnt_en              ;//q5 消息发送统计

    logic                          q0_rframe_cnt_en            ;
    logic                          q3_rframe_cnt_en            ;
    logic                          q5_rframe_cnt_en            ;
    logic                          q6_rframe_cnt_en            ;
    logic                          q7_rframe_cnt_en            ;
    logic                          tatol_rframe_cnt_en         ;//接收总帧统计
    logic                          q5_rxiu_cnt_en              ;//q5 消息接收统计
    logic                          q0_bufful_dsip_en           ;
    logic                          q3_bufful_dsip_en           ;
    logic                          q5_bufful_dsip_en           ;
    logic                          q6_bufful_dsip_en           ;
    logic                          q7_bufful_dsip_en           ; 
    logic                          q5_multi_dsip_en            ; 

    logic                          arbit_q0_reqhead_en         ;//arbit_dma_wreq 模块统计
    logic                          arbit_q3_reqhead_en         ;
    logic                          arbit_q6_reqhead_en         ;
    logic                          arbit_q7_reqhead_en         ;
    logic                          arbit_q5_reqhead_en         ;
    logic                          arbit_q5_reqhead_seqerr     ;

modport sinput (
    input                          q0_tframe_cnt_en            ,
    input                          q3_tframe_cnt_en            ,
    input                          q5_tframe_cnt_en            ,
    input                          q6_tframe_cnt_en            ,
    input                          q7_tframe_cnt_en            ,
    input                          tatol_tframe_cnt_en         ,//发送总帧统计
    input                          q5_txiu_cnt_en              ,//q5 消息发送统计

    input                          q0_rframe_cnt_en            ,
    input                          q3_rframe_cnt_en            ,
    input                          q5_rframe_cnt_en            ,
    input                          q6_rframe_cnt_en            ,
    input                          q7_rframe_cnt_en            ,
    input                          tatol_rframe_cnt_en         ,//接收总帧统计
    input                          q5_rxiu_cnt_en              ,//q5 消息接收统计

    input                          q0_bufful_dsip_en           ,
    input                          q3_bufful_dsip_en           ,
    input                          q5_bufful_dsip_en           ,
    input                          q6_bufful_dsip_en           ,
    input                          q7_bufful_dsip_en           ,
    input                          q5_multi_dsip_en            ,

    input                          arbit_q0_reqhead_en         ,//arbit_dma_wreq 模块统计
    input                          arbit_q3_reqhead_en         ,
    input                          arbit_q6_reqhead_en         ,
    input                          arbit_q7_reqhead_en         ,
    input                          arbit_q5_reqhead_en         ,
    input                          arbit_q5_reqhead_seqerr
);

modport soutput (
    output                         q0_tframe_cnt_en            ,
    output                         q3_tframe_cnt_en            ,
    output                         q5_tframe_cnt_en            ,
    output                         q6_tframe_cnt_en            ,
    output                         q7_tframe_cnt_en            ,
    output                         tatol_tframe_cnt_en         ,//发送总帧统计
    output                         q5_txiu_cnt_en              ,//q5 消息发送统计

    output                         q0_rframe_cnt_en            ,
    output                         q3_rframe_cnt_en            ,
    output                         q5_rframe_cnt_en            ,
    output                         q6_rframe_cnt_en            ,
    output                         q7_rframe_cnt_en            ,
    output                         tatol_rframe_cnt_en         ,//接收总帧统计
    output                         q5_rxiu_cnt_en              ,//q5 消息接收统计
    
    output                         q0_bufful_dsip_en           ,
    output                         q3_bufful_dsip_en           ,
    output                         q5_bufful_dsip_en           ,
    output                         q6_bufful_dsip_en           ,
    output                         q7_bufful_dsip_en           ,
    output                         q5_multi_dsip_en            ,


    output                         arbit_q0_reqhead_en         ,//arbit_dma_wreq 模块统计
    output                         arbit_q3_reqhead_en         ,
    output                         arbit_q6_reqhead_en         ,
    output                         arbit_q7_reqhead_en         ,
    output                         arbit_q5_reqhead_en         ,
    output                         arbit_q5_reqhead_seqerr
);


endinterface //disp_en_intf
