"""unnamed fine boughs for small families: thin branches grow out of the real limbs into every empty part of the crown and carry small slim leaves, never over a name"""
from parts import *; from soyfix import shp; from shapely.ops import unary_union; from shapely.prepared import prep as _prep
def grow(A,br,can,seed=7,pt=8.6,step=3.6,kill=6.2,infl=70,ytop=None,gap=2.6,iters=260):
    rnd=np.random.default_rng(seed); N=[p for p in A if p.gen>1]; names=unary_union([affinity.translate(shp(p,gap),p.x,p.y) for p in N]); PN=_prep(names); dome_=Polygon(can.P); PD=_prep(dome_.buffer(-3))
    big=unary_union([LineString(b[1]).buffer(float(np.median(b[3]))+1.5) for b in br if b[3].max()>5]); PB=_prep(big); x0,y0,x1,y1=dome_.bounds; att=[]
    X,Y=np.meshgrid(np.arange(x0,x1,pt),np.arange(y0,y1,pt*.87)); X[1::2]+=pt/2; Q=np.c_[X.ravel(),Y.ravel()]+rnd.uniform(-.38,.38,(X.size,2))*pt; att=np.array([q for q in Q if PD.contains(Point(q)) and not PN.contains(Point(q)) and not PB.contains(Point(q))])
    pos=[];par=[];w0=[]
    for b in br:
        if b[0].meta['kind']!='med' or b[0].gen<3 and b[3].max()<0: continue
        C,_L=resample(b[1],max(5,int(LineString(b[1]).length/3.2))); r=np.interp(np.linspace(0,1,len(C)),np.linspace(0,1,len(b[3])),b[3])
        for c,rr,u in zip(C,r,np.linspace(0,1,len(C))):
            if (b[0].gen==2 and u<.55): continue
            pos.append(c); par.append(-1); w0.append(rr)
    root=len(pos); alive=np.ones(len(att),bool); last=np.zeros((0,2))
    for it in range(iters):
        if not alive.any(): break
        P=np.array(pos); T=cKDTree(P); ids=np.where(alive)[0]; d,i=T.query(att[ids]); ok=d<infl; ids,d,i=ids[ok],d[ok],i[ok]; new={}
        for a,j in zip(ids,i): v=att[a]-P[j]; new.setdefault(int(j),[]).append(v/np.hypot(*v))
        ad=0
        for j,vs in new.items():
            v=np.sum(vs,0)+rnd.normal(0,.12,2)
            if par[j]>=0: u=P[j]-P[par[j]]; v=v/(np.hypot(*v)+1e-6)+.55*u/(np.hypot(*u)+1e-6)
            v=v/(np.hypot(*v)+1e-6); q=P[j]+v*step
            if PN.contains(Point(q)):
                for s in(.7,-.7,1.3,-1.3):
                    R_=np.array([[math.cos(s),-math.sin(s)],[math.sin(s),math.cos(s)]]); q=P[j]+R_@v*step
                    if not PN.contains(Point(q)): break
                else: continue
            if T.query(q)[0]<step*.45: continue
            pos.append(q); par.append(j); ad+=1
        P=np.array(pos); d,_=cKDTree(P[root:]).query(att) if len(P)>root else (np.full(len(att),9e9),0); alive&=d>kill
        if not ad: break
    # thickness from the tips down
    n=len(pos); kids=[[] for _ in range(n)]; [kids[par[i]].append(i) for i in range(root,n)]; tips=np.zeros(n)
    for i in range(n-1,-1,-1): tips[i]=max(1,sum(tips[k] for k in kids[i])) if i>=root else sum(tips[k] for k in kids[i])
    return np.array(pos),par,kids,tips,root,names,dome_
def foliage(c,A,br,can,cols,stem,leaf,seed=7,size=1.0,line=None,rmax=1.5,**k):
    pos,par,kids,tips,root,names,dome_=grow(A,br,can,seed=seed,**k); rnd=np.random.default_rng(seed); PN=_prep(names.buffer(-1.2)); used=[]; W=lambda i:min(rmax,.42*tips[i]**.42)
    LB=unary_union([LineString(b[1][j:j+3]).buffer(max(.1,float(b[3][j:j+3].min())-.5),cap_style=2) for b in br for j in range(0,len(b[1])-2,2) if b[0].meta['kind']=='med']); PL=_prep(LB); pb=_prep(LB.buffer(.9))
    L0=11.5*size; T=[]; sd={}; live=np.zeros(len(pos),bool)
    for i in [i for i in range(root,len(pos)) if tips[i]<=5]:
        d=pos[i]-pos[par[i]]; a=math.atan2(d[1],d[0]); tip=not kids[i]; sd[i]=-sd.get(par[i],1 if rnd.random()<.5 else -1)
        if pb.contains(Point(pos[i])): continue
        for s in((0,-1,1) if tip else (sd[i],)):
            b=a+s*rnd.uniform(.55,.95); L=L0*rnd.uniform(.82,1.12)*(1.05 if s==0 else 1); x,y=pos[i]+np.array([math.cos(b),math.sin(b)])*L*.52
            if any(PN.contains(Point(pos[i][0]+math.cos(b)*L*f,pos[i][1]+math.sin(b)*L*f)) for f in(.10,.5,.98)): continue
            if any((x-u)**2+(y-v)**2<(L*.36)**2 for u,v in used[-400:]): continue
            used.append((x,y)); T.append((float(x),float(y),b,L)); j=i
            while j>=root and not live[j]: live[j]=True; j=par[j]
    c.save(); lp=skia.Path()   # twigs come out from behind the limb: nothing of them is drawn on it
    for g in getattr(LB,'geoms',[LB]):
        lp.addPath(poly(list(g.exterior.coords)))
    c.clipPath(lp,skia.ClipOp.kDifference,True)
    K=[[q for q in ks if live[q]] for ks in kids]
    for i in range(root,len(pos)):   # wood: one stroke per run, thinning to its tip
        j=par[i]
        if not live[i] or (j>=root and len(K[j])==1): continue
        run=[pos[j],pos[i]]; q=i; rr=[W(i)]*2
        while len(K[q])==1: q=K[q][0]; run.append(pos[q]); rr.append(W(q))
        if not K[q]: rr[-1]*=.45
        C=np.array(run); C[1:-1]=(C[:-2]+2*C[1:-1]+C[2:])/4; d=np.gradient(C,axis=0); d/=np.hypot(*d.T)[:,None]+1e-9; Nn=np.c_[d[:,1],-d[:,0]]; r=np.array(rr); setdir(0,.4); c.drawPath(ribbon(C,Nn,np.zeros(len(C)),2*r+.34),fill(line or mix(stem,'#120a05',.6))); c.drawPath(ribbon(C,Nn,np.zeros(len(C)),2*r),fill(stem))
    c.restore()
    for x,y,b,L in T: leaf(c,x,y,b,L,L*.36,mix(cols[0],cols[1],rnd.random()),seed=int(x*13+y*7))
    return len(T)
