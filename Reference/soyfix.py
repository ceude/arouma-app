"""last touches on a finished layout: true shapes pushed apart, limbs kept clear, until every count is zero"""
from soy import *; import nasab
def shp(p,g):
    if p.meta['kind']=='leaf': return affinity.rotate(_leafpoly(round(p.meta['L'],2),round(p.meta['W'],2),g),math.degrees(p.ang),origin=(0,0))
    return affinity.scale(Point(0,0).buffer(1,16),p.meta['w']+g,p.r+g)
@functools.lru_cache(4000)
def _leafpoly(L,W,g):
    _,_,w=leaf_shape(L,W); it=skia.PathMeasure(w,False); ln=it.getLength(); return Polygon([(lambda a:(a[0].x(),a[0].y()))(it.getPosTan(ln*i/40)) for i in range(40)]).buffer(g)
def limb_shapes(br,extra):
    out=[]
    for b in br:
        if b[0].meta['kind']!='med': continue
        C,r=b[1],b[3]; n=len(C); P=[]
        for i in range(0,n-1,2): P.append((LineString(C[i:i+3]).buffer(float(max(r[i],r[min(i+2,len(r)-1)]))+extra,quad_segs=3),i/(n-1)))
        out.append((b[0],P))
    return out
def fix(R,A,base,trunk,can,iters=400,gap=.55,clear=1.8,verbose=True,hook=None):
    f=fams(R); B=[p for p in A if p is not R]; ix={p:i for i,p in enumerate(B)}; S_=[shp(p,gap) for p in B]; lim=None
    for it in range(iters):
        if it%6==0: br=limbs(R,base,**trunk); lim=[(k,s,t) for k,P in limb_shapes(br,clear) for s,t in P]; TL=STRtree([s for _,s,_ in lim])
        polys=[affinity.translate(s,p.x,p.y) for s,p in zip(S_,B)]; T=STRtree(polys); mv=np.zeros((len(B),2)); n=m=0
        def push(I,d0,w=1):
            r=I.minimum_rotated_rectangle
            if r.geom_type!='Polygon': return d0/(np.hypot(*d0)+1e-6)*.2
            xs=np.array(r.exterior.coords); a,b=xs[1]-xs[0],xs[2]-xs[1]; s=a if np.hypot(*a)<np.hypot(*b) else b; dep=np.hypot(*s); s=s/(dep+1e-6); s=s if s@d0>0 else -s; v=s*.75+.25*d0/(np.hypot(*d0)+1e-6); return v/np.hypot(*v)*min(.9,dep*.5)*w
        for i,g in enumerate(polys):
            for j in T.query(g):
                if j<=i: continue
                I=g.intersection(polys[j])
                if I.area<.2: continue
                n+=1; c=I.centroid; d=np.array([polys[j].centroid.x-g.centroid.x,polys[j].centroid.y-g.centroid.y]); v=push(I,d); wi=.45 if B[i].meta['kind']=='med' else 1; wj=.45 if B[j].meta['kind']=='med' else 1; mv[i]-=v*wi; mv[j]+=v*wj
            p=B[i]; med=p.meta['kind']=='med'
            for q in TL.query(g):
                k,s,t=lim[q]
                if k is p or (k is p.parent and not (med and hook)) or (k.parent is p): continue
                if not med and (f[k]==f[p] or k.gen>3): continue
                I=g.intersection(s)
                if I.area<.3: continue
                m+=1; cs=s.centroid; v=push(I,np.array([g.centroid.x-cs.x,g.centroid.y-cs.y]),.9 if med and hook else .5); mv[i]+=v
                if k in ix: mv[ix[k]]-=v*t*.4
                if k.parent in ix: mv[ix[k.parent]]-=v*(1-t)*.4
        if hook and it<iters*.62: m+=hook(B,mv,it/iters)
        mv=np.clip(mv,-1.2,1.2)
        for p,v in zip(B,mv):
            p.x+=float(v[0]); p.y+=float(v[1]); d=float(can.d([p.x],[p.y])[0])+ (p.meta['W']*.5 if p.meta['kind']=='leaf' else p.r)
            if d>0: p.x+=(can.cx-p.x)*.004*min(d,6); p.y+=(can.cy-p.y)*.004*min(d,6)
        if n==0 and m==0: break
    br=limbs(R,base,**trunk); 
    if verbose: print('fix: it',it,'touching',n,'on limb',m)
    return br
def _cross(R,br):
    X=nasab.check(R,[p for p in walk(R)],br,pad=.95)[1]; return X
def repair(R,A,base,trunk,can,rounds=8,verbose=True):
    """two limbs cross: pull the smaller household back over the other limb, keep the move only if the drawing gets cleaner, then let shapes settle"""
    br=limbs(R,base,**trunk); X=_cross(R,br)
    for rd in range(rounds):
        if not X: break
        best=(len(X)+sum(x[2] for x in X),None)
        LN={b[0]:LineString(b[1]) for b in br if b[0].meta['kind']=='med'}
        for k,q,_ in X[:6]:
            I=LN[k].intersection(LN[q]); c=np.array([I.centroid.x,I.centroid.y])
            for m,o in((k,q),(q,k)):
                if m.gen==2: continue
                for f in(1.0,1.12,1.3):
                    d=(c-[m.x,m.y])*f+(np.array([m.parent.x,m.parent.y])-c)*.10*(f>1.05); sub=list(walk(m)); old=[(p.x,p.y) for p in sub]
                    if np.hypot(*d)>110: continue
                    for p in sub: p.x+=float(d[0]); p.y+=float(d[1])
                    b2=limbs(R,base,**trunk); X2=_cross(R,b2); sc=len(X2)+sum(x[2] for x in X2)+np.hypot(*d)/400
                    if sc<best[0]-1e-6: best=(sc,[(p,p.x,p.y) for p in sub])
                    for p,(x,y) in zip(sub,old): p.x,p.y=x,y
                # the other way: the household swings to the far side of its own father
        if best[1] is None: break
        for p,x,y in best[1]: p.x,p.y=x,y
        br=fix(R,A,base,trunk,can,iters=90,verbose=False); X=_cross(R,br)
    if verbose: print('repair rounds',rd if rounds else 0,'crossings left',len(X))
    return br
