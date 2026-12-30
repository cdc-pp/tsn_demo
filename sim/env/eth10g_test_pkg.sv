
`timescale 1ns/1ps

package eth10g_test_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"
    import oc_crc_func::hash_crc11_d48;
    import oc_crc_func::hash_crc10_d48;
    import oc_crc_func::hash_crc16_d48;


    parameter GLBL_TEST_REG              =32'h14;
    parameter H2C_DOORBELL               =32'h60;
    parameter DMA_EN                     =32'h30;

    parameter DMA_TX_WPTR_ADDR_REG       =32'h70;
    parameter DMA_TX_WPTR_HADDR_REG      =32'h74;
    parameter DMA_TX_RPTR_ADDR_REG       =32'h78;
    parameter DMA_TX_RPTR_HADDR_REG      =32'h7C;
    parameter DMA_RX_WPTR_ADDR_REG       =32'h80;
    parameter DMA_RX_WPTR_HADDR_REG      =32'h84;
    parameter DMA_RX_RPTR_ADDR_REG       =32'h88;
    parameter DMA_RX_RPTR_HADDR_REG      =32'h8C;

    parameter DMA_CFG_FRE_PA_LIST_ADDR_REG  =32'h100;
    parameter DMA_CFG_FRE_PA_LIST_HADDR_REG =32'h104;
    parameter DMA_CFG_FRE_BUF_SIZE_REG      =32'h108;
    parameter DMA_CFG_FRE_BUF_NUM_REG       =32'h10C;
    parameter DMA_CFG_FRE_BLK_NUM_REG       =32'h110;
    parameter DMA_CFG_FRE_FLAG_ADDR_REG     =32'h114;
    parameter DMA_CFG_FRE_FLAG_HADDR_REG    =32'h118;

    parameter DMA_CFG_RX_PA_LIST_ADDR_REG   =32'h200;
    parameter DMA_CFG_RX_PA_LIST_HADDR_REG  =32'h204;
    parameter DMA_CFG_RX_BUF_NUM_REG        =32'h208;
    parameter DMA_CFG_RX_BUF_SIZE_REG       =32'h20C;
    parameter DMA_CFG_TX_PKT_DSC_ADDR_REG   =32'h210;
    parameter DMA_CFG_TX_PKT_DSC_HADDR_REG  =32'h214;
    parameter DMA_CFG_TX_PKT_DSC_SIZE_REG   =32'h218;
    parameter DMA_CFG_CHN_REG               =32'h22C;

    parameter PRTL_TEST_REG                 =32'h10000 + 32'h0;
    parameter PRTL_PORT0_MAC_LOW32_REG      =32'h10000 + 32'h10;
    parameter PRTL_PORT0_MAC_HIGH16_REG     =32'h10000 + 32'h14;
    parameter PRTL_PORT1_MAC_LOW32_REG      =32'h10000 + 32'h18;
    parameter PRTL_PORT1_MAC_HIGH16_REG     =32'h10000 + 32'h1C;

    parameter PRTL_CFG_PRI_REG              =32'h10000 + 32'h40;
    parameter PRTL_CFG_RATE_REG             =32'h10000 + 32'h44;
    parameter PRTL_CFG_REDT_PORT_REG        =32'h10000 + 32'h48;
    parameter PRTL_CFG_REDT_CHN_REG         =32'h10000 + 32'h4C;

    parameter PRTL_CFG_SIP_REG              =32'h10000 + 32'hB0;
    parameter PRTL_CFG_SPORT_REG            =32'h10000 + 32'hB4;
    parameter PRTL_CFG_CHN_REG              =32'h10000 + 32'hBC;
    parameter PRTL_CFG_HASH_CTL_REG         =32'h10000 + 32'hC0;

    parameter PRTL_CFG_DIP_REG              =32'h10000 + 32'hF0;
    parameter PRTL_CFG_DMAC_LOW32_REG       =32'h10000 + 32'hF4;
    parameter PRTL_CFG_DMAC_HIGH16_REG      =32'h10000 + 32'hF8;
    parameter PRTL_CFG_ARPCHN_REG           =32'h10000 + 32'hFC;

    parameter MAC_TEST_REG                 =32'h20000 + 32'h0;
    parameter MAC_PORT0_MAC_LOW32_REG      =32'h20000 + 32'h10;
    parameter MAC_PORT0_MAC_HIGH16_REG     =32'h20000 + 32'h14;
    parameter MAC_PORT1_MAC_LOW32_REG      =32'h20000 + 32'h18;
    parameter MAC_PORT1_MAC_HIGH16_REG     =32'h20000 + 32'h1C;

    parameter MAC_CFG_VLANID_REG            = 32'h20000 + 16'h48;
    parameter MAC_CFG_CHN_REG               = 32'h20000 + 16'h4C;

	parameter INDIV_RECOVERY_EN				= 32'h20000 + 16'h50;
	parameter VECTOR_RECOVERY_EN			= 32'h20000 + 16'h54;
	parameter MAC_CFG_REDUND_TIME_OUT_1G	= 32'h20000 + 16'h60; 
	parameter MAC_CFG_REDUND_TIME_OUT_10G   = 32'h20000 + 16'h64; 
	parameter MAC_CFG_REDUND_REV_WINDOW	    = 32'h20000 + 16'h68; 
	parameter MAC_CFG_REDUND_OUTWINDOW_DISEN= 32'h20000 + 16'h6C; 
	parameter LATENT_ERROR_EN				= 32'h20000 + 16'h70; 
	parameter LATENT_ERROR_PERIOD			= 32'h20000 + 16'h74; 
	parameter LATENT_ERROR_RESET_PERIOD		= 32'h20000 + 16'h78; 
	parameter LATENT_ERROR_THRESH			= 32'h20000 + 16'h7C; 

	parameter MAC_CFG_REDUND_STRM_ID		= 32'h20000 + 16'h100; 
	parameter MAC_CFG_REDUND_STRM_ID_HASH	= 32'h20000 + 16'h10C; 

    parameter TAS_CFG_DONE_REG              = 32'h24000 + 16'h000;
    parameter TAS_CBS_CTRL_REG              = 32'h24000 + 16'h004;
    parameter TAS_SLOT_NUM_REG              = 32'h24000 + 16'h008;
    parameter TAS_BAND_PROTECT_REG          = 32'h24000 + 16'h00C;
    parameter TAS_LOOP_LIST_REG             = 32'h24000 + 16'h010;
    parameter TAS_FRAME_GAP_REG             = 32'h24000 + 16'h014;
    parameter TAS_START_NS_REG              = 32'h24000 + 16'h020;
    parameter TAS_START_SEC_L32_REG         = 32'h24000 + 16'h024;
    parameter TAS_START_SEC_H16_REG         = 32'h24000 + 16'h028;
    parameter TAS_GATE_CTRL_REG             = 32'h24000 + 16'h200;
    parameter CBS_PRI_IDLE_SLOPE_REG        = 32'h24000 + 16'h100;
    parameter CBS_PRI_SEND_SLOPE_REG        = 32'h24000 + 16'h104;
    parameter CBS_PRI_HI_CREDIT_REG         = 32'h24000 + 16'h108;
    parameter CBS_PRI_LO_CREDIT_REG         = 32'h24000 + 16'h10C;





    // parameter PORT_NUM              = 32;
    // parameter APP_NUM               = 8;
    // parameter PRI_NUM               = 4;
	
    parameter PORT_NUM              = 32;
    parameter APP_NUM               = 1;
    parameter PRI_NUM               = 8;	
    parameter CB_CFG_NUM            = 256;	
	
    parameter FIRST_FRAG_PLD_LEN    = 1472;
    parameter PAGE_SIZE             = 4096;
    parameter REASSEM_PAGE_SIZE     = 4096;
    parameter PKT_DSC_SIZE          = 32;
    parameter REASSEM_FLAG_PAGE_SIZE= 8;

    parameter TX_CHANNEL_NUM        = 1024;
    parameter RX_CHANNEL_NUM        = 1024;
    parameter SOCKET_CHANNEL        = 1;
    parameter REASSEM_BLOCK_NUM     = 32;
    parameter REASSEM_PAGE_NUM      = 32;

    parameter XGMII_CTRL_IDLE       = 8'h07;
    parameter XGMII_CTRL_START      = 8'hfb;
    parameter XGMII_CTRL_TERMINATE  = 8'hfd;
    parameter XGMII_CTRL_ERROR      = 8'hfe;
    parameter ETHERNET_SFD          = 8'hd5;

	parameter RX_CB_START_CNT		= 65500;
	parameter RX_CB_GAP				= 10;
	parameter RX_CB_WINDOW			= 64;

    parameter Q0_MAX_UDP_LEN           = 1522;//6+6+2+4+4+20+8+1472;
    parameter MAX_UDP_LEN              = 1472;//

    typedef class eth_pkt_item;
    typedef class pkt_buffer;
    typedef class page;
    typedef int int_array[];
    typedef eth_pkt_item eth_pkt_array[];
    typedef pkt_buffer pkt_buf_array[];
    typedef enum {TX,RX,REASSEM,TX_WPTR,TX_RPTR,RX_WPTR,RX_RPTR,TX_PKT_DSC,TX_PA_LIST,RX_PA_LIST,REASSEM_PA_LIST,REASSEM_FLAG} page_domain;

    int tx_page_num[TX_CHANNEL_NUM];//up to 4096
    int rx_page_num[RX_CHANNEL_NUM];//up to 4096
    
    page tx_page[TX_CHANNEL_NUM][];
    page rx_page[RX_CHANNEL_NUM][];
    page reassem_page[REASSEM_BLOCK_NUM][];
    page tx_wptr_page;
    page tx_rptr_page;
    page rx_wptr_page;
    page rx_rptr_page;
    //page tx_pa_list_page[TX_CHANNEL_NUM];
    page tx_pkt_dsc_page[TX_CHANNEL_NUM];
    page rx_pa_list_page[RX_CHANNEL_NUM];
    page reassem_pa_list_page;
    page reassem_flag_page;
    page page_valid_q[$];

    typedef struct packed{
        int idx;
        int offset;
    } buf_ptr;

    class xdma_transaction;
        bit[63:0] address;
        int len;
        bit[7:0] data[];
    endclass
    
    int         tx_buf_wptr[TX_CHANNEL_NUM];
    int         tx_buf_rptr[TX_CHANNEL_NUM];
    buf_ptr     rx_buf_wptr[RX_CHANNEL_NUM];
    buf_ptr     rx_buf_rptr[RX_CHANNEL_NUM];

    bit[31:0] crc_reverse_table[256];

    function void set_reverse_crc_table();
        bit[31:0] crc;
        $display("Reverse CRC Table:");
        for(int i=0;i<256;i++)
        begin
            crc=i;
            for(int j=0;j<8;j++)
            begin
                if(crc & 32'h1)
                    crc = (crc>>1) ^ 32'hedb88320;
                else
                    crc = crc>>1;
            end
            crc_reverse_table[i]=crc;
            $write("%8h ",crc);
            if((i+1)%8==0)
                $write("\n");
        end
    endfunction

    `include "eth_base_item.sv"
    `include "eth_L4_item.sv"
    `include "eth_L3_item.sv"
    `include "eth_L2_item.sv"
    `include "eth_pkt_item.sv"
    `include "page.sv"
    `include "pkt_description.sv"
    `include "pkt_buffer.sv"
    `include "xgmii_driver.sv"
    `include "xgmii_monitor.sv"
    `include "xdma_model.sv"
    `include "eth10g_base_test.sv"
    `include "eth10g_sanity_test.sv"
    `include "eth10g_16chn_sch_test.sv"
    `include "eth10g_256chn_sch_test.sv"
    `include "eth10g_1023chn_sch_test.sv"
    `include "eth10g_4pri_tas_test.sv"
    `include "eth10g_40ports_tas_test.sv"
    `include "eth10g_8pri_sch_test.sv"
    `include "eth10g_4pri_cbs_test.sv"
    `include "eth10g_4pri_cbs_mon_test.sv"
    `include "eth10g_64chn_sch_cbs_test.sv"
    `include "eth10g_1024chn_rx_test.sv"
    `include "eth10g_1chn_tx_test.sv"
    `include "eth10g_1chn_rx_test.sv"
    `include "eth10g_64chn_sp_test.sv"
    `include "eth10g_8pri_tas_test.sv"
    `include "eth10g_udp_frag_test.sv"
    `include "eth10g_4pri_video_tas_test.sv"
    `include "eth10g_3pri_tas_test.sv"
    `include "eth10g_1023chn_1025B_test.sv"
    `include "eth10g_1023chn_65B_test.sv"
    `include "eth10g_1pri_cbs_only_test.sv"
    `include "eth10g_4pri_cbs_only_test.sv"
    `include "eth10g_udp_frag_rand_chn_test.sv"
    `include "eth10g_frer_test.sv"
    `include "eth10g_cb_gap_window_test.sv"

endpackage
