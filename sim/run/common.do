set UVM_HOME    E:/software/modelsim10_6d/verilog_src/uvm-1.1d/src
set GLBL_DIR    E:/software/Vivado/2018.3/data/verilog/src
set TB_DIR      F:/602-tsn/LG2412_1.0.9_AES-602/sim
set LG2412_DIR  F:/602-tsn/LG2412_1.0.9_AES-602

if [file exists work] {
    vdel -all -lib work
}

vlib work


vlog -64 -incr -sv -work work \
$TB_DIR/fake_modules/IBUFDS_GTE2.sv \
$TB_DIR/fake_modules/IBUF.sv \
$TB_DIR/fake_modules/mult_32x32.sv \
$TB_DIR/fake_modules/mult_32x48.sv \
$TB_DIR/fake_modules/mult_56x56.sv \
$TB_DIR/fake_modules/clk_wiz_0.sv \
$TB_DIR/fake_modules/ten_gig_eth_pcs_pma_0_gt_common.sv \
$TB_DIR/fake_modules/phy_ctrl_top.sv \
$TB_DIR/fake_modules/xdma_0.sv \
$TB_DIR/fake_modules/axi_10g_ethernet_0.sv \
$TB_DIR/fake_modules/axi_10g_ethernet_0_shared_clocking_wrapper.sv

vlog -64 -incr -work work  \
"$LG2412_DIR/eth_card_design/eth_card_design.gen/async_axis_fifo/ip/async_axis_fifo/sim/async_axis_fifo.v" \
"$LG2412_DIR/eth_card_design/eth_card_design.gen/async_user_axis_fifo/ip/async_user_axis_fifo/sim/async_user_axis_fifo.v" \
"$LG2412_DIR/eth_card_design/eth_card_design.gen/axis_fifo_mod/ip/axis_fifo_mod/sim/axis_fifo_mod.v" \
"$LG2412_DIR/eth_card_design/eth_card_design.gen/clk_wiz_0/ip/clk_wiz_0/clk_wiz_0.v" \
"$LG2412_DIR/eth_card_design/eth_card_design.gen/clk_wiz_0/ip/clk_wiz_0/clk_wiz_0_clk_wiz.v" \
"$LG2412_DIR/eth_card_design/eth_card_design.gen/sync_axis_fifo/ip/sync_axis_fifo/sim/sync_axis_fifo.v" \
"$LG2412_DIR/eth_card_design/eth_card_design.gen/sources_1/ip/sync_axis_npacket_fifo/sim/sync_axis_npacket_fifo.v"

# vcom -64 -93 -work work  \
# "$LG2412_DIR/eth_card_design/eth_card_design.gen/mult_32x48/ip/mult_32x48/sim/mult_32x48.vhd" \
# "$LG2412_DIR/eth_card_design/eth_card_design.gen/mult_56x56/ip/mult_56x56/sim/mult_56x56.vhd" 

vlog -64 -incr -sv -work work  \
+define+SIM_MOD \
"$LG2412_DIR/src/utils/xpm_ram_sdpram.v" \
"$LG2412_DIR/src/pcie/pci_pkg.sv" \
"$LG2412_DIR/src/utils/oc_crc_func.sv" \
"$LG2412_DIR/src/utils/utils_func.sv" \
"$LG2412_DIR/src/utils/eth_pkg.sv" \
"$LG2412_DIR/src/utils/xpm_ram_gen.sv" \
"$LG2412_DIR/src/utils/xpm_fifo_gen.v" \
"$LG2412_DIR/src/utils/count_en_intf.sv" \
"$LG2412_DIR/src/tx_manager/udp_tx_manager.sv" \
"$LG2412_DIR/src/tx_manager/udp_tx_ctrl.sv" \
"$LG2412_DIR/src/tx_manager/udp_tx_arbit.sv" \
"$LG2412_DIR/src/tx_manager/tx_manager.sv" \
"$LG2412_DIR/src/tx_manager/lkup_id.sv" \
"$LG2412_DIR/src/tx_manager/ipv4_hdr_checksum_parallel.sv" \
"$LG2412_DIR/src/tx_manager/dma_rreq_manager.sv" \
"$LG2412_DIR/src/tx_manager/dma_rreq_arbit.sv" \
"$LG2412_DIR/src/tx_manager/dma_cache_manager.sv" \
"$LG2412_DIR/src/tx_manager/cfg_buf_manager.sv" \
"$LG2412_DIR/src/tx_manager/cfg_buf_index.sv" \
"$LG2412_DIR/src/rx_manager/strip_frame_header.sv" \
"$LG2412_DIR/src/rx_manager/rx_manager.sv" \
"$LG2412_DIR/src/rx_manager/rx_data_cache.sv" \
"$LG2412_DIR/src/rx_manager/Q5_wrapper.sv" \
"$LG2412_DIR/src/rx_manager/Q5_timeout_manager.sv" \
"$LG2412_DIR/src/rx_manager/Q5_rxdata_cache.sv" \
"$LG2412_DIR/src/rx_manager/Q5_packet.sv" \
"$LG2412_DIR/src/rx_manager/lkup_seqcnt.sv" \
"$LG2412_DIR/src/rx_manager/dma_wreq_mod.sv" \
"$LG2412_DIR/src/rx_manager/dma_rxaddr_manager.sv" \
"$LG2412_DIR/src/rx_manager/dma_addr_cfg.sv" \
"$LG2412_DIR/src/rx_manager/buf_size_cfg.sv" \
"$LG2412_DIR/src/rx_manager/arbit_dma_wreq.sv" \
"$LG2412_DIR/src/top/user_pcie_wrapper.sv" \
"$LG2412_DIR/src/pcie/glb_manager.sv" \
"$LG2412_DIR/src/pcie/axiLite_conv_native.v" \
"$LG2412_DIR/src/pcie/axi_write_master.sv" \
"$LG2412_DIR/src/pcie/axi_read_master.sv" \
"$LG2412_DIR/src/utils/arbitrate_tx_mod.sv" \
"$LG2412_DIR/src/utils/async_data_storage_wrapper.sv" \
"$LG2412_DIR/src/mac/cb/rtag_add_wrapper.sv" \
"$LG2412_DIR/src/mac/cb/rtag_generate_mod.sv" \
"$LG2412_DIR/src/mac/cb/mac_fcs_replace_mod.sv" \
"$LG2412_DIR/src/mac/cb/fram_recv_ana_wrapper.sv" \
"$LG2412_DIR/src/mac/cb/fcs_remove_mod.sv" \
"$LG2412_DIR/src/ipcores/axis_fifo_mod/axis_fifo_mod_sim_netlist.v" \
"$LG2412_DIR/src/ipcores/axis_fifo_mod/axis_fifo_mod_sim_netlist.v" \
"$LG2412_DIR/src/ipcores/sync_axis_fifo/sync_axis_fifo_sim_netlist.v" \
"$LG2412_DIR/src/ipcores/sync_axis_npacket_fifo/sync_axis_npacket_fifo_sim_netlist.v" \
"$LG2412_DIR/src/phy/eth/ten_pcs_phy/Tengig_pcs_phy_design.v" \
"$LG2412_DIR/src/phy/eth/one_gt_ipcore/eth_2p5g_rx_ctrl.sv" \
"$LG2412_DIR/src/phy/eth/one_gt_ipcore/eth_2p5g_tx_ctrl.sv" \
"$LG2412_DIR/src/phy/eth/one_gt_ipcore/eth_mac.sv" \
"$LG2412_DIR/src/phy/eth/one_gt_ipcore/gtwizard_0_clock_module.v" \
"$LG2412_DIR/src/phy/eth/one_gt_ipcore/gtwizard_0_support_c.v" \
"$LG2412_DIR/src/phy/eth/one_gt_ipcore/one_gig_eth_support.v" \
"$LG2412_DIR/src/phy/eth/one_gt_ipcore/tsn_1g_wrapper.sv" \
"$LG2412_DIR/src/phy/eth/eth_core_top.sv" \
"$LG2412_DIR/src/mac/sch/cbs_register.sv" \
"$LG2412_DIR/src/mac/sch/cbs_top.v" \
"$LG2412_DIR/src/phy/eth/ten_pcs_phy/oc_mac.v" \
"$LG2412_DIR/src/phy/eth/ten_pcs_phy/rx_control.v" \
"$LG2412_DIR/src/flash/spi_flash_ctl.v" \
"$LG2412_DIR/src/phy/eth/ten_pcs_phy/tx_control.v" \
"$LG2412_DIR/src/utils/afifo_ctrl_mod.sv" \
"$LG2412_DIR/src/utils/sync_data_storage_wrapper.sv" \
"$LG2412_DIR/src/top/clk_rst_mod.sv" \
"$LG2412_DIR/src/mac/sch/dispatch.sv" \
"$LG2412_DIR/src/top/eth_phy_wrapper.sv" \
"$LG2412_DIR/src/utils/fram_adjust_mod.sv" \
"$LG2412_DIR/src/mac/fcs/mac_fcs_ctrl_mod.sv" \
"$LG2412_DIR/src/mac/pri/pri_ctrl_mod.sv" \
"$LG2412_DIR/src/mac/pri/pri_tas_cbs_top.sv" \
"$LG2412_DIR/src/mac/fcs/send_data_completion.sv" \
"$LG2412_DIR/src/mac/fcs/send_deal.sv" \
"$LG2412_DIR/src/mac/cb/frame_elimination_wrapper.sv" \
"$LG2412_DIR/src/mac/cb/stream_id_inquire_mod.sv" \
"$LG2412_DIR/src/mac/cb/individual_recovery_mod.sv" \
"$LG2412_DIR/src/mac/cb/vector_recovery_mod.sv" \
"$LG2412_DIR/src/mac/cb/mac_replace_mod.sv" \
"$LG2412_DIR/src/mac/cb/frame_elimlite_mod.sv" \
"$LG2412_DIR/src/mac/cb/frame_replication_mod.sv" \
"$LG2412_DIR/src/mac/cb/frame_replication_wrapper.sv" \
"$LG2412_DIR/src/mac/cb/cb_frame_analysis_mod.sv" \
"$LG2412_DIR/src/mac/sch/gate_list_cfg.sv" \
"$LG2412_DIR/src/utils/mac_8user_intf.sv" \
"$LG2412_DIR/src/top/mac_layer_wrapper.sv" \
"$LG2412_DIR/src/utils/mac_user_intf.sv" \
"$LG2412_DIR/src/mac/base/maclayer_basereg_mod.sv" \
"$LG2412_DIR/src/phy/1588/nr_96.sv" \
"$LG2412_DIR/src/phy/1588/pdelay_calc.sv" \
"$LG2412_DIR/src/utils/phy_user_intf.sv" \
"$LG2412_DIR/src/top/protocol_layer_wrapper.sv" \
"$LG2412_DIR/src/phy/1588/ptp_pkg.sv" \
"$LG2412_DIR/src/phy/1588/ptp_announce_req.sv" \
"$LG2412_DIR/src/phy/1588/ptp_frequency_ratio_calculation.sv" \
"$LG2412_DIR/src/phy/1588/ptp_nrfrequency_ratio_calculation.sv" \
"$LG2412_DIR/src/phy/1588/ptp_pdelay_ack_mod.sv" \
"$LG2412_DIR/src/phy/1588/ptp_pdelay_req_mod.sv" \
"$LG2412_DIR/src/phy/1588/ptp_port_ctrl_mod.sv" \
"$LG2412_DIR/src/phy/1588/ptp_reg_ctrl_mod.sv" \
"$LG2412_DIR/src/phy/1588/ptp_rtc_mod.sv" \
"$LG2412_DIR/src/phy/1588/ptp_sync_ack_mod.sv" \
"$LG2412_DIR/src/phy/1588/ptp_sync_req_mod.sv" \
"$LG2412_DIR/src/phy/1588/ptp_top.sv" \
"$LG2412_DIR/src/phy/1588/ptp_tx_ctrl.sv" \
"$LG2412_DIR/src/phy/1588/ptp_tx_deal_8byte_mod.sv" \
"$LG2412_DIR/src/phy/1588/ptp_tx_req_abrit.sv" \
"$LG2412_DIR/src/phy/1588/ptp_work_st_ctrl.sv" \
"$LG2412_DIR/src/phy/1588/ptp_wrapper_top.sv" \
"$LG2412_DIR/src/utils/ram_ctrl_mod.sv" \
"$LG2412_DIR/src/mac/cb/redund_ctrl_mod.sv" \
"$LG2412_DIR/src/mac/cb/redund_rx_crc_mod.sv" \
"$LG2412_DIR/src/register/register_ctrl_wrapper.sv" \
"$LG2412_DIR/src/phy/1588/req_interface.sv" \
"$LG2412_DIR/src/phy/1588/ptp_send_deal.sv" \
"$LG2412_DIR/src/mac/cb/rtag_append_mod.sv" \
"$LG2412_DIR/src/mac/cb/rtag_delect_mod.sv" \
"$LG2412_DIR/src/phy/eth/ten_pcs_phy/rx_deal.sv" \
"$LG2412_DIR/src/utils/sdpram_ctrl_mod.sv" \
"$LG2412_DIR/src/utils/sfifo_ctrl_mod.sv" \
"$LG2412_DIR/src/mac/sch/tas_cbs_top.sv" \
"$LG2412_DIR/src/utils/tdpram_ctrl_mod.sv" \
"$LG2412_DIR/src/utils/time_device_mod.sv" \
"$LG2412_DIR/src/phy/eth/ten_pcs_phy/tsn_10g_wrapper.sv" \
"$LG2412_DIR/src/mac/sch/tx_dispatch_top.sv" \
"$LG2412_DIR/src/utils/udp_user_intf.sv" \
"$LG2412_DIR/src/mac/vlan/vlan_append_mod.sv" \
"$LG2412_DIR/src/mac/vlan/vlan_delect_mod.sv" \
"$LG2412_DIR/src/phy/wdt/wdt_timestamp_tx_mod.sv" \
"$LG2412_DIR/src/utils/width_trans_mod.sv" \
"$LG2412_DIR/src/top/lg2412_design_top.sv"

vlog -work work $GLBL_DIR/glbl.v

vlog -work work -sv -timescale 1ns/1ps +define+XGMII +incdir+$UVM_HOME+$TB_DIR/fake_modules+$TB_DIR/env+$TB_DIR/testcase+$TB_DIR/eth_pkt_pkg \
$TB_DIR/env/xgmii_intf.sv \
$TB_DIR/env/xdma_dsc_intf.sv \
$TB_DIR/env/xdma_axi_intf.sv \
$TB_DIR/env/axi_lite_intf.sv \
$TB_DIR/sim_tb_top.sv

vsim -voptargs="+acc" +UVM_TESTNAME=$TC_NAME \
-L unisims_ver \
-L unimacro_ver \
-L xpm \
-L fifo_generator_v13_2_1 \
work.sim_tb_top work.glbl \
-l sim.log


set SolveArrayResizeMax 65536
log -r sim:/tb_top/dut/*
#do wave.do
run -all
#quit -f
#+acc=4+fc_core_mac+rx_manage+fc_core_rx_manage +acc=4+fc_core_mac+gtx_intf  5+tx_manage  
