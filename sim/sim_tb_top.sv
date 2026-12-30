`timescale 1ns/1ps
`include "udp_frame.sv"
`include "dma_tx_buffer.sv"

class xdma_dsc_element;
    bit[63:0] src_addr;
    bit[63:0] dst_addr;
    bit[31:0] len;
    real      timestamp;
endclass

class xdma_transaction;
    bit[63:0] address;
    int len;
    int poll;
    int pri;
    bit[7:0] data[];
endclass

module sim_tb_top();
    // import udp_pkg::*;

    // import uvm_pkg::*;
    // `include "uvm_macros.svh"
    // import eth10g_test_pkg::*;

parameter MAX_ETH_LEN = 1522;
parameter   BURST_SIZE=512;
parameter   DATA_WIDTH=128;
parameter   AXI_ADR_WIDTH=64;
localparam  STRB_WIDTH=DATA_WIDTH/8;
parameter  FLOW_BUF_MAX = 32*1024-16;

reg         pcie_rst_n;
reg         clk_156m;
logic       pcie_clk;
int         tx_buf_used_cnt;
int         tx_buf_used_num;
bit         host_busy;
udp_frame   tx_q0_rm_q[$];

// dma_rx_buffer rx_buf[4096];
dma_tx_buffer tx_buf[4096];

xdma_dsc_element xdma_h2c_req_q[$];
xdma_dsc_element xdma_c2h_req_q[$];

xdma_transaction dma_write_trans_q[$];
xdma_transaction dma_read_req_trans_q[$];
xdma_transaction dma_read_rsp_trans_q[$];

bit[9:0]  rx_pri0_avaliable_buf_q[$];
bit[9:0]  rx_pri3_avaliable_buf_q[$];
bit[9:0]  rx_pri5_avaliable_buf_q[$];
bit[9:0]  rx_pri6_avaliable_buf_q[$];
bit[9:0]  rx_pri7_avaliable_buf_q[$];

bit [15:0] sip_quence[$];
bit [15:0] tx_frame_cnt;

bit[63:0] wr_reg_q[$];
bit[11:0] tx_release_buf_q[$];


initial
begin
    clk_156m=1'b0;
    pcie_rst_n=1'b0;
    #100ns;
    pcie_rst_n=1'b1;
    forever
    begin
        #3.2;
        clk_156m=1'b0;
        #3.2;
        clk_156m=1'b1;
    end
end


lb_intf lb_if(u_dut.pcie_user_clk);

axi_lite_intf m_axil_vif(.clk(pcie_clk));
xdma_axi_intf xdma_axi_mst_if();
xdma_dsc_intf xdma_dsc_if(.clk(pcie_clk));

assign pcie_clk = u_dut.pcie_user_clk;

assign lb_if.rx_q5_empty    =u_dut.rx_manager_inst.Q5_wrapper_inst.Q5_packet_inst.u_dma_head_info.o_empty;
assign lb_if.rx_q7_empty    =u_dut.rx_manager_inst.Q7_rxdma.dma_wreq_mod_inst.u_dma_head_info.o_empty;
assign lb_if.rx_q6_empty    =u_dut.rx_manager_inst.Q6_rxdma.dma_wreq_mod_inst.u_dma_head_info.o_empty;
assign lb_if.rx_q3_empty    =u_dut.rx_manager_inst.Q3_rxdma.dma_wreq_mod_inst.u_dma_head_info.o_empty;
assign lb_if.rx_q0_empty    =u_dut.rx_manager_inst.Q0_rxdma.dma_wreq_mod_inst.u_dma_head_info.o_empty;


assign lb_if.tx_q5_empty    =u_dut.tx_manager_inst.cfg_buf_manager_inst.Q5_txbuf.u_xpm_fifo_gen.o_empty;
assign lb_if.tx_q7_empty    =u_dut.tx_manager_inst.cfg_buf_manager_inst.Q7_txbuf.u_xpm_fifo_gen.o_empty;
assign lb_if.tx_q6_empty    =u_dut.tx_manager_inst.cfg_buf_manager_inst.Q6_txbuf.u_xpm_fifo_gen.o_empty;
assign lb_if.tx_q3_empty    =u_dut.tx_manager_inst.cfg_buf_manager_inst.Q3_txbuf.u_xpm_fifo_gen.o_empty;
assign lb_if.tx_q0_empty    =u_dut.tx_manager_inst.cfg_buf_manager_inst.Q0_txbuf.u_xpm_fifo_gen.o_empty;

assign lb_if.tx_q5_full     =u_dut.tx_manager_inst.cfg_buf_manager_inst.Q5_txbuf.u_xpm_fifo_gen.o_full;
assign lb_if.tx_q7_full     =u_dut.tx_manager_inst.cfg_buf_manager_inst.Q7_txbuf.u_xpm_fifo_gen.o_full;
assign lb_if.tx_q6_full     =u_dut.tx_manager_inst.cfg_buf_manager_inst.Q6_txbuf.u_xpm_fifo_gen.o_full;
assign lb_if.tx_q3_full     =u_dut.tx_manager_inst.cfg_buf_manager_inst.Q3_txbuf.u_xpm_fifo_gen.o_full;
assign lb_if.tx_q0_full     =u_dut.tx_manager_inst.cfg_buf_manager_inst.Q0_txbuf.u_xpm_fifo_gen.o_full;

assign u_dut.pcie_top.u_pcie_5g_x4.m_axil_awaddr  = m_axil_vif.awaddr  ;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axil_awvalid = m_axil_vif.awvalid ;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axil_wdata   = m_axil_vif.wdata   ;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axil_wstrb   = m_axil_vif.wstrb   ;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axil_wvalid  = m_axil_vif.wvalid  ;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axil_bready  = m_axil_vif.bready  ;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axil_arvalid = m_axil_vif.arvalid ;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axil_araddr  = m_axil_vif.araddr  ;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axil_rready  = m_axil_vif.rready  ;

assign m_axil_vif.arready = u_dut.pcie_top.u_pcie_5g_x4.m_axil_arready;
assign m_axil_vif.rdata   = u_dut.pcie_top.u_pcie_5g_x4.m_axil_rdata  ;
assign m_axil_vif.rresp   = u_dut.pcie_top.u_pcie_5g_x4.m_axil_rresp  ;
assign m_axil_vif.rvalid  = u_dut.pcie_top.u_pcie_5g_x4.m_axil_rvalid ;
assign m_axil_vif.wready  = u_dut.pcie_top.u_pcie_5g_x4.m_axil_wready ;
assign m_axil_vif.bvalid  = u_dut.pcie_top.u_pcie_5g_x4.m_axil_bvalid ;
assign m_axil_vif.awready = u_dut.pcie_top.u_pcie_5g_x4.m_axil_awready;


assign u_dut.pcie_top.u_pcie_5g_x4.c2h_sts_0 = xdma_dsc_if.c2h_sts;
assign u_dut.pcie_top.u_pcie_5g_x4.h2c_sts_0 = xdma_dsc_if.h2c_sts;

assign xdma_dsc_if.c2h_dst_addr = u_dut.pcie_top.u_pcie_5g_x4.c2h_dsc_byp_dst_addr_0;
assign xdma_dsc_if.c2h_src_addr = u_dut.pcie_top.u_pcie_5g_x4.c2h_dsc_byp_src_addr_0;
assign xdma_dsc_if.c2h_len      = u_dut.pcie_top.u_pcie_5g_x4.c2h_dsc_byp_len_0;
assign xdma_dsc_if.c2h_load     = u_dut.pcie_top.u_pcie_5g_x4.c2h_dsc_byp_load_0;
assign u_dut.pcie_top.u_pcie_5g_x4.c2h_dsc_byp_ready_0      =xdma_dsc_if.c2h_ready;

assign xdma_dsc_if.h2c_dst_addr = u_dut.pcie_top.u_pcie_5g_x4.h2c_dsc_byp_dst_addr_0;
assign xdma_dsc_if.h2c_src_addr = u_dut.pcie_top.u_pcie_5g_x4.h2c_dsc_byp_src_addr_0;
assign xdma_dsc_if.h2c_len      = u_dut.pcie_top.u_pcie_5g_x4.h2c_dsc_byp_len_0;
assign xdma_dsc_if.h2c_load     = u_dut.pcie_top.u_pcie_5g_x4.h2c_dsc_byp_load_0;
assign u_dut.pcie_top.u_pcie_5g_x4.h2c_dsc_byp_ready_0      =xdma_dsc_if.h2c_ready;

assign xdma_axi_mst_if.m_axi_awready    = u_dut.pcie_top.u_pcie_5g_x4.m_axi_awready;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_awaddr     = xdma_axi_mst_if.m_axi_awaddr;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_awprot     = xdma_axi_mst_if.m_axi_awprot;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_awvalid    = xdma_axi_mst_if.m_axi_awvalid;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_awsize     = xdma_axi_mst_if.m_axi_awsize;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_awburst    = xdma_axi_mst_if.m_axi_awburst;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_awcache    = xdma_axi_mst_if.m_axi_awcache;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_awlen      = xdma_axi_mst_if.m_axi_awlen;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_awlock     = xdma_axi_mst_if.m_axi_awlock;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_awid       = xdma_axi_mst_if.m_axi_awid;

assign xdma_axi_mst_if.m_axi_wready     = u_dut.pcie_top.u_pcie_5g_x4.m_axi_wready;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_wdata      = xdma_axi_mst_if.m_axi_wdata;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_wstrb      = xdma_axi_mst_if.m_axi_wstrb;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_wvalid     = xdma_axi_mst_if.m_axi_wvalid;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_wlast      = xdma_axi_mst_if.m_axi_wlast;

assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_bready     = xdma_axi_mst_if.m_axi_bready;
assign xdma_axi_mst_if.m_axi_bresp      = u_dut.pcie_top.u_pcie_5g_x4.m_axi_bresp;
assign xdma_axi_mst_if.m_axi_bvalid     = u_dut.pcie_top.u_pcie_5g_x4.m_axi_bvalid;
assign xdma_axi_mst_if.m_axi_bid        = u_dut.pcie_top.u_pcie_5g_x4.m_axi_bid;

assign xdma_axi_mst_if.m_axi_arready    = u_dut.pcie_top.u_pcie_5g_x4.m_axi_arready;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_araddr     = xdma_axi_mst_if.m_axi_araddr;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_arprot     = xdma_axi_mst_if.m_axi_arprot;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_arvalid    = xdma_axi_mst_if.m_axi_arvalid;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_arsize     = xdma_axi_mst_if.m_axi_arsize;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_arburst    = xdma_axi_mst_if.m_axi_arburst;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_arcache    = xdma_axi_mst_if.m_axi_arcache;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_arlen      = xdma_axi_mst_if.m_axi_arlen;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_arlock     = xdma_axi_mst_if.m_axi_arlock;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_arid       = xdma_axi_mst_if.m_axi_arid;

assign xdma_axi_mst_if.m_axi_rdata      = u_dut.pcie_top.u_pcie_5g_x4.m_axi_rdata;
assign xdma_axi_mst_if.m_axi_rvalid     = u_dut.pcie_top.u_pcie_5g_x4.m_axi_rvalid;
assign xdma_axi_mst_if.m_axi_rresp      = u_dut.pcie_top.u_pcie_5g_x4.m_axi_rresp;
assign xdma_axi_mst_if.m_axi_rlast      = u_dut.pcie_top.u_pcie_5g_x4.m_axi_rlast;
assign xdma_axi_mst_if.m_axi_rid        = u_dut.pcie_top.u_pcie_5g_x4.m_axi_rid;
assign u_dut.pcie_top.u_pcie_5g_x4.m_axi_rready     = xdma_axi_mst_if.m_axi_rready;

lg2412_design_top u_dut(
    .eth_refclk_p(clk_156m),
    .eth_refclk_n(~clk_156m),
    .pcie_rst_n(pcie_rst_n)
);

//---------------------------------------------------------------------------------------
// main                                                                                    
//---------------------------------------------------------------------------------------
logic [31:0] l_radata,h_radata,version;
// parameter LG_VER0ID0= 12'd601;    /*???601*/
// parameter LG_VER0ID1= 8'd6;       /*????????? 01:16, 02?????9, 03??16D, 04??15D, 05??176 06??15T, 07?? 1810*/
// parameter LG_VER0ID2= 1'd0;       /*?????? 0??????  1??????*/ 
// parameter LG_VER0ID3= 2'd1;       /*????? 0??????????   1??????????*   2??????????   3??????????*/ 
// parameter LG_VER0ID4= 2'd0;       /*??????? 0????????2??   1????????3??*   2????????4??   3????????5??*/
// parameter LG_VER0ID5= 7'd3;       /*?????????0????????*/   

parameter LG_VER0ID0= 12'd601;    /*常数601*/
parameter LG_VER0ID1= 8'd6;       /*飞机型号定义 01:16, 02：无�??9, 03�??16D, 04�??15D, 05�??176 06�??15T, 07�?? 1810*/
parameter LG_VER0ID2= 1'd0;       /*子卡类型 0：节点卡  1：监控卡*/ 
parameter LG_VER0ID3= 2'd1;       /*特征�?? 0：转义为“A�??   1：转义为“B�??*   2：转义为“C�??   3：转义为“D�??*/ 
parameter LG_VER0ID4= 2'd0;       /*主版�??�?? 0：转义为�??2�??   1：转义为�??3�??*   2：转义为�??4�??   3：转义为�??5�??*/
parameter LG_VER0ID5= 7'd3;       /*�??订号：仿0弿�?�鿒�??*/ 
initial begin
    
    repeat(10000) @(posedge pcie_clk);
    //check_inderect_write_read();
    //$display("h_radata = %0h,l_radata = %0h",h_radata,l_radata);
    init();
    
    fork
        main();
        wr_register_on_line();//д�Ĵ���
        rx_buf_idx_manage();//���ý���buf������
        get_h2c_dsc();//���h2c load
        xdma_write();
        get_c2h_dsc();
        xdma_read();
    join
end
//
task check_inderect_write_read();
    m_axil_write(32'h5C,32'hA);
    version = {LG_VER0ID0,LG_VER0ID1,LG_VER0ID2,LG_VER0ID3,LG_VER0ID4,LG_VER0ID5};
    $display("version = %0h,",version);
    m_axil_write(32'h2_0000,32'haa55_aa55);
    m_axil_read(32'h2_0000,l_radata);
    if(l_radata != 32'h55aa_55aa) 
        $stop;


    indirect_write(17'h0000,1'b1,32'h1111);
    indirect_write(17'h1_0000,1'b1,32'h2222);
    indirect_read(17'h0000,1'b1,l_radata);
    indirect_read(17'h1_0000,1'b1,h_radata);
    $display("h_radata = %0h,l_radata = %0h",h_radata,l_radata);
    if(l_radata != 32'h1111 || h_radata != 32'h2222) 
        $stop;

    indirect_write(17'h1000,1'b1,32'h1111);
    indirect_write(17'h1_1000,1'b1,32'h2222);
    indirect_read(17'h1000,1'b1,l_radata);
    indirect_read(17'h1_1000,1'b1,h_radata);
    $display("h_radata = %0h,l_radata = %0h",h_radata,l_radata);
    if(l_radata != 32'h1111 || h_radata != 32'h2222) 
        $stop;

    indirect_write(17'h3000,1'b1,32'h1111);
    indirect_write(17'h1_3000,1'b1,32'h2222);
    indirect_read(17'h3000,1'b1,l_radata);
    indirect_read(17'h1_3000,1'b1,h_radata);
    $display("h_radata = %0h,l_radata = %0h",h_radata,l_radata);
    if(l_radata != 32'h1111 || h_radata != 32'h2222) 
        $stop;

    indirect_write(17'h4001,1'b1,32'h1111);
    indirect_write(17'h1_4001,1'b1,32'h2222);
    indirect_read(17'h4001,1'b1,l_radata);
    indirect_read(17'h1_4001,1'b1,h_radata);
    $display("h_radata = %0h,l_radata = %0h",h_radata,l_radata);
    if(l_radata != 32'h1111 || h_radata != 32'h2222) 
        $stop;

    indirect_write(17'h0_5001,1'b1,32'h5678);
    indirect_write(17'h1_5001,1'b1,32'h5678);
    indirect_read(17'h5001,1'b1,l_radata);
    indirect_read(17'h1_5001,1'b1,h_radata);
    if(l_radata != 32'h5678 || h_radata != 32'h5678) 
        $stop;

    indirect_write(17'h0_6001,1'b1,32'h5678);
    indirect_write(17'h1_6001,1'b1,32'h5678);
    indirect_read(17'h6001,1'b1,l_radata);
    indirect_read(17'h1_6001,1'b1,h_radata);
    if(l_radata != 32'h5678 || h_radata != 32'h5678) 
        $stop;

    indirect_write(17'h0_7001,1'b1,32'h5678);
    indirect_write(17'h1_7001,1'b1,32'h5678);
    indirect_read(17'h7001,1'b1,l_radata);
    indirect_read(17'h1_7001,1'b1,h_radata);
    if(l_radata != 32'h5678 || h_radata != 32'h5678) 
        $stop;

    indirect_write(17'h0_8001,1'b1,32'h5678);
    indirect_write(17'h1_8001,1'b1,32'h5678);
    indirect_read(17'h8001,1'b1,l_radata);
    indirect_read(17'h1_8001,1'b1,h_radata);
    if(l_radata != 32'h5678 || h_radata != 32'h5678) 
        $stop;

    indirect_write(17'h0_9001,1'b1,32'h5678);
    indirect_write(17'h1_9001,1'b1,32'h5678);
    indirect_read(17'h9001,1'b1,l_radata);
    indirect_read(17'h1_9001,1'b1,h_radata);
    if(l_radata != 32'h5678 || h_radata != 32'h5678) 
        $stop;
    //目的mac
    m_axil_write(32'h78,32'h0000_1122);
    m_axil_write(32'h74,32'h3344_5566);
    //Դmac
    m_axil_write(32'hBC,32'h0000_7788);
    m_axil_write(32'hB8,32'h99aa_ccdd);
    
    //接收a端口mac配置
    m_axil_write(32'h2_0014,32'h0000_1122);
    m_axil_write(32'h2_0010,32'h3344_5566);
    m_axil_write(32'h2_0104,32'h0000_FFFF);
    m_axil_write(32'h2_0100,32'hFFFF_0000);

    //接收b端口mac配置
    m_axil_write(32'h2_001c,32'h0000_7788);
    m_axil_write(32'h2_0018,32'h99aa_ccdd);
    m_axil_write(32'h2_0108,32'hFFFF_0000);
    m_axil_write(32'h2_010C,32'h0000_FFFF);
endtask //

task main ();
    repeat(10) @(posedge pcie_clk);
    
    
    //gen_tx_q0_msg(5,24,24);
    //gen_tx_q5_msg(5,40000,40000);
    //gen_tx_q3_msg(5,24,24);
    //gen_tx_q0_msg(5,24,24);
    
    
    gen_tx_q5_msg(5,32700,32700);
    gen_tx_q5_msg(5,40000,40000);
    
    for (int i = 0; i< 5; i++) begin
        // gen_tx_q0_msg(5,1472,1472);
        // gen_tx_q3_msg(5,6,6);
        // gen_tx_q6_msg(5,1472,1472);
        // gen_tx_q7_msg(5,1472,1472);
        // gen_tx_q5_msg(5,32*1024*2,32*1024*2);
        
        // gen_tx_q5_msg(5,1472,1472);
        // gen_tx_q3_msg(5,1472,1472);
    end
    fork
        // gen_tx_q0_msg(5,1500,1500);
        // gen_tx_q3_msg(5,1472,1472);
        // gen_tx_q6_msg(5,1472,1472);
        // gen_tx_q7_msg(5,1472,1472);
        // gen_tx_q5_msg(5,1472,1472);
    join

    // gen_tx_q5_msg(5,1473,1473);

    // fork
        // gen_tx_q6_msg(5,1,1);
        // gen_tx_q6_msg(5,16,16);
        // gen_tx_q7_msg(5,64,64);
        // gen_tx_q6_msg(5,3,3);
        // gen_tx_q6_msg(5,4,4);
        // gen_tx_q6_msg(5,5,5);
        // gen_tx_q6_msg(5,6,6);
        // gen_tx_q6_msg(5,7,7);
        // gen_tx_q5_msg(5,1024*1,1024*1);
        // gen_tx_q5_msg(5,1472*5,1472*5);
        // gen_tx_q5_msg(5,1472*3,1472*3);
        // gen_tx_q5_msg(5,32*1024-16,32*1024-16);
        // gen_tx_q6_msg(5,6,6);
        // gen_tx_q5_msg(5,(32*1024-16)*32,(32*1024-16)*32);
        // gen_tx_q6_msg(5,1472);
        // gen_tx_q7_msg(5,1472);
    // join
    repeat(10000) @(posedge pcie_clk);
    $stop;
    
endtask //main

//---------------------------------------------------------------------------------------
// udp�����������??                                                                                    
//---------------------------------------------------------------------------------------
    task gen_tx_q0_msg(int t_1us,int min_len,int max_len);
        int msg_len;
        while(1)
        begin
            repeat(t_1us) #1us;
            @(posedge pcie_clk);
            #300ps;
            std::randomize(msg_len) with{msg_len inside{[min_len:max_len]};};
            gen_tx_msg(0,msg_len);
            @(posedge lb_if.tx_q0_empty);
            if(tx_buf_used_cnt>tx_buf_used_num)
                break;
        end
    endtask
    
    task gen_tx_q3_msg(int t_1us,int min_len,int max_len);
        int msg_len;
        while(1)
        begin
            repeat(t_1us) #1us;
            @(posedge pcie_clk);
            #300ps;
            std::randomize(msg_len) with{msg_len inside{[min_len:max_len]};};
            gen_tx_msg(3,msg_len);
            @(posedge lb_if.tx_q3_empty);
            if(tx_buf_used_cnt>tx_buf_used_num)
                break;
        end
    endtask
    task gen_tx_q5_msg(int t_1us,int min_len,int max_len);
        int msg_len;
        while(1)
        begin
            repeat(t_1us) #1us;
            @(posedge pcie_clk);
            #300ps;
            std::randomize(msg_len) with{msg_len inside{[min_len:max_len]};};
            gen_tx_msg(5,msg_len);
            @(posedge lb_if.tx_q5_empty);
            if(tx_buf_used_cnt>tx_buf_used_num)
                break;
        end
    endtask
    task gen_tx_q6_msg(int t_1us,int min_len,int max_len);
        int msg_len;
        while(1)
        begin
            repeat(t_1us) #1us;
            @(posedge pcie_clk);
            #300ps;
            std::randomize(msg_len) with{msg_len inside{[min_len:max_len]};};
            sip_quence.push_back(tx_frame_cnt);
            gen_tx_msg(6,msg_len);
            tx_frame_cnt++;
            @(posedge lb_if.tx_q6_empty);
            if(tx_buf_used_cnt>tx_buf_used_num)
                break;
        end
    endtask
    task gen_tx_q7_msg(int t_1us,int min_len,int max_len);
        int msg_len;
        while(1)
        begin
            repeat(t_1us) #1us;
            @(posedge pcie_clk);
            #300ps;
            std::randomize(msg_len) with{msg_len inside{[min_len:max_len]};};
            gen_tx_msg(7,msg_len);
            @(posedge lb_if.tx_q7_empty);
            if(tx_buf_used_cnt>tx_buf_used_num)
                break;
        end
    endtask

    function void gen_tx_msg(bit[5:0] pri, int msg_len);
        int tx_buf_num;
        tx_buf_num=load_tx_buf(msg_len,pri);//chn,msg_len, pri
        if(tx_buf_num<0)
            $display("Lack of DMA TX Avaliable Buffer");
        tx_buf_used_cnt+=tx_buf_num;
    endfunction

//---------------------------------------------------------------------------------------
// buf���??��                                                                                    
//---------------------------------------------------------------------------------------
    function int load_tx_buf(int msg_len,bit[5:0] pri);
        int msg_data_offset,buf_num,buf_data_len,buf_len;
        bit[31:0] wdata;
        bit[10:0] dma_rd_num;
        xdma_transaction xdma_tr;
        msg_data_offset = 0;
        if(pri==0) begin
            bit[11:0] idx;
            bit[15:0]  q0_len;
            udp_frame q0_fr;
            udp_frame rm_q0_fr;
            if(msg_len>MAX_ETH_LEN)
                $display("Load ELS when the message length > %0d",MAX_ETH_LEN);
            if(tx_release_buf_q.size()>0)
                idx=tx_release_buf_q.pop_front();
            else
                return -1;
            q0_fr=q0_gen_data(pri,msg_len,INCREASE);//SOF/FC_HEADER/CRC/EOF
            rm_q0_fr=new();
            rm_q0_fr.copy(q0_fr);
            tx_q0_rm_q.push_back(rm_q0_fr);
            q0_len=(q0_fr.udp_frame_data.size());
            buf_len=q0_fr.udp_frame_data.size()+16;//ELS_Frame length, 8=SOF/EOF, 16=W0W1 + Desc0
            $display("udp frame data buf len =%0h",buf_len);
            xdma_tr = new();
            xdma_tr.len = buf_len;
            xdma_tr.poll = 0;
            xdma_tr.pri = pri;
            xdma_tr.data = new[buf_len];
            buf_num=1;
            tx_buf[idx].sop=1;
            tx_buf[idx].eop=1;
            tx_buf[idx].dscp=pri;
            tx_buf[idx].msg_length=q0_len;
            dma_rd_num=buf_len[31:7] + |buf_len[6:0];//how many 128Bytes, include W0W1(8bytes)
            wdata={9'd0,idx[11:0],dma_rd_num};
            tx_buf[idx].pack_buf(q0_len);
            tx_buf[idx].print(idx);
            tx_buf_idx_push(pri,wdata);
            for(int i=16;i<buf_len;i++)
            begin
                tx_buf[idx].payload[i]=q0_fr.udp_frame_data[i-16];
            end
            for(int i=0;i<buf_len;i++)
            begin
                xdma_tr.data[i]= tx_buf[idx].payload[i];
                // $write("%2h ",xdma_tr.data[i]);
                // if(i==buf_len-1) $write(" -  ");
            end
            $display("XDMA get a buf size =%0h",xdma_tr.data.size());
            dma_read_rsp_trans_q.push_back(xdma_tr);
            idx++;
        end else if(pri == 7 || pri == 6 || pri == 3) begin
            bit [11:0] idx;
            bit [2:0]  sip_3;
            bit [4:0]  dip_5;
            bit [2:0]  dip_3;

            if(tx_release_buf_q.size()>0)
                idx=tx_release_buf_q.pop_front();
            else
                return -1;
            buf_num=1;
            tx_buf[idx].sop=1;
            tx_buf[idx].eop=1;
            tx_buf[idx].dscp=pri;
            tx_buf[idx].msg_length=msg_len;
            $display("msg_len = %0d",msg_len);
            sip_3 = dip_5==5'b1_1111 && dip_3==3'b111 ? sip_3 + 'd1 : sip_3;
            dip_5 = dip_3==3'b111 ? dip_5 + 'd1 : dip_5;
            dip_3 = dip_3 + 'd1;

            tx_buf[idx].sip={8'h00,5'd0,sip_3};
            tx_buf[idx].dip={3'd0,dip_5,5'd0,dip_3};
            // tx_buf[idx].sip=$random();
            // tx_buf[idx].dip=$random();
            buf_len = msg_len + 'd16;
            dma_rd_num=buf_len[31:7] + |buf_len[6:0];//how many 128Bytes, include W0W1(8bytes)
            wdata={9'd0,idx[11:0],dma_rd_num};

            xdma_tr = new();
            xdma_tr.len = buf_len;
            xdma_tr.poll = 0;
            xdma_tr.pri = pri;
            xdma_tr.data = new[buf_len];
            tx_buf[idx].pack_buf(msg_len);
            tx_buf[idx].print(idx);
            for (int i = 0; i < buf_len; i++) begin
                xdma_tr.data[i] = tx_buf[idx].payload[i];
            end
            tx_buf_idx_push(pri,wdata);
            $display("XDMA get a buf size =%0h",xdma_tr.data.size());
            dma_read_rsp_trans_q.push_back(xdma_tr);
            idx++;
        end else begin
            udp_frame rm_fr;
            bit [15:0] tx_num;
            bit [2:0]  sip_3;
            bit [4:0]  dip_5;
            bit [2:0]  dip_3;
            tx_num = sip_quence.pop_front();

            buf_num=msg_len/FLOW_BUF_MAX;
            $display("buf_num == %0h",buf_num);
            if(msg_len%FLOW_BUF_MAX);
                buf_num++;
            if(tx_release_buf_q.size()<buf_num)
                return -1;
            rm_fr = new();
            rm_fr.payload=new[msg_len];

            sip_3 = dip_5==5'b1_1111 && dip_3==3'b111 ? sip_3 + 'd1 : sip_3;
            dip_5 = dip_3==3'b111 ? dip_5 + 'd1 : dip_5;
            dip_3 = dip_3 + 'd1;

            for(int buf_cnt=0;buf_cnt<buf_num;buf_cnt++)
                begin 
                    bit[11:0] idx;//make idx in the range of 4096
                    idx=tx_release_buf_q.pop_front();
                    if(buf_cnt==0)
                        tx_buf[idx].sop=1;
                    else
                        tx_buf[idx].sop=0;

                    if(buf_cnt==buf_num-1) begin
                        tx_buf[idx].eop=1;
                        buf_data_len=msg_len-msg_data_offset;
                    end else begin
                        buf_data_len=FLOW_BUF_MAX;
                        msg_data_offset+=buf_data_len;
                        tx_buf[idx].eop=0;
                    end
                    tx_buf[idx].dscp=pri;
                    //tx_buf[idx].msg_length=buf_data_len;
                    tx_buf[idx].msg_length=msg_len;

                    tx_buf[idx].sip={8'h00,5'd0,sip_3};
                    tx_buf[idx].dip={3'd0,dip_5,5'd0,dip_3};
                    buf_len=buf_data_len+16;

                    xdma_tr = new();
                    xdma_tr.len = buf_len;
                    xdma_tr.poll = 0;
                    xdma_tr.pri = pri;
                    xdma_tr.data = new[buf_len];

                    dma_rd_num=buf_len[31:7] + |buf_len[6:0];//how many 128Bytes, include W0W1(8bytes)
                    wdata={9'd0,idx[11:0],dma_rd_num};
                    tx_buf[idx].pack_buf(buf_data_len);
                    for(int i=0;i<buf_data_len;i++)begin
                        rm_fr.payload[rm_fr.payload_len+i]=tx_buf[idx].payload[i+16];
                        
                    end //excluding w0w1
                    for (int i= 0; i < buf_len; i++) begin
                        xdma_tr.data[i] = tx_buf[idx].payload[i];
                    end
                    rm_fr.payload_len+=buf_data_len;
                    tx_buf[idx].print(idx);
                    tx_buf_idx_push(pri,wdata);
                    dma_read_rsp_trans_q.push_back(xdma_tr);
                end
        end
        return buf_num;
    endfunction


//---------------------------------------------------------------------------------------
// ����h2c                                                                                    
//---------------------------------------------------------------------------------------
    
    task get_h2c_dsc();
        while(1)
        begin
            @(negedge pcie_clk);
            if(xdma_dsc_if.h2c_load)
            begin
                xdma_dsc_element dsc;
                dsc=new();
                dsc.dst_addr=xdma_dsc_if.h2c_dst_addr;
                dsc.src_addr=xdma_dsc_if.h2c_src_addr;
                dsc.len     =xdma_dsc_if.h2c_len;
                dsc.timestamp=$realtime;
                if(dsc.len==0)
                    $display("XDMA get a H2C Request with Length=0");
                xdma_h2c_req_q.push_back(dsc);
                $display("XDMA get a H2C Request with Length=%0h",dsc.len);

            end
        end
    endtask


    task xdma_write();
        while(1)
        begin
            xdma_transaction dma_rd_req;
            xdma_transaction dma_rd_rsp;
            xdma_dsc_element dsc;
            bit[63:0] h2c_src_addr;
            bit[63:0] h2c_dst_addr;
            bit[27:0] h2c_len;
            int  poll;
            int  pri;
            int  buf_len;
            int len;
            len = 0;

            wait(dma_read_rsp_trans_q.size>0 || poll != 0);
            dma_rd_rsp=dma_read_rsp_trans_q.pop_front();
            buf_len = dma_rd_rsp.len;
            if (dma_rd_rsp.pri == 5) begin
                while (buf_len > 0) begin
                    bit [7:0] data[];
                    $display("h2c quence is empty!");
                    while(xdma_h2c_req_q.size==0 || host_busy==1)
                    begin
                        #10ns;
                    end
                    $display("h2c quence is not empty!");
                    dsc=xdma_h2c_req_q.pop_front();
                    h2c_len=dsc.len;
                    h2c_src_addr=dsc.src_addr;
                    h2c_dst_addr=dsc.dst_addr;
                    dma_rd_req=new();
                    dma_rd_req.len=h2c_len;
                    dma_rd_req.address=h2c_src_addr;
                    dma_rd_req.data=new[h2c_len];
                    data = new[h2c_len];
                    dma_read_req_trans_q.push_back(dma_rd_req);
                    $display("h2c quence get one txbuf of data");
                    begin
                        real gap,delay;
                        void'(std::randomize(delay)with{delay inside{[100.0:1000.0]};});
                        while(gap<delay)
                        begin
                            #1ns;
                            gap=$realtime-dsc.timestamp;
                        end
                    end
                    $display("h2c start write of data");
                    for (int i = len; i < (len + h2c_len); i++) begin
                        data[i-len] = dma_rd_rsp.data[i];
                    end
                    len = len + h2c_len;
                    axi_trans_write(h2c_len,h2c_src_addr,h2c_dst_addr,data);
                    // total_len = total_len + h2c_len;
                    // if(total_len >= )
                    @(posedge pcie_clk);
                    #1ps;
                    xdma_dsc_if.h2c_sts=8'h08;
                    @(posedge pcie_clk);
                    #1ps;
                    xdma_dsc_if.h2c_sts=8'h00;
                    buf_len = buf_len <= h2c_len ? 'd0 : buf_len - h2c_len;
                end
            end else begin
                $display("h2c quence is empty!");
                while(xdma_h2c_req_q.size==0 || host_busy==1)
                begin
                    #10ns;
                end
                $display("h2c quence is not empty!");
                dsc=xdma_h2c_req_q.pop_front();
                h2c_len=dsc.len;
                h2c_src_addr=dsc.src_addr;
                h2c_dst_addr=dsc.dst_addr;
                dma_rd_req=new();
                dma_rd_req.len=h2c_len;
                dma_rd_req.address=h2c_src_addr;
                dma_rd_req.data=new[h2c_len];
                dma_read_req_trans_q.push_back(dma_rd_req);


                $display("h2c quence get one txbuf of data");
                begin
                    real gap,delay;
                    void'(std::randomize(delay)with{delay inside{[100.0:1000.0]};});
                    while(gap<delay)
                    begin
                        #1ns;
                        gap=$realtime-dsc.timestamp;
                    end
                end
                //xdma_write
                $display("h2c start write of data");
                // for(int i=0;i<dma_rd_rsp.data.size();i++)
                // begin
                //     $write("%2h ",dma_rd_rsp.data[i]);
                //     if(i==dma_rd_rsp.data.size()-1) $write(" -  ");
                // end
                // $write("\n");
                axi_trans_write(h2c_len,h2c_src_addr,h2c_dst_addr,dma_rd_rsp.data);
                // total_len = total_len + h2c_len;
                // if(total_len >= )
                @(posedge pcie_clk);
                #1ps;
                xdma_dsc_if.h2c_sts=8'h08;
                @(posedge pcie_clk);
                #1ps;
                xdma_dsc_if.h2c_sts=8'h00;
            end


        end
    endtask
    
    // task xdma_write();
    //     while(1)
    //     begin
    //         xdma_transaction dma_rd_req;
    //         xdma_transaction dma_rd_rsp;
    //         xdma_dsc_element dsc;
    //         bit[63:0] h2c_src_addr;
    //         bit[63:0] h2c_dst_addr;
    //         bit[27:0] h2c_len;
    //         int  total_len;
    //         $display("h2c quence is empty!");
    //         while(xdma_h2c_req_q.size==0 || host_busy==1)
    //         begin
    //             #10ns;
    //         end
    //         $display("h2c quence is not empty!");
    //         dsc=xdma_h2c_req_q.pop_front();
    //         h2c_len=dsc.len;
    //         h2c_src_addr=dsc.src_addr;
    //         h2c_dst_addr=dsc.dst_addr;
    //         dma_rd_req=new();
    //         dma_rd_req.len=h2c_len;
    //         dma_rd_req.address=h2c_src_addr;
    //         dma_rd_req.data=new[h2c_len];
    //         dma_read_req_trans_q.push_back(dma_rd_req);

    //         wait(dma_read_rsp_trans_q.size>0);
    //         dma_rd_rsp=dma_read_rsp_trans_q.pop_front();

    //         $display("h2c quence get one txbuf of data");
    //         begin
    //             real gap,delay;
    //             void'(std::randomize(delay)with{delay inside{[100.0:1000.0]};});
    //             while(gap<delay)
    //             begin
    //                 #1ns;
    //                 gap=$realtime-dsc.timestamp;
    //             end
    //         end
    //         //xdma_write
    //         $display("h2c start write of data");
    //         // for(int i=0;i<dma_rd_rsp.data.size();i++)
    //         // begin
    //         //     $write("%2h ",dma_rd_rsp.data[i]);
    //         //     if(i==dma_rd_rsp.data.size()-1) $write(" -  ");
    //         // end
    //         // $write("\n");
    //         axi_trans_write(h2c_len,h2c_src_addr,h2c_dst_addr,dma_rd_rsp.data);
    //         // total_len = total_len + h2c_len;
    //         // if(total_len >= )
    //         @(posedge pcie_clk);
    //         #1ps;
    //         xdma_dsc_if.h2c_sts=8'h08;
    //         @(posedge pcie_clk);
    //         #1ps;
    //         xdma_dsc_if.h2c_sts=8'h00;
    //     end
    // endtask

    task axi_trans_write(
        input bit [31:0]                     len,
        input bit[64-1:0]                    src_addr,
        input bit[64-1:0]                    dst_addr,
        input bit[7:0]                       data[]
      );
        bit[64-1:0]             s_addr;
        bit[64-1:0]             d_addr;
        bit[64-1:0]             awaddr_q[$];
        bit[31:0]               awlen_q[$];
        bit[128-1:0]            wdata_q[$];
        bit[128/8-1:0]          wstrb_q[$];
        int idx;
        int byte_cnt;
        int byte_num;
        int burst_cnt;
        int burst_num;
        int burst_size;
        int num_4096;
        int num_16;
    
        idx=0;//4096��λ����
        byte_cnt=0;//�ֽڼ���
        s_addr   =src_addr;
        d_addr   =dst_addr;
        // byte_num =data.size();
        byte_num =len;
        num_16   =byte_num[31:4] + |byte_num[3:0];
        num_4096 = byte_num[31:12] + |byte_num[11:0];
        $display("h2c start write of data ,num_4096 = %0h,byte_num = %0h,num_16=%0h",num_4096,byte_num,num_16);
        while(idx < num_4096) begin

            bit [127:0]           wdata;
            int                   awlen;
            int                   burst_byte;

            wdata=0;
            awlen=0;
            awaddr_q.push_back(d_addr);
            // awlen_q.push_back(num_16);
            if (num_4096==1) begin//С��4096�ֽ�
                for (int i = 0; i < num_16; i++) begin
                    for (int j = 0; j < 16; j++) begin
                        wdata[(j*8) +: 8]=data[byte_cnt++];
                    end
                    awlen++;
                    wdata_q.push_back(wdata);
                end
                awlen_q.push_back(num_16);
                idx++;
                // $display("h2c wirte one packet data ,awlen = %0h",awlen);
            end else begin //����4096�ֽ�
                burst_byte = 4096;
                for (int i = 0; i < burst_byte; i++) begin
                    for (int j = 0; j < 16; j++) begin
                        wdata[(j*8) +: 8]=data[byte_cnt++];
                    end
                    awlen++;
                    wdata_q.push_back(wdata);
                end
                awlen_q.push_back(awlen);
                // $display("awlen = %0h ",awlen);
            end
        end 

        while(awlen_q.size()>0)
        begin
            bit                   bvalid;
            int                   awlen;
    
            bvalid=0;
            awlen=awlen_q.pop_front();
            $display("awlen = %0h ",awlen);
            @(posedge pcie_clk);
            #1ps;
            xdma_axi_mst_if.m_axi_awaddr=awaddr_q.pop_front();
            xdma_axi_mst_if.m_axi_awid=0;
            xdma_axi_mst_if.m_axi_awlen=awlen-1;
            xdma_axi_mst_if.m_axi_awsize=$clog2(STRB_WIDTH);
            xdma_axi_mst_if.m_axi_awburst=2'b01;
            xdma_axi_mst_if.m_axi_awprot=3'h0;
            xdma_axi_mst_if.m_axi_awlock=1'b0;
            xdma_axi_mst_if.m_axi_awcache=4'h3;
            xdma_axi_mst_if.m_axi_wuser=0;
            while(xdma_axi_mst_if.m_axi_awready==0)
            begin
                @(posedge pcie_clk);
            end
            #1ps;
            xdma_axi_mst_if.m_axi_awvalid=1'b1;
            @(posedge pcie_clk);
            #1ps;
            xdma_axi_mst_if.m_axi_bready=1;
            xdma_axi_mst_if.m_axi_awvalid=1'b0;
            xdma_axi_mst_if.m_axi_awlen=0;
            $display("start get data ");
            while(awlen>0)
            begin
                @(posedge pcie_clk);
                if(xdma_axi_mst_if.m_axi_wready)
                begin
                    #1ps;
                    if(awlen==1)
                        xdma_axi_mst_if.m_axi_wlast=1;
                    else
                        xdma_axi_mst_if.m_axi_wlast=0;
                    xdma_axi_mst_if.m_axi_wvalid=1;
                    xdma_axi_mst_if.m_axi_wstrb=wstrb_q.pop_front();
                    xdma_axi_mst_if.m_axi_wdata=wdata_q.pop_front();
                    awlen--;
                    // $display(" m_axi_wdata= %0h ",xdma_axi_mst_if.m_axi_wdata);
                end
            end
            $display("start get data done");
            @(posedge pcie_clk);
            #1ps;
            xdma_axi_mst_if.m_axi_wvalid=0;
            xdma_axi_mst_if.m_axi_wstrb=0;
            xdma_axi_mst_if.m_axi_wuser=0;
            xdma_axi_mst_if.m_axi_wdata=0;
            xdma_axi_mst_if.m_axi_wlast=0;
            while(bvalid==0)
            begin
                @(posedge pcie_clk);
                bvalid=xdma_axi_mst_if.m_axi_bvalid;
                if(bvalid)
                begin
                    if(xdma_axi_mst_if.m_axi_bresp!=2'b00)
                        $display("XDMA AXI Write Fail, Response is not OK");
                    #1ps;
                    xdma_axi_mst_if.m_axi_bready=0;
                end
            end
        end
      endtask

//---------------------------------------------------------------------------------------
// ����                                                                                    
//---------------------------------------------------------------------------------------

    task get_c2h_dsc();
        while(1)
        begin
            @(negedge pcie_clk);
            if(xdma_dsc_if.c2h_load & xdma_dsc_if.c2h_ready)
            begin
                xdma_dsc_element dsc;
                dsc=new();
                dsc.dst_addr=xdma_dsc_if.c2h_dst_addr;
                dsc.src_addr=xdma_dsc_if.c2h_src_addr;
                dsc.len     =xdma_dsc_if.c2h_len;
                dsc.timestamp=$realtime;
                if(dsc.len==0)
                    $display("XDMA MODEL","XDMA get a C2H Request with Length=0");
                xdma_c2h_req_q.push_back(dsc);
            end
        end
    endtask


    task xdma_read();
    while(1)
    begin
        bit[63:0] c2h_dst_addr;
        bit[63:0] c2h_src_addr;
        bit[27:0] c2h_len;
        xdma_transaction dma_tr;
        xdma_dsc_element dsc;
        while(xdma_c2h_req_q.size==0 || host_busy==1)
        begin
            #10ns;
        end
        dsc=xdma_c2h_req_q.pop_front();
        c2h_len=dsc.len;
        c2h_dst_addr=dsc.dst_addr;
        c2h_src_addr=dsc.src_addr;
        //$display("XDMA Model: AXI Read Request: Length=%0d, src-address=%h, dst-address=%h",c2h_len,c2h_src_addr,c2h_dst_addr);
        dma_tr=new();
        dma_tr.address=c2h_dst_addr;
        dma_tr.len=c2h_len;
        begin
            real gap,delay;
            void'(std::randomize(delay)with{delay inside{[100.0:1000.0]};});
            while(gap<delay)
            begin
                #1ns;
                gap=$realtime-dsc.timestamp;
            end
        end
        //xdma_read
        axi_trans_read(c2h_src_addr,c2h_len,dma_tr.data);
        @(posedge pcie_clk);
        #1ps;
        xdma_dsc_if.c2h_sts=8'h08;
        @(posedge pcie_clk);
        #1ps;
        xdma_dsc_if.c2h_sts=8'h00;
        // $display("XDMA Model: DMA Write OK. Length=%0d, the address=%h",c2h_len,c2h_dst_addr);
        dma_write_trans_q.push_back(dma_tr);
    end
    endtask

    task axi_trans_read(
        input bit[AXI_ADR_WIDTH-1:0]         src_addr,
        input int                            len,
        output  bit[7:0]                     data[]
    );
        int arlen_q[$];
        bit[AXI_ADR_WIDTH-1:0]         araddr;
        bit[AXI_ADR_WIDTH-1:0]         araddr_q[$];
        int idx;
        int first_burst_size;
        int byte_num;
        int burst_num;
        int burst_4096;
        int burst_16;
        int alen;
        int num;
        num = 0;
        idx = 0;
        byte_num   =len;
        burst_4096 = byte_num[31:12] + |byte_num[11:0];
        burst_16   = byte_num[31:4] + |byte_num[3:0];
        data = new[len];
        araddr_q.push_back(araddr);
        $display("XDMA Model: DMA read . burst_4096=%0d, burst_16=%h",burst_4096,burst_16);
        while (idx < burst_4096) begin

            if (burst_4096 == 1) begin
                arlen_q.push_back(burst_16);
                idx++;
            end else begin
                arlen_q.push_back(256);//4K
                idx++;
            end
        end

        while (arlen_q.size()>0) begin
            
            // wait(arlen_q.size()>0);
            alen = arlen_q.pop_front();
            $display("XDMA Model: arlen=%h",alen);
            while(xdma_axi_mst_if.m_axi_arready==0)
                @(posedge pcie_clk);
            #1ps;

            xdma_axi_mst_if.m_axi_araddr=araddr;
            xdma_axi_mst_if.m_axi_arid=0;
            xdma_axi_mst_if.m_axi_arvalid=1'b1;
            xdma_axi_mst_if.m_axi_arlen=alen-1;
            xdma_axi_mst_if.m_axi_arsize=$clog2(STRB_WIDTH);
            xdma_axi_mst_if.m_axi_arburst=2'b01;
            xdma_axi_mst_if.m_axi_arprot=3'h0;
            xdma_axi_mst_if.m_axi_arlock=1'b0;
            xdma_axi_mst_if.m_axi_arcache=4'h3;
            @(posedge pcie_clk);
            // @(posedge pcie_clk);
            #1ps;
            xdma_axi_mst_if.m_axi_arvalid=1'b0;
            xdma_axi_mst_if.m_axi_rready=1'b1;
            while((xdma_axi_mst_if.m_axi_rvalid & xdma_axi_mst_if.m_axi_rready)==0) begin
                @(posedge pcie_clk); 
            end
            if(xdma_axi_mst_if.m_axi_rvalid) begin
                bit[DATA_WIDTH-1:0] rdata;
                for (int i = 0; i < alen; i++) begin
                    rdata=xdma_axi_mst_if.m_axi_rdata;
                    for (int j = 0; j < 16; j++) begin
                        data[num++] = rdata[8*j +: 8];
                    end
                    @(negedge pcie_clk);
                end
            end
            @(posedge pcie_clk); 
            xdma_axi_mst_if.m_axi_rready=1'b0;
            if(alen == 1) begin
                for(int i=0;i<16;i++)
                begin
                    $write("%2h ",data[i]);
                    if(i==15) $write(" -  ");
                end
                $write("\n");
            end
        end
    endtask


    task rx_buf_idx_manage();
        bit[9:0] buf_idx;
        bit[31:0] wdata;
        while(1)
        begin
            #1us;
            if(rx_pri0_avaliable_buf_q.size()>0)
            begin
                buf_idx=rx_pri0_avaliable_buf_q.pop_front();
                wdata=32'h40000000+buf_idx;
                wr_reg_q.push_back({32'h2C,wdata});
            end
            if(rx_pri3_avaliable_buf_q.size()>0)
            begin
                buf_idx=rx_pri3_avaliable_buf_q.pop_front();
                wdata=32'h40000000+buf_idx;
                wr_reg_q.push_back({32'h30,wdata});
            end
            if(rx_pri5_avaliable_buf_q.size()>0)
            begin
                buf_idx=rx_pri5_avaliable_buf_q.pop_front();
                wdata=32'h40000000+buf_idx;
                wr_reg_q.push_back({32'h34,wdata});
            end
            if(rx_pri6_avaliable_buf_q.size()>0)
            begin
                buf_idx=rx_pri6_avaliable_buf_q.pop_front();
                wdata=32'h40000000+buf_idx;
                wr_reg_q.push_back({32'h38,wdata});
            end
            if(rx_pri7_avaliable_buf_q.size()>0)
            begin
                buf_idx=rx_pri7_avaliable_buf_q.pop_front();
                wdata=32'h40000000+buf_idx;
                wr_reg_q.push_back({32'h3C,wdata});
            end
        end
    endtask


//---------------------------------------------------------------------------------------
// ����q0                                                                                    
//---------------------------------------------------------------------------------------

    function udp_frame q0_gen_data(bit [2:0] pri,int data_len,payload_in_mode pld_mod,bit[7:0] pld_const=8'ha5);
        udp_frame fc_fr;
        if(data_len>MAX_ETH_LEN)
            $display("Gen ELS Frame payload size=%0d, setting Error!",MAX_ETH_LEN);
        else
        begin
            fc_fr=new();
            assert(fc_fr.randomize() with{payload_len==data_len;payload.size() == data_len;});
            fc_fr.dmac = 48'hffff_ffff_ffff;
            fc_fr.smac = 48'h0000_ffff_ffff;
            fc_fr.frame_type = 16'h0806;
            fc_fr.version = 4'h4;
            fc_fr.IHL = 4'h4;
            fc_fr.DSCP         = pri;
            fc_fr.ECN          = 0;
            fc_fr.total_len    = 0;
            fc_fr.ident        = 0;
            fc_fr.flag_0       = 0;
            fc_fr.flag_df      = 1;
            fc_fr.flag_mf      = 0;
            fc_fr.offset_8byte = 0;
            fc_fr.TTL          = 8'h77;
            fc_fr.protocol     = 8'd17;
            fc_fr.head_checksum= 0;
            fc_fr.sip          = 32'hC0A80001;
            fc_fr.dip          = 32'hC0A80001;
            fc_fr.payload_set(pld_mod,pld_const);
            fc_fr.frame_pack();
        end
        return fc_fr;
    endfunction

//---------------------------------------------------------------------------------------
// ��ʼ��                                                                                    
//---------------------------------------------------------------------------------------
    bit [16:0] l_addr0,h_addr0;
    bit [16:0] l_addr3,h_addr3;
    bit [16:0] l_addr5,h_addr5;
    bit [16:0] l_addr6,h_addr6;
    bit [16:0] l_addr7,h_addr7;

    bit [16:0] l_raddr0,h_raddr0;
    bit [16:0] l_raddr3,h_raddr3;
    bit [16:0] l_raddr5,h_raddr5;
    bit [16:0] l_raddr6,h_raddr6;
    bit [16:0] l_raddr7,h_raddr7;

    task init();

        //mac CFG
        m_axil_write(32'h2_0024,0);
        m_axil_write(32'h2_0028,3);
        m_axil_write(32'h2_002C,0);
        m_axil_write(32'h2_0050,0);//����ģʽ�ر�

        for (int i = 0; i < 1024; i++) begin
            indirect_write(17'h5000+i,1,i*1024*1024);
            indirect_write(17'h6000+i,1,i*1024*1024);
            indirect_write(17'h7000+i,1,i*1024*1024);
            indirect_write(17'h8000+i,1,i*1024*1024);
            indirect_write(17'h9000+i,1,i*1024*1024);
        end 
        for (int i = 0; i < 1024; i++) begin
            indirect_write(17'h1_5000+i,1,i*1024*1024);
            indirect_write(17'h1_6000+i,1,i*1024*1024);
            indirect_write(17'h1_7000+i,1,i*1024*1024);
            indirect_write(17'h1_8000+i,1,i*1024*1024);
            indirect_write(17'h1_9000+i,1,i*1024*1024);
        end 
        // for (int i = 0; i < 1024; i++) begin

        //     indirect_write(17'h0000+i,0,i);
        //     indirect_write(17'h1000+i,0,i);
        //     indirect_write(17'h2000+i,0,i);
        //     indirect_write(17'h3000+i,0,i);
        //     indirect_write(17'h4000+i,0,i);

        // end 
        // for (int i = 0; i < 1024; i++) begin

        //     indirect_write(17'h1_0000+i,0,i);
        //     indirect_write(17'h1_1000+i,0,i);
        //     indirect_write(17'h1_2000+i,0,i);
        //     indirect_write(17'h1_3000+i,0,i);
        //     indirect_write(17'h1_4000+i,0,i);

        // end 

        indirect_write(17'ha000,1,1);
        indirect_write(17'ha001,1,1);
        indirect_write(17'ha002,1,16);
        indirect_write(17'ha003,1,1);
        indirect_write(17'ha004,1,1); 

        for(int i=0;i<4096;i++) begin
            tx_release_buf_q.push_back(i[11:0]);
        end
        for(int i=0;i<512;i++)
        begin
            rx_pri0_avaliable_buf_q.push_back(i[9:0]);
            rx_pri3_avaliable_buf_q.push_back(i[9:0]);
            rx_pri5_avaliable_buf_q.push_back(i[9:0]);
            rx_pri6_avaliable_buf_q.push_back(i[9:0]);
            rx_pri7_avaliable_buf_q.push_back(i[9:0]);
        end

        // foreach(rx_buf[i]) rx_buf[i]=new();
        foreach(tx_buf[i]) tx_buf[i]=new();
    endtask //

//---------------------------------------------------------------------------------------
// �Ĵ��� д�Ĵ���
//---------------------------------------------------------------------------------------
    task wr_register_on_line();
        while(1)
        begin
            #10ns;
            while(wr_reg_q.size()>0)
            begin
                bit[31:0] addr;
                bit[31:0] wdata;
                {addr,wdata}=wr_reg_q.pop_front();
                m_axil_write(addr,wdata);
            end
        end
    endtask
//---------------------------------------------------------------------------------------
// ѹ���Ͷ���
//---------------------------------------------------------------------------------------
    function void tx_buf_idx_push(bit[5:0]  pri, bit[31:0] wdata);
        if(pri==0)
            wr_reg_q.push_back({32'h40,wdata});
        if(pri==3)
            wr_reg_q.push_back({32'h44,wdata});
        if(pri==5)
            wr_reg_q.push_back({32'h48,wdata});
        if(pri==6)
            wr_reg_q.push_back({32'h4C,wdata});
        if(pri==7)
            wr_reg_q.push_back({32'h50,wdata});
    endfunction

//---------------------------------------------------------------------------------------
// �Ĵ�����д                                                                                    
//---------------------------------------------------------------------------------------
    task m_axil_write(bit[31:0] addr,bit[31:0] wdata);
        int wait_cnt;
        @(posedge pcie_clk);
        m_axil_vif.awvalid=1;
        m_axil_vif.awaddr=addr;
        while(!m_axil_vif.awready)
        begin

            if(wait_cnt>200)
                $display("AXI Lite AW-Ready time out!");
            @(posedge pcie_clk);
            wait_cnt++;
        end
        #1ps;
        m_axil_vif.awaddr=addr;
        m_axil_vif.awvalid=1;
        @(posedge pcie_clk);
        #1ps;
        m_axil_vif.awaddr=0;
        m_axil_vif.awvalid=0;
        m_axil_vif.wvalid=1;
        m_axil_vif.wdata=wdata;
        m_axil_vif.wstrb=4'hf;
        @(posedge pcie_clk);
        wait_cnt=0;
        while(!m_axil_vif.wready)
        begin
            if(wait_cnt>200)
                $display("AXI Lite W-Ready time out!");
            @(posedge pcie_clk);
            wait_cnt++;
        end
        #1ps;
        m_axil_vif.awvalid=0;
        m_axil_vif.bready=1;
        m_axil_vif.wvalid=0;
        m_axil_vif.wdata=0;
        m_axil_vif.wstrb=4'h0;
        @(posedge pcie_clk);
        wait_cnt=0;
        while(!m_axil_vif.bvalid)
        begin
            if(wait_cnt>200)
                $display("AXI Lite B-Valid time out!");
            @(posedge pcie_clk);
            wait_cnt++;
        end
        #1ps;
        m_axil_vif.bready=0;
        @(posedge pcie_clk);
    endtask

    task m_axil_read(input bit[31:0] addr,output logic [31:0] rdata);
        int wait_cnt;
        @(posedge pcie_clk);
        m_axil_vif.araddr=addr;
        m_axil_vif.arvalid=1;
        while(!m_axil_vif.arready)
        begin
            if(wait_cnt>200)
                $display("AXI Lite AR-Ready time out!");
            @(posedge pcie_clk);
            wait_cnt++;
        end
        #1ps;
        m_axil_vif.araddr=addr;
        m_axil_vif.arvalid=1;
        @(posedge pcie_clk);
        #1ps;
        m_axil_vif.araddr=0;
        m_axil_vif.arvalid=0;
        m_axil_vif.rready=1;
        @(posedge pcie_clk);
        wait_cnt=0;
        while(!m_axil_vif.rvalid)
        begin
            if(wait_cnt>200)
                $display("AXI Lite R-Valid time out!");
            @(posedge pcie_clk);
            wait_cnt++;
        end
        if(m_axil_vif.rresp!=0)
        begin
            rdata=32'hdead_c0de;
            $display("AXI Lite Read Fail");
        end
        else
            rdata=m_axil_vif.rdata;
        #1ps;
        m_axil_vif.rready=0;
    endtask

//---------------------------------------------------------------------------------------
// ��ӼĴ���??                                                                                    
//---------------------------------------------------------------------------------------
    task indirect_write(bit[16:0] addr,bit t_r,bit[31:0] wdata);
        m_axil_write(32'h58,wdata);//bit31: 1-write,0-read, bit30: port, bit29: 1-TX,0-RX
        m_axil_write(32'h54,{1'b1,1'b0,t_r,12'b0,addr});
    endtask

    task indirect_read(bit[16:0] addr,bit t_r,output logic[31:0] rdata);
        m_axil_write(32'h54,{1'b0,1'b0,t_r,12'b0,addr});//bit31: 1-write,0-read, bit30: port, bit29: 1-TX,0-RX
        m_axil_read(32'h58,rdata);
    endtask

    // initial
    // begin
    //     uvm_config_db#(virtual lb_intf)::set(null,"","lb_if",lb_if);
    //     uvm_config_db#(virtual xdma_axi_intf)::set(null,"","xdma_axi_mst_if", u_dut.pcie_top.u_pcie_5g_x4.xdma_axi_mst_if);
    //     uvm_config_db#(virtual xdma_dsc_intf)::set(null,"","dsc_vif",                   u_dut.pcie_top.u_pcie_5g_x4.xdma_dsc_if);
    //     uvm_config_db#(virtual axi_lite_intf)::set(null,"","m_axil_vif",                u_dut.pcie_top.u_pcie_5g_x4.axil_if);
    //     uvm_config_db#(virtual xgmii_intf)::set(null,"","xgmii_vif_0",u_dut.u_eth_phy_wrapper.u_eth_core_top.genblk1.u_tsn_10g_wrapper.genblk1[0].u_Tengig_pcs_phy_design.u_phy_ctrl_top.xgmii_if);
    //     uvm_config_db#(virtual xgmii_intf)::set(null,"","xgmii_vif_1",u_dut.u_eth_phy_wrapper.u_eth_core_top.genblk1.u_tsn_10g_wrapper.genblk1[1].u_Tengig_pcs_phy_design.u_phy_ctrl_top.xgmii_if);
    //     run_test();
    // end

//---------------------------------------------------------------------------------------
// UDP���?                                                                                    
//---------------------------------------------------------------------------------------

  // XGMII һ��: 8 �ֽ����� + 8 ����λ (����λ b ��Ӧ�����ֽ� b)
    typedef struct {
        logic [63:0] txd;   // 8 �ֽ�����, �ֽ� b �� txd[8*b+7 : 8*b]
        logic [7:0]  txc;   // 8 ����λ, txc[b] ��Ӧ�� b �������ֽ�
      } xgmii_beat_t;
      xgmii_beat_t xgmii;
      logic [63:0] xgmii_txd;
      logic [7:0]  xgmii_txc;
      logic         eth_clk;
    
      typedef bit [7:0]  byte_t;
      typedef bit [15:0] word16_t;
      typedef bit [31:0] word32_t;
    
      localparam MAX_UDP_PAYLOAD = 1472;
      localparam ETH_TYPE_IPV4   = 16'h0800;
      localparam IP_PROTO_UDP    = 8'h11;
      word32_t seq_table [bit [31:0]];
    
    
      assign xgmii_txd = xgmii.txd;
      assign xgmii_txc = xgmii.txc;
    
      assign eth_clk = u_dut.net_clk;
      assign u_dut.u_eth_phy_wrapper.u_eth_core_top.genblk1.u_tsn_10g_wrapper.genblk1[0].u_Tengig_pcs_phy_design.u_phy_ctrl_top.xgmii_rxd = xgmii_txd;
      assign u_dut.u_eth_phy_wrapper.u_eth_core_top.genblk1.u_tsn_10g_wrapper.genblk1[0].u_Tengig_pcs_phy_design.u_phy_ctrl_top.xgmii_rxc = xgmii_txc;
    //   assign u_dut.u_eth_phy_wrapper.u_eth_core_top.genblk1.u_tsn_10g_wrapper.genblk1[0].u_Tengig_pcs_phy_design.u_phy_ctrl_top.u_ten_gig_phy_mod.ten_gig_eth_pcs_pma_i.xgmii_rxd = xgmii_txd;
    //   assign u_dut.u_eth_phy_wrapper.u_eth_core_top.genblk1.u_tsn_10g_wrapper.genblk1[0].u_Tengig_pcs_phy_design.u_phy_ctrl_top.u_ten_gig_phy_mod.ten_gig_eth_pcs_pma_i.xgmii_rxc = xgmii_txc;
      // ================= IPv4/UDP У��ͣ�������ͣ� =================
      function automatic [15:0] ip_csum(input byte data[], input int len);
        longint sum; int j;
        sum = 0;
        for (j = 0; j < len; j += 2)
          sum += {data[j], data[j+1]};         // ���? 16-bit ��
        while (sum >> 16) sum = (sum & 16'hffff) + (sum >> 16);
        return $unsigned(~sum);
      endfunction
      //IP header checksum
      function automatic word16_t ip_checksum(byte_t hdr[]);
        word32_t sum = 0;
        for (int i = 0; i < hdr.size(); i += 2) begin
          word16_t w = {hdr[i], (i+1<hdr.size()) ? hdr[i+1] : 8'h00};
          sum += w;
        end
        while(sum >> 16) sum = (sum & 16'hffff) + (sum >> 16);
        return ~sum;
      endfunction
    
      //udp check sum
      function automatic word16_t udp_checksum(
        word32_t sip, dip,
        byte_t payload [],
        int udp_len
      );
        word32_t sum;
        int i;
        sum = 0;
        for (i = 0; i < udp_len; i += 2) begin
          if (i + 1 < udp_len)
            sum += {payload[i], payload[i+1]};
          else
            sum += {payload[i], 8'h00};
        end
        sum += sip[31:16];
        sum += sip[15:0];
        sum += dip[31:16];
        sum += dip[15:0];
        sum += 16'h0011;
        sum = sum + udp_len;
        while(sum >> 16) sum = (sum & 16'hffff) + (sum >> 16);
        return ~sum;
      endfunction
    
      task automatic gen_xgmii(
        ref xgmii_beat_t xgmii_out,
        input byte_t frame[]
      );
        int idx = 0;
        byte_t pre_sfd[0:7] = '{8'hfb,8'h55,8'h55,8'h55,8'h55,8'h55,8'h55,8'hd5};
        $display("start xgmii");
        // ֡ǰ������
        xgmii_out.txd = 64'h07070707_07070707;
        xgmii_out.txc = 8'hff;
        @(posedge eth_clk);
        
        // $display("wait eth_clk posedge");
        // Preamble(7��0x55) + SFD(0xD5)
        xgmii_out.txd = {pre_sfd[7],pre_sfd[6],pre_sfd[5],pre_sfd[4],pre_sfd[3],pre_sfd[2],pre_sfd[1],pre_sfd[0]};
        xgmii_out.txc = 8'h01;
        @(posedge eth_clk);
        // $display("frame.size() = %0d",frame.size());
    
        while (idx < frame.size()) begin
          bit [63:0] data = 0;
          bit [7:0]  ctrl = 0;
          for (int b = 0; b < 8; b++) begin
            if (idx < frame.size()) begin
              data[8*b + 7 -:8] = frame[idx];
              ctrl[b] = 1'b0;
            end else begin
              data[8*b + 7 -:8] = 8'h07;
              ctrl[b] = 1'b1;
            end
            idx++;
        end
            xgmii_out.txd = data;
            xgmii_out.txc = ctrl;
            @(posedge eth_clk);
            // $write("%0h,",xgmii_out.txd);
        end
    
        // EOF ��
        xgmii_out.txd = 64'h07070707_070707fd;
        xgmii_out.txc = 8'hff;
        @(posedge eth_clk);
    
        xgmii_out.txd = 64'h07070707_07070707;
        xgmii_out.txc = 8'hff;
        @(posedge eth_clk);
        $display("end xgmii");
      endtask
/*
      //vlan / rtag
      task automatic send_udp_pkt(
        input int payload_len,
        input word32_t sip,dip,
        input bit [5:0] dscp,
        input word16_t sport,dport,
        input bit is_first_pkt,
        input bit is_last_pkt,
        ref xgmii_beat_t xgmii_out
      );
        
        // ============ ��������(����������) ============
        bit [31:0] flow_key = {sport, dport};
        bit [15:0] cb_cnt;
        word32_t seq = seq_table[flow_key];
        word32_t pkt_tag = {is_first_pkt, is_last_pkt, seq[13:0],dport};
        byte_t udp_payload [] = new[payload_len];
        byte_t ip_hdr [20];
        word16_t ip_tot_len  = 20 + 8 + payload_len;
        byte_t udp_hdr_pl [] = new[8 + payload_len];
        byte_t eth_frame []  = new[14 + 10 + 20 + 8 + payload_len + 4];
        int udp_total_len = 8 + payload_len;
        int i;
        bit [31:0] cal_crc;
        byte_t crc_s[];
        int crc_size;
    
    
        $display("start udp pkt");
        // ============ ��䲿��? ============
        seq_table[flow_key] = seq + 'd1;
        cb_cnt = seq[15:0];
        //
        $display("pkt_tag = %0h",pkt_tag[29:0]);
        crc_size = payload_len + 6 + 6 + 4 + 6 + 2 + 20 + 8;
        crc_s = new[crc_size];
        // ---- IPv4 ͷ (20B) ----
        ip_hdr[0] = 8'h45;
        ip_hdr[1] = {dscp,2'h0};
        {ip_hdr[2],ip_hdr[3]} = ip_tot_len;
        {ip_hdr[4],ip_hdr[5]} = $random;
        {ip_hdr[6],ip_hdr[7]} = 16'h4000;
        ip_hdr[8] = 8'h40;
        ip_hdr[9] = IP_PROTO_UDP;
        {ip_hdr[10],ip_hdr[11]} = 16'h0000;
        {ip_hdr[12],ip_hdr[13]} = sip[31:16];
        {ip_hdr[14],ip_hdr[15]} = sip[15:0];
        {ip_hdr[16],ip_hdr[17]} = dip[31:16];
        {ip_hdr[18],ip_hdr[19]} = dip[15:0];
        {ip_hdr[10],ip_hdr[11]} = ip_checksum(ip_hdr);
    
        // ---- UDP ͷ(8B) + ���� ----
        for (i = 0; i < payload_len; i++) udp_payload[i] = i;
        {udp_hdr_pl[0],udp_hdr_pl[1]} = pkt_tag[31:16];
        {udp_hdr_pl[2],udp_hdr_pl[3]} = pkt_tag[15:0];
        {udp_hdr_pl[4],udp_hdr_pl[5]} = udp_total_len;
        {udp_hdr_pl[6],udp_hdr_pl[7]} = 16'h0000;
        for (i = 0; i < payload_len; i++) udp_hdr_pl[8+i] = udp_payload[i];
        {udp_hdr_pl[6],udp_hdr_pl[7]} = udp_checksum(sip,dip,udp_hdr_pl,udp_total_len);
    
        // ---- ��̫��֡: Eth(14)+IP(20)+UDP(udp_total_len)+VLAN(4) ----
        eth_frame[0:5]  = '{8'h00,8'h11,8'h22,8'h33,8'h44,8'h55};
        eth_frame[6:11] = '{8'hAA,8'hBB,8'hCC,8'hDD,8'hEE,8'hFF};
        eth_frame[12:15] = {16'h8100,dscp[2:0],1'b0,12'd0};
        eth_frame[16:21] = '{8'hF1,8'hC1,8'h0,8'h0,cb_cnt[15:8],cb_cnt[7:0]};
        for (i = 0; i < 20; i++) eth_frame[24+i] = ip_hdr[i];
        for (i = 0; i < udp_total_len; i++) eth_frame[44+i] = udp_hdr_pl[i];
    
        for (int i = 0; i < crc_size; i++) begin
            crc_s[i] = eth_frame[i];
        end
        cal_crc = eth_crc32(crc_s,crc_size);
    
        {eth_frame[eth_frame.size()-4],eth_frame[eth_frame.size()-3],
         eth_frame[eth_frame.size()-2],eth_frame[eth_frame.size()-1]} = cal_crc;
    
        gen_xgmii(xgmii_out, eth_frame);
        $display("end udp pkt");
      endtask
*/


        task automatic send_udp_pkt(
            input int payload_len,
            input word32_t sip,dip,
            input bit [5:0] dscp,
            input word16_t sport,dport,
            input bit is_first_pkt,
            input bit is_last_pkt,
            ref xgmii_beat_t xgmii_out
        );
        
        // ============ ��������(����������) ============
        bit [31:0] flow_key = {sip[15:0], dip[15:0]};
        bit [15:0] cb_cnt;
        word32_t seq = seq_table[flow_key];
        word32_t pkt_tag = {is_first_pkt, is_last_pkt, seq[13:0],dport};
        byte_t udp_payload [] = new[payload_len];
        byte_t ip_hdr [20];
        word16_t ip_tot_len  = 20 + 8 + payload_len;
        byte_t udp_hdr_pl [] = new[8 + payload_len];
        byte_t eth_frame []  = new[14 + 8 + payload_len + 4];
        int udp_total_len = 8 + payload_len;
        int i;
        bit [31:0] cal_crc;
        byte_t crc_s[];
        int crc_size;
    
        $display("start udp pkt");
        $display("sip = %0h , dip = %0h , ",sip,dip);

        // ============ ��䲿��? ============
        seq_table[flow_key] = seq + 'd1;
        cb_cnt = seq[15:0];
        //
        $display("seq[13:0] = %0h",seq[13:0]);
        crc_size = payload_len + 6 + 6 + 2 + 20 + 8;
        crc_s = new[crc_size];
        // ---- IPv4 ͷ (20B) ----
        ip_hdr[0] = 8'h45;
        ip_hdr[1] = {dscp,2'h0};
        {ip_hdr[2],ip_hdr[3]} = ip_tot_len;
        {ip_hdr[4],ip_hdr[5]} = $random;
        {ip_hdr[6],ip_hdr[7]} = 16'h4000;
        ip_hdr[8] = 8'h40;
        ip_hdr[9] = IP_PROTO_UDP;
        {ip_hdr[10],ip_hdr[11]} = 16'h0000;
        {ip_hdr[12],ip_hdr[13]} = sip[31:16];
        {ip_hdr[14],ip_hdr[15]} = sip[15:0];
        {ip_hdr[16],ip_hdr[17]} = dip[31:16];
        {ip_hdr[18],ip_hdr[19]} = dip[15:0];
        {ip_hdr[10],ip_hdr[11]} = ip_checksum(ip_hdr);
    
        // ---- UDP ͷ(8B) + ���� ----
        for (i = 0; i < payload_len; i++) udp_payload[i] = i;
        {udp_hdr_pl[0],udp_hdr_pl[1]} = pkt_tag[31:16];
        {udp_hdr_pl[2],udp_hdr_pl[3]} = pkt_tag[15:0];
        {udp_hdr_pl[4],udp_hdr_pl[5]} = udp_total_len;
        {udp_hdr_pl[6],udp_hdr_pl[7]} = 16'h0000;
        for (i = 0; i < payload_len; i++) udp_hdr_pl[8+i] = udp_payload[i];
        {udp_hdr_pl[6],udp_hdr_pl[7]} = udp_checksum(sip,dip,udp_hdr_pl,udp_total_len);
    
        // ---- ��̫��֡: Eth(14)+IP(20)+UDP(udp_total_len)+VLAN(4) ----
        eth_frame[0:5]  = '{8'h00,8'h11,8'h22,8'h33,8'h44,8'h55};
        eth_frame[6:11] = '{8'hAA,8'hBB,8'hCC,8'hDD,8'hEE,8'hFF};
        eth_frame[12:13] = '{8'h08,8'h06};
        for (i = 0; i < 20; i++) eth_frame[14+i] = ip_hdr[i];
        for (i = 0; i < udp_total_len; i++) eth_frame[34+i] = udp_hdr_pl[i];
    
        for (int i = 0; i < crc_size; i++) begin
            crc_s[i] = eth_frame[i];
        end
        cal_crc = eth_crc32(crc_s,crc_size);
    
        {eth_frame[eth_frame.size()-4],eth_frame[eth_frame.size()-3],
         eth_frame[eth_frame.size()-2],eth_frame[eth_frame.size()-1]} = cal_crc;
        gen_xgmii(xgmii_out, eth_frame);
        $display("end udp pkt");
      endtask
     
    // ��̫�� FCS / CRC-32 (IEEE 802.3)
    function automatic [31:0] eth_crc32(input byte_t data[], input int len);
        int i, j;
        bit [31:0] crc;
        crc = 32'hFFFFFFFF;
        for (i = 0; i < len; i++) begin
            crc = crc ^ data[i];                       // �ֽ��������? 8 λ
            for (j = 0; j < 8; j++) begin
                if (crc[0])
                    crc = (crc >> 1) ^ 32'hED787880;   // ��������?
                else
                    crc = crc >> 1;
            end
        end
        return ~crc;                                   // ĩ���?
    endfunction
    
    semaphore sem = new(1);   // 1 个许可证
    logic [31:0] txnum0;
    logic [31:0] txnum1;
    initial begin
        txnum0 = 30;
        txnum1 = 30;
        repeat(10000) @(posedge eth_clk);
        // fork
        //     begin
        //         for (int i = 0; i < txnum0; i++) begin
        //             sem.get(1);
        //             send_udp_pkt(
        //                 .payload_len(1472),
        //                 .sip(32'hc0a80103),
        //                 .dip(32'hc0a80104),
        //                 .dscp(6'd5),
        //                 .sport(16'd1000),
        //                 .dport(16'd4000),
        //                 .is_first_pkt(i==0),
        //                 .is_last_pkt(i==txnum0-1),
        //                 .xgmii_out(xgmii)
        //             );
        //             sem.put(1);                       // 发完一帧就释放
        //             #($urandom_range(10,50) * 6.4);
        //         end
        //     end
    
        //     begin
        //         for (int i = 0; i < txnum1; i++) begin
        //             sem.get(1);
        //             send_udp_pkt(
        //                 .payload_len(1472),
        //                 .sip(32'hc0a80103),
        //                 .dip(32'hc0a80105),
        //                 .dscp(6'd5),
        //                 .sport(16'd1000),
        //                 .dport(16'd4000),
        //                 .is_first_pkt(i==0),
        //                 .is_last_pkt(i==txnum1-1),
        //                 .xgmii_out(xgmii)
        //             );
        //             sem.put(1);                       // 发完一帧就释放
        //             #($urandom_range(10,50) * 6.4);
        //         end
        //         repeat(50000) @(posedge pcie_clk);
        //         $stop;
        //     end

            
        // join
    end
    
endmodule
