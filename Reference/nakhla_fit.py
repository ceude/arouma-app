"""Leaf sized to its name: every stroke and dot stays at least `mg` mm inside the edge of the leaflet. Long names get a longer leaflet first, then a slightly wider one, and only then smaller letters."""
import sys,os,functools; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from core import *
TRK=os.environ.get('LANG_ART')=='tr'; FN=F('Fondamento-Italic.ttf' if TRK else 'Amiri-Bold.ttf'); FA=F('Fondamento-Regular.ttf' if TRK else 'Amiri-Regular.ttf')
XS=np.array([0,.07,.17,.28,.40,.52,.64,.76,.87,.95,1.]); RS=np.array([.10,.40,.76,.96,1.,1.,.96,.80,.52,.24,0.])
EM=8.2 if TRK else 8.2; EMIN=7.3 if TRK else 7.5
def pts(p): return np.array([(a.x(),a.y()) for v,q in p for a in q])
@functools.lru_cache(4000)
def fit(name,em0=None,mg=1.15,lmin=32.5,lmax=52.,wmax=13.4):
    """-> L, W, em, dx (centre of the name along the leaflet), dy"""
    best=None
    for em in np.arange(em0 or EM,EMIN-.01,-.1):
        P=pts(text_path(name,FN,size=float(em),cx=0,cy=0)); w=np.ptp(P[:,0])
        for W in np.arange(11.2,wmax+.01,.2):
            for L in np.arange(max(lmin,w+2*mg+3),lmax+.01,.75):
                c=L*W+(EM-em)*190+(W-11.2)*34+max(0,L-44)*9
                if best and c>=best[0]: continue
                g=np.linspace(0,1,161); r=np.interp(g,XS,RS)*W/2; sl=np.gradient(r,g*L); rr=np.maximum(0,r-mg*np.sqrt(1+sl**2)); ok=False
                for dx in(.485,.47,.50,.455,.515,.44):
                    X=P[:,0]+dx*L
                    if X.min()<0 or X.max()>L: continue
                    lim=np.interp(X,g*L,rr); lo=(-lim-P[:,1]).max(); hi=(lim-P[:,1]).min()
                    if lo<=hi: ok=True; best=(c,float(L),float(W),float(em),float(dx),float(min(max(0,lo),hi))); break
                if ok: break
    if best is None: raise ValueError(name)
    return best[1:]
if __name__=='__main__':
    R,A=family(); lv=[p for p in A if p.gen>=4 and not p.kids]; Z={p.name:fit(p.name) for p in lv}; V=np.array([Z[p.name] for p in lv]); print('mean L W em',V.mean(0).round(2),'area',(V[:,0]*V[:,1]*.74).sum().round()); print('min em',V[:,2].min(),'alif mm',V[:,2].min()*ink('ا' if not TRK else 'l',FN).height()); [print(n,z) for n,z in sorted(Z.items(),key=lambda t:-t[1][0]*t[1][1])[:24]]
