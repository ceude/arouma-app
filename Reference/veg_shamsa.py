"""Vegetal arabesque + interlace for the Shamsa, drawn as four hand-painting passes: M.mode = 'color' | 'foil' | 'text' | 'flow'."""
from treeart import *
from paint import flow_col
class M: mode='color'; r=random.Random(5)
NIGHT='#16233f'; LAPIS='#22457c'; LAPL='#3d68a3'; SKY='#b9cbd6'; IVORY='#f3e8d0'; PAPER='#f3e8d0'; WHITE='#f8f1e0'; RED='#a5432c'; INK='#1b1c2a'; OCH='#b9883c'; BROWN='#6d4a1c'
GOLD_G=GOLD_F=GOLD_L=None
def sweep(*a,**k): return None
def _mrot(c): m=c.getTotalMatrix(); return math.atan2(m.getSkewY(),m.getScaleX())
def put(c,p,col='#000000',gold=False,sh=None,w=None,a=1.0,txt=False,fl=None,jit=.035,cen=None,dab=0):
    """one call for every pass. fl: brush direction in local radians, or 'tan'/'rad' around cen"""
    j=M.r.uniform(-1,1); idr=M.r.random(); mode=M.mode
    if mode=='text':
        if txt and not gold: c.drawPath(p,stroke(col,w) if w else fill(col))
        return
    if txt and not gold: return
    if mode=='foil':
        if a<.55: return
        k='#ff0000' if gold else '#000000'; c.drawPath(p,stroke(k,w) if w else fill(k)); return      # red = gold that never wears: a dark speck beside a letter would read as a dot
    if mode=='flow':
        if a<.55: return
        if fl in('tan','rad'):
            n=48; o=math.pi/2 if fl=='tan' else 0; sh=skia.GradientShader.MakeSweep(cen[0],cen[1],[rgb(flow_col(2*math.pi*i/n+o,idr)) for i in range(n+1)]); q='#808080'
        else: q=flow_col((fl or 0)+_mrot(c),idr); sh=None
        pt=stroke(q,w,1,sh) if w else fill(q,1,sh); pt.setAntiAlias(False); c.drawPath(p,pt)
        if dab:   # broad grounds: loose overlapping brush directions instead of a lathe-turned circle
            R2=random.Random(int(idr*1e6)); b=p.getBounds(); c.save(); c.clipPath(p,skia.ClipOp.kIntersect,False)
            for _ in range(int(b.width()*b.height()/dab)):
                x,y=R2.uniform(b.left(),b.right()),R2.uniform(b.top(),b.bottom()); a_=(math.atan2(y-cen[1],x-cen[0])+math.pi/2 if cen else (fl or 0))+R2.gauss(0,.42); L=R2.uniform(5,12); pp=fill(flow_col(a_,idr)); pp.setAntiAlias(False)
                c.save(); c.translate(x,y); c.rotate(math.degrees(a_)); c.drawOval(skia.Rect.MakeLTRB(-L,-L*.42,L,L*.42),pp); c.restore()
            c.restore()
        return
    if gold: col=OCH
    col=mix(col,'#ffffff' if j>0 else '#0a1226',abs(j)*jit)
    c.drawPath(p,stroke(col,w,a) if w else fill(col,a))
def tr(p,x=0,y=0,rot=0,s=1,flip=False):
    m=skia.Matrix(); m.setTranslate(x,y)
    if rot: m.preRotate(rot)
    m.preScale(s,-s if flip else s); q=skia.Path(); p.transform(m,q); return q
def circ(x,y,r): p=skia.Path(); p.addCircle(x,y,r); return p
def bez(spec):
    p=skia.Path(); p.moveTo(*spec[0])
    for q in spec[1:]: p.cubicTo(*q)
    p.close(); return p
# --- motifs, unit length along +x, curling to +y (screen down)
RUMI=bez([(0,-.02),(.10,-.15,.30,-.26,.51,-.23),(.78,-.19,.99,.02,.97,.38),(.93,.20,.80,.07,.65,.07),(.55,.07,.54,.14,.57,.22),(.61,.35,.51,.49,.31,.47),(.42,.42,.44,.31,.35,.23),(.25,.15,.10,.08,0,.03)])
RUMI_V=[smooth([(.07,-.02),(.28,-.10),(.50,-.12),(.72,-.05),(.90,.16)]),smooth([(.20,-.01),(.38,.05),(.49,.18),(.47,.36)])]
BUD=bez([(0,0),(.12,-.22,.45,-.26,.66,-.12),(.80,-.04,.90,-.01,1,0),(.90,.01,.80,.04,.66,.12),(.45,.26,.12,.22,0,0)])
LOBE=bez([(0,0),(.02,-.20,.20,-.40,.46,-.36),(.64,-.33,.70,-.16,.58,-.10),(.52,-.07,.47,-.12,.49,-.17),(.38,-.17,.22,-.10,0,0)])   # curled side lobe of a palmette
def leafs(c,x,y,rot,s,flip=False,red=False,out=NIGHT,sh=None,kind='rumi',ow=.34,col=None):
    rot+=M.r.gauss(0,2.6); s*=1+M.r.gauss(0,.045); FA=math.radians(rot)
    p=tr(RUMI if kind=='rumi' else BUD,x,y,rot,s,flip); 
    if ow: put(c,p,out,w=ow*2,fl=FA)
    if col: put(c,p,col,fl=FA)
    else: put(c,p,gold=True,fl=FA)
    if kind=='rumi' and not col:
        for v in RUMI_V: put(c,tr(v,x,y,rot,s,flip),BROWN,w=max(.12,.017*s),a=.8)
    elif s>2.5: put(c,tr(smooth([(.1,0),(.4,0),(.8,0)]),x,y,rot,s,flip),BROWN,w=.13,a=.7)
def palmette(c,x,y,rot,s,out=NIGHT,sh=None,heart=RED,ow=.34):
    rot+=M.r.gauss(0,1.2); s*=1+M.r.gauss(0,.025)
    parts=[]
    for f in(False,True): parts+= [tr(LOBE,x,y,rot,s*1.05,f), tr(LOBE,x,y,rot+(-34 if not f else 34),s*.80,f)]
    cen=tr(BUD,x,y,rot,s*1.18); r=math.radians(rot)
    for p in parts+[cen]: put(c,p,out,w=ow*2)
    for p in parts+[cen]: put(c,p,gold=True,sh=sh or GOLD_F); put(c,p,BROWN,w=.13,a=.65)
    if heart: put(c,tr(BUD,x+math.cos(r)*s*.24,y+math.sin(r)*s*.24,rot,s*.62),heart); 
    put(c,circ(x,y,s*.13),out); put(c,circ(x,y,s*.085),gold=True,sh=GOLD_F)
def flower(c,x,y,r,rot=0,n=6,pet=WHITE,heart=RED,out=NIGHT):
    P=[]; rot+=M.r.gauss(0,7); r*=1+M.r.gauss(0,.05)
    for i in range(n):
        a=rot+360*i/n+M.r.gauss(0,2.5); P.append(tr(bez([(0,0),(.10,-.42,.62,-.62,.92,-.30),(.88,-.12,.86,-.05,1,0),(.86,.05,.88,.12,.92,.30),(.62,.62,.10,.42,0,0)]),x,y,a,r*(1+M.r.gauss(0,.04))))
    for p in P: put(c,p,out,w=.6)
    for p in P: put(c,p,pet); put(c,p,mix(pet,LAPIS,.55),w=.11,a=.8)
    put(c,circ(x,y,r*.33),gold=True,sh=GOLD_F); put(c,circ(x,y,r*.19),heart)
def stem(c,pts,w0=1.0,w1=.55,out=NIGHT,sh=None,ow=.32):
    P=np.asarray(pts,float); fa=math.atan2(P[-1][1]-P[0][1],P[-1][0]-P[0][0]); d=np.gradient(P,axis=0); d/=np.hypot(d[:,0],d[:,1])[:,None]+1e-9; N=np.c_[-d[:,1],d[:,0]]; w=np.linspace(w0,w1,len(P)); z=np.zeros(len(P))
    
    if ow: put(c,ribbon(P,N,z,w+2*ow),out,fl=fa)
    put(c,ribbon(P,N,z,w),gold=True,fl=fa); return P,d
def arc(cx,cy,R0,a0,sweep_,R1=None,n=60,p=1.0):
    t=np.linspace(0,1,n); R=R0+((R1 if R1 is not None else R0)-R0)*t**p; a=np.radians(a0+sweep_*t); return np.c_[cx+R*np.cos(a),cy+R*np.sin(a)]
def on(P,d,t): i=int(round(t*(len(P)-1))); return P[i],math.degrees(math.atan2(d[i][1],d[i][0]))
def scroll(c,pts,leaves,w0=1.0,w1=.5,end=('rumi',5,False),**k):
    """leaves: (t, side(+1 = right of travel / +y local), size, kind, turn)"""
    P,d=stem(c,pts,w0,w1,**k)
    for t,side,s,kind,turn in leaves:
        q,a=on(P,d,t)
        if kind=='flower': flower(c,*q,s)
        else: leafs(c,q[0],q[1],a+side*turn,s,flip=(side<0),kind=kind)
    if end:
        q,a=on(P,d,1)
        if end[0]=='flower': flower(c,*q,end[1])
        elif end[0]=='palmette': palmette(c,*q,a,end[1])
        else: leafs(c,q[0],q[1],a,end[1],flip=end[2],kind=end[0])
def mirrored(c,fn):
    """draw fn twice, second time mirrored on the y axis"""
    fn(c); c.save(); c.scale(-1,1); fn(c); c.restore()
# --- interlace on a ring or a line
def plait(c,xy,L,strands,A,k,w,out=NIGHT,shs=None,closed=True,gold=True,cols=None,n_per=26,ow=.32):
    """strands j: offset A*sin(2*pi*k*s/L + phase_j). xy(s,off)->point. Alternating over/under."""
    m=int(k*n_per); s=np.linspace(0,L,m+1); ph=[2*math.pi*j/strands for j in range(strands)]; off=lambda j,q: A*np.sin(2*math.pi*k*q/L+ph[j])
    def seg(j,a,b,n): q=np.linspace(a,b,n); P=xy(q,off(j,q)); return P
    def raw(p,colr,g,ww):
        if M.mode=='text': return
        if M.mode=='foil': q='#ffffff' if g else '#000000'
        elif M.mode=='flow': b_=p.getBounds(); q=flow_col(0,.5)
        else: q=OCH if g else colr
        c.drawPath(p,stroke(q,ww,cap='butt'))
    def drawseg(P,j,outline=True):
        p=smooth(P); g=gold is True or (gold and gold[j%len(gold)])
        if outline: raw(p,out,False,w+2*ow)
        raw(p,None if g else cols[j%len(cols)],g,w)
    for j in range(strands): drawseg(seg(j,0,L,m),j)
    cr=[]
    for a in range(strands):
        for b in range(a+1,strands):
            mid=(ph[a]+ph[b])/2; # sin(x+pa)=sin(x+pb) -> x = pi/2 - mid + n pi
            for n in range(-2,2*k+3):
                x=math.pi/2-mid+n*math.pi; q=x*L/(2*math.pi*k)
                if -1e-6<=q<L-1e-6: cr.append((q,a,b))
    cr.sort(); state={}; per=L/k
    half=per*.105 if strands>2 else per*.17
    for idx in range(strands): state[idx]=None
    # rule for a regular plait: at a crossing the strand that is moving outward goes over on the outer half, under on the inner half
    for q,a,b in cr:
        o=off(a,q); da=math.cos(2*math.pi*k*q/L+ph[a])
        if strands==2: n=round((q*2*math.pi*k/L)/math.pi); top=a if n%2==0 else b
        else:
            out_=a if da>0 else b; inn=b if da>0 else a; lvl=round((o/A)*2) if strands==4 else (1 if o>0 else -1)
            top=out_ if (o>1e-6 or (abs(o)<=1e-6 and round(q/per*4)%2==0)) else inn
            if strands==4 and abs(o)<=1e-6: top=inn
            elif strands==4: top=out_
        raw(smooth(seg(top,q-half,q+half,9)),out,False,w+2*ow); drawseg(seg(top,q-half*1.14,q+half*1.14,9),top,False)
def ring_xy(cx,cy,r): return lambda s,o: np.c_[cx+(r+o)*np.cos(-np.asarray(s)/r),cy+(r+o)*np.sin(-np.asarray(s)/r)]
def ring(c,cx,cy,r,w,col=None,gold=False,sh=None): put(c,circ(cx,cy,r),col or '#000000',gold=gold,sh=sh,w=w)

def frieze(c,xy,L,k,A,s_leaf=5,w=.8,fl=2.6,alt=(WHITE,),heart=RED,out=NIGHT,turns=1.42,ok=None,okl=lambda q:True):
    """classical rinceau: the stem swings over each hollow, a shoot completes the circle and spirals in to a flower. xy(s,o)->sheet"""
    n=int(round(2*k)); rho=L/n/2; sc=A/rho; hol=[(2*rho*(i+.5)+M.r.gauss(0,.12),1 if i%2==0 else -1) for i in range(n)]
    X=[];Y=[]
    for i in range(n):
        cx=2*rho*(i+.5); sg=1 if i%2==0 else -1; a=np.linspace(math.pi,0,19)[(0 if i==0 else 1):]; X+=list(cx+rho*np.cos(a)); Y+=list(sg*A*np.sin(a))
    todo=[]
    for i,(cx,sg) in enumerate(hol):
        t=np.linspace(0,1,64); a=-t*2*math.pi*turns; r=rho*(1-.86*t**.82)*(1+M.r.gauss(0,.012)); todo.append((cx,sg,cx+r*np.cos(a),sg*sc*r*np.sin(a)))
    for cx,sg,x,y in todo: stem(c,xy(x,y),w*.88,w*.5,out=out)
    stem(c,xy(np.array(X),np.array(Y)),w,w,out=out)
    for i,(cx,sg,x,y) in enumerate(todo):
        QP=xy(x,y); qd=np.gradient(QP,axis=0)
        for tt,sd,ls in((.13,1,1.0),(.30,1,.95),(.46,1,.82),(.63,1,.62)):
            q,an=on(QP,qd,tt); sd2=-sg*sd
            if okl(q): leafs(c,q[0],q[1],an+sd2*(-24),s_leaf*ls,flip=(sd2>0),out=out,ow=.26)
        # leaf in the outer corner between two swings
        P0=xy(np.array([cx-rho*.72,cx]),np.array([sg*A*.72,sg*A])); q=P0[0]; an=math.degrees(math.atan2(*(P0[1]-P0[0])[::-1]))
        if okl(q): leafs(c,q[0],q[1],an-sg*(-38),s_leaf*.85,flip=(sg<0),out=out,ow=.26)
        if fl and (ok is None or ok(QP[-1])): q,an=on(QP,qd,1); flower(c,q[0],q[1],fl,rot=an,n=6,pet=alt[i%len(alt)],heart=heart,out=out)
        elif fl and okl(QP[-1]): q,an=on(QP,qd,1); leafs(c,q[0],q[1],an,s_leaf*.62,kind='bud',out=out,ow=.26)

def marker(c,x,y,r):
    """gold verse-marker rosette with blue and red dots"""
    q=scallop(x,y,r,8,.13,rot=M.r.uniform(0,.2)); put(c,q,NIGHT,w=.9); put(c,q,gold=True); put(c,circ(x,y,r*.50),NIGHT,w=.22)
    for i in range(8): a=2*math.pi*(i+.5)/8; put(c,circ(x+r*.74*math.cos(a),y+r*.74*math.sin(a),r*.115),LAPIS if i%2 else RED)
    put(c,circ(x,y,r*.17),RED)
