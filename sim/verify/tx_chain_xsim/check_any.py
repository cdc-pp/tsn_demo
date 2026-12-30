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
        out.append(bs)
    return out
def payload_byte(j):
    v=4+j//4; k=j%4
    return (v>>(24-8*k))&0xff
M=int(sys.argv[1]); fn=sys.argv[2]
exp=[payload_byte(j) for j in range(M)]
fr=parse(fn); off=0; bad=[]
for i,bs in enumerate(fr):
    pl=bs[42:]
    if pl!=exp[off:off+len(pl)]:
        j=next((k for k in range(min(len(pl),max(0,M-off))) if pl[k]!=exp[off+k]),None)
        bad.append((i,off+(j if j is not None else 0),len(pl)))
    off+=len(pl)
print(f"M={M} frames={len(fr)} emitted={off} OK={not bad and off==M} bad={bad[:3]}")
