"""take a finished layout, push apart the last touching leaves, rebuild the limbs"""
import sys,os,pickle; modn,src,dst=sys.argv[1:4]; N=int(sys.argv[4]) if len(sys.argv)>4 else 260; os.environ['SEED']='1'; sys.argv=['x']; import importlib; import oak; from hand import *; from shapely.strtree import STRtree; from shapely.geometry import Polygon,Point; from shapely import affinity; MOD=importlib.import_module(modn)
sys.setrecursionlimit(5000); R0,A0,can0,_=pickle.load(open(src,'rb')); G={}
def base(p,g=.55):
    if p.meta['kind']=='leaf':
        k=(p.meta['L'],p.meta['W']); 
        if k not in G:
            _,_,w=oak.leaf_shape(*k); it=skia.PathMeasure(w,False); ln=it.getLength(); G[k]=Polygon([(lambda a:(a[0].x(),a[0].y()))(it.getPosTan(ln*i/48)) for i in range(48)]).buffer(g)
        return affinity.rotate(G[k],math.degrees(p.ang),origin=(0,0))
    return affinity.scale(Point(0,0).buffer(1),p.meta['w']+g,p.r+g)
def fake(R,can,hub,*a,**k):
    A=A0
    B=[p for p in A if p is not R]; print('before',oak.measure(A,FN)); home=np.array([[p.x,p.y] for p in B]); shp=[base(p) for p in B]
    for it in range(N):
        polys=[affinity.translate(s,p.x,p.y) for s,p in zip(shp,B)]; T=STRtree(polys); mv=np.zeros((len(B),2)); n=0
        for i,g in enumerate(polys):
            for j in T.query(g):
                if j<=i: continue
                I=g.intersection(polys[j]); 
                if I.area<.25: continue
                n+=1; c=I.centroid; d=np.array([B[j].x-B[i].x,B[j].y-B[i].y]); e=np.array([polys[j].centroid.x-c.x,polys[j].centroid.y-c.y])-np.array([g.centroid.x-c.x,g.centroid.y-c.y]); d=e/(np.hypot(*e)+1e-6)
                mr=I.minimum_rotated_rectangle; xs=np.array(mr.exterior.coords) if mr.geom_type=='Polygon' else None
                if xs is not None:
                    a,b=xs[1]-xs[0],xs[2]-xs[1]; s=a if np.hypot(*a)<np.hypot(*b) else b; s=s/(np.hypot(*s)+1e-6); s=s if s@d>0 else -s; dep=min(np.hypot(*a),np.hypot(*b)); d=(s*.75+d*.25); d/=np.hypot(*d); st=min(.8,dep*.5)
                else: st=.2
                wi=.35 if B[i].meta['kind']=='med' else 1; wj=.35 if B[j].meta['kind']=='med' else 1; mv[i]-=d*st*wi; mv[j]+=d*st*wj
        cur=np.array([[p.x,p.y] for p in B]); mv+=(home-cur)*.004; mv=np.clip(mv,-1,1)
        for p,m in zip(B,mv): p.x+=float(m[0]); p.y+=float(m[1])
        if n==0: break
    print('it',it,'left',n,'moved max',round(float(np.hypot(*(np.array([[p.x,p.y] for p in B])-home).T).max()),1)); return A
MOD.pack=fake; MOD.family=lambda *a,**k:(R0,A0); r=MOD.build(); pickle.dump(r,open(dst,'wb'))
