"""kin.py : who does a leaf seem to belong to?  misread(): leaves whose stalk end sits at another man's plate, or whose stem is hidden. regroup(): hands every household the leaf places nearest to its own father."""
import sys; from tree_common import *; from soyfix import *; from scipy.optimize import linear_sum_assignment
def _ell(p,g=0): return affinity.translate(affinity.scale(Point(0,0).buffer(1,20),p.meta['w']+g,p.r+g),p.x,p.y)
def tail(p): return Point(p.x-math.cos(p.ang)*p.meta['L']*.47,p.y-math.sin(p.ang)*p.meta['L']*.47)
def misread(R,A,near=3.2):
    """[(leaf, seeming father, d_own, d_other, hidden share of the stem)]"""
    med=[p for p in A if p is not R and p.meta['kind']=='med']; lf=[p for p in A if p.meta.get('kind')=='leaf']; E={p:_ell(p) for p in med}; S_=[affinity.translate(shp(p,-.4),p.x,p.y) for p in lf]; ALL=S_+[E[p] for p in med]; own=lf+med; T=STRtree(ALL); out=[]
    for p in lf:
        b=tail(p); f=p.parent; d0=E[f].distance(b); q=min((m for m in med if m is not f),key=lambda m:E[m].distance(b)); d1=E[q].distance(b); ln=LineString([(f.x,f.y),(b.x,b.y)]).difference(E[f]); hid=0.
        if ln.length>1:
            U=[ALL[i] for i in T.query(ln) if own[i] not in(p,f)]; hid=sum(ln.intersection(u).length for u in U)/ln.length*ln.length
        bad=(d1<near and d0>d1+.6) or (d0>9 and hid>.55*ln.length and d1<d0) 
        if not bad and d0>4 and hid>.35*ln.length:
            e=Point(p.x+math.cos(p.ang)*p.meta['L']*.5,p.y+math.sin(p.ang)*p.meta['L']*.5); d2,q2=min(((E[m].distance(e),m) for m in med if m is not f),key=lambda z:z[0])
            if d2<2.2: bad=True; q,d1=q2,d2
        if bad: out.append((p,q,round(d0,1),round(d1,1),round(hid,1)))
    return out
def _dell(X,Y,m):
    """distance from points to plates (approx., 0 inside); X,Y (...,1) against plates m=(x,y,w,r)"""
    dx=X-m[:,0]; dy=Y-m[:,1]; rho=np.sqrt((dx/m[:,2])**2+(dy/m[:,3])**2)+1e-9; return np.hypot(dx,dy)*np.maximum(0,1-1/rho)
def _cl(t,am=math.radians(60)): b=np.where(np.cos(t)>=0,0,np.pi); return b+np.clip((t-b+np.pi)%(2*np.pi)-np.pi,-am,am)
def regroup(R,A,near=4.,stay=.03,rnd=None,amp=0.):
    med=[p for p in A if p is not R and p.meta['kind']=='med']; lf=[p for p in A if p.meta.get('kind')=='leaf']; ix={p:i for i,p in enumerate(med)}; M_=np.array([[p.x,p.y,p.meta['w'],p.r] for p in med]); S_=np.array([[p.x,p.y,p.meta['L']] for p in lf]); n=len(lf); C=np.zeros((n,n))
    for i,p in enumerate(lf):
        f=ix[p.parent]; dx=S_[:,0]-M_[f,0]; dy=S_[:,1]-M_[f,1]; a=_cl(np.arctan2(dy,dx)); L=p.meta['L']; bx=S_[:,0]-np.cos(a)*L*.47; by=S_[:,1]-np.sin(a)*L*.47; D=_dell(bx[:,None],by[:,None],M_); d0=D[:,f].copy(); D[:,f]=1e9; d1=D.min(1)
        # plates standing on the straight stem
        t=np.linspace(.15,.9,8)[None,:]; lx=M_[f,0]+(bx-M_[f,0])[:,None]*t; ly=M_[f,1]+(by-M_[f,1])[:,None]*t; on=np.zeros(n)
        for j in range(8): Q=_dell(lx[:,j:j+1],ly[:,j:j+1],M_*[1,1,.85,.85]); Q[:,f]=1; on+=(Q.min(1)<=0)
        ex=S_[:,0]+np.cos(a)*L*.5; ey=S_[:,1]+np.sin(a)*L*.5; DT=_dell(ex[:,None],ey[:,None],M_); DT[:,f]=1e9; tip=(DT.min(1)<3)&(d0>3.5)
        C[i]=tip*9+np.minimum(d0,60)**1.35*.55+(d0>d1)*(6+3*np.clip(near+2-d1,0,6))+on*4+np.maximum(0,L-S_[:,2])*.5+np.maximum(0,S_[:,2]-L)*.12+stay*np.hypot(S_[:,0]-p.x,S_[:,1]-p.y)
    if rnd is not None and amp: C+=rnd.gumbel(0,amp,C.shape)
    r,c=linear_sum_assignment(C); mv=0
    for i,s in zip(r,c):
        p=lf[i]; mv+=i!=s; p.x,p.y=map(float,S_[s,:2]); p.ang=float(_cl(np.arctan2(p.y-p.parent.y,p.x-p.parent.x)))
    return mv
def hook(R,A,near=4.2,k=1.):
    """during settling: leaves lean to their own father, stalk ends keep off other plates"""
    med=[p for p in A if p is not R and p.meta['kind']=='med']; ix={p:i for i,p in enumerate(med)}
    def h(B,mv,T):
        M_=np.array([[p.x,p.y,p.meta['w'],p.r] for p in med]); I=[i for i,p in enumerate(B) if p.meta['kind']=='leaf']; X=np.array([[B[i].x-math.cos(B[i].ang)*B[i].meta['L']*.47,B[i].y-math.sin(B[i].ang)*B[i].meta['L']*.47] for i in I]); D=_dell(X[:,:1],X[:,1:],M_); F=np.array([ix[B[i].parent] for i in I]); a=np.arange(len(I)); d0=D[a,F].copy(); D[a,F]=1e9; j=D.argmin(1); d1=D[a,j]; bad=0
        for q,i in enumerate(I):
            f=M_[F[q]]; v=np.array([f[0]-X[q,0],f[1]-X[q,1]]); v/=np.hypot(*v)+1e-6
            if d0[q]>2.2: mv[i]+=v*min(.5,.05*(d0[q]-2.2)+.08)*k; mv[A_ix(B,med[F[q]])]-=v*min(.10,.012*(d0[q]-2.2))*k*(T<.35)
            if d1[q]<near and d0[q]>d1[q]-.4: o=M_[j[q]]; w=np.array([X[q,0]-o[0],X[q,1]-o[1]]); w/=np.hypot(*w)+1e-6; mv[i]+=(w*.6+v*.5)*.7*k; mv[A_ix(B,med[j[q]])]-=w*.15*k*(T<.35); bad+=1
        E_=np.array([[B[i].x+math.cos(B[i].ang)*B[i].meta['L']*.5,B[i].y+math.sin(B[i].ang)*B[i].meta['L']*.5] for i in I]); G=_dell(E_[:,:1],E_[:,1:],M_); G[a,F]=1e9; g=G.argmin(1); g1=G[a,g]
        for q,i in enumerate(I):
            if g1[q]<3 and d0[q]>3.5: o=M_[g[q]]; w=np.array([E_[q,0]-o[0],E_[q,1]-o[1]]); w/=np.hypot(*w)+1e-6; mv[i]+=w*.35*k
        return bad
    cache={}
    def A_ix(B,p):
        if not cache: cache.update({q:i for i,q in enumerate(B)})
        return cache[p]
    return h
def score(R,A,br):
    X=misread(R,A); bad,cr=nasab.check(R,A,br,pad=.95); m=measure(A,FN); return 3*len(X)+4*len(cr)+3*len(bad)+2*m['overlap_pairs']+2*m['names_touched_by_neighbour'],dict(misread=len(X),cross=len(cr),under=len(bad),overlap=m['overlap_pairs'],touched=m['names_touched_by_neighbour'])
def heal(R,A,can,br,base,tk,rounds=10,seed=0,log=print):
    rnd=np.random.default_rng(seed); snap=lambda:[(p,p.x,p.y,p.ang) for p in A if p is not R]; best=(*score(R,A,br),snap(),br); log('start',best[0],best[1])
    for t in range(rounds):
        mv=regroup(R,A,rnd=rnd,amp=0 if t==0 else [.6,1.2,2.][t%3]); br=fix(R,A,base,tk,can,iters=150,verbose=False,hook=hook(R,A)); br=repair(R,A,base,tk,can,rounds=2,verbose=False); s,d=score(R,A,br)
        if 0<s<=8: br=fix(R,A,base,tk,can,iters=60,clear=2.6,verbose=False,hook=hook(R,A,k=.4)); s,d=score(R,A,br); log('round',t,'swapped',mv,'score',s,d)
        if s<best[0]: best=(s,d,snap(),br)
        elif t%3==2:
            for p,x,y,a in best[2]: p.x,p.y,p.ang=x,y,a
        if best[0]==0: break
    for p,x,y,a in best[2]: p.x,p.y,p.ang=x,y,a
    return best[3],best[0],best[1]
if __name__=='__main__':
    import pickle,time; sys.setrecursionlimit(5000)
    if sys.argv[1]=='heal':   # kin.py heal <layout> <art> <seed> <rounds>
        import solve; n,art,seed,rn=sys.argv[2],sys.argv[3],int(sys.argv[4]),int(sys.argv[5]); t=time.time(); R,A,can,br=pickle.load(open(f'art/{n}.pkl','rb')); q=solve.CFG[art]; tk=R.meta.get('tk') or q['tk']; br,s,d=heal(R,A,can,br,q['base'],tk,rn,seed); print('HEAL',n,seed,s,d,round(time.time()-t)); pickle.dump((R,A,can,br),open(f'art/K_{n}_{seed}.pkl','wb')); sys.exit()
    for n in sys.argv[1:]:
        R,A,can,br=pickle.load(open(f'art/{n}.pkl','rb')); X=misread(R,A); n1=sum(x[3]<3.2 and x[2]>x[3]+.6 for x in X); print(n,'leaves',sum(p.meta.get('kind')=='leaf' for p in A),'misread',len(X),'at foreign plate',n1,[(x[0].name,x[0].parent.name,'->',x[1].name,*x[2:]) for x in X[:7]])
