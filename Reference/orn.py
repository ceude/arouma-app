"""Vegetal ornament (rumi / palmette scrolls), rules, girih. All vector, mm."""
from treeart import *
def rumi(L,W,flip=1,curl=1.0):
    f=flip; p=skia.Path(); p.moveTo(0,0)
    p.cubicTo(.10*L,-.42*W*f,.34*L,-.74*W*f,.56*L,-.50*W*f); p.cubicTo(.70*L,-.34*W*f,.80*L,-.30*W*f,L,-.62*W*f*curl)
    p.cubicTo(1.02*L,-.10*W*f,.84*L,.20*W*f,.60*L,.26*W*f); p.cubicTo(.36*L,.32*W*f,.14*L,.20*W*f,0,0); p.close(); return p
def rumi_vein(L,W,flip=1):
    f=flip; p=skia.Path(); p.moveTo(.08*L,-.05*W*f); p.cubicTo(.24*L,-.30*W*f,.44*L,-.26*W*f,.56*L,-.10*W*f); p.cubicTo(.66*L,.02*W*f,.80*L,-.04*W*f,.90*L,-.24*W*f); return p
def petal(L,W):
    p=skia.Path(); p.moveTo(0,0); p.cubicTo(.18*L,-.62*W,.70*L,-.62*W,L,0); p.cubicTo(.70*L,.62*W,.18*L,.62*W,0,0); p.close(); return p
class Orn:
    def __init__(s,c,gold=GOLD,line='#3a2408',lw=.16,flat=None): s.c=c;s.g=gold;s.line=line;s.lw=lw;s.flat=flat
    def paint(s,path,cx,cy,r,col=None):
        c=s.c
        if s.flat: c.drawPath(path,fill(s.flat)); return
        c.drawPath(path,fill(col or s.g[1],1,None if col else lin((cx-r,cy-r),(cx+r,cy+r),s.g,[0,.28,.5,.74,1])))
        if s.lw: c.drawPath(path,stroke(s.line,s.lw,.75))
    def leaf(s,x,y,a,L,W,flip=1,col=None,vein=True):
        c=s.c; c.save(); c.translate(x,y); c.rotate(math.degrees(a)); s.paint(rumi(L,W,flip),L/2,0,L*.6,col)
        if vein and not s.flat: c.drawPath(rumi_vein(L,W,flip),stroke(s.line,s.lw*.9,.6))
        c.restore()
    def palmette(s,x,y,a,R,cols=None,n=3):
        c=s.c; c.save(); c.translate(x,y); c.rotate(math.degrees(a)); cols=cols or [None]*(n+1)
        for i in range(n,0,-1):
            for sg in(-1,1):
                c.save(); c.rotate(sg*(28+34*(i-1)+4)); q=petal(R*(1.0-.13*i),R*.40); s.paint(q,R*.4,0,R*.6,cols[i%len(cols)]); c.restore()
        q=petal(R*1.12,R*.46); s.paint(q,R*.5,0,R*.7,cols[0]); 
        q=petal(R*.62,R*.20); c.save(); c.translate(R*.16,0); s.paint(q,R*.3,0,R*.3,cols[1%len(cols)]); c.restore()
        c.drawCircle(0,0,R*.17,fill(s.flat or s.g[2])); 
        if not s.flat: c.drawCircle(0,0,R*.17,stroke(s.line,s.lw,.75))
        c.restore()
    def rosette(s,x,y,r,n=6,col='#f7efdc',core='#c9583b',rot=0):
        c=s.c
        for i in range(n):
            a=rot+2*math.pi*i/n; q=skia.Path(); m=skia.Matrix(); m.setTranslate(x,y); m.preRotate(math.degrees(a)); petal(r,r*.86).transform(m,q); c.drawPath(q,fill(s.flat or col)); 
            if not s.flat: c.drawPath(q,stroke(s.line,s.lw*.8,.7))
        c.drawCircle(x,y,r*.28,fill(s.flat or core)); 
        if not s.flat: c.drawCircle(x,y,r*.28,stroke(s.line,s.lw*.8,.7))
    def stem(s,pts,w0,w1=None):
        P=np.asarray(pts,float); d=np.gradient(P,axis=0); d/=np.hypot(d[:,0],d[:,1])[:,None]+1e-9; N=np.c_[-d[:,1],d[:,0]]; w=np.linspace(w0,w1 if w1 is not None else w0,len(P)); q=ribbon(P,N,np.zeros(len(P)),w); s.c.drawPath(q,fill(s.flat or s.g[1])); 
        if not s.flat and s.lw: s.c.drawPath(ribbon(P,N,w*.18,w*.32),fill(s.g[2],.9))
def spiral(x,y,r0,a0,turn,sgn,r1=.18,n=46):
    """from the rim point inward; returns pts, last tangent angle"""
    t=np.linspace(0,1,n); a=a0+sgn*turn*2*math.pi*t; r=r0*(1-(1-r1)*t**.9); P=np.c_[x+r*np.cos(a),y+r*np.sin(a)]; d=P[-1]-P[-3]; return P,math.atan2(d[1],d[0])
def scroll_band(o,L,H,cell=None,bloom=None,accent=None,phase=0):
    """horizontal band centred on y=0 from x=0..L, amplitude inside H; alternating spirals each ending in a palmette"""
    n=max(2,int(round(L/(cell or H*1.02)))); n+=n%2 if phase is None else 0; q=L/n; R=H*.345
    t=np.linspace(0,1,int(n*24)); X=t*L; Y=-H*.30*np.cos(np.pi*X/q+phase*np.pi)
    o.stem(np.c_[X,Y],H*.040)
    for i in range(n):
        sg=1 if (i+phase)%2==0 else -1; cx=(i+.5)*q; cy=0
        a0=-sg*math.pi/2 - 0  # start on the rim nearest to the wave crest
        x0=i*q; y0=-H*.30*math.cos(math.pi*i+phase*math.pi)
        # spiral offshoot
        P,ta=spiral(cx,cy,R,math.atan2(y0-cy,x0-cx)*0+ (math.pi+sg*.95 if True else 0),1.02,sg,r1=.36)
        lead=np.c_[np.linspace(x0+q*.02,P[0,0],10),np.linspace(y0,P[0,1],10)]
        o.stem(np.r_[lead,P],H*.040,H*.026)
        for k,(f,fl) in enumerate(((.20,-1),(.38,1),(.55,-1),(.72,1))):
            j=int(f*len(P)); d=P[j+1]-P[j]; a=math.atan2(d[1],d[0]); o.leaf(P[j,0],P[j,1],a-sg*fl*(-.62),H*(.205-.018*k),H*.115,flip=sg*fl,col=(accent if (accent and k==1) else None))
        o.palmette(P[-1,0],P[-1,1],ta,H*.165,cols=bloom)
        # wave leaves toward the edges
        xb=(i+.5)*q
        for dx,fl in((-.30,1),(.30,-1)): 
            xx=xb+dx*q; yy=-H*.30*math.cos(math.pi*xx/q+phase*math.pi); sl=math.atan(H*.30*math.pi/q*math.sin(math.pi*xx/q+phase*math.pi)); 
        o.leaf(i*q+q*.03,y0,sg*-.15+(-sg*.95),H*.20,H*.10,flip=sg)
def frame_bands(c,x,y,w,h,parts):
    """parts: list of (thickness, painter(c,x,y,w,h,t)) from outside inwards"""
    for t,pf in parts: pf(c,x,y,w,h,t); x+=t;y+=t;w-=2*t;h-=2*t
    return x,y,w,h
def ring(c,x,y,w,h,t,paint):
    p=skia.Path(); p.addRect(skia.Rect.MakeXYWH(x,y,w,h)); p.addRect(skia.Rect.MakeXYWH(x+t,y+t,w-2*t,h-2*t)); p.setFillType(skia.PathFillType.kEvenOdd); c.drawPath(p,paint)
def gold_ring(c,x,y,w,h,t,cols=GOLD,flat=None):
    """mitred gold rule: each side with its own gradient, so it reads as metal"""
    sides=[([(x,y),(x+w,y),(x+w-t,y+t),(x+t,y+t)],(x,y),(x+w,y)),([(x+w,y),(x+w,y+h),(x+w-t,y+h-t),(x+w-t,y+t)],(x,y),(x,y+h)),([(x+w,y+h),(x,y+h),(x+t,y+h-t),(x+w-t,y+h-t)],(x+w,y),(x,y)),([(x,y+h),(x,y),(x+t,y+t),(x+t,y+h-t)],(x,y+h),(x,y))]
    pos=[0,.12,.22,.38,.5,.63,.76,.88,1]; cc=[cols[1],cols[2],cols[1],cols[3],cols[2],cols[3],cols[1],cols[2],cols[3]]
    for q,a,b in sides: c.drawPath(poly(q),fill(cols[1]) if not flat else fill(flat)); (None if flat else c.drawPath(poly(q),fill(cols[1],1,lin(a,b,cc,pos))))
def girih(c,cx,cy,R,s,paint):
    """8-fold star-and-cross lattice clipped to a disc"""
    c.save(); q=skia.Path(); q.addCircle(cx,cy,R); c.clipPath(q,doAntiAlias=True); n=int(R/s)+2
    for i in range(-n,n+1):
        for j in range(-n,n+1):
            x=cx+i*s;y=cy+j*s; pts=[]
            for k in range(16): a=k*math.pi/8; r=s*.5/math.cos(math.pi/8)*1.0 if k%2 else s*.5*.7654*1.0; pts.append((x+r*math.cos(a+math.pi/8*0),y+r*math.sin(a)))
            pts=[]
            for k in range(8):
                a=k*math.pi/4; pts.append((x+s*.5*math.cos(a),y+s*.5*math.sin(a))); b=a+math.pi/8; r=s*.5*math.cos(math.pi/4)/math.cos(math.pi/8); pts.append((x+r*math.cos(b),y+r*math.sin(b)))
            c.drawPath(poly(pts),paint)
            for sx,sy in((1,1),(1,-1),(-1,1),(-1,-1)):
                k=s*.5*math.cos(math.pi/4)*math.cos(math.pi/4)/math.cos(math.pi/8)
    c.restore()
def arc(cx,cy,r0,r1,a0,a1,n=40):
    a=np.linspace(a0,a1,n); r=np.linspace(r0,r1,n); return np.c_[cx+r*np.cos(a),cy+r*np.sin(a)]
def rinceau(o,L,H,n=None,bloom=None,accent=None,start=1,w=.036,fl=None,flower=None,dens=1.0):
    """classical scroll: alternating semicircles carry the stem, each lobe winds inward to a palmette. x 0..L, centred y=0"""
    n=n or max(2,int(round(L/(H*.90)))); q=L/n; R=min(q/2,H*.455); kx=q/2/R
    c=o.c; c.save(); c.scale(kx,1) if abs(kx-1)>1e-3 else None; q=2*R; W=H*w
    for i in range(n):
        s=start*(1 if i%2==0 else -1); cx=(i+.5)*q  # s=1: stem passes over the top, winding clockwise on screen
        st=arc(cx,0,R,R,math.pi,math.pi+s*math.pi,30); o.stem(st,W*1.15)
    for i in range(n):
        s=start*(1 if i%2==0 else -1); cx=(i+.5)*q; tot=2*math.pi*.98
        sp=arc(cx,0,R,R*.44,0,s*tot,64); rr=np.linspace(0,1,64); o.stem(sp,W*1.1,W*.75)
        inn=arc(cx,0,R*.44,R*.10,s*tot,s*(tot+2.0),18)
        # leaves riding on the spiral: outside of the curl and inside, following the direction of growth
        for f,side,k,col in((.13,-1,.62,None),(.24,1,.50,accent),(.40,-1,.58,None),(.55,1,.46,None),(.70,-1,.46,accent),(.86,1,.36,None)):
            j=int(f*63); d=sp[min(63,j+1)]-sp[max(0,j-1)]; a=math.atan2(d[1],d[0]); o.leaf(sp[j,0],sp[j,1],a+side*s*.55,R*k*1.06,R*k*.56,flip=side*s,col=col)
        d=sp[-1]-sp[-3]; a=math.atan2(d[1],d[0]); 
        base=sp[-1]; tgt=np.array([cx,0]); a2=math.atan2(tgt[1]-base[1],tgt[0]-base[0])+s*.30
        o.stem(np.array([base*(1-t)+(base+np.array([math.cos(a2),math.sin(a2)])*R*.12)*t for t in np.linspace(0,1,6)]),W*.75); o.palmette(base[0]+math.cos(a2)*R*.12,base[1]+math.sin(a2)*R*.12,a2,R*.60,cols=(bloom[i%len(bloom)] if bloom else None))
    for i in range(n+1):  # spandrel sprays at every junction, on the empty side
        s=start*(1 if i%2==0 else -1); x=i*q
        for sg in(-1,1):
            yy=sg*H*.10; 
            for da,k in((-.62,.40),(.62,.40),(0,.52)): 
                a=sg*math.pi/2+da; 
                o.leaf(x+math.cos(a)*.6,yy*.0+sg*R*.10,a,R*k*1.45,R*k*.62,flip=(1 if da>0 else -1)*sg if da else sg,col=(accent if da==0 else None))
        o.c.drawCircle(x,0,R*.085,fill(o.flat or o.g[2])); 
        if not o.flat: o.c.drawCircle(x,0,R*.085,stroke(o.line,o.lw,.7))
    c.restore()
def corner_star(o,s,ground,ink_,bloom=('#f7efdc','#c9583b')):
    """square corner tile centred at 0 with side s: 8-fold star and rosette"""
    c=o.c; r=s*.47
    for rot in(0,math.pi/4): 
        q=poly([(r*math.cos(rot+k*math.pi/2+math.pi/4),r*math.sin(rot+k*math.pi/2+math.pi/4)) for k in range(4)]); c.drawPath(q,stroke(o.flat or o.g[1],s*.045)); 
        if not o.flat: c.drawPath(q,stroke(o.g[2],s*.014))
    for k in range(8): a=k*math.pi/4+math.pi/8; o.leaf(math.cos(a)*r*.18,math.sin(a)*r*.18,a,r*.58,r*.30,flip=1)
    o.rosette(0,0,r*.34,8,col=bloom[0],core=bloom[1])
def scroll_frame(c,x,y,w,h,t,ground,o,bloom=None,accent=None,corner=True,nx=None,ny=None):
    """four rinceau sides with mirrored growth from the middle, star corners"""
    if ground: ring(c,x,y,w,h,t,fill(ground))
    H=t*.94; Lx=w-2*t; Ly=h-2*t; ex=lambda L: max(2,2*int(round(L/(H*.90)/2)))
    for px,py,ang,L in((x+t,y+t/2,0,Lx),(x+w-t/2,y+t,90,Ly),(x+w-t,y+h-t/2,180,Lx),(x+t/2,y+h-t,270,Ly)):
        n=ex(L)//2
        for m in(0,1):
            c.save(); c.translate(px,py); c.rotate(ang)
            if m: c.translate(L,0); c.scale(-1,1)
            rinceau(o,L/2,H,n=n,bloom=bloom,accent=accent); c.restore()
    if corner:
        for cx,cy in((x+t/2,y+t/2),(x+w-t/2,y+t/2),(x+w-t/2,y+h-t/2),(x+t/2,y+h-t/2)):
            c.save(); c.translate(cx,cy); corner_star(o,t*.86,ground,None); c.restore()
