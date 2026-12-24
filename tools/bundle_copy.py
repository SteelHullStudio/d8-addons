#!/usr/bin/env python3
"""A second copy of a model bundle with its own inner name.

    python3 tools/bundle_copy.py resources/d8-christmas/data/d8christmas.unity3d resources/d8-christmas/content/d8xmasworld.unity3d d8xmasworld

The game opens a bundle once: a file that both the game's blocks and a resource's scripts use needs two bundles, and
Unity takes two files with the same inner name (CAB-...) for the same bundle. This gives the copy an inner name of its
own (as long as the old one) and a bundle name of its own; the models, textures and sounds stay the same, byte for byte.
Run it again after every build of the first bundle. Needs nothing but Python 3."""
import hashlib, lzma, re, struct, sys
def cstr(b,o):
    e=b.index(0,o); return b[o:e].decode(),e+1
def lz4d(src,size):
    out=bytearray(); i=0; n=len(src)
    while i<n:
        t=src[i]; i+=1; l=t>>4
        if l==15:
            while True:
                x=src[i]; i+=1; l+=x
                if x!=255: break
        out+=src[i:i+l]; i+=l
        if i>=n: break
        off=src[i]|src[i+1]<<8; i+=2; m=t&15
        if m==15:
            while True:
                x=src[i]; i+=1; m+=x
                if x!=255: break
        m+=4; s=len(out)-off
        if off>=m: out+=out[s:s+m]
        else:
            for k in range(m): out.append(out[s+k])
    assert len(out)==size,(len(out),size); return bytes(out)
def lzmad(src,size):
    p=src[0]; d=struct.unpack('<I',src[1:5])[0]
    return lzma.LZMADecompressor(lzma.FORMAT_RAW,filters=[{'id':lzma.FILTER_LZMA1,'dict_size':d,'lc':p%9,'lp':p//9%5,'pb':p//45}]).decompress(src[5:],size)
def dec(b,size,c): return b if c==0 else lzmad(b,size) if c==1 else lz4d(b,size)
def read(path):
    b=open(path,'rb').read(); sig,o=cstr(b,0); ver=struct.unpack('>I',b[o:o+4])[0]; o+=4; pv,o=cstr(b,o); ev,o=cstr(b,o)
    total,cs,us,fl=struct.unpack('>QIII',b[o:o+20]); o+=20
    if ver>=7: o=(o+15)&~15
    if fl&0x80: info=b[len(b)-cs:]
    else: info=b[o:o+cs]; o+=cs
    if fl&0x200: o=(o+15)&~15
    inf=dec(info,us,fl&63); h=inf[:16]; q=16; nb=struct.unpack('>I',inf[q:q+4])[0]; q+=4; blocks=[]
    for _ in range(nb): blocks.append(struct.unpack('>IIH',inf[q:q+10])); q+=10
    nn=struct.unpack('>I',inf[q:q+4])[0]; q+=4; nodes=[]
    for _ in range(nn):
        of,sz,f=struct.unpack('>QQI',inf[q:q+20]); q+=20; nm,q=cstr(inf,q); nodes.append((of,sz,f,nm))
    data=[]
    for u,c,f in blocks: data.append(dec(b[o:o+c],u,f&63)); o+=c
    return dict(ver=ver,pv=pv,ev=ev,flags=fl,hash=h,blocks=blocks,nodes=nodes,data=b''.join(data),total=total,len=len(b))


def copy(src, dst, name):
    r = read(src); raw = open(src, 'rb').read(); old = r['data']
    cab = re.match(r'CAB-[0-9a-f]{32}', r['nodes'][0][3]).group(0); new = 'CAB-' + hashlib.md5((name + ':' + cab).encode()).hexdigest()
    was = re.search(rb'[\w-]+(?=\.unity3d)', old).group(0)
    if len(was) != len(name): sys.exit('the new bundle name needs %d characters, as %s has' % (len(was), was.decode()))
    data = old.replace(cab.encode(), new.encode()).replace(was + b'.unity3d', name.encode() + b'.unity3d')
    assert len(data) == len(old) and cab.encode() not in data
    # the packed blocks that did not change go over as they are; a changed one is stored unpacked
    o, _ = cstr(raw, 0), 0
    ver = r['ver']; p = o[1] + 4; _, p = cstr(raw, p); _, p = cstr(raw, p); head = raw[:p]; cs = struct.unpack('>I', raw[p + 8:p + 12])[0]; p += 20
    if ver >= 7: p = (p + 15) & ~15
    if not r['flags'] & 0x80: p += cs
    if r['flags'] & 0x200: p = (p + 15) & ~15
    out, blocks, at = [], [], 0
    for u, c, f in r['blocks']:
        same = data[at:at + u] == old[at:at + u]
        out.append(raw[p:p + c] if same else data[at:at + u]); blocks.append((u, c, f) if same else (u, u, f & ~63)); p += c; at += u
    inf = r['hash'] + struct.pack('>I', len(blocks)) + b''.join(struct.pack('>IIH', *b) for b in blocks) + struct.pack('>I', len(r['nodes']))
    for of, sz, f, nm in r['nodes']: inf += struct.pack('>QQI', of, sz, f) + nm.replace(cab, new).encode() + b'\0'
    fl = (r['flags'] & ~63 & ~0x80) | 0x40      # block list not packed, right after the head
    def build(total):
        b = head + struct.pack('>QIII', total, len(inf), len(inf), fl)
        if ver >= 7: b += b'\0' * (-len(b) % 16)
        b += inf
        if fl & 0x200: b += b'\0' * (-len(b) % 16)
        return b + b''.join(out)
    b = build(len(build(0))); open(dst, 'wb').write(b)
    n = read(dst)                                # read back: the same but for the names
    assert n['total'] == n['len'] == len(b) and n['data'] == data and [x[:3] for x in n['nodes']] == [x[:3] for x in r['nodes']]
    print('%s: %s -> %s, %d of %d blocks stored anew, %d -> %d bytes' % (dst, cab, new, sum(1 for a, c in zip(blocks, r['blocks']) if a != c), len(blocks), len(raw), len(b)))


if __name__ == '__main__':
    if len(sys.argv) != 4: sys.exit(__doc__)
    copy(*sys.argv[1:])
