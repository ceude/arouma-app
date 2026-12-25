"""Layout that keeps the lineage readable: no plate on a foreign limb, no limb under a foreign plate, no crossing limbs, every name inside its leaf."""
from oak import *; from hand import seat,_pts,_hw; from core import text_path
import functools
@functools.lru_cache(4000)
def fit_leaf(name,font,em,Lmin,W):
    """shortest leaf that holds every stroke and dot of the name; long names get a longer leaf, only then smaller letters"""
    for s in(1,.96,.92,.88):
        P=_pts(text_path(name,font,size=em*s,cx=0,cy=0)); L0=max(Lmin,np.ptp(P[:,0])*1.10)
        for L in np.arange(L0,L0*1.30,1.0):
            for dx in np.linspace(-.05,.05,5)*L:
                if (abs(P[:,0]+dx)<L*.455).all() and (abs(P[:,1])<=_hw(P[:,0]+dx,L,W)*.86).all(): return float(L),float(em*s)
    return float(L0*1.30),float(em*.88)
def prep(R,font,sc,hname,med,medw,leafL):
    for p in walk(R):
        if p.kids or p.gen<=2: r=med[min(p.gen,len(med)-1)]*sc; p.r=r; p.meta['kind']='med'; p.meta['w']=medw(p,r) if medw else r
        else: W=leafL[2]*sc; L,em=fit_leaf(p.name,font,hname/.62*sc,leafL[0]*sc,W); p.meta.update(kind='leaf',L=L,W=W,em=em)
def content(p,pad=1.5): return (np.pi*(p.r+pad)*(p.meta['w']+pad)*1.15 if p.meta['kind']=='med' else p.meta['L']*p.meta['W']*.86)+sum(content(k) for k in p.kids)
def fams(R): return {q:i for i,k in enumerate(R.kids) for q in walk(k)}
def pack(R,can,hub,base,font,trunk,sc=1.0,hname=6.4,med=(0,0,16,12.4,10.4,9.4),medw=None,seed=3,iters=2600,angmax=60,gap=1.3,arc=(8,172),fan=(160,205,15),leafL=(33,17,16.2),inset={2:.46,3:.34,4:.16},drift_k=(.05,.07),anchor=.04,pmax=.9,fgap=5.,sun=None,log=True,clear=2.2,LL=0):
    """sun = dict of limbs() keywords"""
    rnd=np.random.default_rng(seed); prep(R,font,sc,hname,med,medw,leafL); A=list(walk(R)); f=fams(R); hub=np.array(hub,float); R.x,R.y=hub
    step=4.; P=can.P; X,Y=np.meshgrid(np.arange(P[:,0].min(),P[:,0].max(),step),np.arange(P[:,1].min(),P[:,1].max(),step)); m=can.d(X,Y)<-2; pts=np.c_[X[m],Y[m]]; car=len(pts)*step**2
    if log: print(f'canopy {car:.0f} content {sum(content(k) for k in R.kids):.0f} fill {sum(content(k) for k in R.kids)/car:.2f}')
    def rec(p,pp,region):
        """pie slices round the plate: a straight line from the plate to anything in a slice stays in that slice, so nothing can cross"""
        ks=p.kids
        if not ks: return
        o=np.array([p.x,p.y]); d=region-o; th=np.arctan2(-d[:,1],d[:,0])
        if p is R: cut=math.radians(-90); lst=ks
        else:
            v=pp-o; cut=math.atan2(-v[1],v[0]); lf=[k for k in ks if not k.kids]; br=[k for k in ks if k.kids]; h=len(lf)//2 if br else 0; lst=lf[:h]+br+lf[h:]
        rel=(th-cut)%(2*np.pi); o_=np.argsort(rel+rnd.uniform(0,1e-6,len(rel))); ca=np.cumsum([0]+[content(k) for k in lst]); ix=np.round(ca/ca[-1]*len(region)).astype(int)
        for i,k in enumerate(lst):
            s=o_[ix[i]:ix[i+1]]; reg=region[s] if len(s) else (o+np.array([0,-10.]))[None]; c=reg.mean(0)
            if p is R:   # the five sons stand in an even fan round the head of the trunk
                w=np.array([content(q) for q in lst])**.7; mid=(np.cumsum(w)-w/2)/w.sum(); q=math.radians(arc[0]+mid[i]*(arc[1]-arc[0])); k.x,k.y=o[0]+fan[0]*math.cos(q),o[1]-fan[1]*math.sin(q)-fan[2]; rec(k,o,reg); continue
            if k.meta['kind']=='med': k.x,k.y=c+(o-c)*inset.get(k.gen,.1); rec(k,o,reg)
            else: v=c-o; v/=np.hypot(*v)+1e-6; k.x,k.y=o+v*min(np.hypot(*(c-o)),p.r+k.meta['L']*.6+3)
    rec(R,None,pts)
    N=[p for p in A if p is not R]; idx={p:i for i,p in enumerate(N)}; n=len(N); pos=np.array([[p.x,p.y] for p in N]); lf=np.array([p.meta['kind']=='leaf' for p in N]); par=np.array([idx.get(p.parent,-1) for p in N]); has=par>=0; F0=np.array([f[p] for p in N]); gen=np.array([p.gen for p in N])
    a=np.array([p.meta['L']/2 if q else 0 for p,q in zip(N,lf)]); bw=np.array([p.meta['W']/2 if q else p.r for p,q in zip(N,lf)]); am=math.radians(angmax); PP=lambda: np.where(has[:,None],pos[par.clip(0)],hub[None])
    def cl(t): b=np.where(np.cos(t)>=0,0,np.pi); return b+np.clip((t-b+np.pi)%(2*np.pi)-np.pi,-am,am)
    e=pos-PP(); ang=np.where(lf,cl(np.arctan2(e[:,1],e[:,0])),0); own,off,rd=proxies(N,gap); parr=np.array([N[par[i]].meta['w']*.5+N[par[i]].r*.5 if has[i] else 10 for i in range(n)]); vel=np.zeros_like(pos); LC=None; lp=np.zeros_like(pos)
    home=pos[gen==2].copy()
    # pressure field: crowded places push gently towards empty ones, neighbours move together so nothing gets tangled
    from scipy.fft import dctn,idctn
    gx0,gy0=P.min(0)-12; nx,ny=(np.ceil((P.max(0)+12-[gx0,gy0])/step)).astype(int)+1; GX,GY=np.meshgrid(gx0+np.arange(nx)*step,gy0+np.arange(ny)*step); inside=can.d(GX,GY)<0; kx=np.pi*np.arange(nx)/nx; ky=np.pi*np.arange(ny)/ny; K2=(kx[None]**2+ky[:,None]**2); K2[0,0]=1; pa=np.pi*rd**2; ar=np.array([p.meta['L']*p.meta['W']*.80 if q else np.pi*p.r*p.meta['w']*1.05 for p,q in zip(N,lf)]); pa*=(ar/np.bincount(own,pa,n))[own]; press=None; E_=np.zeros_like(pos)
    def field(C):
        rho=np.zeros((ny,nx)); 
        def dep(Q,v): u=(Q[:,0]-gx0)/step; w=(Q[:,1]-gy0)/step; i0=np.clip(u.astype(int),0,nx-2); j0=np.clip(w.astype(int),0,ny-2); fu,fw=u-i0,w-j0; [np.add.at(rho,(j0+b,i0+a_),v*(fu if a_ else 1-fu)*(fw if b else 1-fw)) for a_ in(0,1) for b in(0,1)]
        dep(C,pa/step**2); m_=(LG<=3)&(LC[:,1]<hub[1]-20); dep(LC[m_],2*LR[m_]*4/step**2*.8); rho=gaussian_filter(rho,1.6); tgt=rho[inside].mean(); rho=np.where(inside,rho,np.where(GY>hub[1]-30,tgt*1.4,tgt*1.15))-tgt; rho-=rho.mean(); ph=idctn(dctn(rho,type=2)/K2,type=2); gy_,gx_=np.gradient(ph); return -gx_,-gy_
    for t in range(iters):
        T=t/iters
        if t%25==0:
            for i,p in enumerate(N): p.x,p.y=map(float,pos[i]); p.ang=float(ang[i])
            c_=[];r_l=[];o_l=[];t_l=[]
            for b in limbs(R,base,**trunk):
                k=b[0]
                if k.meta['kind']!='med': continue
                C,Ln=resample(b[1],max(4,int(LineString(b[1]).length/4))); u=np.linspace(0,1,len(C)); rr=np.interp(u,np.linspace(0,1,len(b[3])),b[3]); c_.append(C); r_l.append(rr); o_l.append(np.full(len(C),idx[k])); t_l.append(u)
            LC=np.concatenate(c_); LR=np.concatenate(r_l); LO=np.concatenate(o_l); LT=np.concatenate(t_l); LTr=cKDTree(LC); LP=par[LO]; LG=gen[LO]
        ca,sa=np.cos(ang),np.sin(ang); C=pos[own]+np.c_[off*ca[own],off*sa[own]]; tr=cKDTree(C); pr=tr.query_pairs(2*rd.max()+fgap,output_type='ndarray'); i,j=pr[:,0],pr[:,1]; ok=own[i]!=own[j]; i,j=i[ok],j[ok]
        extra=np.where(F0[own[i]]!=F0[own[j]],fgap*min(1,T*2),0); dv=C[j]-C[i]; ds=np.hypot(dv[:,0],dv[:,1])+1e-6; hard=rd[i]+rd[j]-ds; pen=np.where(hard>0,hard+extra*.35,(hard+extra)*.35); ok=pen>0; i,j,dv,ds,pen,hard=i[ok],j[ok],dv[ok],ds[ok],pen[ok],hard[ok]; nr=dv/ds[:,None]; mi=np.where(lf[own[i]],1,.45); mj=np.where(lf[own[j]],1,.45); s_=mi+mj; k=(.40+.12*T)*(1 if T<.8 else 1.25)*min(1,.15+T*5)
        F_=np.zeros_like(pos); tq=np.zeros(n); pi=-(nr*(pen*mi/s_*k)[:,None]); pj=nr*(pen*mj/s_*k)[:,None]; np.add.at(F_,own[i],pi); np.add.at(F_,own[j],pj)
        for q,pv in((i,pi),(j,pj)): r_=C[q]-pos[own[q]]; np.add.at(tq,own[q],r_[:,0]*pv[:,1]-r_[:,1]*pv[:,0])
        # limbs: plates never on a foreign limb; leaves keep off the big ones
        sp=tr.sparse_distance_matrix(LTr,rd.max()+LR.max()+clear*sc+1,output_type='coo_matrix'); q_,l=sp.row,sp.col; ow=own[q_]; lim=LO[l]; rel=(ow!=lim)&(ow!=LP[l]); q_,l,ow,lim,dd=q_[rel],l[rel],ow[rel],lim[rel],sp.data[rel]
        leaf=lf[ow]; same=F0[ow]==F0[lim]; sib=(par[ow]==LP[l])|(par[ow]==lim); g2=LG[l]==2
        w_=np.where(~leaf,.5,np.where(sib,.06,np.where(~same,np.where(g2,.45,np.where(LG[l]==3,.3,.10)),np.where(g2,.22,.05)))); need=rd[q_]+LR[l]+np.where(~leaf,clear*sc,np.where(~same&g2,2.5,0))-dd; ok=need>0; q_,l,ow,lim,dd,w_,need=q_[ok],l[ok],ow[ok],lim[ok],dd[ok],w_[ok],need[ok]
        if len(q_):
            nv=(C[q_]-LC[l])/(dd[:,None]+1e-6); push=nv*(np.minimum(need,8)*w_)[:,None]*min(1,.25+T*5)*(1 if T<.8 else .7); cn=np.bincount(ow*n+lim,minlength=n*n)[ow*n+lim]; push/=cn[:,None]**.7; np.add.at(F_,ow,push); mv=~lf[ow]; back=-push*.45
            np.add.at(F_,lim[mv],(back*LT[l][:,None])[mv]); hp=mv&(LP[l]>=0); np.add.at(F_,LP[l][hp],(back*(1-LT[l])[:,None])[hp])
        if LL and t%5==0 and T>.08:
            pp=LTr.query_pairs(26*sc,output_type='ndarray'); u,v=pp[:,0],pp[:,1]; ok=(LO[u]!=LO[v])&(LP[u]!=LO[v])&(LP[v]!=LO[u])&(LP[u]!=LP[v])&~((LG[u]==2)&(LG[v]==2)); u,v=u[ok],v[ok]; dl=LC[v]-LC[u]; dq=np.hypot(dl[:,0],dl[:,1])+1e-6; nd=LR[u]+LR[v]+4*sc-dq; ok=nd>0; u,v,dl,dq,nd=u[ok],v[ok],dl[ok],dq[ok],nd[ok]; lp=np.zeros_like(pos)
            if len(u):
                ph=dl/dq[:,None]*(np.minimum(nd,6)*.10)[:,None]
                for z,sg in((u,-1),(v,1)):
                    np.add.at(lp,LO[z],sg*ph*LT[z][:,None]); hp=LP[z]>=0; np.add.at(lp,LP[z][hp],(sg*ph*(1-LT[z])[:,None])[hp])
        if T>.08: F_+=np.clip(lp,-1.2,1.2)
        P_=PP(); ax=np.c_[a*ca,a*sa]; e=np.where(lf[:,None],pos-ax,pos)-P_; de=np.hypot(e[:,0],e[:,1])+1e-6; fade=max(.25,1-T/.92); far=np.where(lf,de-parr-1.8*sc,0); kl=.075*(.35+.65*fade)
        pull=-(e/de[:,None])*np.where(lf,np.clip(far,-6,40)*kl,np.where(has,np.maximum(0,de-parr-bw-22*sc)*.006*fade,0))[:,None]; F_+=pull; r_=-ax; tq+=np.where(lf,(r_[:,0]*pull[:,1]-r_[:,1]*pull[:,0])*.6,0)
        want=cl(np.arctan2(e[:,1]*.85,e[:,0])); da=(want-ang+np.pi)%(2*np.pi)-np.pi; ang2=ang+np.where(lf,.03*fade*da+np.clip(tq/(np.maximum(a,1)**2*.55),-.1,.1),0)
        g=can.d(C[:,0],C[:,1]); h=2.; gx=can.d(C[:,0]+h,C[:,1])-can.d(C[:,0]-h,C[:,1]); gy=can.d(C[:,0],C[:,1]+h)-can.d(C[:,0],C[:,1]-h); gn=np.hypot(gx,gy)+1e-6; out=g+rd; o=out>0; np.add.at(F_,own[o],-np.c_[gx[o]/gn[o],gy[o]/gn[o]]*(np.minimum(out[o],12)*.16)[:,None])
        if t%8==0 and T<.85:
            allc=np.r_[C,LC[LG<=3]]; ow_=np.r_[own,np.full((LG<=3).sum(),n)]; _,near=cKDTree(allc).query(pts); bo=ow_[near]; cnt=np.bincount(bo,minlength=n+1).clip(1)[:n]; cen=np.c_[np.bincount(bo,pts[:,0],n+1)[:n]/cnt,np.bincount(bo,pts[:,1],n+1)[:n]/cnt]; drift=(cen-pos)*(np.bincount(bo,minlength=n+1)[:n]>0)[:,None]
        if t%6==0 and T<.93:
            ex,ey=field(C); u=(C[:,1]-gy0)/step,(C[:,0]-gx0)/step; ex=map_coordinates(ex,u,order=1,mode='nearest'); ey=map_coordinates(ey,u,order=1,mode='nearest'); E_=np.c_[np.bincount(own,ex*pa,n),np.bincount(own,ey*pa,n)]/np.bincount(own,pa,n)[:,None]
            if press is None: press=pmax/np.percentile(np.hypot(*E_.T),90)
        if T<.93: F_+=np.clip(E_*press,-1.6,1.6)*np.where(gen==2,.3,1)[:,None]
        if T<.85: F_+=drift*np.where(lf,*drift_k)[:,None]*(1-T/.85)**.5
        F_[gen==2]+=(home-pos[gen==2])*anchor*(1 if T<.7 else .5)
        vel=vel*.35+np.clip(F_,-2.5,2.5)+rnd.normal(0,1,pos.shape)*.12*sc*max(0,1-T/.4)**2; vel=np.clip(vel,-2,2); pos=pos+vel; ang=np.where(lf,cl(ang2),0)
    for i,p in enumerate(N): p.x,p.y=map(float,pos[i]); p.ang=float(ang[i])
    if log: print('residual',round(float(max(0,(hard.max() if len(hard) else 0)-gap)),2))
    return A
