# Check regression output produced by tb_tx_tail_cover.sv.
# Expected payload byte: ((j * 13) + 0x5A + ((tag * 19 + 3) & 0xFF)) & 0xFF
import sys

fn = sys.argv[1] if len(sys.argv) > 1 else "out_tail_cover.txt"
msgs = []
cur = None
for line in open(fn):
    p = line.split()
    if not p:
        continue
    if p[0] == "#MSG":
        cur = {"tag": int(p[1]), "M": int(p[2]), "frames": {}}
        msgs.append(cur)
        continue
    if len(p) < 4 or cur is None:
        continue
    cur["frames"].setdefault(int(p[0]), []).append(
        (int(p[1]), int(p[2], 16), int(p[3].replace("x", "0").replace("X", "0"), 16))
    )

all_ok = True
total_frames = 0
for msg in msgs:
    tag = msg["tag"]
    M = msg["M"]
    pat = (tag * 19 + 3) & 0xFF
    exp = [((j * 13) + 0x5A + pat) & 0xFF for j in range(M)]
    off = 0
    ok = True
    for fr in sorted(msg["frames"]):
        bs = []
        for last, k, d in msg["frames"][fr]:
            for i in range(16):
                if (k >> (15 - i)) & 1:
                    bs.append((d >> (8 * (15 - i))) & 0xFF)
        pl = bs[42:]
        if pl != exp[off:off + len(pl)]:
            ok = False
        off += len(pl)
    nfr = len(msg["frames"])
    total_frames += nfr
    print(f"tag{tag:2d} M={M:5d} frames={nfr} payload={off} OK={ok and off == M}")
    if not (ok and off == M):
        all_ok = False

print(f"ALL {all_ok} frames={total_frames} messages={len(msgs)}")
sys.exit(0 if all_ok else 1)
