set_property PACKAGE_PIN G8 [get_ports eth_refclk_p]
set_property PACKAGE_PIN H6 [get_ports {eth_rxp[0]}]
set_property PACKAGE_PIN K6 [get_ports {eth_rxp[1]}]
set_property PACKAGE_PIN L8 [get_ports pcie_clk_p]
set_property PACKAGE_PIN R24 [get_ports sys_clk_pad]
set_property PACKAGE_PIN AG29 [get_ports led_state[0]]
set_property PACKAGE_PIN AH29 [get_ports led_state[1]]
set_property PACKAGE_PIN AE28 [get_ports led_state[2]]
set_property PACKAGE_PIN AE25 [get_ports o_pluse_sec]
set_property PACKAGE_PIN AB27 [get_ports pcie_rst_n]


set_property IOSTANDARD LVCMOS33 [get_ports sys_clk_pad]
set_property IOSTANDARD LVCMOS33 [get_ports o_pluse_sec]
set_property IOSTANDARD LVCMOS33 [get_ports pcie_rst_n]
set_property IOSTANDARD LVCMOS33 [get_ports led_state[0]]
set_property IOSTANDARD LVCMOS33 [get_ports led_state[1]]
set_property IOSTANDARD LVCMOS33 [get_ports led_state[2]]

set_property PULLUP true [get_ports pcie_rst_n]
#////////////////////////flash/////////////////////////////////////////
set_property IOSTANDARD LVCMOS33 [get_ports {spi_dq_jtag[*]}]
set_property IOSTANDARD LVCMOS33 [get_ports spi_cs_jtag]
set_property IOSTANDARD LVCMOS33 [get_ports spi_dpi_jtag]
set_property IOSTANDARD LVCMOS33 [get_ports spi_dpo_jtag]
# set_property IOSTANDARD LVCMOS33 [get_ports spi_clk_jtag]

set_property PACKAGE_PIN P24 [get_ports spi_dpi_jtag]
set_property PACKAGE_PIN R25 [get_ports spi_dpo_jtag]
set_property PACKAGE_PIN R20 [get_ports {spi_dq_jtag[0]}]
set_property PACKAGE_PIN R21 [get_ports {spi_dq_jtag[1]}]
set_property PACKAGE_PIN U19 [get_ports spi_cs_jtag]
# set_property PACKAGE_PIN G22 [get_ports spi_clk_jtag]
set_property PULLUP true [get_ports spi_dpi_jtag]
set_property PULLUP true [get_ports spi_dpo_jtag]
set_property PULLUP true [get_ports {spi_dq_jtag[0]}]
set_property PULLUP true [get_ports {spi_dq_jtag[1]}]


set_property IOSTANDARD LVCMOS33 [get_ports {spi_dq[*]}]
set_property IOSTANDARD LVCMOS33 [get_ports spi_clk]
set_property IOSTANDARD LVCMOS33 [get_ports spi_cs]
set_property IOSTANDARD LVCMOS33 [get_ports spi_dpi]
set_property IOSTANDARD LVCMOS33 [get_ports spi_dpo]
set_property PULLUP true [get_ports spi_dpi]
set_property PULLUP true [get_ports spi_dpo]
set_property PULLUP true [get_ports {spi_dq[0]}]
set_property PULLUP true [get_ports {spi_dq[1]}]

set_property PACKAGE_PIN V29 [get_ports spi_dpi]
set_property PACKAGE_PIN V30 [get_ports spi_dpo]
set_property PACKAGE_PIN V25 [get_ports {spi_dq[0]}]
set_property PACKAGE_PIN W26 [get_ports {spi_dq[1]}]
set_property PACKAGE_PIN T26 [get_ports spi_clk]
set_property PACKAGE_PIN U27 [get_ports spi_cs]

create_clock -period 15.152 -name sys_clk_pad -waveform {0.000 7.756} [get_ports sys_clk_pad]
create_clock -period 6.400 -name eth_refclk_p -waveform {0.000 3.200} [get_ports eth_refclk_p]
create_clock -period 10.000 -name pcie_clk_p -waveform {0.000 5.000} [get_ports pcie_clk_p]

set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets u_clk_rst_mod/u_clk_wiz_0/inst/clk_in1_clk_wiz_0] 

set_property LOC IBUFDS_GTE2_X0Y1 [get_cells refclk_ibuf]

# set_false_path -from [get_cells {u_eth_phy_wrapper/u_eth_core_top/u_tsn_10g_wrapper/genblk1[0].u_Tengig_pcs_phy_design/u_phy_ctrl_top/u_ten_gig_phy_mod/ten_gig_eth_pcs_pma_shared_clock_reset_block/reset_pulse_reg[0]}] -to [get_cells {u_eth_phy_wrapper/u_eth_core_top/u_tsn_10g_wrapper/genblk1[0].u_Tengig_pcs_phy_design/u_phy_ctrl_top/u_ten_gig_phy_mod/ten_gig_eth_pcs_pma_shared_clock_reset_block/gttxreset_txusrclk2_sync_i/sync1_r_reg[*]}]
# set_false_path -from [get_cells {u_eth_phy_wrapper/u_eth_core_top/u_tsn_10g_wrapper/genblk1[1].u_Tengig_pcs_phy_design/u_phy_ctrl_top/u_ten_gig_phy_mod/ten_gig_eth_pcs_pma_shared_clock_reset_block/reset_pulse_reg[0]}] -to [get_cells {u_eth_phy_wrapper/u_eth_core_top/u_tsn_10g_wrapper/genblk1[1].u_Tengig_pcs_phy_design/u_phy_ctrl_top/u_ten_gig_phy_mod/ten_gig_eth_pcs_pma_shared_clock_reset_block/gttxreset_txusrclk2_sync_i/sync1_r_reg[*]}]

# set_clock_groups -asynchronous \
# -group [get_clocks -of_objects [get_pins pcie_top/u_pcie_5g_x4/inst/xdma_0_pcie2_to_pcie3_wrapper_i/pcie2_ip_i/inst/inst/gt_top_i/pipe_wrapper_i/pipe_clock_int.pipe_clock_i/mmcm_i/CLKOUT3]] \
# -group [get_clocks eth_refclk_p] \
# -group [get_clocks -of_objects [get_pins u_clk_rst_mod/u_clk_wiz_0/inst/mmcm_adv_inst/CLKOUT0]] \
# -group [get_clocks -of_objects [get_pins u_clk_rst_mod/u_clk_wiz_0/inst/mmcm_adv_inst/CLKOUT1]] \
# -group [get_clocks clk_125mhz_mux_x0y0] \
# -group [get_clocks clk_250mhz_mux_x0y0]

# set_clock_groups -asynchronous \
# -group [get_clocks {u_eth_phy_wrapper/u_eth_core_top/u_tsn_10g_wrapper/genblk1[1].u_Tengig_pcs_phy_design/u_phy_ctrl_top/u_ten_gig_phy_mod/ten_gig_eth_pcs_pma_i/inst/gt0_gtwizard_10gbaser_multi_gt_i/gt0_gtwizard_10gbaser_i/gtxe2_i/TXOUTCLK}] \
# -group [get_clocks {u_eth_phy_wrapper/u_eth_core_top/u_tsn_10g_wrapper/genblk1[1].u_Tengig_pcs_phy_design/u_phy_ctrl_top/u_ten_gig_phy_mod/ten_gig_eth_pcs_pma_i/inst/gt0_gtwizard_10gbaser_multi_gt_i/gt0_gtwizard_10gbaser_i/gtxe2_i/RXOUTCLK}] \
# -group [get_clocks {u_eth_phy_wrapper/u_eth_core_top/u_tsn_10g_wrapper/genblk1[0].u_Tengig_pcs_phy_design/u_phy_ctrl_top/u_ten_gig_phy_mod/ten_gig_eth_pcs_pma_i/inst/gt0_gtwizard_10gbaser_multi_gt_i/gt0_gtwizard_10gbaser_i/gtxe2_i/TXOUTCLK}] \
# -group [get_clocks {u_eth_phy_wrapper/u_eth_core_top/u_tsn_10g_wrapper/genblk1[0].u_Tengig_pcs_phy_design/u_phy_ctrl_top/u_ten_gig_phy_mod/ten_gig_eth_pcs_pma_i/inst/gt0_gtwizard_10gbaser_multi_gt_i/gt0_gtwizard_10gbaser_i/gtxe2_i/RXOUTCLK}] \
# -group [get_clocks eth_refclk_p]

set_clock_groups -asynchronous \
-group [get_clocks -include_generated_clocks pcie_clk_p] \
-group [get_clocks -include_generated_clocks eth_refclk_p] \
-group [get_clocks -include_generated_clocks sys_clk_pad] 

set_clock_groups -asynchronous \
-group [get_clocks -of_objects [get_pins pcie_top/u_pcie_5g_x4/inst/xdma_0_pcie2_to_pcie3_wrapper_i/pcie2_ip_i/inst/inst/gt_top_i/pipe_wrapper_i/pipe_clock_int.pipe_clock_i/mmcm_i/CLKOUT3]] \
-group [get_clocks eth_refclk_p] \
-group [get_clocks {u_eth_phy_wrapper/u_eth_core_top/u_tsn_10g_wrapper/genblk1[0].u_Tengig_pcs_phy_design/u_phy_ctrl_top/u_ten_gig_phy_mod/ten_gig_eth_pcs_pma_i/inst/gt0_gtwizard_10gbaser_multi_gt_i/gt0_gtwizard_10gbaser_i/gtxe2_i/TXOUTCLK}] \
-group [get_clocks {u_eth_phy_wrapper/u_eth_core_top/u_tsn_10g_wrapper/genblk1[1].u_Tengig_pcs_phy_design/u_phy_ctrl_top/u_ten_gig_phy_mod/ten_gig_eth_pcs_pma_i/inst/gt0_gtwizard_10gbaser_multi_gt_i/gt0_gtwizard_10gbaser_i/gtxe2_i/TXOUTCLK}]

set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 40 [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
set_property BITSTREAM.CONFIG.SPI_FALL_EDGE YES [current_design]
#set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
#set_property BITSTREAM.CONFIG.CONFIGFALLBACK ENABLE [current_design]
# set_property BITSTREAM.CONFIG.USR_ACCESS TIMESTAMP [current_design]
# set_property BITSTREAM.CONFIG.TIMER_CFG 32'h00100000 [current_design]
# set_property C_CLK_INPUT_FREQ_HZ 300000000 [get_debug_cores dbg_hub]
# set_property C_ENABLE_CLK_DIVIDER false [get_debug_cores dbg_hub]
# set_property C_USER_SCAN_CHAIN 1 [get_debug_cores dbg_hub]
# connect_debug_port dbg_hub/clk [get_nets pcie_user_clk]

# set_property BITSTREAM.CONFIG.SPI_32BIT_ADDR YES [current_design]

#set_property BITSTREAM.ENCRYPTION.ENCRYPT YES [current_design]
#set_property BITSTREAM.ENCRYPTION.ENCRYPTKEYSELECT EFUSE [current_design]
#set_property BITSTREAM.READBACK.SECURITY LEVEL1 [current_design]
#set_property BITSTREAM.ENCRYPTION.KEY0 256'h55455354434F4383149055455354434F4383149055455354434F438314905505 [current_design]
#set_property BITSTREAM.ENCRYPTION.HKEY 256'hAABAACABBCB0BC7CEB6FAABAACABBCB055455354434F4383149055455354434F [current_design]
#set_property BITSTREAM.ENCRYPTION.STARTCBC 128'hAABAACABBCB0BC7CEB6FAABAACABBCB0 [current_design]