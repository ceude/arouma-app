"""counts places where the drawing could be misread: a limb running under a name plate that is not its own start/end, and limbs of different families crossing"""
import sys,pickle; sys.setrecursionlimit(5000)
from oak import *
def fam_of(R):
    f={}
    for i,k in enumerate(R.kids):
        for q in walk(k): f[q]=i
    return f
def check(R,A,br,pad=.8,ytop=None):
    f=fam_of(R); M_=[p for p in A if p is not R and p.meta['kind']=='med']; hub=R.y; bad=[]
    E=[(p,affinity.translate(affinity.scale(Point(0,0).buffer(1,24),p.meta['w']*pad,p.r*pad),p.x,p.y)) for p in M_]
    for b in br:
        k,C=b[0],b[1]
        if k.meta['kind']!='med' : continue
        ln=LineString(C)
        for p,e in E:
            if p is k or p is k.parent: continue
            if ln.intersects(e) and ln.intersection(e).length>2: bad.append((p,k,f[p]!=f[k],ln.intersection(e).length))
    X=[]; B=[(b[0],LineString(b[1][b[1][:,1]<hub-25] if b[0].gen==2 and (b[1][:,1]<hub-25).sum()>2 else b[1])) for b in br if b[0].meta['kind']=='med']
    for i,(k,l) in enumerate(B):
        for q,m in B[i+1:]:
            if k.parent is q or q.parent is k or k.parent is q.parent: continue
            if l.crosses(m): X.append((k,q,f[k]!=f[q]))
    # leaves: stem crossing foreign plates
    return bad,X
if __name__=='__main__':
    for n in sys.argv[1:]:
        R,A,can,br=pickle.load(open(f'art/{n}.pkl','rb')); bad,X=check(R,A,br)
        print(n,'| limb under plate:',len(bad),'other family:',sum(b[2] for b in bad),'| limb x limb:',len(X),'other family:',sum(x[2] for x in X))
