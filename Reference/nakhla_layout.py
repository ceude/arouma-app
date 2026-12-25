"""Who hangs where on the palm. One frond = one grandson of the founder. On his stem, from the crown outwards:
   his own plaque, his childless sons as leaflets, then for each of his other sons: bare stem, that man's plaque, that man's own sons as leaflets.
   Small families (FAM_N) get larger names, leaflets and plaques, up to a limit."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from nakhla_fit import *
H=np.array([350.,530.])           # crown heart
DS=2.0; M=186                     # stem sampling
class Frond: pass
def toranj(w,h,q=.62):
    p=skia.Path(); e=h*.62; f=w-e   # body half width f, ogee ends of length e
    p.moveTo(-w,0); p.cubicTo(-w+e*.34,-h*.05,-w+e*.36,-h*.30,-w+e*.44,-h*.48); p.cubicTo(-w+e*.62,-h*.86,-f+e*.02,-h,-f+e*.55,-h); p.lineTo(f-e*.55,-h); p.cubicTo(f-e*.02,-h,w-e*.62,-h*.86,w-e*.44,-h*.48); p.cubicTo(w-e*.36,-h*.30,w-e*.34,-h*.05,w,0)
    p.cubicTo(w-e*.34,h*.05,w-e*.36,h*.30,w-e*.44,h*.48); p.cubicTo(w-e*.62,h*.86,f-e*.02,h,f-e*.55,h); p.lineTo(-f+e*.55,h); p.cubicTo(-f+e*.02,h,-w+e*.62,h*.86,-w+e*.44,h*.48); p.cubicTo(-w+e*.36,h*.30,-w+e*.34,h*.05,-w,0); p.close(); return p
def ringof(w,h):
    pm=skia.PathMeasure(toranj(w,h),False); n=pm.getLength(); import shapely; r=shapely.LinearRing([(lambda a:(a[0].x(),a[0].y()))(pm.getPosTan(n*i/160)) for i in range(160)]); shapely.prepare(r); return r
@functools.lru_cache(4000)
def hullof(name):
    import shapely; return np.array(shapely.multipoints(pts(text_path(name,FN,size=1,cx=0,cy=0))).convex_hull.exterior.coords)
@functools.lru_cache(4000)
def psize(name,em,emin,h,wmin,wmax,need,tall=0):
    """smallest plaque of half height h that keeps the name `need` mm off its outer edge -> em, w; only when even the widest plaque is too tight the letters get smaller"""
    import shapely; Q=hullof(name); e=em
    while True:
        P=Q*e
        for w in np.arange(max(wmin,np.ptp(P[:,0])/2+need*.8),wmax+.01,.35):
            if abs(P[:,1]).max()<h-need*.9 and shapely.distance(ringof(w,h),shapely.points(P)).min()>=need: return float(e),float(w),h
        if e<=emin:
            if tall<=0: return float(e),float(wmax),h
            h+=.3; tall-=1; e=em; continue
        e-=.1
R,A=family(); FAM=os.environ.get('FAM_N',''); TAGL=('tr' if TRK else 'ar')+(f'_f{FAM}' if FAM else '')
def load(sc,sg):
    """room the names ask for, mm2"""
    a=0
    for g in (g for s in R.kids for g in s.kids):
        a+=1500*sg**2
        for k in g.kids:
            if not k.kids: f=fit(k.name); a+=f[0]*f[1]*sc**2
            else: a+=850*sc**2+sum((lambda f:f[0]*f[1])(fit(q.name)) for q in k.kids)*sc**2
    return a
FULL=165000.
_f=f'{S}/nk/nakhla_{TAGL}.npz'; _z=np.load(_f) if os.path.exists(_f) and not os.environ.get('SC') else {}
SC=float(os.environ.get('SC','0')) or (float(_z['SC']) if 'SC' in _z else 0) or min(1.92,(FULL/load(1,1))**.5*(1.0 if load(1,1)<150000 else 1)); SC=SC if os.environ.get('SC') or 'SC' in _z else max(1.,SC); SCG=min(1.46,SC**.6)
SON_W,SON_H=17.8*SCG**.8,10.9*SCG**.8; G_H=8.2*SCG; K_H=(6.8 if TRK else 7.1)*min(SC,1.6)
def fronds():
    out=[]
    for si,s in enumerate(R.kids):
        for g in s.kids or [None]:       # a son without children still has a (nameless) frond
            f=Frond(); f.g=g; f.son=si; f.items=[]; out.append(f)
            if g is None: f.gem,f.gw=1.,2.; continue
            f.gem,f.gw,_=psize(g.name,(8.4 if TRK else 9.4)*SCG,7.6*SCG,G_H,12.*SCG,(21 if TRK else 18.5)*SCG,1.2+1.3*SCG)
            sl=lambda q:('leaf',q)+tuple(v*SC if i in(0,1,2,4) else v for i,v in enumerate(fit(q.name)))
            f.items+=[sl(k) for k in g.kids if not k.kids]
            for k in g.kids:
                if k.kids: z=min(SC,1.6); em,w,hh=psize(k.name,(7.2 if TRK else 8.1)*z,(6.8 if TRK else 7.5)*z,K_H,9.2*z,(20. if TRK else 19.)*z,1.05+1.1*z,3); f.items.append(('plaque',k,w,hh,em)); f.items+=[sl(q) for q in k.kids]
    return out
