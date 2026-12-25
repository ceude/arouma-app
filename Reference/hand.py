"""One drawing, four passes. Patches core fill/stroke in all drawing modules so existing code can be replayed as color / foil / flow / text."""
import sys; from tree_common import *; import core,treeart,orn,oak,tree_common,layout
from paint import *
M=dict(mode='color',ang=0.0,rid=.5)
GOLDS={g.lower() for g in GOLD}|{'#cda553','#d2ac5f','#e9cb84','#f0cf86','#c79a45','#b98a35','#f6dc9c','#8a6421','#7d5a1e','#d4ac5a'}
GFLAT='#b98a3a'
def hfill(c,a=1,shader=None):
    m=M['mode']; g=c.lower() in GOLDS
    if m=='color': return skia.Paint(AntiAlias=True,Color=rgb(GFLAT if g else c,a))
    if m=='foil': return skia.Paint(AntiAlias=True,Color=rgb('#ffffff' if g else '#000000',a if a>.5 or g else 0))
    if m=='relief': v=int(255*M.get('h',0)); return skia.Paint(AntiAlias=True,Color=skia.Color(v,v,v,255 if a>.45 else 0))
    if m=='flow': return skia.Paint(AntiAlias=True,Color=rgb(flow_col(M['ang'],M['rid']),1 if a>.45 else 0))
    return skia.Paint(Color=0)
def hstroke(c,w,a=1,shader=None,cap='round'):
    p=hfill(c,a); 
    if M['mode']=='flow': p=skia.Paint(Color=0)
    p.setStyle(skia.Paint.kStroke_Style); p.setStrokeWidth(w); p.setStrokeCap(skia.Paint.kRound_Cap if cap=='round' else skia.Paint.kButt_Cap); p.setStrokeJoin(skia.Paint.kRound_Join); return p
for mod in(core,layout,treeart,orn,oak,tree_common): mod.fill=hfill; mod.stroke=hstroke
fill,stroke=hfill,hstroke
def seth(h): M['h']=h
def setdir(a,r=None): M['ang']=a; M['rid']=random.random() if r is None else r
def letter(c,path,col,gold=False):
    if gold:
        if M['mode'] in('color','foil'): c.drawPath(path,hfill('#c79a45') if M['mode']=='color' else skia.Paint(AntiAlias=True,Color=rgb('#ff0000')))   # red marks lettering: no wear there
    elif M['mode']=='text': c.drawPath(path,skia.Paint(AntiAlias=True,Color=rgb(col)))
def warp(path,fn):
    q=skia.Path(); 
    for verb,pts in path:
        P=[fn(p.x(),p.y()) for p in pts]
        if verb==skia.Path.kMove_Verb: q.moveTo(*P[0])
        elif verb==skia.Path.kLine_Verb: q.lineTo(*P[1])
        elif verb==skia.Path.kQuad_Verb: q.quadTo(*P[1],*P[2])
        elif verb==skia.Path.kCubic_Verb: q.cubicTo(*P[1],*P[2],*P[3])
        elif verb==skia.Path.kConic_Verb: q.quadTo(*P[1],*P[2])
        elif verb==skia.Path.kClose_Verb: q.close()
    q.setFillType(path.getFillType()); return q
def bender(k): return lambda x,y:(x-k*2*x*y*.9,y+k*(x*x)-k*0)   # gentle arc along the axis
import functools as _ft
from core import _LAT
def _pts(path): return np.array([[p.x(),p.y()] for _,ps in path for p in ps])
def seat(t,L,W,lim=.92):
    """every stroke and dot of a name sits inside its leaf: smallest shrink + nudge that fits"""
    P=_pts(t)
    for sc in np.arange(1,.70,-.02):
        for dx in sorted(np.linspace(-.09,.09,19)*L,key=abs):
            for dy in(0,.03*W,-.03*W,.07*W,-.07*W):
                X=P[:,0]*sc+dx; Y=P[:,1]*sc+dy
                if abs(X).max()<L*.47 and (abs(Y)<=np.array([half_width(x,L,W) for x in X])*lim if False else abs(Y)<=_hw(X,L,W)*lim).all():
                    m=skia.Matrix(); m.setTranslate(float(dx),float(dy)); m.preScale(float(sc),float(sc)); q=skia.Path(); t.transform(m,q); return q
    return t
def _hw(X,L,W):
    g=np.linspace(-L/2,L/2,121); return np.interp(X,g,_hwg(round(L,3),round(W,3)))
@_ft.lru_cache(2000)
def _hwg(L,W): return np.array([half_width(x,L,W) for x in np.linspace(-L/2,L/2,121)])
@_ft.lru_cache(4000)
def plate_scale(name,font,em,w,h,inset):
    """shrink factor that keeps a Latin name off the gold rim of its plate"""
    T=toranj(w-inset*h,h-inset*h); pm=skia.PathMeasure(T,False); ln=pm.getLength(); Q=np.array([(lambda a:(a[0].x(),a[0].y()))(pm.getPosTan(ln*i/400)) for i in range(400)]); u=Q[Q[:,1]<=0]; u=u[np.argsort(u[:,0])]; P=_pts(text_path(name,font,size=em,cx=0,cy=0))
    for sc in np.arange(1,.72,-.02):
        X=P[:,0]*sc; Y=P[:,1]*sc
        if (abs(Y)<=np.interp(X,u[:,0],-u[:,1],left=0,right=0)).all(): return float(sc)
    return .74
def hleaf(c,x,y,ang,L,W,col,name=None,font=None,em=None,ink_c='#f6ecd2',seed=0,dark=None,light=None,line=None,gold_edge=False,bend=None,veins=7,strokes=True,a=1.0,feats=()):
    """gouache leaf: flat body, dark wash on the shaded half, wet strokes along the veins, tahrir outline of uneven weight"""
    r=random.Random(seed*7919+13); dark=dark or mix(col,'#06120c',.42); light=light or mix(col,'#e9e2a8',.30); line=line or mix(col,'#050d08',.68)
    k=(r.uniform(-1,1)*.0022 if bend is None else bend)*34/L; b=bender(k); L*=r.uniform(.985,1.015); W*=r.uniform(.97,1.02); A,B,Wh=leaf_shape(L,W,shift=r.uniform(-.09,-.01))
    c.save(); c.translate(x,y); c.rotate(math.degrees(ang)); setdir(ang,r.random()); ca,sa=math.cos(ang),math.sin(ang); up=(sa*LIGHT[0]-ca*LIGHT[1])>0; lit,shd=(A,B) if up else (B,A); sg=-1 if up else 1
    c.drawPath(warp(Wh,b),fill(col,a)); 
    setdir(ang,r.random()); c.drawPath(warp(shd,b),fill(mix(col,dark,.50),a))
    if strokes and M['mode'] in('color',):
        for i in range(veins*2):
            for s in(-1,1):
                x0=-L/2+L*(.05+.80*(i+r.random()*.7)/(veins*2)); hw=half_width(x0+L*.08,L,W)*r.uniform(.70,.95); w=r.uniform(.35,1.0)*W/16; isl=(s==sg); q=skia.Path(); x1=x0+L*r.uniform(.07,.12)
                q.moveTo(x0,s*.15); q.quadTo(x0+L*.03-w,s*hw*.55,x1,s*hw); q.quadTo(x0+L*.03+w,s*hw*.5,x0+w*.8,s*.15); q.close(); c.drawPath(warp(q,b),fill(light if isl else dark,r.uniform(.10,.30)))
    if M['mode']=='color':
        for i in range(1,veins+1):
            x0=-L/2+L*(.09+.77*(i-.5)/veins)+r.uniform(-.3,.3); 
            for s in(-1,1): hw=half_width(x0+L*.07,L,W)*r.uniform(.74,.90); q=skia.Path(); q.moveTo(x0,0); q.quadTo(x0+L*.035,s*hw*.55,x0+L*.10,s*hw); c.drawPath(warp(q,b),stroke(light,r.uniform(.10,.17),.50))
        for a_,b_ in(((-L/2,L*.46),) if not name else((-L/2,-L*.34),(L*.34,L*.47))): q=skia.Path(); q.moveTo(a_,0); q.lineTo((a_+b_)/2,0); q.lineTo(b_,0); c.drawPath(warp(q,b),stroke(light,.30,.85))
    # uneven outline: difference of two slightly offset contours
    o=.10+r.random()*.10; q=skia.Op(warp(scale_about(Wh,0,0,1+.5/L,1+.62/W),b),place(warp(Wh,b),-o*(.6*ca+.7*sa),-o*(-.6*sa+.7*ca)),skia.PathOp.kDifference_PathOp)
    if q: c.drawPath(q,fill('#cda553' if gold_edge else line))
    if name:
        t=text_path(name,font,size=em,cx=0,cy=0,feats=feats)
        if ca<0: m=skia.Matrix(); m.setRotate(180); u=skia.Path(); t.transform(m,u); t=u
        t=seat(t,L,W); letter(c,warp(t,b),ink_c)
    c.restore()
def hcart(c,p,col,rim=.15,ink_c='#f8edcf',seed=0,line='#2a1608',inner=True,gold_text=False):
    r=random.Random(p.id*31+seed); w,h=p.meta['w'],p.r; T=toranj(w*r.uniform(.99,1.015),h*r.uniform(.985,1.015)); a=r.uniform(-.012,.012); m=skia.Matrix(); m.setTranslate(p.x,p.y); m.preRotate(math.degrees(a)); Q=lambda sx,sy:(lambda q:(scale_about(T,0,0,sx,sy).transform(m,q),q)[1])(skia.Path())
    setdir(0,r.random()); c.drawPath(Q(1+.45/w,1+.45/h),fill(line)); c.drawPath(Q(1,1),fill('#c79a45')); c.drawPath(Q(1-h*rim/w*1.05,1-rim*1.0),fill(line)); setdir(r.uniform(-.1,.1),r.random()); c.drawPath(Q(1-h*(rim+.035)/w,1-(rim+.035)),fill(col))
    if inner: c.drawPath(Q(1-h*(rim+.13)/w,1-(rim+.13)),stroke('#e9cb84',.20))
    letter(c,text_path(p.name,FN,size=p.meta['mem']*plate_scale(p.name,FN,p.meta['mem'],w,h,rim+.10),cx=p.x,cy=p.y,angle=math.degrees(a)),ink_c,gold_text)
class HOrn(Orn):
    """Orn with a human hand: jitter on every leaf and petal, flat colours"""
    def __init__(s,c,seed=1,**k): super().__init__(c,**k); s.r=random.Random(seed)
    def paint(s,path,cx,cy,r,col=None):
        s.c.drawPath(path,hfill(col or '#c79a45')); 
        if s.lw: s.c.drawPath(path,hstroke(s.line,s.lw*s.r.uniform(.7,1.5),.95))
    def leaf(s,x,y,a,L,W,flip=1,col=None,vein=True):
        r=s.r; setdir(a,r.random()); super().leaf(x+r.gauss(0,.012*L),y+r.gauss(0,.012*L),a+r.gauss(0,.06),L*r.gauss(1,.055),W*r.gauss(1,.07),flip,mix(col,'#ffffff' if r.random()<.5 else '#20301f',r.random()*.10) if col else None,vein)
    def palmette(s,x,y,a,R,cols=None,n=3): r=s.r; setdir(a,r.random()); super().palmette(x,y,a+r.gauss(0,.06),R*r.gauss(1,.04),cols,n)
def hwood(c,br,cols,strand=.6,seed=2,cracks=1.0,gold=None,gold_a=.9,bright=1.0,rough=.13,outline='#120a05'):
    """brush-drawn bark: random bundle widths, ink contour, broken strokes"""
    rnd=np.random.default_rng(seed); order=sorted(br,key=lambda b:(b[4].max()>0,b[3].max())); mode=M['mode']
    for p,C,N,r,tk,tu in order:
        n=len(C); t=np.linspace(0,1,n); env=np.sin(np.pi*t)**.7; big=r.max()>2.2; seg=max(1,min(14,n//5)) if big else 2; cut=np.linspace(0,n-1,seg+1).round().astype(int); ph=rnd.uniform(0,6.28,4)
        ow=.22+.16*np.sin(9*t+ph[2])+.10*np.sin(23*t+ph[3]); setdir(0,.3); c.drawPath(ribbon(C,N,np.zeros(n),2*(r+np.clip(ow,.08,1)*(1 if big else .7))),fill(outline))
        for a,b in zip(cut[:-1],cut[1:]): b2=min(n,b+2); i=(a+b)//2; d=C[min(n-1,i+1)]-C[max(0,i-1)]; setdir(math.atan2(d[1],d[0]),(p.meta['w8']*.137+.31*id(p)%7*.1)%1); c.drawPath(ribbon(C[a:b2],N[a:b2],np.zeros(b2-a),2*r[a:b2]),fill(cols[1]))
        if mode in('flow','text'): continue
        m=int(np.clip(2*np.median(r)/strand,3,110)); wd=rnd.gamma(2.2,1,m)+.25; ed=np.r_[0,np.cumsum(wd)]/wd.sum()*2-1
        for k in range(m):
            u=(ed[k]+ed[k+1])/2; uu=np.clip(u+env*(.06*np.sin(5*t+3*u+ph[0])+.03*np.sin(11*t-5*u+ph[1])),-.985,.985); dn=rnd.normal(0,rough)-(.26 if rnd.random()<.15 else 0); tw=(ed[k+1]-ed[k])*r*rnd.uniform(.85,1.25)*(1+.18*np.sin(13*t+rnd.uniform(0,6)))
            if big: s2=min(n-1,max(2,int(seg*1.7))); cu=np.unique(np.clip(np.linspace(0,n-1,s2+1)+np.r_[0,rnd.uniform(-.42,.42,s2-1)*(n-1)/s2,0],0,n-1).round().astype(int)); nz_=np.interp(np.linspace(0,1,len(cu)),np.linspace(0,1,5),rnd.normal(0,.035,5))
            else: cu=cut; nz_=rnd.normal(0,.03,len(cut))
            for z_,(a,b) in enumerate(zip(cu[:-1],cu[1:])):
                if big and rnd.random()<.03: continue
                b2=min(n,b+2); i=(a+b)//2; nn=N[i]*uu[i]; z=math.sqrt(max(0,1-uu[i]**2)); lam=max(0,nn[0]*LIGHT[0]+nn[1]*LIGHT[1]+z*LIGHT[2])
                if tk[i]>0: ug=np.clip(tu[i]+uu[i]*r[i]/40,-1,1); lg=max(0,ug*LIGHT[0]+math.sqrt(1-ug*ug)*LIGHT[2]*1.5); lam=lam*(1-tk[i]*.62)+lg*tk[i]*.62
                c.drawPath(ribbon(C[a:b2],N[a:b2],(uu*r)[a:b2],tw[a:b2]),fill(ramp(cols,.03+.88*lam**1.3*bright+dn+float(nz_[z_]))))
        if cracks and r.max()>2.4:
            L=np.r_[0,np.cumsum(np.hypot(*np.diff(C,axis=0).T))][-1]
            for _ in range(int(cracks*L*r.mean()/26)):
                u=rnd.uniform(-.93,.93); a=rnd.uniform(0,.88); b=min(1,a+rnd.uniform(10,55)/L); s=np.linspace(a,b,12); I=lambda q:np.interp(s,t,q); CC=np.c_[I(C[:,0]),I(C[:,1])]; NN=np.c_[I(N[:,0]),I(N[:,1])]; uu=u+I(env)*.06*np.sin(5*s+3*u+ph[0])+.014*np.sin(40*s+ph[2]); w=np.sin(np.pi*np.linspace(0,1,12)**.8)*rnd.uniform(.2,1.2)*min(1,I(r).mean()/14+.3); dk=rnd.random()<.72; c.drawPath(ribbon(CC,NN,uu*I(r),w),fill(cols[0] if dk else cols[-1],.92 if dk else .6))
        if p.meta['w8'] and gold:
            k=p.meta['w8']; m=max(1,k//2)
            for q in range(m): c.drawPath(ribbon(C,N,((q+.5)/m*2-1)*.86*r+env*.25*np.sin(8*t+q),np.full(n,.10 if big else .16)),fill(gold,gold_a))
def hrule(c,x,y,w,h,t,line='#3a2408',lw=.22):
    """hand-ruled gold band between two ink lines"""
    ring(c,x-lw,y-lw,w+2*lw,h+2*lw,t+2*lw,hfill(line)); ring(c,x,y,w,h,t,hfill('#c79a45'))
def bold(q,w):
    st=skia.Path(); skia.Paint(Style=skia.Paint.kStroke_Style,StrokeWidth=w,StrokeJoin=skia.Paint.kRound_Join).getFillPath(q,st); return skia.Op(q,st,skia.PathOp.kUnion_PathOp) or q
def headline(x,y,size,gap=.30,w=1.0,words=(('آل',()),('وارف',(('cv01',((3,4,5),)),)))):
    """words set by hand on one baseline: right to left, with a real word space"""
    NM=F('NewMadina.otf'); out=skia.Path(); cur=0
    for t,ft in words:
        p,adv,b=shape(t,NM,ft); m=skia.Matrix(); m.setScale(size,size); q=skia.Path(); p.transform(m,q); bb=q.computeTightBounds(); q.offset(cur-bb.right(),0); out.addPath(q); cur-=bb.width()+gap*size
    b=out.computeTightBounds(); out.offset(x-(b.left()+b.right())/2,y-(b.top()+b.bottom())/2); return bold(out,w)
def latecart(c,p,body,ink_c,rimc='#c79a45',line='#2a1608',band=None,rim=.15):
    """plate of someone who has passed away: its own ground colour; sons of the ancestor keep a coloured band"""
    r=random.Random(p.id*31); w,h=p.meta['w'],p.r; T=toranj(w,h); Q=lambda d:scale_about(T,p.x,p.y,1-d/w,1-d/h); setdir(0,r.random()); c.drawPath(Q(-.45),fill(line)); c.drawPath(Q(0),fill(rimc)); d=h*rim*.8; c.drawPath(Q(d),fill(line)); d+=.35
    if band: setdir(0,r.random()); c.drawPath(Q(d),fill(band)); d+=h*.10; c.drawPath(Q(d),fill(line)); d+=.3
    setdir(0,r.random()); c.drawPath(Q(d),fill(body)); letter(c,text_path(p.name,FN,size=p.meta['mem']*plate_scale(p.name,FN,p.meta['mem'],w,h,(d+(1.3 if band else .45))/h),cx=p.x,cy=p.y),ink_c)
def run(draw,W,H,k,out,paper,relief=False,**kw):
    def ps(mode):
        def f(c): M['mode']=mode; M['h']=0; random.seed(5); draw(c)
        return f
    b=float(os.environ.get('BLEED','0'))
    if b:
        g=draw
        def draw_b(c): c.save(); c.translate(b,b); g(c); c.restore()
        ps0=ps
        def ps(mode):
            def f(c): M['mode']=mode; M['h']=0; random.seed(5); draw_b(c)
            return f
    return paint_sheet({m:ps(m) for m in('color','foil','flow','text')+(('relief',) if relief else ())},W+2*b,H+2*b,k,out,paper=paper,bleed=b,**kw)
