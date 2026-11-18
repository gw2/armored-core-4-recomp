import sys, struct, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import xtex
xpr=bytearray(open("../work/match_ex/match.xpr","rb").read())
T={t['i']:t for t in xtex.textures(bytes(xpr))}

def block_pos(t, bx, by):
    wb=t['w']//4
    return t['hdr']+t['base']+xtex.tiled_offset(bx,by,wb,4)
def read_block(t,bx,by):
    p=block_pos(t,bx,by)
    return xtex.swap16(bytes(xpr[p:p+16]))
def write_block(t,bx,by,b16):
    p=block_pos(t,bx,by); xpr[p:p+16]=xtex.swap16(b16)
def px(t, x, y):
    blk=read_block(t,x//4,y//4)
    fmt=t['fmt']
    if fmt=='dxt3': col=xtex.dxt_color(blk[8:16])
    else: col=xtex.dxt_color(blk[8:16])
    return col[(y%4)*4+(x%4)]
def enc_color(pixels):
    # pixels: 16 (r,g,b). endpoints = darkest/lightest by luminance
    lum=[0.3*r+0.59*g+0.11*b for r,g,b in pixels]
    hi=pixels[lum.index(max(lum))]; lo=pixels[lum.index(min(lum))]
    def to565(c): return ((c[0]>>3)<<11)|((c[1]>>2)<<5)|(c[2]>>3)
    c0,c1=to565(hi),to565(lo)
    if c0==c1:
        if c0>0: c1=c0-1
        else: c0=1
    if c0<c1: c0,c1=c1,c0
    p0,p1=xtex.c565(c0),xtex.c565(c1)
    pal=[p0,p1,tuple((2*a+b)//3 for a,b in zip(p0,p1)),tuple((a+2*b)//3 for a,b in zip(p0,p1))]
    bits=0
    for i,p in enumerate(pixels):
        d=[sum((a-b)**2 for a,b in zip(p,q)) for q in pal]
        bits|=d.index(min(d))<<(2*i)
    return struct.pack("<HHI",c0,c1,bits)

t9=T[9]; t1=T[1]
DX=58; DY=-60
X0,X1=152,336; Y0,Y1=12,48   # re-encoded area (multiples of 4)
bgrow_t=10; bgrow_s=70
for by in range(Y0//4,Y1//4):
    for bx in range(X0//4,X1//4):
        pixels=[]
        for j in range(4):
            for i in range(4):
                x=bx*4+i; y=by*4+j
                bg_t=px(t9,x,bgrow_t)
                sx,sy=x-DX,y-DY
                bg_s=px(t1,sx,bgrow_s); p_s=px(t1,sx,sy)
                pixels.append(tuple(min(255,max(0,round(bt*(ps/bs if bs else 1)))) for bt,ps,bs in zip(bg_t,p_s,bg_s)))
        old=read_block(t9,bx,by)
        write_block(t9,bx,by,old[:8]+enc_color(pixels))   # (alpha stays: the banner is opaque)
open("../work/match_ex/match_new.xpr","wb").write(xpr)
# decode result
bs=16; n=(t9['w']//4)*(t9['h']//4)*bs
raw=xtex.swap16(bytes(xpr[t9['hdr']+t9['base']:t9['hdr']+t9['base']+n+0x20000]))
lin=xtex.untile_blocks(raw,t9['w']//4,t9['h']//4,bs)
xtex.write_png("../work/match_ex/tx9_new.png",xtex.decode(lin,t9['w'],t9['h'],'dxt5'),t9['w'],t9['h'])
