"""Checks the woven sheet itself, cell by cell, not the plan it came from.
1 every band and stem touches one father and exactly his own sons, nothing foreign   2 no two patches touch, no band under a foreign patch   3 each patch wears the colour of its son of the founder
4 every name of the family is there once and lies inside its patch   5 motifs, frame, title, foot and tassels touch no patch"""
from sadu_weave import *; import sadu_tree as ST
from scipy import ndimage as nd
def report(C,sol,R,A,NAMES,fn=None):
    O=C.O; K_=OWN_KEYS; by={p.id:p for p in A}; bad=[]; V=lambda *m: bad.append(' '.join(map(str,m)))
    anc=lambda p: p if p.gen<=2 else anc(p.parent)
    # ---- who touches whom, straight from the woven cells
    T={}
    for a,b in((O[1:],O[:-1]),(O[:,1:],O[:,:-1])):
        m=(a!=b)&(a>0)&(b>0); 
        for x,y in np.unique(np.c_[a[m],b[m]],axis=0): T.setdefault(x,set()).add(y); T.setdefault(y,set()).add(x)
    key={k:i for i,k in enumerate(K_) if k}; N=lambda k: {K_[i] for i in T.get(key[k],())}; P=lambda s: {k[1] for k in s if k[0]=='patch'}
    joined=0
    for p in A:
        kidsids={k.id for k in p.kids}
        if p.gen==1:
            got=set()
            for s in p.kids:
                n=P(N(('trunk',s.id))); want={p.id,s.id}
                if n!=want: V('stripe of',s.name,'touches patches',sorted(by[i].name for i in n-want),'misses',[by[i].name for i in want-n])
                got|=n-{p.id}
            if got!=kidsids: V('founder stripes')
            joined+=len(got&kidsids)
        elif p.gen==2:                              # his stripe carries one limb per son
            limbs={k[1] for k in N(('trunk',p.id)) if k[0]=='limb'}
            if limbs!=kidsids: V('stripe of',p.name,'carries',limbs,'not',kidsids)
            joined+=len(limbs&kidsids)
        elif p.gen==3:
            st=('stem',p.id) in key; n=P(N(('limb',p.id))); want={p.id}|(set() if st else kidsids)
            if n!=want: V('band of',p.name,'joins',[by[i].name for i in n-want],'misses',[by[i].name for i in want-n])
            t={k[1] for k in N(('limb',p.id)) if k[0]=='trunk'}
            if t!={p.parent.id}: V('band of',p.name,'leaves the stripe of',t)
            if st: 
                n=P(N(('stem',p.id)))
                if n!={p.id}|kidsids: V('stem of',p.name,'joins',[by[i].name for i in n^({p.id}|kidsids)])
            joined+=len(kidsids&(n if st else n))
        elif p.kids:
            n=P(N(('stem',p.id)))
            if n!={p.id}|kidsids: V('stem of',p.name,'differs by',[by[i].name for i in n^({p.id}|kidsids)])
            joined+=len(kidsids&n)
    # ---- patches against patches, bands against foreign patches
    idx={z.p.id:key['patch',z.p.id] for z in C.P}
    for i,o in idx.items():
        area=int((O==o).sum()); z=next(z for z in C.P if z.p.id==i); want=sum(b-a for _,a,b in z.rows())
        if area!=want: V('patch of',by[i].name,'is covered',want-area,'cells')
        for k in {K_[j] for j in T.get(o,())}:
            if k[0]=='patch': V('patches touch',by[i].name,by[k[1]].name)
            elif k[0] in('limb','stem') and k[1] not in(i,by[i].parent.id if by[i].parent else -1): V(by[i].name,'touches the',k[0],'of',by[k[1]].name)
            elif k[0]=='trunk' and k[1]!=i and by[i].gen!=1: V(by[i].name,'touches the stripe of',by[k[1]].name)
            elif k[0] in('motif','frame'): V(by[i].name,'touches',k[0])
            elif k[0]=='gap' and by[i].gen>2: V(by[i].name,'touches the teeth of the trunk')
    # ---- one piece per band; colours
    for i,k in enumerate(K_):
        if k and k[0] in('limb','stem','trunk','patch'):
            n=nd.label((O==i)|(O==idx[k[1]]),np.ones((3,3)))[1]      # a band may pass under its own man's patch
            if n!=1: V(k[0],by[k[1]].name,'is in',n,'pieces')
    DC=dress(len(R.kids))
    for z in C.P:
        if z.p.gen>1 and DC[R.kids.index(anc(z.p))]!=DC[z.son]: V('colour of',z.p.name)
    # ---- names
    if sorted(z.p.id for z in C.P)!=sorted(p.id for p in A): V('missing or double names')
    out=0; mh=1e9; ih=1e9
    for p,z in NAMES:
        x,y=z.centre(); w=z.path(-.0); r=ST.RING[z.kind]; q=skia.Path(name_path(z.p.name,z.kind,SCL[z.p.name,z.kind],x+z.dx,y+z.dy)); m=np.zeros((z.H,z.L),bool)
        for r_,a,b in z.rows(): m[r_-z.r0,a-z.c0:b-z.c0]=True
        g=skia.OpBuilder(); mm=np.pad(m,3); mm=erode(mm,r if z.kind!='leaf' else 0)[3:-3,3:-3]
        for i in range(z.H):
            c=np.nonzero(mm[i])[0]
            if len(c): g.add(skia.Path().addRect(skia.Rect.MakeLTRB((z.c0+c[0])*PW-.01,(z.r0+i)*PH-.01,(z.c0+c[-1]+1)*PW+.01,(z.r0+i+1)*PH+.01)),skia.PathOp.kUnion_PathOp)
        d=skia.Op(q,g.resolve(),skia.PathOp.kDifference_PathOp)
        if d and not d.isEmpty() and max(d.computeTightBounds().width(),0)*d.computeTightBounds().height()>.02: out+=1; V('name leaves its patch',z.p.name,z.kind)
        ih=min(ih,q.computeTightBounds().height()); mh=min(mh,(Cfg.alif if not TRK else LT.CAP*ST.Cfg.alif/6.73)*ST.K[z.kind]*SCL[z.p.name,z.kind])
    d=dict(piece='السدو',names=len(C.P),sons_joined=joined,sons_expected=len(A)-1,violations=len(bad),size_z=ST.Cfg.z,min_letter_mm=round(mh,2),smallest_ink_height_mm=round(ih,2),late_in_gold=sum(1 for z in C.P if z.p.late),motifs=C.nmot,black_edge_mm=round((SPEC0:=next(i for i,(f,_,_) in enumerate(SIDE) if f(_,0)!=f(_,1) or f(_,0)!=BK))*PW,1),yarn_mm=PW,pick_mm=PH,bands_joined=len([k for k in K_ if k and k[0] in('limb','stem','trunk')]))
    print(json.dumps(d,ensure_ascii=False)); [print(' -',b) for b in bad[:40]]
    if fn: json.dump(dict(d,sheet_mm=[W_,H_],list=bad),open(fn,'w'),ensure_ascii=False,indent=1)
    return bad
