`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/10/19 10:59:01
// Design Name: 
// Module Name: glb_manager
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

import pci_pkg::*;

module glb_manager#(
    parameter                           ADDR_WAITH                 = 32    ,
    parameter                           DATA_WAITH                 = 32    
)(
    input                               i_clk_100m                 ,
    input                               i_sys_clk                  ,
    input                               i_sys_rstn                 ,

    input                               i_wr_en                    ,
    input              [ADDR_WAITH-1: 0]i_wr_addr                  ,
    input              [DATA_WAITH-1: 0]i_wr_data                  ,
    input                               i_rd_en                    ,
    input              [ADDR_WAITH-1: 0]i_rd_addr                  ,
    output logic       [DATA_WAITH-1: 0]o_rd_data                  ,
    output logic                        o_rd_data_valid            ,

    output logic                        o_soft_rst                 ,
    output flash_ctl                    o_flash_ctl                ,
    input  flash_ctl                    i_flash_ctl                ,
    output logic [31:0]                 o_rflow_timeout            ,//接收流buf超时窗口
    output logic                        o_txlist_rst               ,//发送表复位
    output logic                        o_rxlist_rst               ,//接收表复位
    output logic [15:0]                 o_vlan_id                  ,//vlan id默认值
    output logic                        o_q0_rxvlan_en             ,//Q0 接收带VLAN帧使能开关
    output logic [15:0]                 o_hsip_16bit               ,//ip 高16bit
    output logic [47:0]                 o_dmac                     ,//目的MAC
    output logic [47:0]                 o_smac                     ,//ԴMAC
    output logic [1:0]                  o_port_en                  ,
    output logic [15:0]                 o_udp_dport                ,
    count_en_intf.sinput                i_count_en                 ,
    //接收DMA 索引
    output logic [12:0]                 o0_rbuf_num                ,
    output logic                        o0_rbuf_num_valid          ,
    output logic [12:0]                 o3_rbuf_num                ,
    output logic                        o3_rbuf_num_valid          ,
    output logic [12:0]                 o5_rbuf_num                ,
    output logic                        o5_rbuf_num_valid          ,
    output logic [12:0]                 o6_rbuf_num                ,
    output logic                        o6_rbuf_num_valid          ,
    output logic [12:0]                 o7_rbuf_num                ,
    output logic                        o7_rbuf_num_valid          ,
    //发送DMA 索引
    output logic [31:0]                 o0_tbuf_inf                ,
    output logic                        o0_tbuf_inf_valid          ,
    output logic [31:0]                 o3_tbuf_inf                ,
    output logic                        o3_tbuf_inf_valid          ,
    output logic [31:0]                 o5_tbuf_inf                ,
    output logic                        o5_tbuf_inf_valid          ,
    output logic [31:0]                 o6_tbuf_inf                ,
    output logic                        o6_tbuf_inf_valid          ,
    output logic [31:0]                 o7_tbuf_inf                ,
    output logic                        o7_tbuf_inf_valid          ,
    //间接寄存器
    output ext_reg                      o_ext_reg                  ,
    input  ext_reg                      i_ext_reg                   

    );

    logic [ADDR_WAITH-1: 0]             test_reg;
    logic [31:0]                        pci_ext;
    logic [31:0]                        pci_ext_data;
    logic                               clr_cnt_en;

    logic [  15: 0]                     d_year          ,year          ;
    logic [   7: 0]                     d_month         ,month         ;
    logic [   7: 0]                     d_day           ,day           ;
    logic [   7: 0]                     d_hour          ,hour          ;
    logic [   7: 0]                     d_minute        ,minute        ;
    logic [   7: 0]                     d_second        ,second        ;
    logic [  11: 0]                     d_device_temp   ,device_temp   ;
    logic [  11: 0]                     d_device_vccint ,device_vccint ;
    logic [  11: 0]                     d_device_vccaux ,device_vccaux ;
    logic [  11: 0]                     d_device_vccbram,device_vccbram;
    logic                               d_ecc_error     ,ecc_error     ;

//---------------------------------------------------------------------------------------
// 测试寄存器
//---------------------------------------------------------------------------------------
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h14,0) u_test_reg(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,test_reg,);

//---------------------------------------------------------------------------------------
//软件复位寄存器    
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if(!i_sys_rstn) begin 
        o_soft_rst                      <= 'd0;
    end else if(i_wr_en && i_wr_addr == 32'h18) begin
        o_soft_rst                      <= i_wr_data[0];
    end
end
//---------------------------------------------------------------------------------------
// flash 控制                                                                                    
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if(!i_sys_rstn) begin 
        o_flash_ctl.flash_chip_sel      <= 'd0;
    end else if(i_wr_en && i_wr_addr == 32'h20) begin
        o_flash_ctl.flash_chip_sel      <= i_wr_data[0];
    end
end
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h2C,32'h08000000) u_flash_data(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o_flash_ctl.flash_ctl_datao,o_flash_ctl.flash_ctl_vld);

//---------------------------------------------------------------------------------------
// 接收 dma地址索引                                                                                    
//---------------------------------------------------------------------------------------
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h2C,0) u_rQ0(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o0_rbuf_num,o0_rbuf_num_valid);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h30,0) u_rQ3(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o3_rbuf_num,o3_rbuf_num_valid);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h34,0) u_rQ5(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o5_rbuf_num,o5_rbuf_num_valid);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h38,0) u_rQ6(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o6_rbuf_num,o6_rbuf_num_valid);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h3C,0) u_rQ7(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o7_rbuf_num,o7_rbuf_num_valid);

wr_reg#(ADDR_WAITH,DATA_WAITH,32'h40,0) u_tQ0(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o0_tbuf_inf,o0_tbuf_inf_valid);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h44,0) u_tQ3(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o3_tbuf_inf,o3_tbuf_inf_valid);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h48,0) u_tQ5(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o5_tbuf_inf,o5_tbuf_inf_valid);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h4C,0) u_tQ6(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o6_tbuf_inf,o6_tbuf_inf_valid);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h50,0) u_tQ7(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o7_tbuf_inf,o7_tbuf_inf_valid);
//---------------------------------------------------------------------------------------
// 间接寄存器                                                                                    
//---------------------------------------------------------------------------------------
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h54,0) u_ext_waddr(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,pci_ext,o_ext_reg.exte_addr_valid);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h58,0) u_ext_wdata(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,pci_ext_data,);
assign o_ext_reg.exte_reg_rec  = 1'b1;//(pci_ext[29]==1'b0)  ? 1'b1 : 1'b0 ; 地址接收发送是分开的所以不用区分接收和发送
assign o_ext_reg.exte_reg_send = 1'b1;//(pci_ext[29]==1'b1)  ? 1'b1 : 1'b0 ;
assign o_ext_reg.exte_reg_rd   =(pci_ext[31]==1'b0)  ? 1'b1 : 1'b0 ;
assign o_ext_reg.exte_reg_wr   =(pci_ext[31]==1'b1)  ? 1'b1 : 1'b0 ;
assign o_ext_reg.exte_reg_addr = pci_ext[16:0];
assign o_ext_reg.exte_reg_data = pci_ext_data;
//---------------------------------------------------------------------------------------
// 配置                                                                                    
//---------------------------------------------------------------------------------------
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h5C,32'h7A120) u_timeout(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o_rflow_timeout,);

always@(posedge i_sys_clk) begin
    if(!i_sys_rstn) begin 
        o_txlist_rst                    <= 'd0;
    end else if(i_wr_en && i_wr_addr == 32'h60) begin
        o_txlist_rst                    <= i_wr_data[0];
    end
end
always@(posedge i_sys_clk) begin
    if(!i_sys_rstn) begin 
        o_rxlist_rst                    <= 'd0;
    end else if(i_wr_en && i_wr_addr == 32'h64) begin
        o_rxlist_rst                    <= i_wr_data[0];
    end
end
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h68,16'h0000) u_vlanid(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o_vlan_id,);
always@(posedge i_sys_clk) begin
    if(!i_sys_rstn) begin 
        o_q0_rxvlan_en                    <= 'd0;
    end else if(i_wr_en && i_wr_addr == 32'h6C) begin
        o_q0_rxvlan_en                    <= i_wr_data[0];
    end
end
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h70,16'hC0A8) u_Q0_en(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o_hsip_16bit,);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h74,32'hffff_ffff) u_ldmac(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o_dmac[31:0],);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'h78,32'hffff_ffff) u_hdmac(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o_dmac[47:32],);

wr_reg#(ADDR_WAITH,DATA_WAITH,32'hB8,32'hffff_ffff) u_lsmac(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o_smac[31:0],);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'hBC,32'hffff_ffff) u_hsmac(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o_smac[47:32],);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'hC0,32'h3) u_porten(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o_port_en,);
wr_reg#(ADDR_WAITH,DATA_WAITH,32'hC4,16'hffff) u_udp_dport(i_sys_clk,i_sys_rstn,i_wr_en,i_wr_addr,i_wr_data,o_udp_dport,);

//---------------------------------------------------------------------------------------
// 统计清零寄存器                                                                                    
//---------------------------------------------------------------------------------------
logic [31:0]    q0_tx_cnt       , q0_rx_cnt     ;
logic [31:0]    q3_tx_cnt       , q3_rx_cnt     ;
logic [31:0]    q5_tx_cnt       , q5_rx_cnt     ;
logic [31:0]    q6_tx_cnt       , q6_rx_cnt     ;
logic [31:0]    q7_tx_cnt       , q7_rx_cnt     ;
logic [31:0]    total_tx_cnt    , total_rx_cnt  ;
logic [31:0]    q5_txiu_cnt     , q5_rxiu_cnt   ;

logic [31:0]    q0_bufful_rxdsip_cnt     ;
logic [31:0]    q3_bufful_rxdsip_cnt     ;
logic [31:0]    q5_bufful_rxdsip_cnt     ;
logic [31:0]    q6_bufful_rxdsip_cnt     ;
logic [31:0]    q7_bufful_rxdsip_cnt     ;
logic [31:0]    q5_multi_rxdsip_cnt      ;

logic [31:0]    arbit_q0_reqhead_cnt         ;
logic [31:0]    arbit_q3_reqhead_cnt         ;
logic [31:0]    arbit_q6_reqhead_cnt         ;
logic [31:0]    arbit_q7_reqhead_cnt         ;
logic [31:0]    arbit_q5_reqhead_cnt         ;
logic [31:0]    arbit_q5_reqhead_seqerr_cnt  ;

//发送
clr_mod u_Q0_tx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.q0_tframe_cnt_en,clr_cnt_en,q0_tx_cnt);
clr_mod u_Q3_tx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.q3_tframe_cnt_en,clr_cnt_en,q3_tx_cnt);
clr_mod u_Q5_tx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.q5_tframe_cnt_en,clr_cnt_en,q5_tx_cnt);
clr_mod u_Q6_tx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.q6_tframe_cnt_en,clr_cnt_en,q6_tx_cnt);
clr_mod u_Q7_tx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.q7_tframe_cnt_en,clr_cnt_en,q7_tx_cnt);
clr_mod u_tatol_tx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.tatol_tframe_cnt_en,clr_cnt_en,total_tx_cnt);
clr_mod u_Q5_tx_iu_cnt(i_sys_clk,i_sys_rstn,i_count_en.q5_txiu_cnt_en,clr_cnt_en,q5_txiu_cnt);
//接收
clr_mod u_Q0_rx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.q0_rframe_cnt_en,clr_cnt_en,q0_rx_cnt);
clr_mod u_Q3_rx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.q3_rframe_cnt_en,clr_cnt_en,q3_rx_cnt);
clr_mod u_Q5_rx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.q5_rframe_cnt_en,clr_cnt_en,q5_rx_cnt);
clr_mod u_Q6_rx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.q6_rframe_cnt_en,clr_cnt_en,q6_rx_cnt);
clr_mod u_Q7_rx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.q7_rframe_cnt_en,clr_cnt_en,q7_rx_cnt);
clr_mod u_tatol_rx_frame_cnt(i_sys_clk,i_sys_rstn,i_count_en.tatol_rframe_cnt_en,clr_cnt_en,total_rx_cnt);
clr_mod u_Q5_rx_iu_cnt(i_sys_clk,i_sys_rstn,i_count_en.q5_rxiu_cnt_en,clr_cnt_en,q5_rxiu_cnt);

clr_mod u_Q0_bufful_rxdsip_cnt(i_sys_clk,i_sys_rstn,i_count_en.q0_bufful_dsip_en,clr_cnt_en,q0_bufful_rxdsip_cnt);
clr_mod u_Q3_bufful_rxdsip_cnt(i_sys_clk,i_sys_rstn,i_count_en.q3_bufful_dsip_en,clr_cnt_en,q3_bufful_rxdsip_cnt);
clr_mod u_Q5_bufful_rxdsip_cnt(i_sys_clk,i_sys_rstn,i_count_en.q5_bufful_dsip_en,clr_cnt_en,q5_bufful_rxdsip_cnt);
clr_mod u_Q6_bufful_rxdsip_cnt(i_sys_clk,i_sys_rstn,i_count_en.q6_bufful_dsip_en,clr_cnt_en,q6_bufful_rxdsip_cnt);
clr_mod u_Q7_bufful_rxdsip_cnt(i_sys_clk,i_sys_rstn,i_count_en.q7_bufful_dsip_en,clr_cnt_en,q7_bufful_rxdsip_cnt);
clr_mod u_Q5_multi_rxdsip_cnt(i_sys_clk,i_sys_rstn,i_count_en.q5_multi_dsip_en,clr_cnt_en,q5_multi_rxdsip_cnt);

clr_mod u_Q0_arbit_cnt(i_sys_clk,i_sys_rstn,i_count_en.arbit_q0_reqhead_en,clr_cnt_en,arbit_q0_reqhead_cnt);
clr_mod u_Q3_arbit_cnt(i_sys_clk,i_sys_rstn,i_count_en.arbit_q3_reqhead_en,clr_cnt_en,arbit_q3_reqhead_cnt);
clr_mod u_Q6_arbit_cnt(i_sys_clk,i_sys_rstn,i_count_en.arbit_q6_reqhead_en,clr_cnt_en,arbit_q6_reqhead_cnt);
clr_mod u_Q7_arbit_cnt(i_sys_clk,i_sys_rstn,i_count_en.arbit_q7_reqhead_en,clr_cnt_en,arbit_q7_reqhead_cnt);
clr_mod u_Q5_arbit_cnt(i_sys_clk,i_sys_rstn,i_count_en.arbit_q5_reqhead_en,clr_cnt_en,arbit_q5_reqhead_cnt);
clr_mod u_Q5_arbit_seqerr_cnt(i_sys_clk,i_sys_rstn,i_count_en.arbit_q5_reqhead_seqerr,clr_cnt_en,arbit_q5_reqhead_seqerr_cnt);


always@(posedge i_sys_clk) begin
    if(!i_sys_rstn) begin 
        clr_cnt_en                      <= 'd0;
    end else if(i_wr_en && i_wr_addr == 32'hB4 && i_wr_data[0] == 'd1) begin
        clr_cnt_en                      <= 'd1;
    end else begin 
        clr_cnt_en                      <= 'd0;
    end 
end
//---------------------------------------------------------------------------------------
//读寄存器
//---------------------------------------------------------------------------------------
always@(posedge i_sys_clk) begin
    if (i_sys_rstn==0) begin
        o_rd_data_valid                 <= 'd0;
    end else if(i_ext_reg.exte_rdata_valid) begin
        o_rd_data_valid                 <= 'd1;
    end else if(i_rd_en && i_rd_addr ==  'h58) begin//回读间接寄存器
        o_rd_data_valid                 <= 'd0;
    end else if(i_rd_en) begin
        o_rd_data_valid                 <= 'd1;
    end else begin
        o_rd_data_valid                 <= 'd0;
    end
end 

always@(posedge i_sys_clk) begin
    if(!i_sys_rstn) begin 
        o_rd_data                       <= 'd0;
    end else begin
        case (i_rd_addr)
            'h00: begin o_rd_data       <= PRJ_CODE;                         end   
            'h04: begin o_rd_data       <= C_VTB;                            end //客户版本
            'h08: begin o_rd_data       <= NMD;                              end //年月日
            'h0C: begin o_rd_data       <= SMS;                              end //时分秒
            'h10: begin o_rd_data       <= {device_temp,device_vccint,8'd0}; end 
            'h14: begin o_rd_data       <= test_reg;                         end 
            'h18: begin o_rd_data       <= {31'd0,o_soft_rst};               end 
            'h20: begin o_rd_data       <= {31'd0,o_flash_ctl.flash_chip_sel}; end 
            'h24: begin 
                        o_rd_data       <= {o_flash_ctl.flash_ctl_datao[31],
                                            i_flash_ctl.flash_write_done,
                                            o_flash_ctl.flash_ctl_datao[29],
                                            i_flash_ctl.flash_read_done,
                                            o_flash_ctl.flash_ctl_datao[27],
                                            11'd0,
                                            i_flash_ctl.flash_read_data,
                                            o_flash_ctl.flash_ctl_datao[7:0]};
                        
                    end 
            'h28: begin o_rd_data       <= G_VTB;                            end //公司版本 
            'h2C: begin o_rd_data       <= o0_rbuf_num;                      end
            'h30: begin o_rd_data       <= o3_rbuf_num;                      end
            'h34: begin o_rd_data       <= o5_rbuf_num;                      end
            'h38: begin o_rd_data       <= o6_rbuf_num;                      end
            'h3C: begin o_rd_data       <= o7_rbuf_num;                      end

            'h40: begin o_rd_data       <= o0_tbuf_inf;                      end
            'h44: begin o_rd_data       <= o3_tbuf_inf;                      end
            'h48: begin o_rd_data       <= o5_tbuf_inf;                      end
            'h4C: begin o_rd_data       <= o6_tbuf_inf;                      end
            'h50: begin o_rd_data       <= o7_tbuf_inf;                      end
            
            'h54: begin o_rd_data       <= pci_ext;                          end
            'h58: begin o_rd_data       <= i_ext_reg.exte_rdata;             end //间接寄存器读
            'h5C: begin o_rd_data       <= o_rflow_timeout;                  end //接收流超时
            'h60: begin o_rd_data       <= {31'd0,o_txlist_rst};             end //发送建表复位操作
            'h64: begin o_rd_data       <= {31'd0,o_rxlist_rst};             end //接收建表复位操作
            'h68: begin o_rd_data       <= o_vlan_id;                        end //VLAN ID 默认值
            'h6C: begin o_rd_data       <= {31'd0,o_q0_rxvlan_en};           end //Q0 接收带VLAN字段的开关
            'h70: begin o_rd_data       <= {16'd0,o_hsip_16bit};             end //IP高16bit配置
            'h74: begin o_rd_data       <= o_dmac[31:0];                     end //目的MAC低32bit
            'h78: begin o_rd_data       <= {16'd0,o_dmac[47:32]};            end //目的MAC高16bit
            //统计寄存器
            'h7C: begin o_rd_data       <= q0_tx_cnt;                        end 
            'h80: begin o_rd_data       <= q3_tx_cnt;                        end 
            'h84: begin o_rd_data       <= q5_tx_cnt;                        end 
            'h88: begin o_rd_data       <= q6_tx_cnt;                        end 
            'h8C: begin o_rd_data       <= q7_tx_cnt;                        end 
            'h90: begin o_rd_data       <= total_tx_cnt;                     end 
            'h94: begin o_rd_data       <= q0_rx_cnt;                        end 
            'h98: begin o_rd_data       <= q3_rx_cnt;                        end 
            'h9C: begin o_rd_data       <= q5_rx_cnt;                        end 
            'hA0: begin o_rd_data       <= q6_rx_cnt;                        end 
            'hA4: begin o_rd_data       <= q7_rx_cnt;                        end 
            'hA8: begin o_rd_data       <= total_rx_cnt;                     end 
            'hAC: begin o_rd_data       <= q5_txiu_cnt;                      end 
            'hB0: begin o_rd_data       <= q5_rxiu_cnt;                      end 
            'hB8: begin o_rd_data       <= o_smac[31:0];                     end 
            'hBC: begin o_rd_data       <= {16'd0,o_smac[47:32]};            end 
            'hC0: begin o_rd_data       <= {30'd0,o_port_en};                end 
            'hC4: begin o_rd_data       <= {16'd0,o_udp_dport};              end 

            'hC8: begin o_rd_data       <= q0_bufful_rxdsip_cnt;             end 
            'hCC: begin o_rd_data       <= q3_bufful_rxdsip_cnt;             end 
            'hD0: begin o_rd_data       <= q5_bufful_rxdsip_cnt;             end 
            'hD4: begin o_rd_data       <= q6_bufful_rxdsip_cnt;             end 
            'hD8: begin o_rd_data       <= q7_bufful_rxdsip_cnt;             end 
            'hDC: begin o_rd_data       <= arbit_q0_reqhead_cnt       ;      end 
            'hE0: begin o_rd_data       <= arbit_q3_reqhead_cnt       ;      end 
            'hE4: begin o_rd_data       <= arbit_q6_reqhead_cnt       ;      end 
            'hE8: begin o_rd_data       <= arbit_q7_reqhead_cnt       ;      end 
            'hEC: begin o_rd_data       <= arbit_q5_reqhead_cnt       ;      end 
            'hF0: begin o_rd_data       <= arbit_q5_reqhead_seqerr_cnt;      end 
            'hF4: begin o_rd_data       <= q5_multi_rxdsip_cnt;              end 

            default: begin o_rd_data    <= o_rd_data;                        end
        endcase
    end
end

//---------------------------------------------------------------------------------------
// 编译时间                                                                                    
//---------------------------------------------------------------------------------------
logic rstn_100m;
xpm_cdc_async_rst #(
    .DEST_SYNC_FF(4),.INIT_SYNC_FF(0),.RST_ACTIVE_HIGH(0)
 )
 u_mon_rst (
    .dest_arst(rstn_100m), .dest_clk(i_clk_100m),.src_arst(i_sys_rstn)
 );
xpm_cdc_array_single #(
    .DEST_SYNC_FF(4),.INIT_SYNC_FF(0),.SIM_ASSERT_CHK(0),.SRC_INPUT_REG(1),.WIDTH(105)
)
u_mon_pam (
    .dest_out                           (
                                            {
                                            year          ,
                                            month         ,
                                            day           ,
                                            hour          ,
                                            minute        ,
                                            second        ,
                                            device_temp   ,
                                            device_vccint ,
                                            device_vccaux ,
                                            device_vccbram,
                                            ecc_error     
                                            }
                                        ),
    .dest_clk                           (i_sys_clk                 ),
    .src_clk                            (i_clk_100m                ),
    .src_in                             (
                                            {
                                            d_year          ,
                                            d_month         ,
                                            d_day           ,
                                            d_hour          ,
                                            d_minute        ,
                                            d_second        ,
                                            d_device_temp   ,
                                            d_device_vccint ,
                                            d_device_vccaux ,
                                            d_device_vccbram,
                                            d_ecc_error     
                                            }                    
                                        ) 
);

`ifndef SIM_MOD

monitor_7s u_monitor(
    .clk                                (i_clk_100m                ),
    .rst_n                              (rstn_100m                 ),
//output
    .year                               (d_year                    ),
    .month                              (d_month                   ),
    .day                                (d_day                     ),
    .hour                               (d_hour                    ),
    .minute                             (d_minute                  ),
    .second                             (d_second                  ),
    .device_temp                        (d_device_temp             ),
    .device_vccint                      (d_device_vccint           ),
    .device_vccaux                      (d_device_vccaux           ),
    .device_vccbram                     (d_device_vccbram          ),
    .ecc_error                          (d_ecc_error               ),
    .fpga_id                            (                          ) 
);

`endif 

endmodule
//写寄存器模块
module wr_reg #(
    parameter                           ADDR_WAITH                 = 32    ,
    parameter                           DATA_WAITH                 = 32    ,
    parameter                           ADDR                       = 32'h0 ,    
    parameter                           INIT                       = 32'h0    

)(
    input                               i_clk                      ,
    input                               i_rstn                     ,
    input                               i_wen                      ,
    input              [ADDR_WAITH-1: 0]i_waddr                    ,
    input              [DATA_WAITH-1: 0]i_wdata                    ,
    output logic       [DATA_WAITH-1: 0]o_wdata                    ,
    output logic                        o_wdata_valid                    
);
    
always@(posedge i_clk) begin
    if(!i_rstn) begin 
        o_wdata                         <= INIT;
        o_wdata_valid                   <= 'd0;
    end else if(i_wen && i_waddr == ADDR) begin
        o_wdata                         <= i_wdata;
        o_wdata_valid                   <= 'd1;
    end else begin 
        o_wdata_valid                   <= 'd0;
    end 
end

endmodule
//统计寄存器
module clr_mod (
    input                               i_clk                      ,
    input                               i_rstn                     ,
    input                               i_tx_cnt_en                ,     
    input                               i_txclr_cnt_en             ,  
    output logic [31:0]                 o_tx_cnt
);
    
always@(posedge i_clk) begin
    if(!i_rstn) begin 
        o_tx_cnt                        <= 'd0;
    end else if(i_tx_cnt_en && i_txclr_cnt_en) begin //
        o_tx_cnt                        <= 'd1;
    end else if(i_tx_cnt_en) begin //累加
        o_tx_cnt                        <= o_tx_cnt + 'd1;
    end else if(i_txclr_cnt_en) begin //清零
        o_tx_cnt                        <= 'd0;
    end 
end

endmodule
