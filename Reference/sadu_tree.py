"""السدو, the lineage laid out in yarns and picks. Everything here is whole numbers: 1 column = one warp yarn (0.80 mm), 1 row = one pick (1.28 mm).
trunk stripe -> limb band -> father's patch standing on the band -> his sons, edge to edge, either side of a warp stripe."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from core import *; import json,time
TRK=os.environ.get('LANG_ART')=='tr'
PW,PH=.80,1.28; W_,H_=700,1000; NC,NR=875,782; BX,BY=20,16           # sheet in yarns and picks, and what is woven outside it
FN=F('ReemKufi.ttf'); VAR=(('wght',560),)
def rf(t):
    """Reem Kufi: plain heh / teh marbuta only on those letters"""
    r=tuple((i,i+1,1) for i,ch in enumerate(t) if ch in 'هة'); return (('cv01',r),) if r else ()
A0=ink('ا',FN,(),VAR).height()
class Cfg: alif=6.73; hoist=True       # hoist: crowded limbs may put every second household on a tall twig
def kids(p): return p.kids
if TRK: import sadu_latin as LT
for _a,_b in {'هلال':'Hilal','يزيد':'Yavuz','سامي':'Sami','سلمان':'Süleyman','وارف':'Vefa','أسامة':'Üsame','بندر':'Bülent','مطلق':'Mithat','معاذ':'Muaz','هاني':'Hanefi','ريان':'Reyhan','بسام':'Bahri','باسل':'Basri'}.items(): TR.setdefault(_a,_b)      # names that only the small test families draw
# ---------------------------------------------------------------- patches: stepped lozenges
KINDS=('leaf','g4','g3','g2','root')
HGT,TOOTH,TIP,RING,VM,K={},{},{},{},{},{}
FAM=int(os.environ.get('FAM_N') or 300)
CLEAR=(2,1); GAPV=1.28+.30      # framed plates, Latin letters: extra rows above and below; free height kept between letters and white line (a pick, and the stagger of the yarns)
def setz(z,ng=21,root_rows=33):
    """one size for the whole family: z=1 is the 300-name sheet, small families get larger patches, names and bands"""
    global SW,TG,STEM,GAPR,CH,CV,DEP,TH
    Cfg.z=z; big=z>=1.45; g=z**-.22                      # the older generations grow a little less than the leaves
    K.update(leaf=1.0*z,g4=1.0*z,g3=1.16*z*g,g2=1.45*z*g*g,root=1.0)
    ev=lambda v:int(round(v)); r1=2 if big else 1
    RING.update(leaf=r1,g4=2*r1,g3=2*r1,g2=3*r1 if not big else 5,root=5); VM.update(leaf=-.35*r1,g4=.3 if not TRK else .15,g3=.3,g2=.5,root=.5)
    need=dict(leaf=8,g4=8,g3=11,g2=13); HGT.update({k:ev(n*(K[k]/dict(leaf=1,g4=1,g3=1.16,g2=1.45)[k]))+2*RING[k] for k,n in need.items()}); HGT['root']=root_rows
    if TRK: HGT.update({k:HGT[k]+sum(CLEAR) for k in('g4','g3','g2')})   # dots and tails of the Latin letters keep a full dark row to the white line
    t=(2,3) if z<1.3 else (3,5) if z<1.9 else (4,6); TOOTH.update(leaf=t,g4=t,g3=t,g2=t if big else (2,3),root=(3,5)); TIP.update(leaf=1,g4=2,g3=2,g2=1,root=2)
    if big: TIP.update(leaf=2,g4=2,g3=2,g2=3)
    f=z**.75; SW=int(np.clip(round(105/ng),5,13)); STEM=2*round(2*f); TG=2; GAPR=1 if z<1.5 else 2; CH=ev(2.4*f); CV=ev(2*f); DEP=2*round(3*f); TH=[ev(v*f) for v in(8,7,6)]
    insets.cache_clear(); FIT.clear(); SCL.clear()
import functools
@functools.lru_cache(None)
def insets(kind,H=None):
    H=H or HGT[kind]; r,c=TOOTH[kind]; m=(H-1)/2; return [c*max(0,math.ceil((abs(i-m)-TIP[kind])/r)) for i in range(H)]
def nwalk(p):
    yield p
    for k in p.kids: yield from nwalk(k)
_prof={}
def profile(path,q=10):
    """left / right extent of a drawing for every 0.1 mm of height"""
    b=path.computeTightBounds(); x0=math.floor(b.left())-1; y0=math.floor(b.top())-1; w=int((b.width()+4)*q); h=int((b.height()+4)*q)
    s=skia.Surface(skia.ImageInfo.Make(w,h,skia.kGray_8_ColorType,skia.kOpaque_AlphaType)); c=s.getCanvas(); c.clear(skia.ColorBLACK); c.scale(q,q); c.translate(-x0,-y0); c.drawPath(path,skia.Paint(AntiAlias=False,Color=skia.ColorWHITE))
    m=s.makeImageSnapshot().toarray(colorType=skia.kGray_8_ColorType).reshape(h,w,-1)[...,0]>127; r=np.nonzero(m.any(1))[0]
    return y0+(r+.5)/q,x0+m[r].argmax(1)/q,x0+(w-m[r][:,::-1].argmax(1))/q
def name_path(t,kind,k=1.0,cx=0,cy=0):
    if TRK: return LT.path(t,K[kind]*k*Cfg.alif/6.73,cx,cy)
    return text_path(t,FN,size=Cfg.alif/A0*K[kind]*k,cx=cx,cy=cy,var=VAR,feats=rf(t))
FIT={}
def fit(t,kind,clr=.75,minl=None):
    """smallest even patch length (yarns) that holds the name with air all round; returns length and the seat (dx,dy) of the name"""
    q=(t,kind,Cfg.alif)
    if q in FIT: return FIT[q]
    clr={'leaf':.6,'g4':1.1,'g3':1.1,'g2':1.6}.get(kind,clr); tall=TRK and kind!='leaf'; vc=max(VM[kind],GAPV) if tall else VM[kind]; rv=max(clr*.7,GAPV) if tall else clr*.7; H=HGT[kind]; rg=RING[kind]; q0=list(insets(kind)); best=None; z=[max([q0[i+d] if 0<=i+d<H else 999 for d in range(-rg,rg+1)]) for i in range(H)]; ins=np.array([min(v,400) for v in z])*PW   # what the woven border leaves free, row by row
    if kind=='leaf': ins=np.array([min(max([q0[i+d] for d in range(-rg,rg+1) if 0<=i+d<H]),400) for i in range(H)])*PW
    for k in(1,.97,.94,.91,.88):
        p=name_path(t,kind,k); y,l,r=profile(p); dy0=float(np.clip(-.35*(y.min()+y.max()),-PH/2,PH/2)) if tall else 0     # a name with dots only sits half a pick lower
        for dy in np.arange(-3,3.01,.1):
            yy=y+dy+H*PH/2; 
            if yy.min()<rg*PH+vc or yy.max()>(H-rg)*PH-vc: continue
            def need(e):   # inset seen by a point: the worst of the rows within the clearance
                l0=0 if kind=='leaf' else rg; a,b,m=[np.clip(((yy+d)/PH).astype(int),l0,H-1-l0) for d in(-rv,rv,0)]; return (e+np.maximum(np.maximum(ins[a],ins[b]),ins[m])).max()
            R,Lq=need(r),need(-l); L=R+Lq+2*(rg*PW+clr); c=(L+.35*abs(dy-dy0),L,-(R-Lq)/2,dy,k)
            if best is None or c<best: best=c
        if best: break
    assert best,(t,kind,'name is too tall')
    L=2*math.ceil(best[1]/PW/2); L=max(L,2*round((minl or dict(leaf=28,g4=32,g3=44,g2=60,root=0)[kind]*K[kind]/dict(leaf=1,g4=1,g3=1.16,g2=1.45,root=1)[kind])/2)); FIT[q]=(L,best[2],best[3]); SCL[t,kind]=best[4]; return FIT[q]
SCL={}
class Patch:
    __slots__=('p','kind','son','c0','r0','L','H','dx','dy')
    def __init__(s,p,kind,son,c0,r0,L,H,dx=0,dy=0): s.p=p;s.kind=kind;s.son=son;s.c0=c0;s.r0=r0;s.L=L;s.H=H;s.dx=dx;s.dy=dy
    def rows(s):
        for i,q in enumerate(insets(s.kind,s.H)): yield s.r0+i,s.c0+q,s.c0+s.L-q
    def centre(s): return (s.c0+s.L/2)*PW,(s.r0+s.H/2)*PH
    def path(s,g=0.0):
        """outline in mm, grown by g"""
        o=skia.OpBuilder()
        for r,a,b in s.rows(): o.add(skia.Path().addRect(skia.Rect.MakeLTRB(a*PW-g,r*PH-g if g>0 else r*PH-.01,b*PW+g,(r+1)*PH+(g if g>0 else .01))),skia.PathOp.kUnion_PathOp)
        return o.resolve()
# ---------------------------------------------------------------- one household: father below, sons in pairs, odd one on top
def unit(u):
    """patches in outward columns relative to the stem's first column, rows relative to the top of the band (row -1 touches it)"""
    out=[]; k='g4' if u.kids else 'leaf'; L,_,_=fit(u.name,k); H=HGT[k]; out.append((u,k,STEM//2-L//2,-H,L,H)); y=-H; S=u.kids; n=len(S); h=HGT['leaf']
    for i in range(n//2):
        y-=GAPR+h; a,b=S[2*i],S[2*i+1]; la,lb=fit(a.name,'leaf')[0],fit(b.name,'leaf')[0]; out.append((a,'leaf','R',y,la,h)); out.append((b,'leaf','L',y,lb,h))
    if n%2: y-=GAPR+h; a=S[-1]; la=fit(a.name,'leaf')[0]; out.append((a,'leaf',STEM//2-la//2,y,la,h))
    return out,y
def place_unit(u,sg):
    c,y=unit(u); o=[]
    for (p,k,x,r,L,H) in c:
        if x=='R': x=STEM if sg>0 else -L
        elif x=='L': x=-L if sg>0 else STEM
        o.append((p,k,x,r,L,H))
    return o,y
OFFR=400
class Limb: pass
def build(g,son,sg,ex,st,lead,ho=None):
    """limb in outward columns u (0 = first column beyond the trunk) and rows relative to its departure"""
    M=Limb(); M.twig=[]; M.g=g; M.son=son; M.sg=sg; n=len(g.kids); L,_,_=fit(g.name,'g3'); H=HGT['g3']; seq=g.kids[::-1] if sg>0 else g.kids
    if (n and not any(u.kids for u in g.kids)) or (n==0 and len(ex)): return bouquet(M,ex,st,lead,L,H)
    T0=-DEP; t0=thick(n); M.pat=[(g,'g3',lead,T0+t0//2-H//2-(1 if t0%2==0 else 0)*0,L,H)]; prof=np.zeros(OFFR*2,int); _addp(prof,M.pat[0]); M.lev=[(lead+L-8 if n else lead+L//2,T0,t0)]; M.stem=[]; T=T0; prev=lead+L-9
    for j,u in enumerate(seq):
        h_=ho[j] if ho else 0; cs,top=place_unit(u,sg); cs=[(p,k,x,r-h_,l_,h) for p,k,x,r,l_,h in cs]; top-=h_; T-=st[j]; lp=np.full(OFFR*2,10**6); base=cs[0]
        for p,k,x,r,l_,h in cs:
            for i,q in enumerate(insets(k,h)): lp[OFFR+T+r+i]=min(lp[OFFR+T+r+i],x+q)
        if h_: lp[OFFR+T-h_:OFFR+T]=np.minimum(lp[OFFR+T-h_:OFFR+T],0)
        nd=int(np.max(prof-lp))+CH if (lp<10**5).any() else 0; run=3*math.ceil(st[j]/2); ins=max(insets(base[1],base[5])); half=STEM//2+2 if h_ else base[4]//2-ins
        uc=max(nd,prev+run+half-STEM//2)+ex[j]; M.lev.append((uc+STEM//2-half,T,thick(n-j-1) if j<n-1 else thick(0))); prev=uc+STEM//2+half; M.lev[-1]=M.lev[-1]+(prev,)
        for p,k,x,r,l_,h in cs: q=(p,k,uc+x,T+r,l_,h); M.pat.append(q); _addp(prof,q)
        if h_: M.twig.append((uc,T-h_,T)); prof[OFFR+T-h_-CV:OFFR+T]=np.maximum(prof[OFFR+T-h_-CV:OFFR+T],uc+STEM)
        if u.kids: M.stem.append((u,uc,T+cs[-1][3]+cs[-1][5] if len(u.kids)%2 else T+top+HGT['leaf']//2-1,T-h_-HGT['g4']))
    M.far=max(x+l_ for p,k,x,r,l_,h in M.pat); M.end=prev; return M
def bouquet(M,ex,st,lead,L,H):
    """a grandson whose sons have no sons yet: his patch sits on the end of the band and his sons stand round one warp stripe above it"""
    g,sg=M.g,M.sg; t0=TH[0]; T0=-DEP-2*(st[0]//2); r_=2*(st[0]//2); h=HGT['leaf']; S=g.kids; n=len(S); r=T0+t0//2-H//2; y=r; K2=[]
    for i in range(n//2):
        y-=GAPR+h; a,b=S[2*i],S[2*i+1]; K2+=[(a,'R',y),(b,'L',y)]
    if n%2: y-=GAPR+h; K2.append((S[-1],'C',y))
    la=lambda p: fit(p.name,'leaf')[0]
    inner=max([la(p) for p,q,_ in K2 if (q=='L')==(sg>0) and q!='C']+[L//2-STEM//2,max([la(p)//2-STEM//2 for p,q,_ in K2 if q=='C'] or [0])])
    uc=max(lead-SW+max(CH,3)+inner,lead+L//2-STEM//2)+ex[0];  M.pat=[(g,'g3',uc+STEM//2-L//2,r,L,H)]
    for p,q,yy in K2:
        l_=la(p); x=STEM//2-l_//2 if q=='C' else (STEM if (q=='R')==(sg>0) else -l_); M.pat.append((p,'leaf',uc+x,yy,l_,h))
    M.lev=[(lead,-DEP,t0),(uc+STEM//2-L//4,T0,t0,uc+STEM//2)]; M.end=uc+STEM//2; M.stem=[(g,uc,y+(h if n%2 else h//2-1),r)] if n else []; M.far=max(q[2]+q[4] for q in M.pat); return M
def thick(n): return TH[0] if n>=4 else TH[1] if n>=2 else TH[2]
def _addp(prof,q):
    p,k,x,r,l_,h=q
    z=x+l_-np.array(insets(k,h))
    for d in range(-CV,CV+1): j=OFFR+r+d; np.maximum(prof[j:j+h],z,out=prof[j:j+h])
def band_cells(M):
    """per outward column: first row and last row (excl.) of the band"""
    lev=M.lev; top={}; u=0; T=0; n=0; t=lev[0][2]
    # departure: steps of 3 yarns x 2 picks up to the first level
    y=0; seq=[]
    c=0
    while y>lev[0][1]:
        y-=2
        for _ in range(3): top[c]=(max(y,lev[0][1]),t); c+=1
    y=lev[0][1]; end=M.end if len(lev)>1 else lev[0][0]
    for j in range(1,len(lev)):
        a,T2,t2,b=lev[j]; steps=math.ceil((y-T2)/2); a=max(a,c+3*steps); run=a-c; z=y      # the rise is spread over the whole run, three yarns to every two picks
        for q in range(steps):
            s=c+max(0,int(round((run-3*(steps-q))/(steps-q+1)))) if q<steps else c
            while c<s: top[c]=(z,t); c+=1
            z=max(z-2,T2)
            for _ in range(3): top[c]=(z,t2 if q>=steps//2 else t); c+=1
            run=a-c
        while c<b: top[c]=(T2,t2); c+=1
        y=T2; t=t2
    while c<end: top[c]=(y,t); c+=1
    return top
def outline(M):
    """border cells of everything in the limb, in (u,row)"""
    P=[]
    for p,k,x,r,l_,h in M.pat:
        q=insets(k,h)
        for i,z in enumerate(q):
            P+=[(x+z,r+i),(x+l_-1-z,r+i)]
            if i in(0,h-1) or True: P+=[(v,r+i) for v in range(x+z,x+l_-z,2)] if i in(0,h-1) else []
    for u,(y,t) in band_cells(M).items(): P+=[(u,y),(u,y+t-1)]
    for u,a,b in M.twig: P+=[(u+d,r) for r in range(a,b) for d in(0,STEM-1)]
    return np.array(P)
class Side:
    """occupied cloth on one side of the trunk; cells (row, col) on the sheet"""
    def __init__(s): s.occ=np.zeros((NR+2*OFFR,NC),bool)
def fill_occ(occ,inner,sg,M,yb):
    cv,ch=CV,CH
    def put(r,a,b):
        if sg>0: x1,x2=inner+a-ch,inner+b+ch
        else: x1,x2=inner-b-ch,inner-a+ch
        occ[OFFR+r-cv:OFFR+r+cv+1,max(0,x1):min(NC,x2)]=True
    for p,k,x,r,l_,h in M.pat:
        for i,z in enumerate(insets(k,h)): put(yb+r+i,x+z,x+l_-z)
    for u,(y,t) in band_cells(M).items():
        for q in range(t): put(yb+y+q,u,u+1)
    for u,a,b in M.twig:
        for r in range(a,b): put(yb+r,u,u+STEM)
def lowest(occ,P,inner,sg,start,lim=520):
    c=inner+P[:,0] if sg>0 else inner-1-P[:,0]; ok=(c>=0)&(c<NC); c=c[ok]; r=P[:,1][ok]+OFFR
    for d in range(lim):
        if not occ[r+start-d,c].any(): return start-d
    return None
setz(1.0)
_ord={}
def order(R):
    """sons from right to left on the trunk: in order of birth, unless one side would carry far more than the other (small families)"""
    n=len(R.kids)
    if FAM>200 or n<2 or n>6: return list(range(n))
    if id(R) in _ord: return _ord[id(R)]
    import itertools
    rows=lambda k:(k+1)//2; L=[sum(2+(rows(len(g.kids)) if not any(u.kids for u in g.kids) else 2+max(rows(len(u.kids)) for u in g.kids)+.5*len(g.kids)) for g in s.kids)+1.5 for s in R.kids]; best=None
    for q in itertools.permutations(range(n)):
        r=sum(L[i] for i in q[:n//2]); l=sum(L[i] for i in q[n-n//2:]); m=L[q[n//2]] if n%2 else 0; inv=sum(q[i]>q[j] for i in range(n) for j in range(i+1,n)); c=(max(r,l)+.6*m)*1.0+abs(r-l)*.6+.35*inv+.3*q[0]
        if best is None or c<best[0]: best=(c,q)
    _ord[id(R)]=list(best[1]); return _ord[id(R)]
def slots(R,cx=437):
    """trunk: from right to left one stripe per son, inside it one strand per grandson. col ranges [a,b)"""
    n=sum(len(s.kids) for s in R.kids); T=n*SW+TG*(len(R.kids)-1); x=cx+T//2+T%2; S={}; G={}
    for s in [R.kids[i] for i in order(R)]:
        b=x
        for g in s.kids: G[g]=(x-SW,x); x-=SW
        S[s]=(x,b); x-=TG
    return S,G,T
def sides(R):
    """which son hangs on which side: right to left on the trunk, the middle one (odd number of sons) takes the crown"""
    n=len(R.kids); o=order(R); h=n//2; return o[:h],o[::-1][:h],(o[h] if n%2 else None)
def solve(R,yroot,reach,seed=0,K_=60,air=(0,0,0),obst=None,fixed=None,lead=None,crown=None):
    """returns limbs, son patches. yroot = first row of the root patch; air = extra rows left between limbs (right, left, crown)"""
    lead=lead or SW+3; rng=np.random.default_rng(seed); S,G,T=slots(R); sons=R.kids; EX={}; r_,l_,mid=sides(R)
    Rl=[(s,g) for s in r_ for g in sons[s].kids]; Ll=[(s,g) for s in l_ for g in sons[s].kids[::-1]]; Tr=[];Tl=[]
    if mid is not None: h2=(len(sons[mid].kids)+1)//2; Tr=[(mid,g) for g in sons[mid].kids[:h2]]; Tl=[(mid,g) for g in sons[mid].kids[h2:][::-1]]
    occ=np.zeros((NR+2*OFFR,NC),bool)
    if obst is not None: occ[OFFR:OFFR+NR]|=obst
    limbs=[]; sp=[]; H2=HGT['g2']; y={1:yroot-3,-1:yroot-3}; acc={1:0.0,-1:0.0}
    def son_patch(s,sg,yy):
        q=sons[s]; L,dx,dy=fit(q.name,'g2'); a,b=S[q]; c0=(a-1 if sg>0 else b+1-L) if sg else (a+b)//2-L//2
        z=Patch(q,'g2',s,c0,0,L,H2,dx,dy); rows=list(z.rows())
        while any(occ[OFFR+yy+r,a_:b_].any() for r,a_,b_ in rows): yy-=1
        z.r0=yy
        for r,a_,b_ in z.rows(): occ[OFFR+r-CV:OFFR+r+CV+1,a_-CH:b_+CH]=True
        sp.append(z); return z
    def run(lst,sg,cur0,ar):
        cur=cur0
        def gap():
            acc[sg]+=ar; v=int(acc[sg]); acc[sg]-=v; return v
        for s,g in lst:
            if s!=cur: cur=s; z=son_patch(s,sg,y[sg]-H2-(4 if y[sg]<yroot-3 else 2)-gap()); y[sg]=z.r0
            a,b=G[g]; inner=(a if sg>0 else b); n=len(g.kids); best=None; RT=(reach-inner if sg>0 else inner-(NC-reach))
            flat=not any(u.kids for u in g.kids); fx=fixed and str(g.id) in fixed
            if fx: cand=[fixed[str(g.id)]]
            elif flat and FAM<=120:                    # small families: limbs of alternating reach
                f0=build(g,s,sg,[0],[4],lead).far; k_=len([M_ for M_ in limbs if M_.sg==sg]); cand=[]
                for _ in range(max(6,K_//4)): fr=np.clip([.12,.82,.45,.95,.3,.7][(k_+(sg<0))%6]*(1.0 if n else .75)+rng.normal(0,.12),0,1); e_=int(max(0,RT-f0)*fr); cand.append(([e_],[int(np.clip(e_/9,2,16)+rng.integers(0,5))],None))
            else:
                cand=[([0]*n,[4]*n,None)]; smax=max(6,HGT['g4']-2) if FAM>120 else HGT['g4']; tight=n>1 and Cfg.hoist and build(g,s,sg,[0]*n,[6]*n,lead).far>RT
                for _ in range((K_ if not tight else 2*K_) if n else 0):
                    st=[int(v) for v in rng.integers(2,smax,n)]; e0=rng.random(); ex=[0]*n; ho=None
                    if tight: o_=int(rng.integers(0,2)); ho=[int(rng.integers(HGT['g4'],5*HGT['leaf'])) if (j+o_)%2 else 0 for j in range(n)]    # crowded limb: every second household stands on a tall twig
                    if e0<.75: tot=rng.random()*60*Cfg.z; ex=[int(v) for v in rng.dirichlet([.8]*n)*tot]
                    cand.append((ex,st,ho))
            for ex,st,ho in cand:
                M=build(g,s,sg,ex,st,lead,ho)
                if M.far>RT: 
                    if n==0 or M.far-RT>sum(ex): continue
                    over=M.far-RT; k=(sum(ex)-over)/max(1,sum(ex)); ex=[int(e*k) for e in ex]; M=build(g,s,sg,ex,st,lead,ho)
                    if M.far>RT: continue
                P=outline(M); yb=lowest(occ,P,inner,sg,y[sg]-2)
                if yb is None: continue
                sky=min(yb+q[3] for q in M.pat); sc=yb*1.0+.35*sky+.02*M.far+rng.normal(0,2.0)
                if best is None or sc>best[0]: best=(sc,M,yb,ex,st,ho)
            if best is None: return False
            _,M,yb,ex,st,ho=best; yb-=gap() if limbs and limbs[-1].sg==sg and limbs[-1].son==s else 0; yb=lowest(occ,outline(M),inner,sg,yb); M.yb=yb; M.inner=inner; EX[str(g.id)]=(ex,st,ho); limbs.append(M); fill_occ(occ,inner,sg,M,yb); y[sg]=yb
        return True
    if not run(Rl,1,None,air[0]) or not run(Ll,-1,None,air[1]): return None
    mr=(y[1],y[-1]); zr=None
    if mid is not None:
        z=son_patch(mid,0,min(y.values())-H2-5-int(air[2])); y[1]=y[-1]=z.r0; zr=z.r0
        if not run(Tr,1,mid,air[2]) or not run(Tl,-1,mid,air[2]): return None
    tR=min([M.yb+q[3] for M in limbs for q in M.pat if M.sg>0] or [999]); tL=min([M.yb+q[3] for M in limbs for q in M.pat if M.sg<0] or [999])
    return dict(limbs=limbs,sons=sp,S=S,G=G,T=T,top=min(tR,tL),tR=tR,tL=tL,ex=EX,mid=zr,ends=mr)
def patches(sol,R):
    out=list(sol['sons'])
    for M in sol['limbs']:
        for p,k,x,r,l_,h in M.pat: c0=M.inner+x if M.sg>0 else M.inner-x-l_; _,dx,dy=fit(p.name,k); out.append(Patch(p,k,M.son,c0,M.yb+r,l_,h,dx,dy))
    return out

# ---------------------------------------------------------------- the plan: largest patches that fit, then the spare height shared out between the limbs
def plan(R,reach,yroot,TOP,obst=None,budget=50,zs=None,root_rows=33,name=None,force=False):
    name=name or '_sadu_lay%s%s.json'%('_tr' if TRK else '','_f%d'%FAM if os.environ.get('FAM_N') else ''); fn=os.path.join(os.path.dirname(os.path.abspath(__file__)),name); ng=sum(len(s.kids) for s in R.kids)
    if os.path.exists(fn) and not force:
        d=json.load(open(fn))
        if [d['reach'],d['yroot'],d['top'],d['ng']]==[reach,yroot,TOP,ng]:
            setz(d['z'],ng,root_rows); q=solve(R,yroot,reach,fixed=d['ex'],air=d['air'])
            if q: q['air']=d['air']; q['z']=d['z']; return q
    zs=zs or ([.94,.93,.92,.9,.88] if FAM>200 and TRK else [1.04,1.03,1.02,1.0,.98] if FAM>200 else [1.6,1.5,1.4,1.3,1.2,1.1,1.0] if FAM>90 else [2.2,2.1,2.0,1.9,1.8,1.7,1.6,1.5,1.4,1.3]); best=None
    for z,Cfg.hoist in ([(z,False) for z in zs] if FAM>200 and not TRK else [])+[(z,True) for z in zs]:
        setz(z,ng,root_rows); t=time.time(); sd=0; cand=[]
        while time.time()-t<budget/len(zs):
            q=solve(R,yroot,reach,seed=sd,K_=40 if FAM>200 else 30); sd+=1
            if q: cand.append((q['top'],-abs(q['ends'][0]-q['ends'][1]),sd,q))
            if sd>=8 and not cand: break
        if not cand: print(z,'does not fit',flush=True); continue
        c=max(cand,key=lambda v:v[:3]); print(z,sd,c[:2],flush=True)
        if c[0]>=TOP: best=(z,c[3]); break
    assert best,'no layout'
    z,q=best; ex=q['ex']; ok=lambda v: v is not None and v['top']>=TOP; air=[0,0,0]; S_=lambda a: solve(R,yroot,reach,fixed=ex,air=a); a=0
    while True:
        a+=.5; t=[a,a,a]; v=S_(t)
        if not ok(v): break
        for _ in range(80):                            # both sides reach the crown together
            e=v['ends']; w=abs(e[0]-e[1])
            if w<=2: break
            i=0 if e[0]>e[1] else 1; t2=list(t); t2[i]+=.5; v2=S_(t2)
            if not ok(v2) or abs(v2['ends'][0]-v2['ends'][1])>=w: break
            t,v=t2,v2
        air,q=t,v
    for i in(0,1):                                     # and both halves of the crown end level
        for _ in range(60):
            t=list(air); t[i]+=.5; v=S_(t)
            if not ok(v) or (q['mid'] and v['mid']<q['mid']): break
            air,q=t,v
    q['air']=air; q['z']=z; json.dump(dict(z=z,reach=reach,yroot=yroot,top=TOP,ng=ng,ex=ex,air=air),open(fn,'w')); return q
