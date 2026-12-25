import sys,time,pickle; sys.setrecursionlimit(5000); from tree_common import *; import soy,nasab
def report(R,A,br,n=''):
    f=soy.fams(R); med=[p for p in A if p is not R and p.meta['kind']=='med']; bad,X=nasab.check(R,A,br,pad=.95); m=measure(A,FN); D=[]; amb=0
    E={p:affinity.translate(affinity.scale(Point(0,0).buffer(1,24),p.meta['w'],p.r),p.x,p.y) for p in med}
    for p in A:
        if p.meta.get('kind')=='leaf': b=Point(p.x-math.cos(p.ang)*p.meta['L']*.47,p.y-math.sin(p.ang)*p.meta['L']*.47); d={q:E[q].distance(b) for q in med}; D.append(d[p.parent]); q=min(d,key=d.get); amb+=q is not p.parent and d[q]<d[p.parent]-1
    print(n,m,'| under plate',len(bad),'fam',sum(b[2] for b in bad),'| crossings',len(X),'fam',sum(x[2] for x in X),'| leaf nearer other',amb,'dist',np.round(np.percentile(D,[50,90,100]),1)); return len(bad)+len(X)
def draw(R,A,br,fn):
    s=skia.Surface(1050 if max(p.x for p in A)>760 else 700,1000); c=s.getCanvas(); c.clear(0xFFF3EAD3); G=['#23563f','#6a7a30','#1f5a70','#8a6f2f','#7a4a6c']; f=soy.fams(R)
    for b in br:
        C,r=b[1],b[3]
        for i in range(len(C)-1): c.drawLine(*C[i],*C[i+1],stroke('#6b4a2a',max(.6,2*r[min(i,len(r)-1)])))
    for p in A:
        if p is R: continue
        if p.meta['kind']=='leaf':
            L,W=p.meta['L'],p.meta['W']; _,_,w=leaf_shape(L,W); c.save(); c.translate(p.x,p.y); c.rotate(math.degrees(p.ang)); c.drawPath(w,fill(G[f[p]])); c.restore()
        else: c.drawPath(place(toranj(p.meta['w'],p.r),p.x,p.y),fill(mix(G[f[p]],'#ffffff',.65))); c.drawPath(place(toranj(p.meta['w'],p.r),p.x,p.y),stroke('#222222',.6)); c.drawPath(text_path(p.name,FN,size=p.meta['mem'],cx=p.x,cy=p.y),fill('#111111'))
    s.makeImageSnapshot().save(fn,skia.kPNG)
if __name__=='__main__':
    t=time.time(); SC=float(sys.argv[1]); seed=int(sys.argv[2]); TG=os.environ.get('TG',seed); it=int(sys.argv[3]); R,A0=family(); can=PolyCanopy(dome(350,462,288,262,240,p=.84,notch=80,depth=.55)); hub=(350,735); base=(349,840); tk=dict(trunk_r=30,exp=.585,flare=.7,lead=float(os.environ.get('LEAD','.6')),sway=2)
    A=soy.pack(R,can,hub,base,FN,tk,sc=SC,medw=medw(SC),seed=seed,iters=it,**eval(os.environ.get('KW','{}'))); br=limbs(R,base,**tk); report(R,A,br,f's{seed}'); print(round(time.time()-t))
    pickle.dump((R,A,can,br),open(f'art/n_{TG}.pkl','wb'))
    draw(R,A,br,f'out/_n{TG}.png')
