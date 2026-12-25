"""Finds the palm: angles and bend of the 21 fronds, every plaque and every leaflet.  `python engine/nakhla_solve.py <seconds> <seed> [start.npz]`  writes nk/lay_<ar|tr>_<seed>.npz"""
import ctypes,json; from nakhla_layout import *
FR=fronds(); N=len(FR); ITEMS=[(i,it) for i,f in enumerate(FR) for it in f.items]; TOT=len(ITEMS); cnt=np.array([len(f.items) for f in FR],np.int32); start=np.r_[0,np.cumsum(cnt)[:-1]].astype(np.int32); grp=np.array([f.son for f in FR],np.int32)
SMALL=max(0.,min(1.,(90-TOT)/40))   # 1 for families up to about 70 names
SO=os.environ.get('SO','ns9.so')
def obstacles():
    hx,hy=H; o=[(hx,hy+y,35) for y in range(6,330,14)]+[(hx+x,718,25) for x in(-36,-18,18,36)]
    for sx in(-1,1):
        for x,y,r in ((50,62,17),(56,84,20),(56,106,20),(54,126,17)): o.append((hx+sx*x,hy+y,r))
    return np.array(o,float)
CONF=np.array([H[0],H[1],55.*SCG**.6,53.*SCG**.6, 41.,659.,178.,806., 62.,.9+.9*(SC-1),12.2,2.4,SON_W,SON_H,14.,352.,12.5, 42*SCG,140.*min(1.1,SCG),1., SMALL*8*SC+1.,.10*SMALL])
def init(seed):
    rnd=np.random.default_rng(seed); w=np.array([c*.62*(1-.8*SMALL)+7 for c in cnt],float); g=np.zeros(N); 
    for i in range(1,N): g[i]=g[i-1]+(w[i]+w[i-1])/2+(9 if grp[i]!=grp[i-1] else 0)
    t=-42+264*(g-g[0])/(g[-1]-g[0]) if N<16 else -46+272*(g-g[0])/(g[-1]-g[0]); D=26+40*np.abs(np.cos(np.radians(t))); rm=SCG*np.array([[52,92][(i-np.where(grp==grp[i])[0][0])%2] for i in range(N)],float); return np.r_[t+rnd.normal(0,1.5,N),D,rm]
def solve(secs,seed,p0=None,T0=60.):
    lib=ctypes.CDLL(S+'/nk/'+SO); d=lambda a:np.ascontiguousarray(a,float).ctypes.data_as(ctypes.POINTER(ctypes.c_double)); n_=lambda a:np.ascontiguousarray(a,np.int32).ctypes.data_as(ctypes.POINTER(ctypes.c_int))
    ty=np.array([it[0]=='plaque' for _,it in ITEMS],np.int32); a=np.array([it[2] for _,it in ITEMS],float); b=np.array([it[3] for _,it in ITEMS],float); gw=np.array([f.gw for f in FR],float); ob=obstacles(); par=np.r_[np.array(init(seed) if p0 is None else p0[:3*N],float),init(0)]
    s=np.zeros(TOT);dl=np.zeros(TOT);th=np.zeros(TOT);sd=np.zeros(TOT,np.int32);oxy=np.zeros(20);info=np.zeros(2,np.int32); lib.anneal.restype=ctypes.c_double; cd=ctypes.c_double
    c=lib.anneal(N,TOT,n_(grp),n_(start),n_(cnt),n_(ty),d(a),d(b),d(gw),cd(G_H),d(ob),len(ob),d(CONF),cd(secs),cd(T0),seed,d(par),d(s),sd.ctypes.data_as(ctypes.POINTER(ctypes.c_int)),d(dl),d(th),d(oxy),info.ctypes.data_as(ctypes.POINTER(ctypes.c_int)))
    return dict(cost=c,fail=int(info[0]),evals=int(info[1]),par=par,s=s,sd=sd,dl=dl,th=th,O=oxy.reshape(-1,2)[:grp.max()+1])
def stems(par,O):
    th,D=par[:N],par[N:2*N]; s=np.arange(M)*DS; sg=np.where(np.cos(np.radians(th))>=0,1,-1); ph=np.radians(th[:,None]-sg[:,None]*D[:,None]*(s[None]/330)**1.7); d=np.stack([np.cos(ph),-np.sin(ph)],2); C=np.zeros((N,M,2)); C[:,1:]=np.cumsum((d[:,1:]+d[:,:-1])/2*DS,1); return C+O[grp][:,None],ph
def debug(L,out,px=1500):
    C,ph=stems(L['par'],L['O']); rm=L['par'][2*N:]
    def d(c):
        c.drawColor(rgb('#F4EFE4')); [c.drawCircle(x,y,r,fill('#d9c9a0',.6)) for x,y,r in obstacles()]
        for i in range(N): c.drawPath(smooth(C[i][:160:6]),stroke(['#7a6a3a','#3a6a7a'][FR[i].son%2],1.6))
        for (i,it),s,sd,th in zip(ITEMS,L['s'],L['sd'],L['th']):
            if s<0: continue
            b=np.array([np.interp(s,np.arange(M)*DS,C[i][:,q]) for q in(0,1)])
            if it[0]=='plaque': c.drawRoundRect(skia.Rect.MakeXYWH(b[0]-it[2],b[1]-it[3],2*it[2],2*it[3]),4,4,fill('#fffbe8')); c.drawRoundRect(skia.Rect.MakeXYWH(b[0]-it[2],b[1]-it[3],2*it[2],2*it[3]),4,4,stroke('#1d3a2c',.8)); c.drawPath(text_path(it[1].name,FN,size=it[4],cx=b[0],cy=b[1]),fill('#22301f')); continue
            LL,W=it[2],it[3]; u=np.array([math.cos(th),-math.sin(th)]); m=b+u*(1+LL/2); c.save(); c.translate(*map(float,m)); c.rotate(-math.degrees(th)); q=list(np.c_[XS*LL-LL/2,RS*W/2]); c.drawPath(smooth(q+[(x,-y) for x,y in q[::-1][1:-1]],True),fill('#C6A052' if it[1].late else ['#24513d','#3b6442','#2a5350'][FR[i].son%3]))
            if math.cos(th)<0: c.rotate(180)
            c.drawPath(text_path(it[1].name,FN,size=it[4]),fill('#ffffff')); c.restore()
        for i,f in enumerate(FR):
            x,y=C[i][int(rm[i]/DS)]; c.drawRoundRect(skia.Rect.MakeXYWH(x-f.gw,y-G_H,2*f.gw,2*G_H),5,5,fill('#12332b')); f.g and c.drawPath(text_path(f.g.name,FN,size=f.gem,cx=x,cy=y),fill('#ffffff'))
        for (x,y),k in zip(L['O'],R.kids): c.drawRoundRect(skia.Rect.MakeXYWH(x-SON_W,y-SON_H,2*SON_W,2*SON_H),6,6,fill('#5b1a1e')); c.drawPath(text_path(k.name,FN,width=26,height=15,cx=x,cy=y),fill('#ffffff'))
    render(d,700,1000,out,png_px=px,pdf=False)
if __name__=='__main__':
    secs,seed=float(sys.argv[1]),int(sys.argv[2]); p0=np.load(sys.argv[3])['par'] if len(sys.argv)>3 else None; L=solve(secs,seed,p0,T0=float(sys.argv[4]) if len(sys.argv)>4 else 60.); print(TAGL,seed,'SC %.2f %.2f'%(SC,SCG),'cost',round(L['cost'],1),'fail',L['fail'],'evals',L['evals'],'items',TOT); np.savez(f'nk/lay_{TAGL}_{seed}.npz',**L); debug(L,f'nk/dbg_{TAGL}_{seed}')
