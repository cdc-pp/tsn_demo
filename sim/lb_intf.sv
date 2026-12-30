`timescale 1ns/1ps
interface lb_intf(input logic clk);

    logic       wr;
    logic       rd;
    wire        rack;
    logic[31:0] wdata;
    wire [31:0] rdata;
    logic[10:0] addr;
    wire        rstn_53m;
    wire        gtx_rx_fsm_rst_done;

    logic       pcie_user_reset;

    logic       rx_q5_empty;
    logic       rx_q7_empty;
    logic       rx_q6_empty;
    logic       rx_q3_empty;
    logic       rx_q0_empty;
    logic       tx_q5_empty;
    logic       tx_q7_empty;
    logic       tx_q6_empty;
    logic       tx_q3_empty;
    logic       tx_q0_empty;
    logic       tx_q5_full ;
    logic       tx_q7_full ;
    logic       tx_q6_full ;
    logic       tx_q3_full ;
    logic       tx_q0_full ;
    wire        link0;
    wire        link1;

    logic       fc_rx_wrapper_reset0;
    logic       fc_rx_wrapper_reset1;

    initial
    begin
        wr=0;
        rd=0;
        addr=0;
        wdata=0;
        fc_rx_wrapper_reset0=0;
        fc_rx_wrapper_reset1=0;
    end
endinterface
