"""Refined organic tree: SDF canopy, Voronoi-equalised packing, limbs bundled into the trunk, buttress roots, filler foliage."""
from treeart import *
from scipy.ndimage import distance_transform_edt, map_coordinates, gaussian_filter
from shapely.geometry import Polygon, LineString, Point
from shapely import affinity
from shapely.strtree import STRtree
class PolyCanopy:
    def __init__(s,pts,res=2.0,pad=60):
        import cv2
        P=np.asarray(pts,float); s.x0,s.y0=P.min(0)-pad; x1,y1=P.max(0)+pad; s.res=res; w,h=int((x1-s.x0)/res),int((y1-s.y0)/res)
        m=np.zeros((h,w),np.uint8); cv2.fillPoly(m,[np.round((P-[s.x0,s.y0])/res).astype(np.int32)],1)
        s.sdf=gaussian_filter((distance_transform_edt(m==0)-distance_transform_edt(m==1))*res,1.2); s.P=P
        s.cx=(P[:,0].min()+P[:,0].max())/2; s.cy=(P[:,1].min()+P[:,1].max())/2; s.rx=np.ptp(P[:,0])/2; s.rt=s.rb=np.ptp(P[:,1])/2
    def d(s,X,Y):
        X=np.asarray(X,float);Y=np.asarray(Y,float); return map_coordinates(s.sdf,[(Y-s.y0)/s.res,(X-s.x0)/s.res],order=1,mode='nearest')
    def f(s,X,Y): return 1+s.d(X,Y)/100
def proxies(N,gap=0):
    ks=np.array([-.84,-.50,-.05,.40,.80]); kr=np.array([.34,.80,1.0,.84,.36]); own=[];off=[];rad_=[]
    for i,p in enumerate(N):
        if p.meta['kind']=='leaf':
            for kk,rr in zip(ks,kr): own.append(i);off.append(kk*p.meta['L']/2);rad_.append(rr*p.meta['W']/2)
        else:
            w=p.meta.get('w',p.r); r=p.r
            if w>r*1.12:
                for q in np.linspace(-(w-r),(w-r),3): own.append(i);off.append(q);rad_.append(r)
            else: own.append(i);off.append(0);rad_.append(r)
    return np.array(own),np.array(off),np.array(rad_)+gap/2
def pack(R,can,hub,font,sc=1.0,hname=6.4,med=(0,0,16,12.4,10.4,9.4),medw=None,seed=3,iters=2600,angmax=60,gap=1.3,arc=(-12,192),leafL=(34,17,15.6),lift=.95,log=True,stretch=0,inset={2:.34,3:.28,4:.10},drift_k=(.012,.020)):
    rnd=np.random.default_rng(seed); A=list(walk(R))
    for p in A:
        if p.kids or p.gen<=2:
            r=med[min(p.gen,len(med)-1)]*sc; p.r=r; p.meta['kind']='med'; p.meta['w']=medw(p,r) if medw else r
        else:
            em=hname/0.62*sc; w=ink(p.name,font).width()*em; p.meta.update(kind='leaf',L=max(leafL[0]*sc,w+leafL[1]*sc),W=leafL[2]*sc,em=em)
    area=lambda p:(np.pi*(p.r+1.5)*(p.meta['w']+1.5)*1.15 if p.meta['kind']=='med' else p.meta['L']*p.meta['W']*.86)+sum(area(k) for k in p.kids)
    step=4.0; P=can.P; X,Y=np.meshgrid(np.arange(*(P[:,0].min(),P[:,0].max()),step),np.arange(*(P[:,1].min(),P[:,1].max()),step)); m=can.d(X,Y)<-2; pts=np.c_[X[m],Y[m]]; car=len(pts)*step*step
    if log: print(f'canopy {car:.0f}, content {sum(area(k) for k in R.kids):.0f}, fill {sum(area(k) for k in R.kids)/car:.2f}')
    hub=np.array(hub,float); R.x,R.y=hub
    def rec(p,pp,region):
        ks=p.kids
        if not ks: return
        ca=np.cumsum([0]+[area(k) for k in ks]); mid=(ca[1:]+ca[:-1])/2/ca[-1]
        if p is R: th=np.radians(arc[0]+mid*(arc[1]-arc[0])); rr=.58*can.rx; sites=np.c_[hub[0]+rr*np.cos(th),hub[1]-rr*lift*np.sin(th)-30]
        else:
            c=region.mean(0); d=c-pp; b=math.atan2(-d[1],d[0]); rr=math.sqrt(len(region)*step*step)*.36; th=b+(mid-.5)*2.6; sites=np.c_[c[0]+rr*np.cos(th),c[1]-rr*np.sin(th)]
        a,S=territories(region,[area(k) for k in ks],sites) if len(ks)>1 else (np.zeros(len(region),int),region.mean(0)[None])
        for i,k in enumerate(ks):
            reg=region[a==i]; reg=reg if len(reg) else S[i][None]; c=reg.mean(0)
            if k.meta['kind']=='med': k.x,k.y=c+(pp-c)*inset.get(k.gen,.06)
            else: k.x,k.y=c
            rec(k,np.array([k.x,k.y]),reg)
    rec(R,hub,pts)
    N=[p for p in A if p is not R]; idx={p:i for i,p in enumerate(N)}; n=len(N); pos=np.array([[p.x,p.y] for p in N]); lf=np.array([p.meta['kind']=='leaf' for p in N]); par=np.array([idx.get(p.parent,-1) for p in N]); has=par>=0
    a=np.array([p.meta['L']/2 if q else 0 for p,q in zip(N,lf)]); bw=np.array([p.meta['W']/2 if q else p.r for p,q in zip(N,lf)]); gen=np.array([p.gen for p in N])
    PP=lambda: np.where(has[:,None],pos[par.clip(0)],hub[None]); am=math.radians(angmax)
    def cl(t): b=np.where(np.cos(t)>=0,0,np.pi); return b+np.clip((t-b+np.pi)%(2*np.pi)-np.pi,-am,am)
    e=pos-PP(); ang=np.where(lf,cl(np.arctan2(e[:,1],e[:,0])),0); own,off,rd=proxies(N,gap); parr=np.array([N[par[i]].meta['w']*.5+N[par[i]].r*.5 if has[i] else 10 for i in range(n)]); vel=np.zeros_like(pos); medi=np.where(~lf)[0]
    grid=pts; gridstep=max(1,len(pts)//9000); grid=pts[::1]
    for t in range(iters):
        T=t/iters; ca,sa=np.cos(ang),np.sin(ang); C=pos[own]+np.c_[off*ca[own],off*sa[own]]; tr=cKDTree(C); pr=tr.query_pairs(2*rd.max(),output_type='ndarray'); i,j=pr[:,0],pr[:,1]; ok=own[i]!=own[j]; i,j=i[ok],j[ok]
        dv=C[j]-C[i]; ds=np.hypot(dv[:,0],dv[:,1])+1e-6; pen=rd[i]+rd[j]-ds; ok=pen>0; i,j,dv,ds,pen=i[ok],j[ok],dv[ok],ds[ok],pen[ok]; nr=dv/ds[:,None]; mi=np.where(lf[own[i]],1,.45); mj=np.where(lf[own[j]],1,.45); s_=mi+mj; k=.40+.12*T
        F_=np.zeros_like(pos); tq=np.zeros(n); pi=-(nr*(pen*mi/s_*k)[:,None]); pj=nr*(pen*mj/s_*k)[:,None]; np.add.at(F_,own[i],pi); np.add.at(F_,own[j],pj)
        for q,pv in((i,pi),(j,pj)): r_=C[q]-pos[own[q]]; np.add.at(tq,own[q],r_[:,0]*pv[:,1]-r_[:,1]*pv[:,0])
        P_=PP(); ax=np.c_[a*ca,a*sa]; e=np.where(lf[:,None],pos-ax,pos)-P_; de=np.hypot(e[:,0],e[:,1])+1e-6; fade=max(0,1-T/.92)
        far=np.where(lf,de-parr-1.8*sc,0); far=np.where(far>0,np.maximum(far-stretch*sc,0)+far*.10*(stretch>0)+far*(stretch==0),far); kl=.05*(0.25+.75*fade)
        pull=-(e/de[:,None])*np.where(lf,far*kl,np.where(has,np.maximum(0,de-parr-bw-26*sc)*.004*fade,0))[:,None]; F_+=pull; r_=-ax; tq+=np.where(lf,(r_[:,0]*pull[:,1]-r_[:,1]*pull[:,0])*.6,0)
        want=cl(np.arctan2(e[:,1]*.85,e[:,0])); da=(want-ang+np.pi)%(2*np.pi)-np.pi; ang2=ang+np.where(lf,.03*fade*da+np.clip(tq/(np.maximum(a,1)**2*.55),-.1,.1),0)
        g=can.d(C[:,0],C[:,1]); h=2.; gx=can.d(C[:,0]+h,C[:,1])-can.d(C[:,0]-h,C[:,1]); gy=can.d(C[:,0],C[:,1]+h)-can.d(C[:,0],C[:,1]-h); gn=np.hypot(gx,gy)+1e-6; out=g+rd; o=out>0
        np.add.at(F_,own[o],-np.c_[gx[o]/gn[o],gy[o]/gn[o]]*(np.minimum(out[o],12)*.16)[:,None])
        if t%8==0 and T<.8:   # equalise density: drift every body to the centroid of its free cell
            dd,near=tr.query(grid,workers=1); bo=own[near]; cnt=np.bincount(bo,minlength=n).clip(1); cen=np.c_[np.bincount(bo,grid[:,0],n)/cnt,np.bincount(bo,grid[:,1],n)/cnt]; drift=(cen-pos)*np.where(np.bincount(bo,minlength=n)>0,1,0)[:,None]
        if T<.8: F_+=drift*np.where(lf,*drift_k)[:,None]*(1-T/.8)**.5
        if t%2==0:
            A0=P_[medi]; B0=pos[medi]
            for q in medi:
                ab=B0-A0; ap=pos[q]-A0; tt=np.clip((ap*ab).sum(1)/((ab**2).sum(1)+1e-6),0,1); dd_=pos[q]-(A0+ab*tt[:,None]); L_=np.hypot(dd_[:,0],dd_[:,1])+1e-6; bad=(L_<bw[q]+4*sc)&(medi!=q)&(par[medi]!=q)&(medi!=par[q])&((par[medi]!=par[q])|(par[q]<0))
                if bad.any(): F_[q]+=((dd_[bad]/L_[bad][:,None])*((bw[q]+4*sc-L_[bad])*.12)[:,None]).sum(0)
        vel=vel*.35+np.clip(F_,-4,4)+rnd.normal(0,1,pos.shape)*.6*sc*max(0,1-T/.5)**2; pos=pos+vel; ang=np.where(lf,cl(ang2),0)
    if log: print(f'residual {max(0,(pen.max() if len(pen) else 0)-gap):.2f} mm beyond contact; pairs {(pen>gap).sum()}')
    for i,p in enumerate(N): p.x,p.y=map(float,pos[i]); p.ang=float(ang[i])
    return A
def measure(A,font,extra=()):
    """true geometry check with shapely: ink height of names, leaf/medallion overlaps, name covered by a neighbour"""
    polys=[];names=[]
    for p in A:
        if p.gen==1: continue
        if p.meta['kind']=='leaf':
            L,W=p.meta['L'],p.meta['W']; _,_,w=leaf_shape(L,W); q=[]; it=skia.PathMeasure(w,False); n=48; ln=it.getLength()
            for i in range(n): a_=it.getPosTan(ln*i/n); q.append((a_[0].x(),a_[0].y()))
            g=affinity.translate(affinity.rotate(Polygon(q),math.degrees(p.ang),origin=(0,0)),p.x,p.y); b=ink(p.name,font); em=p.meta['em']; t=affinity.translate(affinity.rotate(Polygon([(-b.width()*em/2,-b.height()*em/2),(b.width()*em/2,-b.height()*em/2),(b.width()*em/2,b.height()*em/2),(-b.width()*em/2,b.height()*em/2)]),math.degrees(p.ang),origin=(0,0)),p.x,p.y)
        else: g=affinity.scale(Point(p.x,p.y).buffer(1),p.meta['w'],p.r); t=affinity.scale(g,.8,.55)
        polys.append(g);names.append(t)
    T=STRtree(polys); ov=[];cov=0
    for i,g in enumerate(polys):
        for j in T.query(g):
            if j!=i:
                if j>i: ar=g.intersection(polys[j]).area; ov.append(ar) if ar>.5 else None
                if names[i].intersection(polys[j]).area>.6: cov+=1
    return dict(items=len(polys),overlap_pairs=len(ov),max_overlap_mm2=round(max(ov+[0]),1),names_touched_by_neighbour=cov)
def resample(C,n):
    s=np.r_[0,np.cumsum(np.hypot(*np.diff(C,axis=0).T))]; q=np.linspace(0,s[-1],n); return np.c_[np.interp(q,s,C[:,0]),np.interp(q,s,C[:,1])],s[-1]
def limbs(R,base,trunk_r=34,exp=.62,per=2,flare=.75,sway=6,min_r=.5,samples=22,lead=0.):
    """branches; the first-generation limbs run bundled all the way to the ground so that the trunk is made of its sons"""
    def W(p): w=per if not p.kids else sum(W(k) for k in p.kids); p.meta['w8']=w; return w
    WT=W(R); rr=lambda p:max(min_r,trunk_r*(p.meta['w8']/WT)**exp); nz=lambda v:v/(np.hypot(*v)+1e-9); out=[]
    def tan(p):
        pin=nz(np.array([p.x-p.parent.x,p.y-p.parent.y])) 
        if p.meta['kind']=='leaf': return np.array([math.cos(p.ang),math.sin(p.ang)])
        if not p.kids: return pin
        o=nz(sum(nz(np.array([k.x-p.x,k.y-p.y]))*k.meta['w8']**.7 for k in p.kids)); return nz(pin*.6+o*.4)
    def herm(P0,T0,h0,P1,T1,h1,n):
        t=np.linspace(0,1,n); return np.outer((1-t)**3,P0)+np.outer(3*(1-t)**2*t,P0+T0*h0)+np.outer(3*(1-t)*t*t,P1-T1*h1)+np.outer(t**3,P1)
    def nrm(C): d=np.gradient(C,axis=0); d/=np.hypot(d[:,0],d[:,1])[:,None]+1e-9; return np.c_[-d[:,1],d[:,0]],d
    def order(p,C0,T0,N0): 
        def key(k): v=np.array([k.x,k.y])-C0; return math.atan2(v@N0,v@T0+1e-6)
        return sorted(p.kids,key=key)
    def rec(p,C0,T0,N0,r0):
        w0=0;wp=p.meta['w8']
        for k in order(p,C0,T0,N0):
            w=k.meta['w8']; c=((w0+w/2)/wp*2-1)*r0; share=r0*w/wp; w0+=w
            B=np.array([k.x-math.cos(k.ang)*k.meta['L']*.47,k.y-math.sin(k.ang)*k.meta['L']*.47]) if k.meta['kind']=='leaf' else np.array([k.x,k.y])
            P0=C0+N0*c; L=np.hypot(*(B-P0)); tb=tan(k); lf=k.meta['kind']=='leaf'; sd=nz(nz(T0*.75+N0*c/(r0+1e-6)*.5)*(1-lead)+nz(B-P0)*lead); tb=tb if lf or not lead else nz(tb*(1-lead*.6)+nz(B-P0)*lead*.6); C=herm(P0,sd,L*(.45 if lf else .5-.12*lead),B,tb,L*(.28 if lf else .42-.1*lead),12 if lf else samples); N,d=nrm(C); t=np.linspace(0,1,len(C)); e=np.minimum(1,(t*t*(3-2*t))*1.7); r=share+(rr(k)-share)*e
            out.append((k,C,N,r,np.zeros(len(C)),np.zeros(len(C))))
            if k.kids: rec(k,C[-1],d[-1],N[-1],r[-1])
    base=np.array(base,float); hub=np.array([R.x,R.y]); H=base[1]-hub[1]; w0=0; ks=order(R,hub,np.array([0,-1.]),np.array([1.,0])); 
    for q,k in enumerate(ks):
        w=k.meta['w8']; u=(w0+w/2)/WT*2-1; sh=w/WT; w0+=w; t=np.linspace(0,1,26); tr=trunk_r*(1+flare*np.exp(-t*6.5)+.05*t**2); y=base[1]-H*t; swy=sway*np.sin(t*np.pi*1.1)
        wob=trunk_r*.055*np.sin(t*np.pi*(2.1+.35*q)+q*1.9)*np.sin(np.pi*np.minimum(1,t*1.15)); x=base[0]+swy+u*tr+wob; lo=np.c_[x,y]; B=np.array([k.x,k.y]); P0=lo[-1]; T0=nz(lo[-1]-lo[-3]+np.array([u*2.2,0])); L=np.hypot(*(B-P0)); hi=herm(P0,T0,L*.52,B,tan(k),L*.42,40)
        C=np.r_[lo[:-1],hi]; C,Lt=resample(C,64); C[1:-1]=(C[:-2]+C[1:-1]*2+C[2:])/4; N,d=nrm(C); f=np.clip((base[1]-C[:,1])/H,0,1); f=np.where(np.arange(64)>40,1,f); trk=1/(1+np.exp((f-.93)*22)); trC=trunk_r*(1+flare*np.exp(-f*6.5)); r=trC*sh*1.16*trk+rr(k)*(1-trk)
        s=np.linspace(0,1,64); r=gaussian_filter(r,2,mode='nearest'); out.append((k,C,N,r,trk*.75,(C[:,0]-base[0]-0)/trC))
        rec(k,C[-1],d[-1],N[-1],r[-1])
    return out
def wood2(c,br,cols,strand=.6,seed=2,cracks=1.0,gold=None,gold_a=.6,bright=1.0,outline=None,rough=.09):
    rnd=np.random.default_rng(seed); order=sorted(br,key=lambda b:(b[4].max()>0,b[3].max()))
    for p,C,N,r,tk,tu in order:
        n=len(C); t=np.linspace(0,1,n); env=np.sin(np.pi*t)**.7; seg=max(1,min(14,int(n/5))) if r.max()>2.2 else 2; big=r.max()>2.2
        if outline: c.drawPath(ribbon(C,N,np.zeros(n),2*r+outline[1]*2),fill(outline[0],outline[2]))
        c.drawPath(ribbon(C,N,np.zeros(n),2*r*1.01),fill(cols[1])); m=int(np.clip(2*np.median(r)/strand,3,110)); ph=rnd.uniform(0,6.28,4); us=(np.arange(m)+.5)/m*2-1; cut=np.linspace(0,n-1,seg+1).round().astype(int)
        for u in us:
            wob=env*(.05*np.sin(5*t+3*u+ph[0])+.03*np.sin(11*t-5*u+ph[1])); uu=np.clip(u+wob,-.99,.99); dn=rnd.normal(0,rough)-(.24 if rnd.random()<.13 else 0); tw=(2*r/m)*(1.3 if rnd.random()<.75 else .65)
            for a,b in zip(cut[:-1],cut[1:]):
                b2=min(n,b+2); i=(a+b)//2; nn=N[i]*uu[i]; z=math.sqrt(max(0,1-uu[i]**2)); lam=max(0,nn[0]*LIGHT[0]+nn[1]*LIGHT[1]+z*LIGHT[2])
                if tk[i]>0: ug=np.clip(tu[i]+uu[i]*r[i]/40,-1,1); lg=max(0,ug*LIGHT[0]+math.sqrt(1-ug*ug)*LIGHT[2]*1.5); lam=lam*(1-tk[i]*.62)+lg*tk[i]*.62
                v=.04+.86*lam**1.25*bright+dn; c.drawPath(ribbon(C[a:b2],N[a:b2],(uu*r)[a:b2],tw[a:b2]),fill(ramp(cols,v)))
        if cracks and r.max()>2.6:
            L=np.r_[0,np.cumsum(np.hypot(*np.diff(C,axis=0).T))][-1]
            for _ in range(int(cracks*L*r.mean()/34)):
                u=rnd.uniform(-.93,.93); a=rnd.uniform(0,.88); b=min(1,a+rnd.uniform(14,60)/L); s=np.linspace(a,b,12); I=lambda q:np.interp(s,t,q); CC=np.c_[I(C[:,0]),I(C[:,1])]; NN=np.c_[I(N[:,0]),I(N[:,1])]; uu=u+I(env)*.05*np.sin(5*s+3*u+ph[0])+.012*np.sin(40*s+ph[2]); w=np.sin(np.pi*np.linspace(0,1,12))*rnd.uniform(.25,1.15)*min(1,I(r).mean()/14+.3); dk=rnd.random()<.74; c.drawPath(ribbon(CC,NN,uu*I(r),w),fill(cols[0] if dk else cols[-1],.9 if dk else .5))
    if gold: threads(c,br,gold,gold_a)
def threads(c,br,col,al=.6,w=.17):
    for p,C,N,r,tk,tu in br:
        k=p.meta['w8']; m=max(1,k//2)
        for q in range(m): c.drawPath(ribbon(C,N,((q+.5)/m*2-1)*.88*r,np.full(len(C),w if m>1 else w*1.3)),fill(col,al))
def buttress(base,trunk_r,flare,seed=4,W=9,spread=190,drop=40):
    """roots that start as slivers up on the trunk, swell, then run out and dive"""
    rnd=np.random.default_rng(seed); out=[]; half=trunk_r*(1+flare); bx,by=base
    class Q:
        def __init__(s,w): s.meta={'w8':w}
    def add(C,r,w): d=np.gradient(C,axis=0); d/=np.hypot(d[:,0],d[:,1])[:,None]+1e-9; out.append((Q(w),C,np.c_[d[:,1],-d[:,0]],r,np.zeros(len(C)),np.zeros(len(C))))
    for u in sorted(np.linspace(-.96,.96,W),key=lambda q:-abs(q)):
        u=u+rnd.normal(0,.03); sd=1 if u>0 else -1; far=abs(u)**.75*spread*rnd.uniform(.82,1.1)+18; dp=drop*(1.1-abs(u)*.75)*rnd.uniform(.8,1.2); up=rnd.uniform(48,88)*(1.15-abs(u)*.4)
        A=np.array([bx+u*trunk_r*.93,by-up]); M=np.array([bx+u*half*1.02,by-2]); E=np.array([bx+u*half+sd*far*.92,by+dp])
        t=np.linspace(0,1,20); a=np.outer((1-t)**3,A)+np.outer(3*(1-t)**2*t,A+[0,up*.45])+np.outer(3*(1-t)*t*t,M-np.array([u*.75,1.0])*up*.28)+np.outer(t**3,M); L=np.hypot(*(E-M)); b=np.outer((1-t)**3,M)+np.outer(3*(1-t)**2*t,M+np.array([u*.75,1.0])*L*.22)+np.outer(3*(1-t)*t*t,E-np.array([sd*1.,.10+.3*(1-abs(u))])*L*.42)+np.outer(t**3,E)
        C,LL=resample(np.r_[a[:-1],b],44); s=np.linspace(0,1,44); C[:,1]+=np.where(s>.35,np.sin((s-.35)*14+rnd.uniform(0,6))*1.8,0); pk=.34; r=(half*2/W*.72)*np.where(s<pk,np.sin(s/pk*np.pi/2)**1.2,np.clip(1-(s-pk)/(1-pk),0,1)**.85)+.12; add(C,r,12)
        for _ in range(2):
            i=int(rnd.integers(22,34)); s2=rnd.choice([-1,1]); lt=rnd.uniform(22,56); D=C[i+1]-C[i]; D/=np.hypot(*D); Nn=np.array([D[1],-D[0]]); tt=np.linspace(0,1,14); add(C[i]+np.outer(tt,(D*.85+Nn*s2*.45)*lt)+np.c_[np.zeros(14),tt**2*lt*.2],r[i]*.5*(1-tt)**.9+.1,4)
    return out
def fillers(A,br,can,seed=9,minr=4.6,step=3.0,outer=7,n_out=130,maxn=900):
    """ornamental unnamed sprigs in the real gaps and around the silhouette"""
    rnd=np.random.default_rng(seed); N=[p for p in A if p.gen>1]; own,off,rd=proxies(N); ang=np.array([p.ang or 0 if p.meta['kind']=='leaf' else 0 for p in N]); pos=np.array([[p.x,p.y] for p in N]); C=pos[own]+np.c_[off*np.cos(ang[own]),off*np.sin(ang[own])]
    P=can.P; X,Y=np.meshgrid(np.arange(P[:,0].min()-14,P[:,0].max()+14,step),np.arange(P[:,1].min()-14,P[:,1].max()+14,step)); G=np.c_[X.ravel(),Y.ravel()]; G=G[can.d(G[:,0],G[:,1])<outer]; tr=cKDTree(C); d,i=tr.query(G,k=8); fr=(d-rd[i]).min(1); order=np.argsort(-fr); tk=[]; res=[]
    wood_pts=np.concatenate([b[1][::3] for b in br if b[3].max()<14]); wt=cKDTree(wood_pts)
    for q in order:
        if fr[q]<minr or len(res)>=maxn: break
        g=G[q]
        if tk and np.hypot(*(np.array(tk)-g).T).min()<fr[q]*1.25: continue
        tk.append(g); dd,wi=wt.query(g); res.append((g,float(min(fr[q],13)),wood_pts[wi]))
    return res
