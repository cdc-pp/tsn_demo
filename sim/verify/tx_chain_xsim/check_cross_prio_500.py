import sys

Q5_LONG_LEN = 653205
Q5_BUFS = [32752] * 19 + [30917]
Q5S_LENS = [1, 2, 3, 4, 5, 6, 7, 10, 33, 64, 96, 128, 200, 256,
            368, 512, 700, 1000, 1200, 1471, 1472]


def q5_byte(j):
    return (j + (j >> 8) * 3 + (j >> 16) * 5 + 0x21) & 0xff


def msg_byte(mid, j):
    return (mid * 37 + j * 5 + (j >> 4) * 7 + 0x11) & 0xff


def parse(fn):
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


def q5s_len(i):
    return Q5S_LENS[i]


# expected other-priority messages: (dscp, payload_len, id)
other_expected = {}
for r in range(5):
    other_expected[(7, 22 + r)] = (40 + 40 * r, 0)       # Q7 short
    other_expected[(6, 27 + r)] = (100 + 200 * r, 0)     # Q6 short
    other_expected[(3, 32 + r)] = (60 + 60 * r, 0)       # Q3 short
    other_expected[(0, 37 + r)] = (50 + 10 * r, 1)       # Q0 raw

fn = sys.argv[1] if len(sys.argv) > 1 else 'out_cross_prio_500.txt'
frames = parse(fn)
errors = []
order = []

q5_long = []
q5_payload = bytearray()
q5_short = []
other_seen = []

for idx, bs in enumerate(frames):
    is_short_hdr = (len(bs) >= 42 and bs[12] == 0x08 and bs[13] == 0x00
                    and bs[14] == 0x45 and bs[23] == 0x11)
    if is_short_hdr and ((bs[15] >> 2) in (3, 5, 6, 7)):
        dscp = bs[15] >> 2
        iplen = (bs[16] << 8) | bs[17]
        ulen = (bs[38] << 8) | bs[39]
        sp = (bs[34] << 8) | bs[35]
        dp = (bs[36] << 8) | bs[37]
        sop = (sp >> 15) & 1
        eop = (sp >> 14) & 1
        msgseq = (sp >> 10) & 0xf
        frag = sp & 0x3ff
        pay = bytes(bs[42:])
        if ulen != len(pay) + 8:
            errors.append(f'frame {idx}: UDP len {ulen} != {len(pay)+8}')
        if iplen != ulen + 20:
            errors.append(f'frame {idx}: IP len {iplen} != {ulen+20}')
        if dp != 4000:
            errors.append(f'frame {idx}: UDP dport {dp} != 4000')
        if dscp == 5:
            if sop == 1 and eop == 1:
                q5_short.append(dict(idx=idx, msgseq=msgseq, frag=frag,
                                     pay_len=len(pay), sp=sp, pay=pay))
                order.append('Q5S')
            else:
                q5_long.append(dict(idx=idx, sop=sop, eop=eop, msgseq=msgseq,
                                    frag=frag, pay_len=len(pay), sp=sp))
                q5_payload.extend(pay)
                order.append('Q5L')
        else:
            # short-path Q3/Q6/Q7 message: match by payload
            found = None
            for (d, mid), (ln, raw) in other_expected.items():
                if d == dscp and not raw and len(pay) == ln \
                        and all(pay[k] == msg_byte(mid, k) for k in range(ln)):
                    found = (dscp, mid)
                    break
            if found is None:
                errors.append(f'frame {idx}: unknown short frame dscp={dscp} len={len(pay)}')
            else:
                other_seen.append(found)
            if sp != 0xC000:
                errors.append(f'frame {idx}: short srcport {sp:04x} != c000')
            order.append({3: 'Q3', 6: 'Q6', 7: 'Q7'}[dscp])
    else:
        # Q0 raw passthrough
        found = None
        for (d, mid), (ln, raw) in other_expected.items():
            if raw and len(bs) == ln and all(bs[k] == msg_byte(mid, k) for k in range(ln)):
                found = (0, mid)
                break
        if found is None:
            errors.append(f'frame {idx}: unknown raw frame len={len(bs)}')
        else:
            other_seen.append(found)
        order.append('Q0')

if len(frames) != 500:
    errors.append(f'total frames {len(frames)} != 500')

# ---- expected Q5 long fragment lengths ----
exp_frag_lens = []
for blen in Q5_BUFS:
    r = blen
    while r > 0:
        fl = min(1472, r)
        exp_frag_lens.append(fl)
        r -= fl

if len(q5_long) != len(exp_frag_lens):
    errors.append(f'Q5 long frame count {len(q5_long)} != {len(exp_frag_lens)}')
exp_q5 = bytes(q5_byte(j) for j in range(Q5_LONG_LEN))
if bytes(q5_payload) != exp_q5:
    errors.append(f'Q5 long payload mismatch len={len(q5_payload)}')
for i, r in enumerate(q5_long):
    if i >= len(exp_frag_lens):
        break
    if r['frag'] != i:
        errors.append(f'Q5 long frame {r["idx"]} frag {r["frag"]} != {i}')
        break
    if r['msgseq'] != 0:
        errors.append(f'Q5 long frame {r["idx"]} msgseq {r["msgseq"]} != 0')
        break
    if r['sop'] != (1 if i == 0 else 0):
        errors.append(f'Q5 long frame {r["idx"]} sop {r["sop"]} wrong frag {i}')
        break
    if r['eop'] != (1 if i == len(q5_long) - 1 else 0):
        errors.append(f'Q5 long frame {r["idx"]} eop {r["eop"]} wrong frag {i}')
        break
    if r['pay_len'] != exp_frag_lens[i]:
        errors.append(f'Q5 long frame {r["idx"]} frag {i} len {r["pay_len"]} != {exp_frag_lens[i]}')
        break

# ---- Q5 short messages ----
if len(q5_short) != 21:
    errors.append(f'Q5 short count {len(q5_short)} != 21')
else:
    for i, r in enumerate(q5_short):
        ln = q5s_len(i)
        exp_sp = 0xC000 | ((i % 16) << 10)
        if r['pay_len'] != ln:
            errors.append(f'Q5 short {i}: len {r["pay_len"]} != {ln}')
        if r['msgseq'] != (i % 16) or r['frag'] != 0:
            errors.append(f'Q5 short {i}: msgseq/frag {r["msgseq"]}/{r["frag"]} != {i%16}/0')
        if r['sp'] != exp_sp:
            errors.append(f'Q5 short {i}: srcport {r["sp"]:04x} != {exp_sp:04x}')
        exp = bytes(msg_byte(i + 1, k) for k in range(ln))
        if r['pay'] != exp:
            errors.append(f'Q5 short {i}: payload mismatch')

# ---- other priorities ----
if sorted(other_seen) != sorted(other_expected.keys()):
    errors.append(f'other priorities mismatch: seen={len(other_seen)} expected={len(other_expected)}')

# ---- interleaving at each 32K buffer boundary ----
long_pos = [r['idx'] for r in q5_long]
interleaved = 0
if len(q5_long) == len(exp_frag_lens):
    pos = 0
    for bi, blen in enumerate(Q5_BUFS[:-1]):
        nfrag = (blen + 1471) // 1472
        pos += nfrag
        end_idx = long_pos[pos - 1]
        next_idx = long_pos[pos]
        gap = [i for i in range(end_idx + 1, next_idx) if order[i] != 'Q5L']
        if gap:
            interleaved += 1

# summary
short_frags = [(r['frag'], r['pay_len']) for r in q5_long if r['pay_len'] < 1472]
print(f'frames={len(frames)} total_bytes={sum(len(x) for x in frames)}')
print(f'Q5_long_frags={len(q5_long)} payload={len(q5_payload)} '
      f'sop_idx={[r["idx"] for r in q5_long if r["sop"]]} '
      f'eop_idx={[r["idx"] for r in q5_long if r["eop"]]}')
print(f'Q5_long short frames count={len(short_frags)} '
      f'first3={short_frags[:3]} last3={short_frags[-3:]}')
print(f'Q5_short count={len(q5_short)} lens={[r["pay_len"] for r in q5_short]}')
print(f'Q5_short msgseq={[r["msgseq"] for r in q5_short]}')
print(f'others={len(other_seen)} (Q7/Q6/Q3/Q0 = 5 each)')
print(f'interleaved 32K boundaries={interleaved}/{len(Q5_BUFS)-1}')
if errors:
    print('FAIL')
    for e in errors:
        print('  ' + e)
    sys.exit(1)
print('PASS')
