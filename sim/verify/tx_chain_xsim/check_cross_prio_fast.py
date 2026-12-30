import sys

Q5_LEN = 65509
Q5_BUFS = [32752, 32752, 5]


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


fn = sys.argv[1] if len(sys.argv) > 1 else 'out_cross_prio_fast.txt'
frames = parse(fn)
errors = []
order = []

# expected other-priority messages: (priority, payload_len, id)
other_expected = {
    'Q7': [(80, 1), (150, 5)],
    'Q6': [(300, 2), (460, 6)],
    'Q3': [(120, 3), (180, 7)],
    'Q0': [(60, 4), (70, 8)],
}
other_seen = {k: [] for k in other_expected}

q5_long = []       # list of dict with output index and fields
q5_payload = bytearray()
q5_short = []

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
            errors.append(f'frame {idx}: UDP len {ulen} != payload+8 {len(pay)+8}')
        if iplen != ulen + 20:
            errors.append(f'frame {idx}: IP len {iplen} != UDP len+20 {ulen+20}')
        if dp != 4000:
            errors.append(f'frame {idx}: UDP dport {dp} != 4000')
        if dscp == 5:
            if sop == 1 and eop == 1:
                q5_short.append(dict(idx=idx, msgseq=msgseq, frag=frag,
                                     pay_len=len(pay), sp=sp, pay=pay,
                                     iplen=iplen, ulen=ulen))
                order.append('Q5S')
            else:
                q5_long.append(dict(idx=idx, sop=sop, eop=eop, msgseq=msgseq,
                                    frag=frag, pay_len=len(pay), sp=sp))
                q5_payload.extend(pay)
                order.append('Q5L')
        else:
            name = {3: 'Q3', 6: 'Q6', 7: 'Q7'}[dscp]
            found = None
            for ln, mid in other_expected[name]:
                if len(pay) == ln and all(pay[k] == msg_byte(mid, k) for k in range(ln)):
                    found = (ln, mid)
                    break
            if found is None:
                errors.append(f'frame {idx}: {name} payload mismatch len={len(pay)}')
            else:
                other_seen[name].append(found)
            if sp != 0xC000:
                errors.append(f'frame {idx}: {name} srcport {sp:04x} != c000')
            order.append(name)
    else:
        # Q0 raw passthrough frame
        found = None
        for ln, mid in other_expected['Q0']:
            if len(bs) == ln and all(bs[k] == msg_byte(mid, k) for k in range(ln)):
                found = (ln, mid)
                break
        if found is None:
            errors.append(f'frame {idx}: unrecognized frame len={len(bs)}')
        else:
            other_seen['Q0'].append(found)
        order.append('Q0')

# ---- check Q5 long message ----
exp_q5 = bytes(q5_byte(j) for j in range(Q5_LEN))
if bytes(q5_payload) != exp_q5:
    errors.append(f'Q5 long payload mismatch len={len(q5_payload)}')
exp_frag_lens = []
for blen in Q5_BUFS:
    r = blen
    while r > 0:
        fl = min(1472, r)
        exp_frag_lens.append(fl)
        r -= fl
if len(q5_long) != len(exp_frag_lens):
    errors.append(f'Q5 long frame count {len(q5_long)} != {len(exp_frag_lens)}')
for i, r in enumerate(q5_long):
    if r['frag'] != i:
        errors.append(f'Q5 long frag order: frame {r["idx"]} frag {r["frag"]} expected {i}')
        break
    if r['msgseq'] != 0:
        errors.append(f'Q5 long frame {r["idx"]} msgseq {r["msgseq"]} != 0')
        break
    if r['sop'] != (1 if i == 0 else 0):
        errors.append(f'Q5 long frame {r["idx"]} sop {r["sop"]} wrong at frag {i}')
        break
    if r['eop'] != (1 if i == len(q5_long) - 1 else 0):
        errors.append(f'Q5 long frame {r["idx"]} eop {r["eop"]} wrong at frag {i}')
        break
    if i < len(exp_frag_lens) and r['pay_len'] != exp_frag_lens[i]:
        errors.append(f'Q5 long frame {r["idx"]} frag {i} payload {r["pay_len"]} != {exp_frag_lens[i]}')
        break

# ---- check Q5 short messages ----
if len(q5_short) != 2:
    errors.append(f'Q5 short count {len(q5_short)} != 2')
else:
    for k, (r, (ln, mid), exp_msg) in enumerate(zip(
            q5_short, [(256, 9), (96, 10)], [0, 1])):
        exp_sp = 0xC000 | (exp_msg << 10)
        if r['pay_len'] != ln:
            errors.append(f'Q5 short {k}: payload len {r["pay_len"]} != {ln}')
        if r['msgseq'] != exp_msg or r['frag'] != 0:
            errors.append(f'Q5 short {k}: msgseq/frag {r["msgseq"]}/{r["frag"]} != {exp_msg}/0')
        if r['sp'] != exp_sp:
            errors.append(f'Q5 short {k}: srcport {r["sp"]:04x} != {exp_sp:04x}')
        exp = bytes(msg_byte(mid, j) for j in range(ln))
        if r['pay'] != exp:
            errors.append(f'Q5 short {k}: payload mismatch')

# ---- check other priorities ----
for name, exp_list in other_expected.items():
    if sorted(other_seen[name]) != sorted(exp_list):
        errors.append(f'{name}: seen {sorted(other_seen[name])} expected {sorted(exp_list)}')

# ---- interleaving checks ----
long_pos = [r['idx'] for r in q5_long]
short_pos = [r['idx'] for r in q5_short]
# Q5 long buffer boundaries: 23/23/4 fragments
b0_end = long_pos[22]
b1_start = long_pos[23]
b1_end = long_pos[45]
b2_start = long_pos[46]
between01 = [i for i in range(b0_end + 1, b1_start) if order[i] in ('Q3', 'Q6', 'Q7', 'Q0')]
between12 = [i for i in range(b1_end + 1, b2_start)
             if order[i] in ('Q3', 'Q6', 'Q7', 'Q0', 'Q5S')]
if not between01:
    errors.append('no other-priority frame between Q5 long buf0 and buf1')
if not between12:
    errors.append('no other-priority/Q5-short frame between Q5 long buf1 and buf2')

runs = []
for x in order:
    if runs and runs[-1][0] == x:
        runs[-1][1] += 1
    else:
        runs.append([x, 1])

print(f'frames={len(frames)} total_bytes={sum(len(x) for x in frames)}')
print('runs=' + str([f'{r[0]}x{r[1]}' for r in runs]))
print(f'Q5_long={len(q5_long)} frags payload={len(q5_payload)} '
      f'sop_idx={[r["idx"] for r in q5_long if r["sop"]]} '
      f'eop_idx={[r["idx"] for r in q5_long if r["eop"]]}')
short_frags = [(r['frag'], r['pay_len']) for r in q5_long if r['pay_len'] < 1472]
print(f'Q5_long short frames (frag, len)={short_frags}')
print(f'Q5_short={[(r["idx"], r["pay_len"], r["msgseq"], r["frag"], f"0x{r["sp"]:04x}") for r in q5_short]}')
print(f'others={other_seen}')
print(f'interleave between L0/L1 frames={between01}, L1/L2 frames={between12}')
if errors:
    print('FAIL')
    for e in errors:
        print('  ' + e)
    sys.exit(1)
print('PASS')
