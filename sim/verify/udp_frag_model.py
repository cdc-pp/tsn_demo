# Cycle-accurate Python model of udp_tx_ctrl long-packet (Q5) datapath
# Purpose: trace fragmentation at MAX_LEN=1472 and locate lost bytes.
# RAM word = 128-bit big-endian (byte 0 at [127:120])
# Semantics modelled with one Python step per clock: all RHS use pre-edge register values.

def b2w(bs):
    w = 0
    for b in bs:
        w = (w << 8) | (b & 0xff)
    return w

def gen_last_tkeep(n):
    n &= 0x1f
    if n == 0:
        return 0xffff
    t = 0
    for i in range(16):
        if n > i:
            t |= 1 << (15 - i)
        else:
            break
    return t

class Model:
    def __init__(self, ram_words, sfifo_entries, fix_tkeep=False):
        self.fix_tkeep = fix_tkeep
        self.mem = ram_words[:]
        self.ram_rdata = 0
        self.raddr = 0
        self.sfifo = list(sfifo_entries)  # (saddr, dlen, sop, eop)
        self.st = 'S0'
        self.wait_cnt = 0
        self.dly_cnt = 0
        self.rcnt = 0
        self.txlen = 0
        self.buf_remain = 0
        self.lock_buf_remain = 0
        self.lock_num_16B = 0
        self.m_valid = 0; self.m_data = 0; self.m_keep = 0; self.m_last = 0
        self.lock_up_tdata = 0
        self.lock_last_keep = 0
        self.lock_short_len = 0
        self.lock_head = dict(sop=0, eop=0, dscp=0, buf_len=0, dip=0, sip=0, msg_len=0)
        self.lock_ram_info = None
        self.long_ip = dict(flag_df=0, flag_mf=0, total_len=0, offset_8byte=0)
        self.long_udp = dict(sop=0, eop=0, fram_id=0, udp_dport=0, udp_len=0, udp_checksum=0)
        self.flow_lkup_en = 0; self.flow_lkup_id = 0; self.flow_id = 0; self.flow_id_valid = 0
        self.udp_wen = 0; self.udp_waddr = 0; self.udp_winfo = (0, 0)
        self.udp_raddr = 0
        self.udp_tbl = {}
        self.sfifo_ren = 0; self.txbuf_done = 0
        self.valid_frames = []
        self.cur_beats = []
        self.in_frame = False
        self.cycle = 0
        self.sent = []  # (cycle, data, keep, last)
        self.trace = []

    def ram_info(self):
        if self.sfifo:
            s = self.sfifo[0]
            return dict(saddr=s[0], dlen=s[1], sop=s[2], eop=s[3])
        return self.sfifo_last if hasattr(self, 'sfifo_last') else None

    def sfifo_empty(self):
        return 0 if len(self.sfifo) > 0 else 1

    def head0(self):
        r = self.ram_rdata
        return dict(
            sop=(r >> 127) & 1, eop=(r >> 126) & 1, dscp=(r >> 117) & 0x3f,
            buf_len=(r >> 96) & 0x1ffff, dip=(r >> 80) & 0xffff, sip=(r >> 64) & 0xffff,
            msg_len=(r >> 32) & 0x1fffff)

    @staticmethod
    def pri_sel(pri):
        return {3: 0, 5: 1, 6: 2, 7: 3}.get(pri, 0)

    def udp_rinfo(self):
        return self.udp_tbl.get(self.udp_raddr, (0, 0))

    def step(self, ready=1):
        st = self.st; wc = self.wait_cnt; dly = self.dly_cnt; rcnt = self.rcnt; txlen = self.txlen
        buf_remain = self.buf_remain
        head0 = self.head0()
        rin = self.ram_info()
        empty = self.sfifo_empty()
        rdata = self.ram_rdata
        up_tdata = self.lock_up_tdata
        lock = self.lock_head
        fid, off = self.udp_rinfo()

        n = dict(st=st, wait_cnt=wc, dly_cnt=dly, rcnt=rcnt, txlen=txlen,
                 buf_remain=buf_remain, lock_buf_remain=self.lock_buf_remain,
                 raddr=self.raddr,
                 m_valid=self.m_valid, m_data=self.m_data, m_keep=self.m_keep, m_last=self.m_last,
                 lock_up_tdata=up_tdata, lock_last_keep=self.lock_last_keep,
                 lock_short_len=self.lock_short_len, lock_head=dict(lock),
                 lock_ram_info=self.lock_ram_info,
                 lock_num_16B=self.lock_num_16B,
                 long_ip=dict(self.long_ip), long_udp=dict(self.long_udp),
                 flow_lkup_en=self.flow_lkup_en, flow_lkup_id=self.flow_lkup_id,
                 flow_id_valid=self.flow_id_valid,
                 udp_wen=self.udp_wen, udp_waddr=self.udp_waddr, udp_winfo=self.udp_winfo,
                 udp_raddr=self.udp_raddr, sfifo_ren=self.sfifo_ren, txbuf_done=self.txbuf_done)

        if self.m_valid and ready:
            self.sent.append((self.cycle, self.m_data, self.m_keep, self.m_last, st, rcnt, txlen))
            if not self.in_frame:
                self.cur_beats = []
                self.in_frame = True
            self.cur_beats.append((self.m_data, self.m_keep, self.m_last))
            if self.m_last:
                self.valid_frames.append(self.cur_beats)
                self.cur_beats = []
                self.in_frame = False

        if st == 'S0':
            if wc == 0:
                if (not empty) and ready:
                    n['wait_cnt'] = 1
                else:
                    n['wait_cnt'] = 0
                if rin:
                    n['raddr'] = rin['saddr']
                    n['lock_ram_info'] = rin
                n['st'] = 'S0'
            elif wc == 1:
                n['wait_cnt'] = 0
                n['st'] = 'S1'
                n['raddr'] = (self.raddr + 1) & 0x7ff
            else:
                n['wait_cnt'] = 0
            n['buf_remain'] = 0
            n['udp_wen'] = 0
            n['dly_cnt'] = 0
            n['rcnt'] = 0
            n['txlen'] = 0
            n['txbuf_done'] = 0
            n['m_keep'] = 0
            n['m_last'] = 0
            n['m_valid'] = 0
            n['sfifo_ren'] = 0
            n['long_udp'] = dict(self.long_udp); n['long_udp']['sop'] = 0; n['long_udp']['eop'] = 0
            n['udp_winfo'] = (0, 0)
            n['long_ip'] = dict(self.long_ip); n['long_ip']['offset_8byte'] = 0
        elif st == 'S1':
            n['flow_lkup_en'] = 0
            if head0['msg_len'] == 0:
                n['st'] = 'S8'; n['raddr'] = self.raddr
            elif head0['dscp'] == 0:
                n['st'] = 'S2'; n['raddr'] = (self.raddr + 1) & 0x7ff
            elif head0['msg_len'] <= 1472 and head0['dscp'] != 5:
                n['st'] = 'S3'; n['raddr'] = self.raddr
            elif head0['msg_len'] > 1472 or head0['dscp'] == 5:
                n['st'] = 'S10'; n['raddr'] = self.raddr
                n['rcnt'] = (rcnt + 1) & 0xffff
                n['flow_lkup_en'] = 1
                n['flow_lkup_id'] = ((head0['sip'] & 7) << 10) | (((head0['dip'] >> 8) & 0x1f) << 5) | \
                                    ((head0['dip'] & 7) << 2) | self.pri_sel(head0['dscp'] & 7)
                lu = dict(self.long_udp); lu['sop'] = head0['sop']; lu['eop'] = 0
                n['long_udp'] = lu
                li = dict(self.long_ip)
                li['flag_df'] = 0; li['flag_mf'] = 1
                n['long_ip'] = li
            else:
                n['st'] = 'S8'; n['raddr'] = self.raddr
            n['lock_head'] = dict(sop=head0['sop'], eop=head0['eop'], dscp=head0['dscp'],
                                  buf_len=head0['buf_len'], dip=head0['dip'], sip=head0['sip'],
                                  msg_len=head0['msg_len'])
            n['buf_remain'] = head0['buf_len']
            n['lock_num_16B'] = (head0['msg_len'] >> 4) + (1 if (head0['msg_len'] & 0xf) else 0)
        elif st == 'S10':
            n['st'] = 'S5' if self.flow_id_valid else 'S10'
            n['flow_lkup_en'] = 0
            n['udp_wen'] = 0
            n['udp_raddr'] = self.flow_id
            li = dict(self.long_ip)
            if lock['sop']:
                li['offset_8byte'] = 0
            n['long_ip'] = li
        elif st == 'S5':
            n['udp_wen'] = 1 if txlen == 1 else 0
            n['udp_waddr'] = self.udp_raddr
            if txlen == 1:
                n['udp_winfo'] = (0, 0)
            else:
                n['udp_winfo'] = (fid, self.udp_winfo[1])
            n['sfifo_ren'] = 0
            lu = dict(self.long_udp)
            lu['udp_dport'] = 0
            lu['udp_checksum'] = 0
            lu['eop'] = 1 if (lock['eop'] and buf_remain <= 1472) else 0
            n['long_udp'] = lu
            li = dict(self.long_ip)
            li['flag_df'] = 1 if lock['msg_len'] <= 1472 else 0
            li['flag_mf'] = 0 if (lock['msg_len'] <= 1472 or (lock['eop'] and buf_remain <= 1472)) else 1
            li['total_len'] = (buf_remain + 28) if buf_remain <= 1472 else (1472 + 28)
            li['offset_8byte'] = off
            n['long_ip'] = li
            if wc == 0:
                n['wait_cnt'] = 1
                n['m_data'] = 0; n['m_keep'] = 0xffff; n['m_last'] = 0; n['m_valid'] = 1
                n['lock_buf_remain'] = (min(buf_remain, 1472) + 10) if self.fix_tkeep else (buf_remain + 10)
            elif wc == 1:
                n['wait_cnt'] = 2
                n['rcnt'] = (rcnt + 1) & 0xffff
                n['raddr'] = (self.raddr + 1) & 0x7ff
                n['m_data'] = 0; n['m_keep'] = 0xffff; n['m_last'] = 0; n['m_valid'] = 1
                lu2 = dict(n['long_udp'])
                lu2['fram_id'] = fid
                lu2['udp_len'] = (buf_remain + 8) if buf_remain < 1472 else (1472 + 8)
                n['long_udp'] = lu2
                lbr = self.lock_buf_remain
                n['txlen'] = ((lbr >> 4) + (1 if (lbr & 0xf) else 0)) if buf_remain < 1472 else (1472 // 16 + 1)
            elif wc == 2:
                n['wait_cnt'] = 0
                n['st'] = 'S9' if txlen == 1 else 'S6'
                n['rcnt'] = (rcnt + 1) & 0xffff
                n['raddr'] = (self.raddr + 1) & 0x7ff
                n['lock_up_tdata'] = up_tdata if self.m_last else rdata
                n['m_data'] = ((rdata >> 80) & ((1 << 48) - 1))
                n['m_keep'] = gen_last_tkeep(self.lock_buf_remain) if txlen == 1 else 0xffff
                n['m_last'] = 1 if txlen == 1 else 0
                n['m_valid'] = 1
                n['lock_last_keep'] = self.lock_buf_remain & 0xf
                n['buf_remain'] = 0 if buf_remain <= 1472 else buf_remain - 1472
                n['udp_winfo'] = (self.udp_winfo[0], (off + (self.long_udp['udp_len'] >> 3)) & 0x1fff)
            else:
                n['st'] = 'S5'; n['wait_cnt'] = 0
        elif st == 'S6':
            n['st'] = 'S7' if (txlen == 1 and self.m_valid) else 'S6'
            n['lock_up_tdata'] = rdata
            n['m_data'] = ((up_tdata & ((1 << 80) - 1)) << 48) | ((rdata >> 80) & ((1 << 48) - 1))
            n['m_keep'] = gen_last_tkeep(self.lock_last_keep) if txlen == 2 else 0xffff
            n['m_last'] = 1 if txlen == 2 else 0
            if wc == 2:
                n['raddr'] = rin['saddr'] if (not empty and rin) else self.raddr
            elif txlen > 3:
                n['raddr'] = (self.raddr + 1) & 0x7ff
            dlen = self.lock_ram_info['dlen'] if self.lock_ram_info else 0
            if txlen > 3:
                n['rcnt'] = 0 if (rcnt == ((dlen - 1) & 0x3ff)) else (rcnt + 1) & 0xffff
            else:
                n['rcnt'] = rcnt
            if self.m_valid:
                n['txlen'] = 0 if txlen == 1 else (txlen - 1)
            if wc == 3 and dly == 2:
                n['m_valid'] = 1
            elif wc == 3:
                n['m_valid'] = 0
            elif wc == 2 and dly == 2:
                n['m_valid'] = 0
            else:
                n['m_valid'] = 0 if txlen == 1 else 1
            if txlen == 1 and rcnt != 0 and buf_remain == 0:
                n['sfifo_ren'] = 1
            else:
                n['sfifo_ren'] = 1 if (dlen != 0 and rcnt == ((dlen - 3) & 0x3ff)) else 0
            if wc == 0:
                n['dly_cnt'] = 0
                n['wait_cnt'] = 1 if (dlen != 0 and rcnt == ((dlen - 2) & 0x3ff)) else 0
            elif wc == 1:
                if empty == 0:
                    n['wait_cnt'] = 0
                    n['lock_ram_info'] = rin
                else:
                    n['wait_cnt'] = 2
                    n['rcnt'] = 0
            elif wc == 2:
                n['dly_cnt'] = dly if dly == 2 else (dly + 1)
                n['rcnt'] = 0
                if empty == 0 and dly == 2:
                    n['wait_cnt'] = 3
                    n['lock_ram_info'] = rin
                    n['dly_cnt'] = 0
                else:
                    n['wait_cnt'] = 2
            elif wc == 3:
                n['wait_cnt'] = 0 if dly == 2 else 3
                n['rcnt'] = (rcnt + 1) & 0xffff
                n['dly_cnt'] = dly if dly == 2 else (dly + 1)
        elif st == 'S7':
            li = dict(self.long_ip); li['flag_df'] = 0
            n['long_ip'] = li
            n['udp_waddr'] = 0
            wfid, woff = self.udp_winfo
            n['udp_winfo'] = (wfid, 0 if self.long_udp['eop'] else woff)
            if buf_remain == 0:
                n['st'] = 'S9'; n['udp_wen'] = 1
                n['udp_winfo'] = (0 if self.long_udp['eop'] else (wfid + 1) & 0x7fff, n['udp_winfo'][1])
            elif ready:
                n['st'] = 'S5'; n['udp_wen'] = 1
                n['udp_winfo'] = (0 if self.long_udp['eop'] else (wfid + 1) & 0x7fff, n['udp_winfo'][1])
            else:
                n['st'] = 'S7'
            n['txbuf_done'] = 1 if buf_remain == 0 else 0
            n['sfifo_ren'] = 0
            lu = dict(self.long_udp); lu['sop'] = 0
            n['long_udp'] = lu
            n['m_data'] = rdata; n['m_keep'] = 0; n['m_last'] = 0; n['m_valid'] = 0
        elif st == 'S9':
            n['udp_wen'] = 0
            n['m_data'] = rdata; n['m_keep'] = 0; n['m_last'] = 0; n['m_valid'] = 0
            n['st'] = 'S0'; n['wait_cnt'] = 0; n['txbuf_done'] = 0; n['sfifo_ren'] = 0
        elif st == 'S8':
            n['st'] = 'S9'; n['m_valid'] = 0; n['txbuf_done'] = 1; n['sfifo_ren'] = 1

        # ---- clock edge ----
        if self.udp_wen:
            self.udp_tbl[self.udp_waddr] = self.udp_winfo
        self.flow_id = self.flow_lkup_id
        self.flow_id_valid = self.flow_lkup_en
        if self.sfifo_ren and self.sfifo:
            s0 = self.sfifo.pop(0)
            self.sfifo_last = dict(saddr=s0[0], dlen=s0[1], sop=s0[2], eop=s0[3])
        self.ram_rdata = self.mem[self.raddr]
        for k in ('st', 'wait_cnt', 'dly_cnt', 'rcnt', 'txlen', 'buf_remain', 'lock_buf_remain',
                  'lock_num_16B', 'raddr', 'm_valid', 'm_data', 'm_keep', 'm_last',
                  'lock_up_tdata', 'lock_last_keep', 'lock_short_len', 'lock_head', 'lock_ram_info',
                  'long_ip', 'long_udp', 'flow_lkup_en', 'flow_lkup_id', 'udp_wen', 'udp_waddr',
                  'udp_winfo', 'udp_raddr', 'sfifo_ren', 'txbuf_done'):
            setattr(self, k, n[k])
        self.cycle += 1


def build_buffer(M, saddr=0, sop=1, eop=1):
    """TB-like q5 TX buffer in host memory: 16B W0..W3 header + M payload bytes."""
    words_total = ((M + 16) + 15) // 16
    payload = []
    for i in range(4, (M + 16) // 4 + 1):
        payload += [(i >> 24) & 0xff, (i >> 16) & 0xff, (i >> 8) & 0xff, i & 0xff]
    payload = payload[:M] + [0] * max(0, M - len(payload))
    w0 = ((sop & 1) << 31) | ((eop & 1) << 30) | (5 << 21) | (M & 0x1ffff)
    w1 = (0x1234 << 16) | 0x5678
    w2 = M & 0x1fffff
    hdr = [(w0 >> 24) & 0xff, (w0 >> 16) & 0xff, (w0 >> 8) & 0xff, w0 & 0xff,
           (w1 >> 24) & 0xff, (w1 >> 16) & 0xff, (w1 >> 8) & 0xff, w1 & 0xff,
           (w2 >> 24) & 0xff, (w2 >> 16) & 0xff, (w2 >> 8) & 0xff, w2 & 0xff, 0, 0, 0, 0]
    data = hdr + payload
    while len(data) < words_total * 16:
        data.append(0)
    return data, payload, words_total


def make_sfifo(data, words_total, base_addr=0, nchunks=None):
    """Model the 4K-chunk sfifo entries produced by dma_cache_manager / dma_rreq_arbit.
    Each chunk = up to 4096B (256 words of 16B). Return mem and entries."""
    entries = []
    addr = base_addr
    pos = 0
    first = True
    while pos < words_total:
        n = min(256, words_total - pos)
        entries.append((addr, n, 1 if first else 0, 1 if (pos + n >= words_total) else 0))
        # 4K DMA chunks are aligned, but RAM ring is just sequential
        addr = (addr + n) & 0x7ff
        pos += n
        first = False
    return entries


def payload_from_beats(beats):
    bs = []
    for (d, k, l) in beats:
        for i in range(16):
            if (k >> (15 - i)) & 1:
                bs.append((d >> (8 * (15 - i))) & 0xff)
    return bs


def run_case(M, verbose=True, fix_tkeep=False):
    data, payload, words_total = build_buffer(M)
    words_total = ((words_total + 7)//8)*8
    data = data + [0]*(words_total*16-len(data))
    mem = [0] * 2048
    for i in range(words_total):
        mem[i] = b2w(data[i * 16:(i + 1) * 16])
    entries = make_sfifo(data, words_total)
    m = Model(mem, entries, fix_tkeep=fix_tkeep)
    for cyc in range(200000):
        m.step(1)
        if m.txbuf_done:
            break
    if verbose:
        print(f"=== M={M} words_total={words_total} entries={entries[:3]}...{entries[-1]} cycles={m.cycle} frames={len(m.valid_frames)} left={len(m.sfifo)}")
    ok_all = True
    pos = 0
    for fi, beats in enumerate(m.valid_frames):
        pl = payload_from_beats(beats)[42:]
        # compare to payload[pos:pos+len(pl)]
        exp = payload[pos:pos + len(pl)]
        match = (pl == exp)
        # find where it actually came from
        idx = bytes(payload).find(bytes(pl[:8])) if len(pl) >= 8 else -1
        if verbose:
            print(f" frame{fi}: beats={len(beats)} plen={len(pl)} exp_off={pos} found_in_src={idx} match={match} first8={[hex(x) for x in pl[:8]]}")
            if not match:
                # locate first differing byte
                for j in range(min(len(pl), len(exp))):
                    if pl[j] != exp[j]:
                        print(f"   first diff at payload index {j}: act={pl[j]:02x} exp={exp[j]:02x}")
                        # find actual offset of this byte sequence
                        seg = bytes(pl[j:j+8])
                        print(f"   act seg {seg.hex()} found at src {bytes(payload).find(seg)}")
                        break
        ok_all &= match
        pos += len(pl)
    if verbose:
        print(f" total payload emitted={pos} expected={M} ALL_OK={ok_all and pos==M}")
    return m, payload, ok_all, pos

if __name__ == '__main__':
    for M in [2000, 3000, 2944, 4000, 8192]:
        run_case(M)
