import sys

manifest_fn = sys.argv[1] if len(sys.argv) > 1 else 'csum_bp_manifest.txt'
output_fn   = sys.argv[2] if len(sys.argv) > 2 else 'out_csum_bp.txt'

def build(plen, seed, sip, dip):
    fb = bytearray(42 + plen)
    fb[0:6] = bytes([0x66,0x55,0x44,0x33,0x12,0x34])
    fb[6:12] = bytes([0x11,0x22,0x33,0x44,0x56,0x78])
    fb[12:14] = bytes([0x08,0x00])
    fb[14:16] = bytes([0x45,0x14])
    ip_len = 20 + 8 + plen
    fb[16] = (ip_len >> 8) & 0xff
    fb[17] = ip_len & 0xff
    fb[18] = 0x12
    fb[19] = (0x34 + seed) & 0xff
    fb[20:22] = bytes([0x40,0x00])
    fb[22:24] = bytes([0xff,0x11])
    fb[24:26] = b'\x00\x00'
    fb[26:30] = sip.to_bytes(4, 'big')
    fb[30:34] = dip.to_bytes(4, 'big')
    fb[34:36] = bytes([0x80, seed & 0xff])
    fb[36:38] = bytes([0x00,0x02])
    udp_len = 8 + plen
    fb[38] = (udp_len >> 8) & 0xff
    fb[39] = udp_len & 0xff
    fb[40:42] = b'\x00\x00'
    for i in range(plen):
        fb[42+i] = (0x10 + i + seed) & 0xff
    return fb

def udp_csum(fb):
    sip = int.from_bytes(fb[26:30], 'big')
    dip = int.from_bytes(fb[30:34], 'big')
    udp_len = int.from_bytes(fb[38:40], 'big')
    # pseudo header: sip, dip, 0, proto(17), udp_len
    pseudo = bytearray()
    pseudo += fb[26:30]
    pseudo += fb[30:34]
    pseudo += bytes([0x00, 0x11])
    pseudo += fb[38:40]
    # UDP header + payload, checksum field zeroed
    udp = bytearray(fb[34:])
    udp[6] = 0
    udp[7] = 0
    data = pseudo + udp
    if len(data) % 2:
        data += b'\x00'
    s = 0
    for i in range(0, len(data), 2):
        s += (data[i] << 8) | data[i+1]
    while s >> 16:
        s = (s & 0xffff) + (s >> 16)
    c = (~s) & 0xffff
    return 0 if c == 0 else c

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

expected = []
for line in open(manifest_fn, encoding='utf-8'):
    p = line.split()
    if len(p) < 4:
        continue
    plen = int(p[0]); seed = int(p[1])
    sip = int(p[2], 16); dip = int(p[3], 16)
    fb = build(plen, seed, sip, dip)
    c = udp_csum(fb)
    fb[40] = (c >> 8) & 0xff
    fb[41] = c & 0xff
    expected.append(bytes(fb))

frames = parse_out(output_fn)
errors = []
if len(frames) != len(expected):
    errors.append(f'frame count {len(frames)} != {len(expected)}')
for i, (got, exp) in enumerate(zip(frames, expected)):
    if bytes(got) != exp:
        bad = next((j for j in range(min(len(got), len(exp))) if got[j] != exp[j]), None)
        errors.append(f'frame {i}: mismatch len {len(got)}/{len(exp)} first bad {bad}')

print(f'frames={len(frames)} expected={len(expected)}')
if errors:
    print('FAIL')
    for e in errors[:20]:
        print('  ' + e)
    sys.exit(1)
print('UDP_CSUM_BP_DATA_PASS')
