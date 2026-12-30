import sys

manifest_fn = sys.argv[1] if len(sys.argv) > 1 else 'tx_all_manifest.txt'
output_fn   = sys.argv[2] if len(sys.argv) > 2 else 'out_tx_all_fast.txt'

def pay_byte(mid, j):
    v = mid * 29 + j * 7 + (j >> 4) * 11 + 0x31
    return v & 0xff

def raw_byte(mid, j):
    v = mid * 43 + j * 13 + (j >> 3) * 5 + 0x5a
    return v & 0xff

def parse_out(fn):
    frames = {}
    for line in open(fn, encoding='utf-8'):
        p = line.split()
        if len(p) < 4:
            continue
        frames.setdefault(int(p[0]), []).append(
            (int(p[1]), int(p[2], 16),
             int(p[3].replace('x', '0').replace('X', '0'), 16)))
    out = []
    for fr in sorted(frames):
        bs = []
        for last, k, d in frames[fr]:
            for i in range(16):
                if (k >> (15 - i)) & 1:
                    bs.append((d >> (8 * (15 - i))) & 0xff)
        out.append(bs)
    return out

# manifest: p mid len dscp sip_low dip_low
msgs = []
for line in open(manifest_fn, encoding='utf-8'):
    p = line.split()
    if len(p) < 6:
        continue
    pidx = int(p[0]); mid = int(p[1]); ln = int(p[2]); dscp = int(p[3])
    sip_low = int(p[4], 16); dip_low = int(p[5], 16)
    msgs.append(dict(p=pidx, mid=mid, len=ln, dscp=dscp,
                     sip=((0xc0a8 << 16) | sip_low),
                     dip=((0xc0a8 << 16) | dip_low),
                     seen=set(), frag_order=[]))

udp_map = {}
q0_msgs = []
for m in msgs:
    if m['p'] == 0:
        q0_msgs.append(m)
    else:
        udp_map[(m['dscp'], m['sip'], m['dip'])] = m

frames = parse_out(output_fn)
errors = []

for idx, bs in enumerate(frames):
    # try Q0 raw first
    matched = None
    for m in q0_msgs:
        if len(bs) == m['len'] and all(bs[j] == raw_byte(m['mid'], j) for j in range(m['len'])):
            matched = m
            break
    if matched is not None:
        if matched['seen']:
            errors.append(f"frame {idx}: duplicate Q0 message mid={matched['mid']}")
        matched['seen'].add(0)
        matched['frag_order'].append(0)
        continue

    # UDP frame
    if len(bs) < 42 or bs[12] != 0x08 or bs[13] != 0x00 or bs[14] != 0x45:
        errors.append(f"frame {idx}: unrecognized raw/udp frame len={len(bs)}")
        continue
    dscp = bs[15] >> 2
    iplen = (bs[16] << 8) | bs[17]
    ulen  = (bs[38] << 8) | bs[39]
    sp    = (bs[34] << 8) | bs[35]
    dport = (bs[36] << 8) | bs[37]
    sip   = (bs[26] << 24) | (bs[27] << 16) | (bs[28] << 8) | bs[29]
    dip   = (bs[30] << 24) | (bs[31] << 16) | (bs[32] << 8) | bs[33]
    sop = (sp >> 15) & 1
    eop = (sp >> 14) & 1
    msgseq = (sp >> 10) & 0xf
    frag = sp & 0x3ff
    pay = bytes(bs[42:])
    key = (dscp, sip, dip)
    if key not in udp_map:
        errors.append(f"frame {idx}: unknown udp message dscp={dscp} sip={sip:08x} dip={dip:08x}")
        continue
    m = udp_map[key]
    nfrag = (m['len'] + 1471) // 1472
    if frag >= nfrag:
        errors.append(f"frame {idx}: mid={m['mid']} frag {frag} >= {nfrag}")
        continue
    exp_len = min(1472, m['len'] - frag * 1472)
    exp_sop = 1 if frag == 0 else 0
    exp_eop = 1 if frag == nfrag - 1 else 0
    exp_sp = (exp_sop << 15) | (exp_eop << 14) | (msgseq << 10) | frag
    if dscp != m['dscp']:
        errors.append(f"frame {idx}: mid={m['mid']} dscp {dscp} != {m['dscp']}")
    if len(pay) != exp_len:
        errors.append(f"frame {idx}: mid={m['mid']} frag {frag} payload {len(pay)} != {exp_len}")
    if iplen != len(pay) + 28:
        errors.append(f"frame {idx}: mid={m['mid']} iplen {iplen} != {len(pay)+28}")
    if ulen != len(pay) + 8:
        errors.append(f"frame {idx}: mid={m['mid']} udp_len {ulen} != {len(pay)+8}")
    if dport != 4000:
        errors.append(f"frame {idx}: mid={m['mid']} dport {dport} != 4000")
    if sop != exp_sop or eop != exp_eop or frag != ((sp) & 0x3ff):
        errors.append(f"frame {idx}: mid={m['mid']} sp={sp:04x} exp_sop/eop/frag={exp_sop}/{exp_eop}/{frag}")
    if msgseq != 0:
        errors.append(f"frame {idx}: mid={m['mid']} msgseq {msgseq} != 0")
    if len(pay) == exp_len:
        off = frag * 1472
        if any(pay[j] != pay_byte(m['mid'], off + j) for j in range(exp_len)):
            bad = next(j for j in range(exp_len) if pay[j] != pay_byte(m['mid'], off + j))
            errors.append(f"frame {idx}: mid={m['mid']} frag {frag} payload mismatch at {bad} got={pay[bad]:02x} exp={pay_byte(m['mid'], off+bad):02x}")
    if frag in m['seen']:
        errors.append(f"frame {idx}: mid={m['mid']} duplicate frag {frag}")
    m['seen'].add(frag)
    m['frag_order'].append(frag)

# final completeness
for m in msgs:
    if m['p'] == 0:
        if not m['seen']:
            errors.append(f"missing Q0 mid={m['mid']} len={m['len']}")
    else:
        nfrag = (m['len'] + 1471) // 1472
        exp = set(range(nfrag))
        if m['seen'] != exp:
            errors.append(f"mid={m['mid']} p={m['p']} len={m['len']} missing frags {sorted(exp-m['seen'])}")
        if m['frag_order'] != list(range(nfrag)):
            errors.append(f"mid={m['mid']} frag order {m['frag_order']} != {list(range(nfrag))}")

print(f"frames={len(frames)} msgs={len(msgs)} slow={output_fn}")
if errors:
    print('FAIL')
    for e in errors[:30]:
        print('  ' + e)
    sys.exit(1)
print('PASS')
