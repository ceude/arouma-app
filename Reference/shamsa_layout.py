"""الشمسة: where every name stands. The rings are chosen from the size of the family (20 to 300 names), then one linear program places all of them,
so that every father stands over his own children. Angles are kept as a running coordinate u (degrees); TH(u) turns it into the sheet angle."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from treeart import *
from scipy.optimize import linprog
from scipy.sparse import lil_matrix
TRK=os.environ.get('LANG_ART')=='tr'; NFAM=os.environ.get('FAM_N','')
FN=F('Fondamento-Italic.ttf') if TRK else F('Amiri-Bold.ttf')
R,A=family(seed=7,target=300); D=math.degrees; RAD_=math.radians
LV={}
def _walk(p): LV.setdefault(p.gen,[]).append(p); [_walk(k) for k in p.kids]
_walk(R); G=max(LV); SONS=R.kids; NS=len(SONS); G3=LV[3]; OUT=LV[G]; FAM=[f for f in LV[G-1] if f.kids]
def house(p):
    while p.gen>2: p=p.parent
    return p
# ---- rings (mm). Fewer people: larger medallions, and the rim of woven bands grows to keep the disc full
r_c,s_R,r_s,r_b0,r_b1=({5:(38.,21.6,70.,96.,106.),4:(42.,27.,74.,105.,116.),3:(47.,33.,85.,122.,134.)}[NS])
_h=lambda p: text_path(p.name,FN,size=1.0).computeTightBounds()
HGT={p:_h(p).height() for p in A}; WID={p:_h(p).width() for p in A}
def need4(p):
    em=min(EM4*K4,(r4[3]-r4[0]-10.5)/WID[p]); return D(max(10.4,HGT[p]*em+2.5)/rm4)
def rings(two=False):
    """radii of every ring; two = the fifth generation in two staggered rows"""
    global r_a,TAGCAP,EMTAG,EMOUT,g_R,r_3,r_b,r4,r_e,r_l,KIND,ROWS,r_rim0,r_rim1,TWO,TAG_,EM4,rm4,rO,rO0,U_HI,U_LO,GMIN,DV,DU,WD
    r_a=r_b1+5.4; TAGCAP=8.4; EMTAG=8.9; EMOUT=(8.9,9.9)
    if G==5:
        if len(OUT)>90 or two: g_R,r_3,r_b=16.4,134.,157.2; r4=(163.,166.4,197.2,202.); r_e,r_l=205.,210.6; KIND='tag2'; ROWS=[(217.,220.6,250.4,257.),(252.4,259.,292.6,300.)]; r_rim0=302.
        else:
            g_R=min(23.,.40*2*math.pi*(r_a+28)/len(G3)); r_3=r_a+6.3+g_R; r_b=r_3+g_R+6.4; a=r_b+6; r4=(a,a+4.,a+38,a+44.); r_e=a+47; r_l=r_e+6.; b=r_l+6.6; KIND='tag1'; ROWS=[(b,b+4.6,291.,299.5)]; r_rim0=302.; TAGCAP=9.6; EMTAG=11.6; EMOUT=(13.0,13.0)
    else:
        r4=None; r_b=None; g_R=min(28.,.415*2*math.pi*(r_a+32)/len(G3)); r_3=r_a+6.6+g_R; r_e=r_3+g_R+4.; r_l=r_e+6.4; b=r_l+6.6
        if len(OUT)<=23: q=27.; KIND='med1'; ROWS=[(b+q,q)]; r_rim0=b+2*q+4.5
        else: q=min(22.,1300/len(OUT)*.62,(300-b-5.7)/3.72); KIND='med2'; ROWS=[(b+q,q),(b+q+1.72*q,q+1.2)]; r_rim0=b+q+1.72*q+q+1.2+4.5
    r_rim1=314.0
    TWO=KIND[-1]=='2'; TAG_=KIND[:3]=='tag'
    EM4=EMTAG*(.97 if TRK else 1)
    rm4=(r4[1]*.7+r4[2]*.3) if r4 else 0
    rO=(sum(ROWS[0][:4])/4 if TAG_ else ROWS[0][0]); rO0=ROWS[0][1] if TAG_ else rO         # where the outer ring is tightest
    if KIND=='tag2': U_HI,U_LO,GMIN,DV,DU=1.66,1.44,.27,5.0,.01
    elif KIND=='tag1': U_HI,U_LO,GMIN,DV,DU=D(24.5/rO0),D(15/rO0),1.0,D(13/rO),.1
    elif KIND=='med1': U_HI,U_LO,GMIN,DV,DU=D((2*ROWS[0][1]+5)/rO),D((2*ROWS[0][1]+1.6)/rO),.6,D(41/rO),.05
    else: U_HI,U_LO,GMIN,DV,DU=D((2*ROWS[0][1]+12)/2/rO),D((ROWS[0][1]*1.30)/rO),.8,D(13/rO),.05
    WD=2.0 if KIND=='tag2' else 0
rings()
K4=1.0
def solve(U,gmin,Dv,free=False):
    """U = pitch between brothers in the outer ring (degrees)"""
    mid=[p for g in range(3,G) for p in LV[g]]; IX={p:i for i,p in enumerate(mid)}; o=len(mid); I5={f:o+i for i,f in enumerate(FAM)}; o+=len(FAM); Id={s:o+i for i,s in enumerate(SONS)}; o+=NS; IS={s:o+i for i,s in enumerate(SONS)}; o+=NS   # Id: divider after house s; IS: the sons
    Aub=[];bub=[];cost={}; nv=[o]; STEP=360./NS
    def new(c): i=nv[0]; nv[0]+=1; cost[i]=c; return i
    def le(d,b): Aub.append(d); bub.append(b)
    def dev(expr,const,c,big=None):      # |expr+const| penalised
        t=new(c); le({**expr,t:-1},-const); le({**{k:-v for k,v in expr.items()},t:-1},const)
        if big is not None: le({t:1,big:-1},0)
    span=lambda f:(len(f.kids)-1)*U
    def add(*ds):
        r={}
        for d,s in ds:
            for k,v in d.items(): r[k]=r.get(k,0)+s*v
        return r
    def before(a,b,gap,wrap=0): le(add((a[0],1),(b[0],-1)),b[1]+wrap-a[1]-gap)      # a+gap <= b
    first=lambda f:({I5[f]:1},0.) if f in I5 else ({IX[f.kids[0]]:1},0.); last=lambda f:({I5[f]:1},span(f)) if f in I5 else ({IX[f.kids[-1]]:1},0.)
    me=lambda p:({IS[p]:1},0.) if p.gen==2 else ({IX[p]:1},0.); dv=lambda s:({Id[s]:1},0.)
    edge=U if TWO or TAG_ else U*.5      # half a cell beside a divider
    if not TWO: edge=U*.5
    nf=len(FAM); mean=(360-sum(span(f) for f in FAM)-nf*U)/nf
    for i,f in enumerate(FAM):
        g=FAM[(i+1)%nf]; w=360 if i==nf-1 else 0; sf,sg=house(f),house(g)
        if sf is sg and nf>1: before(last(f),first(g),U+gmin,w); dev(add((last(f)[0],-1),(first(g)[0],1)),w-span(f)-U-min(mean,gmin*1.8),.10)
    H=[s for s in SONS if any(house(f) is s for f in FAM)]
    for i,s in enumerate(SONS):          # the divider stands between the last child of one house and the first of the next, in every ring
        n=SONS[(i+1)%NS]; w=360 if i==NS-1 else 0; fs=[f for f in FAM if house(f) is s]; fn=[f for f in FAM if house(f) is n]
        if fs: before(last(fs[-1]),dv(s),edge+Dv/2)
        if fn: before(dv(s),first(fn[0]),edge+Dv/2,w)
        before(dv(s),dv(n),12.,w); 
        if G==5 and WD==0: a=[p for p in LV[4] if house(p) is s]; b=[p for p in LV[4] if house(p) is n]; before(me(a[-1]),dv(s),need4(a[-1])/2+.75) if a else 0; before(dv(s),me(b[0]),need4(b[0])/2+.75,w) if b else 0
        if WD and fs and fn: dev(add((first(fn[0])[0],1),(last(fs[-1])[0],-1)),w-last(fs[-1])[1]-2*edge-Dv,WD)      # keep the dividers equally narrow
    for i,s in enumerate(SONS):          # the sons stand at an even step; only a very lopsided family (free) may push them apart
        n=SONS[(i+1)%NS]; w=360 if i==NS-1 else 0; before(me(s),me(n),D((2*s_R+9)/r_s) if free else STEP-1e-6,w); dev(add((me(n)[0],1),(me(s)[0],-1)),w-STEP,3.0)
    bigs={}
    for lv in range(3,G):                # inner rings: room for each name, close to the middle of a man's own children
        P=LV[lv]; n=len(P); bigs[lv]=big=new({3:12,4:60}[lv]); need=(lambda p: D((2*g_R+1.7)/r_3)) if lv==3 else need4
        for i,p in enumerate(P):
            q=P[(i+1)%n]; w=360 if i==n-1 else 0; before(me(p),me(q),(need(p)+need(q))/2+(D(5/r_3) if lv==3 and p.parent is not q.parent else 0),w); dev(add((me(q)[0],1),(me(p)[0],-1)),w-360/n,.10 if lv==4 else .12); (before(me(p),me(q),(need(p)+need(q))/2+1.3,w) if lv==4 and house(p) is not house(q) else None)
            if p.kids: dev(add((me(p)[0],1),(first(p)[0],-.5),(last(p)[0],-.5)),me(p)[1]-.5*first(p)[1]-.5*last(p)[1],1.6 if lv==3 else 1.0,big)
    bigs[2]=big=new(6)
    for s in SONS: dev(add((me(s)[0],1),(first(s)[0],-.5),(last(s)[0],-.5)),me(s)[1]-.5*first(s)[1]-.5*last(s)[1],.6,big)
    def lane(fathers,gap):               # arcs of neighbouring fathers never touch: lo/hi hold a father and all his children
        E=[]
        for f in fathers:
            lo,hi=new(0),new(0); E.append((lo,hi))
            for q in(me(f),first(f)): le(add(({lo:1},1),(q[0],-1)),q[1])
            for q in(me(f),last(f)): le(add((q[0],1),({hi:1},-1)),-q[1])
        for i in range(len(E)): j=(i+1)%len(E); (len(E)>1) and le({E[i][1]:1,E[j][0]:-1},(360 if j==0 else 0)-gap)
    lane(FAM,D((3.0 if KIND=='tag2' else 6)/r_l)); lane(SONS,D(7/r_a))
    if G==5: lane([g for g in G3 if g.kids],D(4.5/r_b))
    N=nv[0]; M_=lil_matrix((len(Aub),N))
    for i,d in enumerate(Aub):
        for k,v in d.items(): M_[i,k]=v
    c=np.zeros(N)
    for k,v in cost.items(): c[k]=v
    E=lil_matrix((1,N)); E[0,IS[SONS[0]]]=1
    r=linprog(c,A_ub=M_.tocsr(),b_ub=bub,A_eq=E.tocsr(),b_eq=[0],bounds=[(-400,800)]*o+[(None,None)]*(N-o),method='highs')
    if not r.success: return None
    x=r.x; pos={p:x[i] for p,i in IX.items()}; pos.update({k:x[I5[f]]+j*U for f in FAM for j,k in enumerate(f.kids)}); m0=sum(x[IS[s]]-STEP*i for i,s in enumerate(SONS))/NS; pos.update({s:x[IS[s]] for s in SONS}); pos={p:v-m0 for p,v in pos.items()}
    return dict(pos=pos,ud={s:x[i]-m0 for s,i in Id.items()},U=U,cost=r.fun,big={k:round(x[v],2) for k,v in bigs.items()})
L=None; best=9e9
for two in(False,True):
    if two: rings(True)
    for K4,free,lo in [(k,fr,l) for l in((1.,.86) if TAG_ else (1.,.86,.74,.64)) for fr in(False,True) for k in((1.,.9,.8,.72) if G==5 else (1.,))]:
        for u_ in np.arange(U_HI,U_LO*lo-1e-9,-DU):      # as wide a cell as possible, as long as every father can stay with his children
            q=solve(float(u_),GMIN,DV,free)
            if q is None: continue
            v=q['cost']*(1+{'tag2':2.0,'tag1':1.2,'med1':.6,'med2':1.0}[KIND]*(U_HI-u_)/U_HI*3)
            if v<best: best,L=v,q
            if KIND=='tag2': break
        if L: L['mode']=(K4,free,lo); break
    if L: break
assert L,'no room'
U=L['U']; POS=L['pos']; SG=-1 if TRK else 1                  # Turkish readers go round the other way
A0=90-180/NS                                                  # a palm, not a name, stands on the vertical axis
TH=lambda u: (A0+u) if SG>0 else (180-A0-u)
ANG={p:TH(POS[p]) for p in POS}; DIV=[TH(L['ud'][s]) for s in SONS]
gap_=lambda a,b: abs((a-b+180)%360-180)
# which brother stands in the near row and which in the far one: strictly by turns along each house, starting so that the tall names get the wider far row
ROW={}
for s in SONS:
    K=[k for f in FAM if house(f) is s for k in f.kids]; sc=[sum(max(0,HGT[k]-1.12) for i,k in enumerate(K) if i%2==t) for t in(0,1)]; t=0 if sc[0]<=sc[1] else 1
    for i,k in enumerate(K): ROW[k]=0 if not TWO or i%2==t else 1          # 0 = near row
def half_angles(items,cap,gap_mm,r):
    """half width (degrees) of each cell of one row: up to its nearest neighbour, never past a divider"""
    out={}; Q=[(ANG[p],.5) for p in items]+[(b,1.) for b in DIV]
    for p in items: a=ANG[p]; out[p]=min(min([gap_(a,b)*k-(D(3/r) if k==1. else 0) for b,k in Q if b!=a]+[cap])-D(gap_mm/2/r),cap)
    return out
HW4={}
if G==5:       # every cell gets what its own name needs plus half of the free space on that side
    P=sorted(LV[4],key=lambda p:POS[p]); n=len(P); sl=[((POS[P[(i+1)%n]]-POS[P[i]])%360-(need4(P[i])+need4(P[(i+1)%n]))/2)/2 for i in range(n)]
    for i,p in enumerate(P): HW4[p]=min(need4(p)/2+min(sl[i],sl[i-1]),max(D(TAGCAP/rm4),need4(p)/2))-D(.75/rm4)
near=[k for k in OUT if ROW[k]==0]; far=[k for k in OUT if ROW[k]==1]; HWO={}
if KIND=='tag2':
    for k in near:   # the near cell stops short of the stalks that climb to the far row on either side
        a=ANG[k]; HWO[k]=min(min([gap_(a,ANG[q]) for q in far]+[gap_(a,ANG[q])/2+.1 for q in near if q is not k]+[gap_(a,b)-.5 for b in DIV]),U*1.12)-D(.95/218)
    HWO.update(half_angles(far,U*1.0,1.1,275))
elif KIND=='tag1': HWO=half_angles(near,D(12.4/rO),2.0,rO0)
if __name__=='__main__':
    print('mode',L['mode']); print('people',len(A),{g:len(v) for g,v in LV.items()},KIND,'U %.2f'%U,'furthest father from the middle of his children (deg)',L['big'],'cost %.0f'%L['cost']); print('radii c%.0f s%.0f@%.0f plait%.0f-%.0f g%.1f@%.0f e%.0f rows'%(r_c,s_R,r_s,r_b0,r_b1,g_R,r_3,r_e),ROWS,'rim %.0f'%r_rim0)
    if HWO: print('HW4',[round(f(HW4.values())*RAD_(1)*rm4,1) for f in(min,max)] if HW4 else '','HWO mm',[round(f(HWO.values())*RAD_(1)*rO,1) for f in(min,max)])
    E_=[(last_,first_) for last_,first_ in ((max((POS[k] for k in OUT if house(k) is s),default=0),min((POS[k] for k in OUT if house(k) is SONS[(i+1)%NS]),default=0)) for i,s in enumerate(SONS))]; print('free stretch between houses (deg)',[round((b-a)%360-2*U*(1 if TWO or TAG_ else .5),1) for a,b in E_],'fathers off their children by',sorted([round(max(POS[f.kids[0]]-POS[f],POS[f]-POS[f.kids[-1]]),1) for f in FAM])[-8:])
