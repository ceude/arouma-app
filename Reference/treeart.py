"""Painterly vector wood, roots, leaves, medallions."""
from layout import *
LIGHT=np.array([-.55,-.62,.56]); LIGHT=LIGHT/np.linalg.norm(LIGHT)
def ramp(cols,t):
    t=max(0,min(.9999,t))*(len(cols)-1); i=int(t); return mix(cols[i],cols[i+1],t-i)
def ribbon(C,N,o,w): 
    a=C+N*(o-w/2)[:,None]; b=C+N*(o+w/2)[:,None]; return poly(np.r_[a,b[::-1]])
def wood(c,br,cols,strand=0.62,seed=2,cracks=1.0,gold=None,gold_a=.55,contrast=1.0,edge=None,shadow=None,relief=False):
    rnd=np.random.default_rng(seed); order=sorted(br,key=lambda b:b[3].max())
    WT=max(b[0].meta['w8'] for b in br)
    if shadow:
        for p,C,N,r in order: c.drawPath(poly(np.r_[C+N*(r+.2)[:,None],(C-N*(r+.2)[:,None])[::-1]]+shadow[1]),fill(shadow[0],shadow[2]))
    for p,C,N,r in order:   # thin first, thick on top at forks
        n=len(C); t=np.linspace(0,1,n); env=np.sin(np.pi*t)
        c.drawPath(ribbon(C,N,np.zeros(n),2*r*1.01),fill(cols[1]))
        if edge: c.drawPath(ribbon(C,N,np.zeros(n),2*r+edge[1]),stroke(edge[0],edge[1]))
        m=int(np.clip(2*r.max()/strand,3,150)); ph=rnd.uniform(0,6.28,4)
        us=(np.arange(m)+.5)/m*2-1
        for u in us:
            wob=env*(0.05*np.sin(5*t+3*u+ph[0])+0.03*np.sin(11*t-5*u+ph[1])); uu=np.clip(u+wob,-.985,.985)
            i=n//2; nn=N[i]*uu[i]; z=math.sqrt(max(0,1-uu[i]**2)); lam=max(0,nn[0]*LIGHT[0]+nn[1]*LIGHT[1]+z*LIGHT[2])
            v=.10+.80*lam**1.15*contrast+rnd.normal(0,.085)
            if rnd.random()<.10: v-=.22
            tw=(2*r/m)*(1.25 if rnd.random()<.75 else .7)
            c.drawPath(ribbon(C,N,uu*r,tw),fill(ramp(cols,v)))
        # cracks: tapered dark slivers, denser on thick wood
        if cracks and r.max()>3:
            L=np.r_[0,np.cumsum(np.hypot(*np.diff(C,axis=0).T))][-1]; k=int(cracks*L*r.max()/52)
            for _ in range(k):
                u=rnd.uniform(-.93,.93); a=rnd.uniform(0,.85); b=min(1,a+rnd.uniform(.06,.30)); s=np.linspace(a,b,10); CC=np.c_[np.interp(s,t,C[:,0]),np.interp(s,t,C[:,1])]; NN=np.c_[np.interp(s,t,N[:,0]),np.interp(s,t,N[:,1])]; rr=np.interp(s,t,r)
                uu=u+np.interp(s,t,env)*0.05*np.sin(5*s+3*u+ph[0])+.01*np.sin(30*s+ph[2]); w=np.sin(np.pi*np.linspace(0,1,10))*rnd.uniform(.25,.95)*min(1,r.max()/14+.35)
                dark=rnd.random()<.72; c.drawPath(ribbon(CC,NN,uu*rr,w),fill(cols[0] if dark else cols[-1],.85 if dark else .55))
    if gold:  # one hairline per person, from its name down to the ancestor
        for p,C,N,r in br:
            w=p.meta['w8']; m=max(1,w//2); 
            for k in range(m):
                u=((k+.5)/m*2-1)*.9; c.drawPath(ribbon(C,N,u*r,np.full(len(C),.16)),fill(gold,gold_a))
def roots(base,tr,W=9,seed=4,spread=175,drop=46,flat=True):
    """root branches continuing the flared trunk section; returns pseudo branches"""
    rnd=np.random.default_rng(seed); out=[]; half=tr; bx,by=base
    class Q: 
        def __init__(s,w): s.meta={'w8':w}
    e=np.linspace(-1,1,W+1); 
    for i in range(W):
        u0,u1=e[i],e[i+1]; uc=(u0+u1)/2; sh=(u1-u0)/2*half; sd=np.sign(uc) if abs(uc)>.05 else rnd.choice([-1,1]); far=(abs(uc)**.8)*spread*rnd.uniform(.80,1.08)+22; dp=drop*(1.05-abs(uc)*.55)*rnd.uniform(.85,1.2)
        P0=np.array([bx+uc*half,by]); P3=np.array([bx+sd*far,by+dp]); T0=np.array([uc*1.1,1.0]); T3=np.array([sd*1.0,.12+.35*(1-abs(uc))]); L=np.hypot(*(P3-P0))
        t=np.linspace(0,1,34); C=np.outer((1-t)**3,P0)+np.outer(3*(1-t)**2*t,P0+T0*L*.26)+np.outer(3*(1-t)*t*t,P3-T3*L*.40)+np.outer(t**3,P3)
        C[:,1]+=np.sin(t*np.pi*2.2+rnd.uniform(0,6))*3.2*t*(1-t)*2.6
        d=np.gradient(C,axis=0); d/=np.hypot(d[:,0],d[:,1])[:,None]; N=np.c_[d[:,1],-d[:,0]]
        r=sh*(1.18*(1-t)**.85*(1+.18*np.sin(t*7+i))+.012); r[-1]=.15; out.append((Q(12),C,N,r))
        for _ in range(2 if abs(uc)>.2 else 1):   # rootlets
            a=int(rnd.integers(10,22)); s2=rnd.choice([-1,1]); LL=rnd.uniform(24,58); D=d[a]*.8+N[a]*s2*.55; tt=np.linspace(0,1,14); E=C[a]+np.outer(tt,D*LL)+np.c_[np.zeros(14),(tt**2)*LL*.22]; d2=np.gradient(E,axis=0); d2/=np.hypot(d2[:,0],d2[:,1])[:,None]; out.append((Q(4),E,np.c_[d2[:,1],-d2[:,0]],r[a]*.52*(1-tt)**.9+.12))
    return out
# ---------- leaves
def leaf_shape(L,W,tip=.5,fat=.60,shift=-.06):
    """botanical outline: returns path halves (upper, lower, whole) around the x axis, base at -L/2"""
    q=skia.Path(); a=L/2
    up=[(-a,0),(-a*.70,-W*.20),(-a*.44,-W*.50),(-a*.02+shift*L,-W*.50),(a*.44,-W*.50),(a*.72,-W*.17),(a,0)]
    def half(s):
        p=skia.Path(); p.moveTo(-a,0); p.cubicTo(up[1][0],s*up[1][1],up[2][0],s*up[2][1],up[3][0],s*up[3][1]); p.cubicTo(up[4][0],s*up[4][1],up[5][0],s*up[5][1],a,0); p.close(); return p
    w=skia.Path(); w.moveTo(-a,0); w.cubicTo(up[1][0],up[1][1],up[2][0],up[2][1],up[3][0],up[3][1]); w.cubicTo(up[4][0],up[4][1],up[5][0],up[5][1],a,0); w.cubicTo(up[5][0],-up[5][1],up[4][0],-up[4][1],up[3][0],-up[3][1]); w.cubicTo(up[2][0],-up[2][1],up[1][0],-up[1][1],-a,0); w.close()
    return half(1),half(-1),w
def half_width(x,L,W):  # approx half width at x for veins
    t=(x+L/2)/L; return W/2*math.sin(math.pi*min(1,max(0,t))**.86)**.92
def draw_leaf(c,x,y,ang,L,W,col,text=None,font=None,em=None,ink_c='#FBF5E6',edge=None,ew=.28,vein=None,shadow=('#2a2014',.22,1.1),sheen=.13,stem=None,feats=(),blank=False,veins=8,var=None):
    c.save(); c.translate(x,y); deg=math.degrees(ang); c.rotate(deg); A,B,Wh=leaf_shape(L,W)
    ca,sa=math.cos(ang),math.sin(ang)
    if shadow:
        o=shadow[2]; c.save(); c.translate(o*ca+o*1.1*sa,-o*sa+o*1.1*ca); c.drawPath(Wh,fill(shadow[0],shadow[1])); c.restore()
    lt=mix(col,'#ffffff',sheen); dk=mix(col,'#07130d',.26)
    lit_up = (sa*LIGHT[0]*-1*-1 + 0) # placeholder
    # which half faces the light: normal of upper half is (sin a, -cos a)
    up=(sa*LIGHT[0]-ca*LIGHT[1])>0
    ga=lin((-L/2,0),(L/2,0),[dk,col,lt],[0,.45,1]); gb=lin((-L/2,0),(L/2,0),[mix(dk,'#07130d',.18),mix(col,'#07130d',.14),mix(col,'#ffffff',.04)],[0,.5,1])
    c.drawPath(Wh,fill(col,1,gb)); c.drawPath(A if up else B,fill(col,1,ga))
    vc=vein or mix(col,'#ffffff',.42)
    for i in range(1,veins+1):
        x0=-L/2+L*(.10+.78*(i-.5)/veins); hw=half_width(x0+L*.07,L,W)*.90
        for s in(-1,1):
            v=skia.Path(); v.moveTo(x0,0); v.quadTo(x0+L*.035,s*hw*.55,x0+L*.095,s*hw); c.drawPath(v,stroke(vc,.13,.42))
    m=skia.Path(); m.moveTo(-L/2,0); m.lineTo(L*.47,0); 
    if blank or not text: c.drawPath(m,stroke(vc,.26,.75))
    else:
        for a_,b_ in((-L/2,-L*.36),(L*.36,L*.47)):
            m=skia.Path(); m.moveTo(a_,0); m.lineTo(b_,0); c.drawPath(m,stroke(vc,.26,.75))
    if edge: c.drawPath(Wh,stroke(edge,ew))
    if text:
        if ca<0: c.rotate(180)
        b=ink(text,font,feats,var); 
        sg=-1 if ca<0 else 1
        c.drawPath(text_path(text,font,size=em,cx=-sg*L*.012,cy=0,feats=feats,var=var),fill(ink_c))
    c.restore()
def scallop(cx,cy,r,n=12,depth=.10,rot=0):
    """lobed medallion outline"""
    p=skia.Path(); 
    for i in range(n):
        a0=rot+2*math.pi*i/n; a1=rot+2*math.pi*(i+1)/n; ri=r*(1-depth); P0=(cx+ri*math.cos(a0),cy+ri*math.sin(a0)); P1=(cx+ri*math.cos(a1),cy+ri*math.sin(a1)); am=(a0+a1)/2; k=r*(1+depth*.72)
        if i==0: p.moveTo(*P0)
        c1=(cx+k*math.cos(a0+(am-a0)*.35),cy+k*math.sin(a0+(am-a0)*.35)); c2=(cx+k*math.cos(a1-(a1-am)*.35),cy+k*math.sin(a1-(a1-am)*.35)); p.cubicTo(*c1,*c2,*P1)
    p.close(); return p
GOLD=['#7d5a1e','#c79a45','#f3dc9b','#b98a35','#8a6421']
def gold_shader(x,y,r,cols=GOLD): return lin((x-r,y-r),(x+r,y+r),cols,[0,.28,.5,.74,1])
