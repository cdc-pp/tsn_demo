onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/ch
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/dly_fdma_wbusy
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i5_dma_head_addr
add wave -noupdate -group rx_mch_dma_arbit -childformat {{/sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i5_dma_head_data.msg_len -radix unsigned}} -expand -subitemconfig {/sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i5_dma_head_data.msg_len {-height 15 -radix unsigned}} /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i5_dma_head_data
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i5_dma_head_empty
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_clrw0_addr
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_clrw0_empty
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_fdma_waddr
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_fdma_wbusy
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_fdma_wdata
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_fdma_wready
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_fdma_wreq
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_fdma_wsize
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_fdma_wvalid
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_last_frame
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_sys_clk
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/i_sys_rst
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/lock_ch
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/NUM
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/o5_dma_head_ren
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/o_clrw0_ren
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/o_fdma_waddr
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/o_fdma_wbusy
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/o_fdma_wdata
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/o_fdma_wready
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/o_fdma_wreq
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/o_fdma_wsize
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/o_fdma_wvalid
add wave -noupdate -group rx_mch_dma_arbit /sim_tb_top/u_dut/rx_manager_inst/arbit_dma_wreq_inst/st
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/AW
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/buf_empty
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/buf_full
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/DEBUG
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/dly_fdma_busy
add wave -noupdate -group q0_dma_wreq_mod -expand /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/dma_dsc_head
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/fifo_ren
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/fifo_wdata
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/fifo_wen
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/i_dfifo_empty
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/i_dfifo_rdata
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/i_dma_addr
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/i_fdma_wbusy
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/i_fdma_wvalid
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/i_rbuf_num
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/i_rbuf_num_valid
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/i_sfifo_empty
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/i_sfifo_rdata
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/i_sys_clk
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/i_sys_rst
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/lock_dma_saddr
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/o_buf_full
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/o_buf_id
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/o_dfifo_ren
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/o_fdma_waddr
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/o_fdma_wdata
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/o_fdma_wready
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/o_fdma_wreq
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/o_fdma_wsize
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/o_last_frame
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/o_sfifo_ren
add wave -noupdate -group q0_dma_wreq_mod -childformat {{/sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/rx_head.buf_len -radix unsigned}} -expand -subitemconfig {/sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/rx_head.buf_len {-height 15 -radix unsigned}} /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/rx_head
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/st
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/time_cnt
add wave -noupdate -group q0_dma_wreq_mod /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/dma_wreq_mod_inst/TIME_OUT
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/DFIFO_DP
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/DFIFO_PFULL
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/dfifo_wen
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/fifo_pfull
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/i_dfifo_ren
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/i_sfifo_ren
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/i_sys_clk
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/i_sys_rst
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/o_dfifo_empty
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/o_dfifo_rdata
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/o_sfifo_empty
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/o_sfifo_rdata
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/PRI
add wave -noupdate -group q0_rx_cache -expand /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/rx_head
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/rxcnt
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/s_axis_tdata
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/s_axis_tkeep
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/s_axis_tlast
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/s_axis_tready
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/s_axis_tuser
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/s_axis_tvalid
add wave -noupdate -group q0_rx_cache /sim_tb_top/u_dut/rx_manager_inst/Q0_rxdma/rx_data_cache_inst/SFIFO_DP
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/axis_tdata
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/axis_tkeep
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/axis_tlast
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/axis_tvalid
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/beat_bytes
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/buf_axis_tdata
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/buf_axis_tkeep
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/buf_vld
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/ch
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/concat_data
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/concat_keep
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/DATA_WIDTH
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/dscp
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/F_AW
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/flow_lkup_en
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/flow_lkup_id
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/frame_len
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/i_buf_full
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/i_rxlist_rst
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/i_sys_clk
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/i_sys_rst
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/KEEP_WIDTH
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_dip
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_dscp
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_eop
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_flow_id
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_frame_state
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_port
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_q5_flow_id
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_seqcnt
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_seqcnt_valid
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_sip
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_sop
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/lock_udp_len
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/m_axis_tdata
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/m_axis_tkeep
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/m_axis_tlast
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/m_axis_tready
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/m_axis_tuser
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/m_axis_tvalid
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/MAX_LEN
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/o_buf_full_timeout_dispen
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/OFFSET_BYTE
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/PAD_W
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/q5_flow_id
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/q5_flow_id_valid
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/Q5_NUM
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/rx_head
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/rxcnt
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/s_axis_tdata
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/s_axis_tkeep
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/s_axis_tlast
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/s_axis_tready
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/s_axis_tuser
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/s_axis_tvalid
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/seq_cnt_err
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/st
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/trans_en
add wave -noupdate -group strip_frame_header /sim_tb_top/u_dut/rx_manager_inst/strip_frame_header_inst/UW
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/ACLK
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/ADDR_WAITH
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/ar_active
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/ARESETN
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/awready
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/AXI_BYTE
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/AXI_BYTE_WIDTH
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/axi_id
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/burst_rem
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/c2h_done
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/c2h_dsc_byp_dst_addr
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/c2h_dsc_byp_len
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/c2h_dsc_byp_load
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/c2h_dsc_byp_ready
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/CNT_W
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/DATA_WAITH
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/dst
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/fdma_waddr
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/fdma_wbusy
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/fdma_wdata
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/fdma_wready
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/fdma_wreq
add wave -noupdate -group c2h_dma -radix unsigned /sim_tb_top/u_dut/pcie_top/u_c2h_dma/fdma_wsize
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/fdma_wvalid
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/LEN_4K_SIZE
add wave -noupdate -group c2h_dma -expand /sim_tb_top/u_dut/pcie_top/u_c2h_dma/dbg_rd_dsc
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/lock_fdma_wsize
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_AWADDR
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_AWBURST
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_AWCACHE
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_AWID
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_AWLEN
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_AWLOCK
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_AWPROT
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_AWQOS
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_AWREADY
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_AWSIZE
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_AWVALID
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_RID
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_WDATA
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_WLAST
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_WREADY
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_WRESP
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/M_AXI_WVALID
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/wd_cnt
add wave -noupdate -group c2h_dma /sim_tb_top/u_dut/pcie_top/u_c2h_dma/c2h_done
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/ACLK
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/ADDR_WAITH
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/ARESETN
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/aw_active
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/AXI_BYTE
add wave -noupdate -group h2c_dma -childformat {{/sim_tb_top/u_dut/pcie_top/u_h2c_dma/dbg_wd_dsc.msg_len -radix unsigned} {/sim_tb_top/u_dut/pcie_top/u_h2c_dma/dbg_wd_dsc.msg_total -radix unsigned}} -expand -subitemconfig {/sim_tb_top/u_dut/pcie_top/u_h2c_dma/dbg_wd_dsc.msg_len {-height 15 -radix unsigned} /sim_tb_top/u_dut/pcie_top/u_h2c_dma/dbg_wd_dsc.msg_total {-height 15 -radix unsigned}} /sim_tb_top/u_dut/pcie_top/u_h2c_dma/dbg_wd_dsc
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/AXI_BYTE_WIDTH
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/axi_id
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/DATA_WAITH
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/dst
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/fdma_raddr
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/fdma_rbusy
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/fdma_rdata
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/fdma_rready
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/fdma_rreq
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/fdma_rsize
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/fdma_rvalid
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/h2c_done
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/h2c_dsc_byp_len
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/h2c_dsc_byp_load
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/h2c_dsc_byp_ready
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/h2c_dsc_byp_src_addr
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/last_burst_done
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/lock_fdma_rsize
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_ARADDR
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_ARBURST
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_ARCACHE
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_ARID
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_ARLEN
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_ARLOCK
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_ARPROT
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_ARQOS
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_ARREADY
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_ARSIZE
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_ARVALID
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_BID
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_BREADY
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_BRESP
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_BVALID
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_RDATA
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_RLAST
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_RREADY
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_RSTRB
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/M_AXI_RVALID
add wave -noupdate -group h2c_dma /sim_tb_top/u_dut/pcie_top/u_h2c_dma/rd_cnt
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/buf_full
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/BUF_ID_AW
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/buf_size
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/DFIFO_DW
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/dfifo_ren
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/dly_fdma_wbusy
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/fifo_buf_empty
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/fifo_buf_full
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/fifo_buf_id
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/fifo_ren
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/fifo_wdata
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/fifo_wen
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/flow_id_empty
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/flow_id_rdata
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/flow_id_ren
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/flow_id_wdata
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/flow_id_wen
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/head_info_full
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/head_info_wen
add wave -noupdate -group q5_packet -childformat {{/sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/head_info_wdata.msg_len -radix unsigned}} -expand -subitemconfig {/sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/head_info_wdata.msg_len {-height 15 -radix unsigned}} /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/head_info_wdata
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/head_rinfo
add wave -noupdate -group q5_packet -childformat {{/sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/head_winfo.msg_len -radix unsigned}} -expand -subitemconfig {/sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/head_winfo.msg_len {-height 15 -radix unsigned}} /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/head_winfo
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i5_head_info_ren
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_buf_size
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_dfifo_rdata
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_dma_addr
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_eof
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_fdma_wbusy
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_fdma_wvalid
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_rbuf_num
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_rbuf_num_valid
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_sfifo_empty
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_sfifo_rdata
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_sys_clk
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_sys_rst
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/i_timeout
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/lkup_flow_id
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/lock_dma_saddr
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/lock_flow_id
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/lock_frame_state
add wave -noupdate -group q5_packet -childformat {{/sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/lock_head_rinfo.addr_offset -radix unsigned} {/sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/lock_head_rinfo.msg_len -radix unsigned}} -expand -subitemconfig {/sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/lock_head_rinfo.addr_offset {-height 15 -radix unsigned} /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/lock_head_rinfo.msg_len {-height 15 -radix unsigned}} /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/lock_head_rinfo
add wave -noupdate -group q5_packet -expand /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/lock_sfifo
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/lock_timeout_info
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o5_dma_phy_addr
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o5_head_info
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o5_head_info_empty
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o_buf_full
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o_buf_id
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o_dfifo_ren
add wave -noupdate -group q5_packet -radix unsigned /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o_fdma_waddr
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o_fdma_wdata
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o_fdma_wready
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o_fdma_wreq
add wave -noupdate -group q5_packet -radix unsigned /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o_fdma_wsize
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o_last_frame
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/o_sfifo_ren
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/ram_addr
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/RAM_DP
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/ram_rdata
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/ram_taddr
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/ram_trdata
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/ram_twdata
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/ram_twen
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/ram_wdata
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/ram_wen
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/sfifo
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/SFIFO_DW
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/st
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/time_cnt
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/TIME_OUT
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/timeout_ack
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/timeout_flow_id
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/timeout_lkup_en
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/timeout_req
add wave -noupdate -group q5_packet /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_packet_inst/wait_cnt
add wave -noupdate -group udp_tx_ctrl -radix unsigned /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/buf_remain
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/dly_cnt
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/ENC
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/ERR_LEN
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/FLOW_BUF_MAX
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/flow_id
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/flow_id_valid
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/flow_lkup_en
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/flow_lkup_id
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/FRAME_TYPE
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/hdr_checksum
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/hdr_word
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/st
add wave -noupdate -group udp_tx_ctrl -childformat {{/sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/head0_info.buf_len -radix unsigned} {/sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/head0_info.msg_len -radix unsigned}} -expand -subitemconfig {/sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/head0_info.buf_len {-height 15 -radix unsigned} /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/head0_info.msg_len {-height 15 -radix unsigned}} /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/head0_info
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i5_tready
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i_dmac
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i_h16_ip
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i_ram_rdata
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i_sfifo_empty
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i_sfifo_rdata
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i_smac
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i_sys_clk
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i_sys_rst
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i_txlist_rst
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i_txport_en
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/i_udp_dport
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/IHL
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/IP_PROTOCOL
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/IPV4_VERSION
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/KEEP_W
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/lock_buf_remain
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/lock_head
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/lock_ip_offset
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/lock_last_keep
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/lock_num_16B
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/lock_ram_info
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/lock_short_len
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/lock_up_tdata
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/long_ip_head
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/long_udp_head
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/m_axis_tdata
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/m_axis_tkeep
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/m_axis_tlast
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/m_axis_tready
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/m_axis_tuser
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/m_axis_tvalid
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/msg_id
add wave -noupdate -group udp_tx_ctrl -radix unsigned /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/o_ram_raddr
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/o_sfifo_ren
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/o_txbuf_done
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/RAM_AW
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/RAM_DEPTH
add wave -noupdate -group udp_tx_ctrl -expand /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/ram_info
add wave -noupdate -group udp_tx_ctrl -radix unsigned /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/rcnt
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/SEQ_OFFSET_AW
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/short_ip_head
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/short_udp_head
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/TTL
add wave -noupdate -group udp_tx_ctrl -radix unsigned /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/txlen
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/udp_raddr
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/udp_ram_rinfo
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/udp_ram_winfo
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/udp_rdata
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/udp_waddr
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/udp_wdata
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/udp_wen
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/vlan_info
add wave -noupdate -group udp_tx_ctrl /sim_tb_top/u_dut/tx_manager_inst/udp_tx_manager_inst/udp_tx_ctrl_inst/wait_cnt
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/DFIFO_DP
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/DFIFO_DW
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/DFIFO_PFULL
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/dfifo_wen
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/fifo_pfull
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/i_dfifo_ren
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/i_sfifo_ren
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/i_sys_clk
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/i_sys_rst
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/o_dfifo_rdata
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/o_eof
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/o_sfifo_empty
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/o_sfifo_rdata
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/PRI
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/rx_head
add wave -noupdate -group q5_rxdata_cache -radix unsigned /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/rxcnt
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/s_axis_tdata
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/s_axis_tkeep
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/s_axis_tlast
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/s_axis_tready
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/s_axis_tuser
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/s_axis_tvalid
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/SFIFO_DP
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/SFIFO_DW
add wave -noupdate -group q5_rxdata_cache /sim_tb_top/u_dut/rx_manager_inst/Q5_wrapper_inst/Q5_rxdata_cache_inst/UW
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/AW
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/ch
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/fifo_empty
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i0_dma_addr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i0_tbuf_empty
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i0_tbuf_index
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i0_tbuf_rlen
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i3_dma_addr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i3_tbuf_empty
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i3_tbuf_index
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i3_tbuf_rlen
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i5_dma_addr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i5_tbuf_empty
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i5_tbuf_index
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i5_tbuf_rlen
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i6_dma_addr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i6_tbuf_empty
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i6_tbuf_index
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i6_tbuf_rlen
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i7_dma_addr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i7_tbuf_empty
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i7_tbuf_index
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i7_tbuf_rlen
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i_dma_rack
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i_dma_rbusy
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i_sys_clk
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i_sys_rst
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/i_tready
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/lock_q5_addr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o0_dma_raddr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o0_tbuf_fifo_rden
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o3_dma_raddr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o3_tbuf_fifo_rden
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o5_dma_raddr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o5_tbuf_fifo_rden
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o6_dma_raddr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o6_tbuf_fifo_rden
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o7_dma_raddr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o7_tbuf_fifo_rden
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o_ch
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o_dma_raddr
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o_dma_req
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o_dma_rlen
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o_first_req
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/o_last_req
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/remain_4k_num
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/remain_len_byte
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/st
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/total_4k_num
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/total_len_byte
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/txcnt_4k
add wave -noupdate -group tx_dma_rreq_arbit /sim_tb_top/u_dut/tx_manager_inst/dma_rreq_manager_inst/dma_rreq_arbit_inst/TYPE_4K_TURN
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/CH_NUM
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/clrw0_fifo_wdata
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/clrw0_fifo_wen
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/clrw0_rd_cnt
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/clrw0_wr_cnt
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i5_first_req
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i5_last_req
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_ch
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_clrw0_ren
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_fdma_raddr
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_fdma_rbusy
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_fdma_rdata
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_fdma_rready
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_fdma_rreq
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_fdma_rsize
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_fdma_rvalid
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_ram_raddr
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_sfifo_ren
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_sys_clk
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/i_sys_rst
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/info
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/lock_ch
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/lock_fdma_addr
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/lock_saddr
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/o_clrw0_addr
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/o_clrw0_empty
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/o_ram_rdata
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/o_sfifo_empty
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/o_sfifo_rdata
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/o_tready
add wave -noupdate -expand -group tx_dma_cache_manager -childformat {{{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_raddr[2]} -radix unsigned}} -expand -subitemconfig {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_raddr[2]} {-height 15 -radix unsigned}} /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_raddr
add wave -noupdate -expand -group tx_dma_cache_manager -expand /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_rdata
add wave -noupdate -expand -group tx_dma_cache_manager -childformat {{{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2]} -radix unsigned -childformat {{{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][10]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][9]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][8]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][7]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][6]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][5]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][4]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][3]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][2]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][1]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][0]} -radix unsigned}}}} -expand -subitemconfig {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2]} {-height 15 -radix unsigned -childformat {{{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][10]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][9]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][8]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][7]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][6]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][5]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][4]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][3]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][2]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][1]} -radix unsigned} {{/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][0]} -radix unsigned}}} {/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][10]} {-radix unsigned} {/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][9]} {-radix unsigned} {/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][8]} {-radix unsigned} {/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][7]} {-radix unsigned} {/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][6]} {-radix unsigned} {/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][5]} {-radix unsigned} {/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][4]} {-radix unsigned} {/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][3]} {-radix unsigned} {/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][2]} {-radix unsigned} {/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][1]} {-radix unsigned} {/sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr[2][0]} {-radix unsigned}} /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_waddr
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_wdata
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/q_wen
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/RAM_AW
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/RAM_DEPTH
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/rd_count
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/sfifo_empty
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/sfifo_pful
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/sfifo_rdata
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/sfifo_ren
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/sfifo_wdata
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/sfifo_wen
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/st
add wave -noupdate -expand -group tx_dma_cache_manager /sim_tb_top/u_dut/tx_manager_inst/dma_cache_manager_inst/wr_count
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 3} {173628000 ps} 1} {{Cursor 3} {1404076000 ps} 1} {{Cursor 3} {1399916000 ps} 0}
quietly wave cursor active 3
configure wave -namecolwidth 192
configure wave -valuecolwidth 97
configure wave -justifyvalue left
configure wave -signalnamewidth 1
configure wave -snapdistance 10
configure wave -datasetprefix 0
configure wave -rowmargin 4
configure wave -childrowmargin 2
configure wave -gridoffset 0
configure wave -gridperiod 1
configure wave -griddelta 40
configure wave -timeline 0
configure wave -timelineunits ps
update
WaveRestoreZoom {1398338663 ps} {1401903325 ps}
