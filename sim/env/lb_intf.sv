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

    wire        tx_q5_empty;
    wire        tx_q7_empty;
    wire        tx_q6_empty;
    wire        tx_q3_empty;
    wire        tx_q0_empty;

    wire        tx_q5_full;
    wire        tx_q7_full;
    wire        tx_q6_full;
    wire        tx_q3_full;
    wire        tx_q0_full;

    wire        rx_q5_empty;
    wire        rx_q7_empty;
    wire        rx_q6_empty;
    wire        rx_q3_empty;
    wire        rx_q0_empty;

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
