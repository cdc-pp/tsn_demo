import sys
def parse(fn):
    frames={}
    for line in open(fn):
        p=line.split()
        if len(p)<4: continue
        frames.setdefault(int(p[0]),[]).append((int(p[1]),int(p[2],16),int(p[3].replace('x','0').replace('X','0'),16)))
    out=[]
    for fr in sorted(frames):
        bs=[]
        for last,k,d in frames[fr]:
            for i in range(16):
                if (k>>(15-i))&1: bs.append((d>>(8*(15-i)))&0xff)
        out.append((len(frames[fr]),bs))
    return out
def payload_byte(j):
    v=4+j//4; k=j%4
    return (v>>(24-8*k))&0xff
M=int(sys.argv[1])
exp=[payload_byte(j) for j in range(M)]
fr=parse(f'out{M}.txt')
ok=True; off=0
lens=[]
for i,(nb,bs) in enumerate(fr):
    pl=bs[42:]; lens.append(len(pl))
    if pl!=exp[off:off+len(pl)]: ok=False
    off+=len(pl)
log=open(f'sim{M}.log',errors='ignore').read()
print(f"M={M}: frames={len(fr)} lens={lens[:3]}..{lens[-1] if lens else None} emitted={off} ALL_OK={ok and off==M and len(fr)>0} done={'o_txbuf_done pulse' in log} timeout={'TIMEOUT' in log}")
