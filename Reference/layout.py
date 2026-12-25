"""Organic tree layout: capacity-constrained territories -> sprigs -> rigid-body relaxation -> fibre branches."""
from core import *
from scipy.spatial import cKDTree
class Canopy:
    """dome silhouette: signed test in normalised coords"""
    def __init__(s,cx,cy,rx,ry_top,ry_bot,n=2.35,notch=0.0): s.cx,s.cy,s.rx,s.rt,s.rb,s.n,s.notch=cx,cy,rx,ry_top,ry_bot,n,notch
    def f(s,X,Y):
        u=np.abs(X-s.cx)/s.rx; dy=Y-s.cy; v=np.where(dy<0,-dy/s.rt,dy/s.rb)
        g=(u**s.n+v**s.n)**(1/s.n)
        if s.notch: # keep a valley free above the trunk
            w=np.exp(-((X-s.cx)/(s.notch*1.0))**2)*np.clip(dy/s.rb,0,1); g=g+w*0.75
        return g
def territories(pts,caps,sites,it=140):
    caps=np.asarray(caps,float); caps=caps/caps.sum()*len(pts); S=np.array(sites,float); W=np.zeros(len(caps)); span=np.ptp(pts,0).max()
    for t in range(it):
        d=((pts[:,None]-S[None])**2).sum(2)-W[None]; a=d.argmin(1); n=np.bincount(a,minlength=len(caps))
        W+= (caps-n)/caps.clip(1)*span*span*0.02*(1-0.6*t/it)
        W-=W.mean()
        for i in range(len(caps)):
            if n[i]: S[i]+= (pts[a==i].mean(0)-S[i])*0.35
    return a,S
def leaf_dims(p,font,sc,hname,short=1.0):
    b=ink(p.name,font); em=hname/0.62*sc; w=b.width()*em   # hname ~ alif height in mm
    L=max(34*sc,w+17*sc)*short; Wd=15.6*sc
    return L,Wd,em
def layout(R,canopy,hub,font,sc=1.0,hname=6.4,med=(0,0,16,12.4,9.6,8.2),seed=3,iters=900,medw=None,log=True,edge_k=0.35,angmax=62,gap=1.0,leafy=None):
    rnd=np.random.default_rng(seed); A=list(walk(R)); 
    for p in A:
        if p.kids or p.gen<=2:
            r=med[min(p.gen,len(med)-1)]*sc; b=ink(p.name,font); p.r=r; p.meta['kind']='med'; p.meta['w']=medw(p,r) if medw else r
        else: p.meta['kind']='leaf'; p.meta['L'],p.meta['W'],p.meta['em']=leaf_dims(p,font,sc,hname)
    def area(p): 
        a=(np.pi*(p.r+1.5)**2*1.15 if p.meta['kind']=='med' else p.meta['L']*p.meta['W']*0.86)
        return a+sum(area(k) for k in p.kids)
    # grid points in canopy
    step=4.0; gx=np.arange(canopy.cx-canopy.rx*1.05,canopy.cx+canopy.rx*1.05,step); gy=np.arange(canopy.cy-canopy.rt*1.05,canopy.cy+canopy.rb*1.05,step)
    X,Y=np.meshgrid(gx,gy); m=canopy.f(X,Y)<1.0; pts=np.c_[X[m],Y[m]]; carea=len(pts)*step*step
    tot=sum(area(k) for k in R.kids); 
    if log: print(f'canopy {carea:.0f} mm2, content {tot:.0f} mm2, fill {tot/carea:.2f}')
    hub=np.array(hub,float); R.x,R.y=hub
    def rec(p,pp,region):
        ks=p.kids; 
        if not ks: return
        if p is R:
            ca=np.cumsum([0]+[area(k) for k in ks]); mid=(ca[1:]+ca[:-1])/2/ca[-1]; th=np.radians(-14+mid*208); rr=0.55*canopy.rx
            sites=np.c_[hub[0]+rr*np.cos(th),hub[1]-rr*0.95*np.sin(th)-40]
        else:
            c=region.mean(0); d=c-pp; base=math.atan2(-d[1],d[0]); ca=np.cumsum([0]+[area(k) for k in ks]); mid=(ca[1:]+ca[:-1])/2/ca[-1]-.5
            rr=math.sqrt(len(region)*step*step)*0.36; th=base+mid*2.6
            sites=np.c_[c[0]+rr*np.cos(th),c[1]-rr*np.sin(th)]
        a,S=territories(region,[area(k) for k in ks],sites) if len(ks)>1 else (np.zeros(len(region),int),region.mean(0)[None])
        for i,k in enumerate(ks):
            reg=region[a==i]
            if len(reg)==0: reg=S[i][None]
            c=reg.mean(0)
            if k.meta['kind']=='med':
                far=[g for g in k.kids]; tgt=c+(pp-c)*(0.30 if k.gen<4 else 0.22); k.x,k.y=tgt
            else: k.x,k.y=c
            rec(k,np.array([k.x,k.y]),reg)
    rec(R,hub,pts)
    N=[p for p in A if p is not R]; idx={p:i for i,p in enumerate(N)}; n=len(N)
    pos=np.array([[p.x,p.y] for p in N]); isleaf=np.array([p.meta['kind']=='leaf' for p in N]); par=np.array([idx.get(p.parent,-1) for p in N])
    a=np.array([(p.meta['L']/2 if p.meta['kind']=='leaf' else 0) for p in N]); bw=np.array([(p.meta['W']/2 if p.meta['kind']=='leaf' else p.r) for p in N])
    ppos=lambda i: pos[par[i]] if par[i]>=0 else hub
    PP=lambda: np.where((par>=0)[:,None],pos[par.clip(0)],hub[None])
    d=pos-PP(); ang=np.arctan2(d[:,1],d[:,0]); am=math.radians(angmax)
    def clampang(t):
        # keep text readable: axis within +-angmax of horizontal
        c=np.cos(t); base=np.where(c>=0,0,np.pi); dt=(t-base+np.pi)%(2*np.pi)-np.pi; return base+np.clip(dt,-am,am)
    ang=np.where(isleaf,clampang(ang),0)
    # collision proxies: leaf = 5 circles of tapering radius on the axis; medallion = 1 (or 3 for wide cartouches)
    ks=np.array([-.80,-.42,0,.42,.80]); kr=np.array([.40,.82,1.0,.82,.40])
    own=[];off=[];rad_=[]
    for i in range(n):
        if isleaf[i]:
            for kk,rr in zip(ks,kr): own.append(i);off.append(kk*a[i]);rad_.append(rr*bw[i])
        else:
            w=N[i].meta['w']; r=bw[i]
            if w>r*1.15:
                for q in np.linspace(-(w-r),(w-r),3): own.append(i);off.append(q);rad_.append(r)
            else: own.append(i);off.append(0);rad_.append(r)
    own=np.array(own);off=np.array(off);rad_=np.array(rad_)+gap/2
    parr=np.array([ (N[par[i]].r if par[i]>=0 else 10) for i in range(n)])
    vel=np.zeros_like(pos)
    for t in range(iters):
        T=t/iters; ca,sa=np.cos(ang),np.sin(ang); C=pos[own]+np.c_[off*ca[own],off*sa[own]]
        tree=cKDTree(C); pr=tree.query_pairs(2*rad_.max(),output_type='ndarray'); 
        i,j=pr[:,0],pr[:,1]; ok=own[i]!=own[j]; i,j=i[ok],j[ok]; dv=C[j]-C[i]; dist=np.hypot(dv[:,0],dv[:,1])+1e-6; pen=rad_[i]+rad_[j]-dist; ok=pen>0; i,j,dv,dist,pen=i[ok],j[ok],dv[ok],dist[ok],pen[ok]
        nrm=dv/dist[:,None]; mi=np.where(isleaf[own[i]],1.0,.55); mj=np.where(isleaf[own[j]],1.0,.55); s_=mi+mj; k=0.42
        F_=np.zeros_like(pos); cnt=np.zeros(n); tq=np.zeros(n)
        pi=-(nrm*(pen*mi/s_*k)[:,None]); pj=nrm*(pen*mj/s_*k)[:,None]
        np.add.at(F_,own[i],pi); np.add.at(F_,own[j],pj)
        for q,pv in((i,pi),(j,pj)):
            r_=C[q]-pos[own[q]]; np.add.at(tq,own[q],r_[:,0]*pv[:,1]-r_[:,1]*pv[:,0])
        # springs
        P_=PP(); base=pos-np.c_[a*ca,a*sa]; e=np.where(isleaf[:,None],base,pos)-P_; de=np.hypot(e[:,0],e[:,1])+1e-6
        rest=np.where(isleaf,parr+2.0*sc,0); far=de-rest; fade=1-0.55*T
        kl=np.where(isleaf,0.055,0.006 if True else 0)*fade
        mask=isleaf|(par>=0)
        pull=-(e/de[:,None])*(np.where(isleaf,far,np.maximum(0,de-parr-bw-10*sc))*kl)[:,None]
        F_+=np.where(mask[:,None],pull,0)
        r_=-np.c_[a*ca,a*sa]; tq+=np.where(isleaf,(r_[:,0]*pull[:,1]-r_[:,1]*pull[:,0])*0.6,0)
        # preferred leaf angle: outward, flattened
        want=clampang(np.arctan2(e[:,1]*0.8,e[:,0])); da=(want-ang+np.pi)%(2*np.pi)-np.pi
        ang_new=ang+np.where(isleaf,0.03*fade*da+np.clip(tq/(np.maximum(a,1)**2*0.55),-.12,.12),0)
        # containment on circle proxies
        g=canopy.f(C[:,0],C[:,1]); h=1.5; gx_=(canopy.f(C[:,0]+h,C[:,1])-canopy.f(C[:,0]-h,C[:,1]))/(2*h); gy_=(canopy.f(C[:,0],C[:,1]+h)-canopy.f(C[:,0],C[:,1]-h))/(2*h)
        gn=np.hypot(gx_,gy_)+1e-6; out=(g-1)/gn+rad_; o=out>0
        if o.any(): np.add.at(F_,own[o],-np.c_[gx_[o]/gn[o],gy_[o]/gn[o]]*(np.minimum(out[o],12)*0.16)[:,None])
        # medallions stay off foreign branches
        if edge_k and t%2==0:
            med_=np.where(~isleaf)[0]; A0=P_[med_]; B0=pos[med_]
            for q in med_:
                ab=B0-A0; ap=pos[q]-A0; tt=np.clip((ap*ab).sum(1)/((ab**2).sum(1)+1e-6),0,1); cl=A0+ab*tt[:,None]; dd=pos[q]-cl; L_=np.hypot(dd[:,0],dd[:,1])+1e-6
                bad=(L_<bw[q]+3*sc)&(med_!=q)&(par[med_]!=q)&(med_!=par[q])&(par[med_]!=par[q])
                if bad.any(): F_[q]+=((dd[bad]/L_[bad][:,None])*((bw[q]+3*sc-L_[bad])*edge_k*0.4)[:,None]).sum(0)
        noise=rnd.normal(0,1,pos.shape)*0.6*sc*(1-T)**2*(t<iters*.6)
        step_=np.clip(F_,-4,4)+noise; vel=vel*0.35+step_; pos=pos+vel
        ang=np.where(isleaf,clampang(ang_new),0)
    worst=pen.max() if len(pen) else 0
    if log: print(f'residual max penetration {max(0,worst-gap):.2f} mm (gap {gap}), overlapping pairs beyond gap: {(pen>gap).sum()}')
    for i,p in enumerate(N): p.x,p.y=map(float,pos[i]); p.ang=float(ang[i])
    R.x,R.y=map(float,hub); return A
# ---------- fibres
def lerp(a,b,t): return a+(b-a)*t
def branches(R,base,trunk_r=34,exp=0.62,per=2,seed=1,sway=0.0,samples=22,min_r=0.55,first=None):
    """returns list of (person, centre pts, radius array, [fibre polylines (pts,u array)]) ; trunk from base to hub is edge of R"""
    rnd=np.random.default_rng(seed)
    def W(p):
        w=per if not p.kids else sum(W(k) for k in p.kids); p.meta['w8']=w; return w
    WT=W(R); rad=lambda p: max(min_r,trunk_r*(p.meta['w8']/WT)**exp)
    out=[]
    # order children by angle seen from the parent so fibres never cross
    def dirv(p,q): v=np.array([q[0]-p[0],q[1]-p[1]],float); return v/(np.hypot(*v)+1e-9)
    up=np.array([0,-1.0])
    def tangent(p):
        if p is R: return up
        pin=dirv((p.parent.x,p.parent.y),(p.x,p.y)); 
        if not p.kids: return np.array([math.cos(p.ang),math.sin(p.ang)]) if p.meta['kind']=='leaf' else pin
        o=np.zeros(2)
        for k in p.kids: o+=dirv((p.x,p.y),(k.x,k.y))*k.meta['w8']
        o/= (np.hypot(*o)+1e-9); t=pin*0.62+o*0.38; return t/np.hypot(*t)
    def edge(p,A0,TA,NA,ra,w0,wp,B0,TB,rb,phase):
        """child occupies share [w0,w0+w]/wp of parent's section"""
        w=p.meta['w8']; c=((w0+w/2)/wp*2-1)*ra; share=ra*w/wp
        L=np.hypot(*(B0-A0)); P0=A0+NA*c; h1=TA*L*0.62; h2=TB*L*0.55
        t=np.linspace(0,1,samples); H=lambda t:(np.outer((1-t)**3,P0)+np.outer(3*(1-t)**2*t,P0+h1)+np.outer(3*(1-t)*t*t,B0-h2)+np.outer(t**3,B0))
        C=H(t); d=np.gradient(C,axis=0); d/=np.hypot(d[:,0],d[:,1])[:,None]+1e-9; Nn=np.c_[-d[:,1],d[:,0]]
        ease=t*t*(3-2*t); r=share+(rb-share)*np.minimum(1,ease*1.6)
        return C,Nn,r,d
    def rec(p,C0,T0,N0,r0):
        ks=sorted(p.kids,key=lambda k: ((np.array([k.x,k.y])-C0)@N0)/(abs((np.array([k.x,k.y])-C0)@T0)+0.35*np.hypot(k.x-C0[0],k.y-C0[1])+1)); w0=0; wp=p.meta['w8']
        for k in ks:
            if k.meta['kind']=='leaf': B=np.array([k.x-math.cos(k.ang)*k.meta['L']*0.46,k.y-math.sin(k.ang)*k.meta['L']*0.46])
            else: B=np.array([k.x,k.y])
            TB=tangent(k); C,Nn,r,d=edge(k,C0,T0,N0,r0,w0,wp,B,TB,rad(k),0)
            out.append((k,C,Nn,r)); 
            if k.kids: rec(k,C[-1],d[-1],Nn[-1],r[-1])
            w0+=k.meta['w8']
    base=np.array(base,float); hub=np.array([R.x,R.y]); L=np.hypot(*(hub-base)); t=np.linspace(0,1,40)
    C=np.outer((1-t)**3,base)+np.outer(3*(1-t)**2*t,base+[sway,-L*.36])+np.outer(3*(1-t)*t*t,hub+[-sway*.4,L*.36])+np.outer(t**3,hub)
    d=np.gradient(C,axis=0); d/=np.hypot(d[:,0],d[:,1])[:,None]; Nn=np.c_[-d[:,1],d[:,0]]
    r=trunk_r*(1+0.85*np.exp(-t*7.5)+0.10*t**3); out.append((R,C,Nn,r)); rec(R,C[-1],d[-1],Nn[-1],r[-1])
    return out
