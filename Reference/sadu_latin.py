"""Latin capitals for السدو: one set of chamfered strokes (kin of the angular kufic title), counted out in cross-stitch for the names and laid in wool cord for the family name.
Units are stitches: capitals 10 high, strokes 2 thick, y grows upwards."""
from core import *
import functools
S0=.62; CAP=10*S0            # stitch in mm at size 1, height of a capital
C=2.0
def _ring(x0,x1,y0=1,y1=9,c=C): return [(x0+c,y0),(x0,y0+c),(x0,y1-c),(x0+c,y1),(x1-c,y1),(x1,y1-c),(x1,y0+c),(x1-c,y0),(x0+c,y0)]
_S=[(5,7),(5,7.5),(3.5,9),(2.5,9),(1,7.5),(1,6.5),(2.5,5),(3.5,5),(5,3.5),(5,2.5),(3.5,1),(2.5,1),(1,2.5),(1,3)]
_O=[_ring(1,5,c=1.5)]; _U=[[(1,10),(1,2.5),(2.5,1),(3.5,1),(5,2.5),(5,10)]]; _Cc=[[(5,7),(5,7.5),(3.5,9),(2.5,9),(1,7.5),(1,2.5),(2.5,1),(3.5,1),(5,2.5),(5,3)]]
_G=[[(5,7),(5,7.5),(3.5,9),(2.5,9),(1,7.5),(1,2.5),(2.5,1),(5,1),(5,5),(3,5)]]
G={'A':[[(1,0),(1,7.5),(2.5,9),(3.5,9),(5,7.5),(5,0)],[(1,4),(5,4)]],
'B':[[(1,1),(1,9),(3.5,9),(5,7.5),(5,6.8),(3.8,5),(1,5)],[(3.5,5),(5,3.5),(5,2.5),(3.5,1),(0,1)],[(0,9),(2,9)]],
'C':_Cc,'D':[[(0,1),(3.5,1),(5,2.5),(5,7.5),(3.5,9),(0,9)],[(1,1),(1,9)]],'E':[[(5,9),(1,9),(1,1),(5,1)],[(1,5),(4,5)]],'F':[[(5,9),(1,9),(1,0)],[(1,5),(4,5)]],'G':_G,
'H':[[(1,0),(1,10)],[(5,0),(5,10)],[(1,5),(5,5)]],'I':[[(1,0),(1,10)]],'J':[[(4,10),(4,2.5),(2.5,1),(0,1)]],'K':[[(1,0),(1,10)],[(5,10),(5,8.5),(1.8,5.3)],[(1.8,4.7),(5,1.5),(5,0)]],'L':[[(1,10),(1,1),(5,1)]],
'M':[[(1,0),(1,10)],[(7,0),(7,10)],[(1,8.6),(4,5.4),(7,8.6)]],'N':[[(1,0),(1,10)],[(6,0),(6,10)],[(1,7.8),(6,2.2)]],'O':_O,'P':[[(1,0),(1,9),(3.5,9),(5,7.5),(5,5.5),(3.5,4),(1,4)]],
'R':[[(1,0),(1,9),(3.5,9),(5,7.5),(5,6.5),(3.5,5),(1,5)],[(2.6,5),(5,2.6),(5,0)]],'S':[_S],'T':[[(0,9),(6,9)],[(3,9),(3,0)]],'U':_U,'V':[[(1,10),(1,6),(2.55,2.4),(2.7,0)],[(5,10),(5,6),(3.45,2.4),(3.3,0)]],
'Y':[[(1,10),(1,6.8),(3,4.8),(5,6.8),(5,10)],[(3,5),(3,0)]],'Z':[[(0,9),(5,9),(5,7),(1,3),(1,1),(6,1)]],
'0':_O,'1':[[(1,7.4),(2.6,9),(2.6,0)]],'2':[[(1,7.5),(2.5,9),(3.5,9),(5,7.5),(5,6),(1,2),(1,1),(6,1)]],'3':[[(0,9),(3.5,9),(5,7.5),(5,6.5),(3.5,5),(2,5)],[(3.5,5),(5,3.5),(5,2.5),(3.5,1),(0,1)]],'4':[[(1,10),(1,4),(6,4)],[(4.4,6),(4.4,0)]],
'5':[[(5,9),(1,9),(1,5.5),(3.5,5.5),(5,4),(5,2.5),(3.5,1),(0,1)]],'6':[[(5,9),(2.5,9),(1,7.5),(1,2.5),(2.5,1),(3.5,1),(5,2.5),(5,4),(3.5,5.5),(1,5.5)]],'7':[[(0,9),(5,9),(5,7),(2.6,4.6),(2.6,0)]],
'8':[_ring(1,5,1,5,1.5),_ring(1,5,5,9,1.5)],'9':[[(1,1),(3.5,1),(5,2.5),(5,7.5),(3.5,9),(2.5,9),(1,7.5),(1,6),(2.5,4.5),(5,4.5)]],
',':[[(1,2),(1,0),(0,-1.4)]],'.':[[(1,0),(1,2)]]}
dot=lambda x: [(x,11),(x,13)]
ced=[[(3,0),(3,-1),(2.1,-2.6)]]
G['İ']=[[(1,0),(1,9)],dot(1)]; G['Ö']=[_ring(1,5,1,8,1.5),dot(1),dot(5)]; G['Ü']=[[(1,9),(1,2.5),(2.5,1),(3.5,1),(5,2.5),(5,9)],dot(1),dot(5)]; G['Ş']=G['S']+ced; G['Ç']=G['C']+ced; G['Ğ']=G['G']+[[(1,13.4),(1,12.6),(1.8,11.8),(4.2,11.8),(5,12.6),(5,13.4)]]
KERN={'LT':-2.2,'LV':-1.5,'LY':-1.6,'FA':-1.0,'TA':-1.0,'YA':-1.0,'VA':-.6,'AV':-.6,'AT':-1.0,'AY':-1.0}
WD={'L':5,'E':5,'F':5,'I':2,'İ':2,'M':8,'N':7,'1':3.6,'.':2,',':2,'J':5}
up=lambda t: t.replace('i','İ').replace('ı','I').upper()
def _bar(pts,w):
    """stroke with mitred corners and butt ends"""
    P=np.array(pts,float); D=np.diff(P,axis=0); T=D/np.hypot(*D.T)[:,None]; N=np.c_[-T[:,1],T[:,0]]; l=[];r=[]; closed=np.allclose(P[0],P[-1])
    for i in range(len(P)):
        a,b=(N[-1],N[0]) if closed and i in(0,len(P)-1) else (N[max(0,i-1)],N[min(len(N)-1,i)]); m=a+b; m/=np.hypot(*m); k=min(1.6,1/(m@b)); l.append(P[i]+m*k*w/2); r.append(P[i]-m*k*w/2)
    if closed: q=poly(l); return skia.Op(q,poly(r),skia.PathOp.kXOR_PathOp)
    return poly(np.r_[np.array(l),np.array(r)[::-1]])
def _glyph(ch,sx=1.0,w=2.0):
    o=skia.OpBuilder()
    for s in G[ch]: o.add(_bar([((x-1)*sx+1,y) for x,y in s],w),skia.PathOp.kUnion_PathOp)
    return o.resolve()
@functools.lru_cache(None)
def bitmap(ch):
    """the letter on the stitch grid: rows from 14 stitches above the line to 4 below"""
    w=math.ceil(WD.get(ch,6)); q=8; s=skia.Surface(skia.ImageInfo.Make(w*q,18*q,skia.kGray_8_ColorType,skia.kOpaque_AlphaType)); c=s.getCanvas(); c.clear(skia.ColorBLACK); c.scale(q,-q); c.translate(0,-14); c.drawPath(_glyph(ch),skia.Paint(AntiAlias=True,Color=skia.ColorWHITE))
    m=s.makeImageSnapshot().toarray(colorType=skia.kGray_8_ColorType).reshape(18*q,w*q,-1)[...,0].astype(float)/255; return m.reshape(18,q,w,q).mean((1,3))>.45
@functools.lru_cache(None)
def cells(t):
    x=0; out=[]
    for ch in up(t):
        if ch==' ': x+=4; continue
        b=bitmap(ch); r,c=np.nonzero(b); out+=[(x+int(j),13-int(i)) for i,j in zip(r,c)]; x+=b.shape[1]+1
    return tuple(out),x-1
def path(t,k=1.0,cx=0,cy=0):
    """solid shape of a stitched name, centred on the capitals; used to measure and to check"""
    C_,w=cells(t); s=S0*k; o=skia.Path(); rows={}
    for x,y in C_: rows.setdefault(y,[]).append(x)
    for y,X in rows.items():
        X=sorted(X); a=b=X[0]
        for v in X[1:]+[None]:
            if v is not None and v==b+1: b=v; continue
            o.addRect(skia.Rect.MakeLTRB(cx+(a-w/2)*s,cy+(5-y-1)*s-.004,cx+(b+1-w/2)*s,cy+(5-y)*s+.004)); a=b=v
    return o
def stitches(t,k=1.0,cx=0,cy=0,seed=0):
    """the same name as crosses of thread, one over every counted cell"""
    C_,w=cells(t); s=S0*k; o=skia.Path(); r=np.random.default_rng(seed+len(t)); h=s*.60; e=s*.235
    for x,y in C_:
        X=cx+(x+.5-w/2)*s+r.normal(0,s*.028); Y=cy+(4.5-y)*s+r.normal(0,s*.028)
        for sg in((1,-1),(1,1)):
            dx,dy=sg[0]*.7071,sg[1]*.7071; nx,ny=-dy,dx; L=h*1.18; o.addPath(poly([(X+dx*L+nx*e*.7,Y+dy*L+ny*e*.7),(X+nx*e*1.25,Y+ny*e*1.25),(X-dx*L+nx*e*.7,Y-dy*L+ny*e*.7),(X-dx*L-nx*e*.7,Y-dy*L-ny*e*.7),(X-nx*e*1.25,Y-ny*e*1.25),(X+dx*L-nx*e*.7,Y+dy*L-ny*e*.7)]))
    o.setFillType(skia.PathFillType.kWinding); return o
def strokes(t,sx=1.0,w=2.0,gap=1.3):
    o=skia.OpBuilder(); x=0; pv=''
    for ch in up(t):
        x+=KERN.get(pv+ch,0)*sx; pv=ch
        if ch==' ': x+=5*sx; continue
        g=_glyph(ch,sx,w); W=(WD.get(ch,6)-2)*sx+2; m=skia.Matrix(); m.setScale(1,-1); q=skia.Path(); g.transform(m,q); q.offset(x,0); o.add(q,skia.PathOp.kUnion_PathOp); x+=W+gap
    return o.resolve()
def title(t): return strokes(t,1.25,2.15,1.5)
def line(t,cx,cy,z):
    """small sentence in thread: z = the size its Arabic neighbour uses"""
    p=strokes(t,1.05,2.0,1.6); k=z*.56/10; q=skia.Path(); p.transform(skia.Matrix().setScale(k,k),q); b=q.computeTightBounds(); q.offset(cx-(b.left()+b.right())/2,cy+5*k); return q
if __name__=='__main__':
    for w in('ABCÇDEF','GĞHIİJK','LMNOÖPR','SŞTUÜVYZ','0123456789'):
        B=[np.pad(bitmap(c),((0,0),(0,2))) for c in w]; m=np.concatenate(B,1); print('\n'.join(''.join('█' if v else '·' for v in r) for r in m if r.any()),'\n')
