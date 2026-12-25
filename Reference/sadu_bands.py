"""Al-Sadu warp stripes read off real pieces (ref/ornament/sadu/71cd1_3.jpg, 5c38f_.jpg).
Stripe = (Arabic name, width in yarns, fn(col,pick)->palette index, flat) ; flat=True: neighbouring yarns not staggered (clean bars).
Palette indices: 0 ivory 1 red 2 black 3 orange 4 green 5 madder 11 band orange 12 band red"""
IV,RE,BK,OR,GR,MA=0,12,2,11,4,5
def plain(c): return lambda i,k: c
def dhurs(a,b): return lambda i,k: a if k%2==0 else b                         # ضروس الخيل: bars, one pick each
def uwairjan(w,tri,gr,flip=False,per=8):                                       # العويرجان: stepped triangles hanging from one edge
    def f(i,k):
        t=k%per; d=w-2*abs(t-per//2)+0; j=(w-1-i) if flip else i
        return tri if j<d else gr
    return f
# ---- الشجرة panel: black on ivory, motifs in sequence along the warp (no animals)
def _rows(n,f,w=19): h=w//2; return [''.join('#' if f(x,r) else '.' for x in range(-h,h+1)) for r in range(n)]
def blank(n): return _rows(n,lambda x,r:False)
def line(): return _rows(1,lambda x,r:abs(x)<=8)
def comb(up=True,h=5):                                                          # المشط
    R=_rows(1,lambda x,r:abs(x)<=9)+_rows(h-1,lambda x,r:abs((x+2)%4-2)<=(1 if r<1 else 0) and abs(x)<=8 and r<h-1); return R if up else R[::-1]
def hour():                                                                     # hourglass of hatched triangles
    def f(x,r):
        y=r-9; a=abs(x); b=abs(y)
        return b==0 and a<=9 or a==b or (a<b and (x+y)%2==0) or (a==b+4 and b>0) or (a==b+7 and b>0)
    return _rows(19,f)
def loz(h=9,w=8,step=4,double=False):                                          # latticed lozenge
    def f(x,r):
        y=r-h; d=abs(x)/w+abs(y)/h
        if d>1.001: return False
        if abs(x)+abs(y)==w: return True
        if double and d>1-2.05/w: return False
        return (x+y)%step==0 or (x-y)%step==0
    return _rows(2*h+1,f)
def twin():
    return _rows(7,lambda x,r: any(abs(x-c)+abs(r-3)==3 or (x==c and r==3) for c in(-5,5)))
def small(): return _rows(11,lambda x,r: abs(x)+abs(r-5)==5 or (r==5 and abs(x)<=5) )
def zig(): return _rows(1,lambda x,r:abs(x)<=9)+_rows(4,lambda x,r: abs(abs((x+20)%8-4)-(3-r)-0)<1 )+_rows(1,lambda x,r:abs(x)<=9)
def ex(): return _rows(13,lambda x,r: abs(abs(x)-abs(r-6))==0 or abs(abs(x)-abs(r-6))==3)
b=blank
SEQ=[b(3),comb(False),b(2),hour(),b(2),comb(True),b(4),loz(8,8),b(3),twin(),b(3),loz(7,7,2),b(3),line(),b(3),small(),b(3),line(),b(3),
     zig(),b(4),loz(9,9,4,True),b(3),comb(False),b(1),comb(True),b(4),ex(),b(4),twin(),b(3),hour(),b(3),line(),b(4),loz(8,8),b(2),loz(8,8),b(4),
     comb(False),b(3),small(),b(2),small(),b(3),zig(),b(4),loz(7,7,2),b(3),twin(),b(4)]
SHAJ=[r for m in SEQ for r in m]
while len(SHAJ)%8: SHAJ+=blank(1)
PERIOD=len(SHAJ)
def shajara(i,k): return BK if SHAJ[k%PERIOD][i]=='#' else IV
SPEC=[('سادة',3,plain(BK),0),('ضروس الخيل',2,dhurs(BK,IV),1),('سادة',4,plain(RE),0),('العويرجان',8,uwairjan(8,BK,OR,True),0),('سادة',3,plain(RE),0),('ضروس الخيل',2,dhurs(BK,IV),1),
      ('الشجرة',19,shajara,0),
      ('ضروس الخيل',2,dhurs(BK,IV),1),('سادة',3,plain(RE),0),('العويرجان',8,uwairjan(8,BK,OR),0),('سادة',4,plain(RE),0),('ضروس الخيل',2,dhurs(BK,IV),1),('سادة',3,plain(BK),0)]
def band(spec): return [(f,i,fl) for _,w,f,fl in spec for i in range(w)]
def svg(path,spec=SPEC,pal=None,yarn=8,pick=12,rows=None):
    rows=rows or PERIOD; pal=pal or {IV:'#e8dcc4',RE:'#8c1a1f',BK:'#211b1a',OR:'#c2521b',GR:'#2b4635',MA:'#5f151d'}
    B=band(spec); out=[]; W=rows*pick; H=len(B)*yarn
    for j,(f,i,_) in enumerate(B):
        k=0
        while k<rows:
            c=f(i,k); e=k
            while e<rows and f(i,e)==c: e+=1
            out.append(f'<rect x="{k*pick}" y="{j*yarn}" width="{(e-k)*pick}" height="{yarn}" fill="{pal[c]}"/>'); k=e
    open(path,'w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" shape-rendering="crispEdges">'+''.join(out)+'</svg>')
if __name__=='__main__':
    print(PERIOD,sum(s[1] for s in SPEC)); print('\n'.join(SHAJ[:80]))
