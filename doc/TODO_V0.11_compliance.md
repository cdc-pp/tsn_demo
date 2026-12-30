# TSN V0.11 符合性偏差待办清单

更新时间：2026-12-22
备份路径：`backup/code_20261222_201653/`

## 已完成（优先修正顺序第 1 项：协议字段）
- IPv4 分片路径（Q5 及 Q7/Q6 >1472）统一为独立 IPv4/UDP 数据报：`DF=1`、`MF=0`、`Fragment Offset=0`。
- UDP 源端口字段改为 `{SOP, EOP, MsgSeq[3:0], FragSeq[9:0]}`（对应 `SrcPort = SOP<<15 | EOP<<14 | MsgSeq<<10 | FragSeq`）。
- TX 长包流表改为按流维护 MsgSeq（模 16 递增）和 FragSeq（跨缓存连续，1023 后不回绕），支持多消息复用和尾片 txlen==1 快捷路径。
- RX `lkup_seqcnt` 增加每流校验：SOP=1 且 FragSeq=0 才建立记录；后续片须同 MsgSeq 且 FragSeq 连续；每条消息最大 1024 片（FragSeq=1023 时必须 EOP）；任何错误后丢弃后续片直到下一个有效 SOP。
- `Q5_packet` 在 SOP 分支之前优先处理 `seq_err`，避免无效 SOP 被写入新缓存。

## 暂办事项（按文档偏差/优先级整理）

### P0
1. **硬件消息长度/片数上限检查**
   - 缺少硬件长度/片数上限检查：`msg_len` 21 位可到 2 MiB-1，`frag_seq` 仅饱和在 1023 不回绕但未中止/报错超 1024 片消息；同时需确认驱动侧对 Q5≤1 MiB、Q7/Q6≤2 KiB 的约束。

2. **32 位 SIP/DIP、完整 TxKey/RxKey 与动态表**
   - 文档 2.2/3.4/3.5：应用可绑定不同 32 位本地 IP，TargetIp 任意 32 位；TxKey=(SIP,DIP,priority)，RxKey=(SIP,DIP,priority) 动态建表/维护/表满保护/老化。
   - 现状：`dma_head`/RX 描述头 SIP/DIP 仅 16 位；TX 组 IP 头 SIP/DIP 高 16 位共用全局 `i_h16_ip`；RX `strip_frame_header` 只保存低 16 位；`vector_recovery_mod` 只比较 `local_h16_dip`；TX/RX 流表都只是取部分 IP 低位+优先级的 13 位哈希（`udp_tx_ctrl.sv:374`、`stream_id_inquire_mod.sv:174`），无完整 key、表满、老化、碰撞保护。

### P1
3. **Q7/Q6 2 KiB 多分片消息 RX 重组**
   - 文档 3.3/3.5：Q7/Q6 2048B 按 1472+576 分两片，仍用源端口分片字段；FPGA 负责分片检查/重组。
   - 现状：只有 Q5 使用 `Q5_wrapper`；Q6/Q7 走 `dma_rxaddr_manager` 每帧一个缓存，无重组；`rx_head.flow_id` 非 Q5 为 0。
4. **Q7/Q6 短帧 R-TAG 与短消息 MsgSeq**
   - 文档 3.4：每片均为带 VLAN 和 R-TAG 的 TSN 帧；每个 TxKey 新消息 MsgSeq 模 16 递增。
   - 现状：`udp_tx_ctrl.sv` 短帧路径（S3）`rtag_en=0`，`short_udp_head.msg_seq=0` 固定；短消息未接入按 TxKey 的 MsgSeq 表。
5. **Q5 RX 描述头缺失字段与 SIP/DIP 对调**
   - 文档 3.5：描述头需含 SIP、DIP、优先级、MsgSeq、首末片号、起始偏移、有效长度、首末标志、结果；EOP 尾段给出最终总长；独立错误通道。
   - 现状：`dma_rx_dsc_head` 仅 16 位低地址、单 `msg_len`（当前缓存有效长度）、无 MsgSeq/片号/偏移/最终总长/结果码；`Q5_packet.sv:558-559` SIP/DIP 赋值反了；错误只放 `frame_state`，无独立错误通道。
6. **Q5 重组超时语义**
   - 文档 3.5：从 SOP 开始计时，换缓存不重计；超时/错误清理对应消息。
   - 现状：`Q5_timeout_manager` 按每个活动缓存 `ram_info.timeout` 计数并扫描，换缓存时新缓存 timeout 清 0；扫描仅在 `Q5_packet` 空闲状态进行；`rflow_timeout` 32 位寄存器接到 `i_timeout[9:0]` 高 22 位截断；超时标志复用 `frame_state[2]`。
7. **组播许可表与 DMAC/地址过滤**
   - 文档 3.5 图 12、5.6.6：按 DIP 的组播许可表，加/退组命令，仅接收许可 DIP，未命中丢弃并计数，最后一个订阅者退出清理重组状态，表满不覆盖活动记录。
   - 现状：仅静态 `mult_mac`/`mult_mac_mask` + DSCP=5 组播 `tans_en` 送 Q0；无 DIP 许可表/加退组/丢弃计数/组清理；`fram_recv_ana_wrapper.sv:67` `dmac_filter_en=0`；`strip_frame_header.sv:383` 组播 DIP 判断被注释。
8. **接入控制/授权状态与收发门控**
   - 文档 4.3/3.2：FPGA 提供状态寄存器并根据板卡就绪、IP 有效、link、802.1X 授权、配置生效、故障状态门控业务收发；802.1X 认证报文授权前可通行，普通诊断服从接入策略。
   - 现状：只有 `port_en/cfg_rxen/cfg_txen/eth_dis/net_phy_link` 等基础使能，无授权/配置/故障状态寄存器、无 802.1X 分类放行、无收发管理器接入门控。
9. **Q3/Q0 源端口与管理报文格式**
   - 文档 3.3/3.4/4.2：Q3/Q0 不采用业务源端口分片格式；Q3 按帧收发。
   - 现状：Q3 仍走 `S3_SHORT_HEAD` 并置 `SOP=EOP=1, MsgSeq=FragSeq=0`（源端口 0xC000）；Q0 为整帧透传。
10. **Q0 1 Gb/s 发送限速**
    - 文档第 1 章：Q0 保持 1 Gb/s 发送限速。
    - 现状：有效顶层未例化旧 `protocol_layer_wrapper` 中的限速模块，也没有其他 Q0 专用 1G 限速；仅 TAS/CBS 且默认关闭。
11. **统计接口**
    - 文档 5.2：DMA/UOE/MAC/SCHED 统计及 64 位宽度、`Opt/Type` 选择清空。
    - 现状：`glb_manager` DMA/队列帧计数 32 位；UOE 统计只在未例化的旧协议 wrapper 中；清计数仅全局 `0xB4` 位；部分成员命名/语义与 `TSN_*_STAT_T` 不一一对应。

### P2 / 待确认
12. TAS/CBS 硬件寄存器已存在（256 项门控、保护时间/周期/base_rtc/gPTP、每队列 slope/credit 寄存器），但 V0.11 的 kbps 单位、非零<1000按1000、ProtectTime/Cycle/GateCount 参数校验、StartTime 日历转换等需确认由驱动映射完成。
13. PTP/1588、版本、温度/电压、Flash 已有；PBIT/CBIT/MBIT、设备事件、MIB 对象、网管状态/认证状态寄存器未实现（文档中部分为规划/TBD，需与硬件接口定义一起定稿）。
14. `mac_replace_mod.sv` 无条件把 SMAC 的 bit[17:16] 替换为端口编码（含 Q0 透传帧），`local_mac` 完整替换代码被注释；需确认是否符合非冗余/透传场景要求。
15. 动态表 MsgSeq 复用保护窗口、老化/一致性读取规则文档本身待硬件定稿，需在完整 TxKey/RxKey 动态表设计中一并定义。
16. 本次仅做 TX 链路 xsim 回归与 RX `lkup_seqcnt` 单元测试；后续建议补 `strip_frame_header + Q5_packet` 端到端 RX 仿真、TX 短帧路径 MsgSeq 测试及超 1024 片异常测试。

## 二级待办
- **缓存块内嵌 16B 描述头，导致 32 KiB/2 KiB 可用数据容量、块数和分片数与文档不符**
  - 文档 3.3：数据区容量不含本地描述头；Q5 每块 32 KiB=32768B=22×1472+384=23 片，1 MiB=32 块、736 片；128 块可放 4 条满消息；Q7/Q6 2048B 消息预留一块 2 KiB 数据区。
  - 现状：TX 从数据 RAM 前 16B 读描述头（`udp_tx_ctrl.sv:243-249`）；RX Q5 `buf_size = {i_buf_size,11'd0}-16`=32752（`Q5_packet.sv:147`）；短包 `dma_wreq_mod.sv:122/131-135` 数据写 `dma_addr+16`、描述头写 `dma_addr`。每 32 KiB 块实际可用 32752B（每块尾片 368B），1 MiB 需 33 块/737 片（需 33×4=132 块才放 4 条满消息）；每 2 KiB 块实际可用 2032B，Q7/Q6 2048B 消息单块放不下。
  - 处理方向：将 16B 描述头移出数据区，或明确调整物理块大小为 32784/2064，并同步更新缓存池核算、块数/分片计算和驱动约定。
