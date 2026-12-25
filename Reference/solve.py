"""solve.py <art> <seed> <iters> : lineage-safe layout for one artwork (LANG_ART=tr for Turkish) -> art/L_<art>[_tr]_<seed>.pkl + score"""
import sys,time,pickle; sys.setrecursionlimit(5000); from _s1 import *; import soyfix,tree_common; TRK=os.environ.get('LANG_ART')=='tr'
tree_common.HN[2]=13.4; tree_common.HN[3]=8.6
def ogee():
    """crown of the emerald piece: a gentle point under the arch"""
    q=dome(350,455,282,236,224,p=.84,notch=80,depth=.55); X,Y=q[:,0],q[:,1]; return np.c_[X,Y-np.where(Y<455,np.exp(-abs(X-350)/74)*42*np.clip((455-Y)/236,0,1),0)]
def umbrella():
    x=np.linspace(-1,1,241); up=(1-abs(x)**3.1)**.62; top=450-250*up-7*np.cos(x*13)*(1-abs(x)**4); bot=450+178*(1-abs(x)**3.4)**.62-92*np.exp(-(x/.30)**2); X=350+300*x; return np.r_[np.c_[X,top],np.c_[X,bot][::-1]]
CFG=dict(
 mahtut=dict(can=lambda:dome(350,456,288,262,238,p=.84,notch=78,depth=.55),hub=(350,718),base=(350,822),tk=dict(trunk_r=30,exp=.585,flare=.7,lead=.6,sway=2),sc=.98,kw={}),
 layl=dict(can=ogee,hub=(350,692),base=(350,792),tk=dict(trunk_r=28,exp=.585,flare=.62,lead=.6,sway=2),sc=.955,kw={}),
 najd=dict(can=umbrella,hub=(350,712),base=(350,828),tk=dict(trunk_r=26,exp=.60,flare=.5,lead=.6,sway=3),sc=.97,kw={}),
 mural=dict(can=lambda:dome(525,322,440,238,202,p=.80,notch=88,depth=.50),hub=(525,556),base=(525,630),tk=dict(trunk_r=34,exp=.585,flare=.8,lead=.6,sway=2),sc=1.10,kw=dict(arc=(2,178),fan=(215,175,10))))
def solve(art,seed,it):
    """letter size follows the number of names: the crown is always about two thirds full; small families get big names, and past a limit a smaller crown"""
    q=CFG[art]; R,_=family(); P=np.array(q['can'](),float); ar=PolyCanopy(P); ar=Polygon(P).area; tgt=float(os.environ.get('FILL','.66' if not TRK else '.63')); sc=q['sc']; cap=float(os.environ.get('CAP','1.9'))*q['sc']; n=len(list(walk(R)))
    for _ in range(5): soy.prep(R,FN,sc,6.4,(0,0,16,12.4,10.4,9.4),medw(sc),(33,17,16.2)); fl=sum(soy.content(k) for k in R.kids)/ar; sc=min(cap,sc*math.sqrt(tgt/fl))
    soy.prep(R,FN,sc,6.4,(0,0,16,12.4,10.4,9.4),medw(sc),(33,17,16.2)); fl=sum(soy.content(k) for k in R.kids)/ar; z=float(np.clip(math.sqrt(fl/.36),float(os.environ.get('ZMIN','.95')),1)) if fl<.36 else 1.; hub=np.array(q['hub'],float); o=np.array([hub[0],hub[1]-40]); P=o+(P-o)*z; can=PolyCanopy(P); kw=dict(pmax=1.6); kw.update(q['kw'])
    f0=kw.get('fan',(160,205,15)); kw['fan']=(f0[0]*z*(1 if n>45 else .92),f0[1]*z,f0[2]*z+(0 if n>45 else 14)); print(f'names {n} sc {sc:.2f} fill {fl:.2f} crown x{z:.2f}'); tk=dict(q['tk']); tk['trunk_r']*=1 if n>150 else .92 if n>45 else .84
    R.meta['sc']=sc; A=soy.pack(R,can,q['hub'],q['base'],FN,tk,sc=sc,medw=medw(sc),seed=seed,iters=it,**kw); br=soyfix.fix(R,A,q['base'],tk,can,iters=180); br=soyfix.repair(R,A,q['base'],tk,can); R.meta['tk']=tk; return R,A,can,br
if __name__=='__main__':
    t=time.time(); art,seed,it=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]); n=art+('_tr' if TRK else '')+(f"_f{os.environ['FAM_N']}" if os.environ.get('FAM_N') else ''); L=solve(art,seed,it); R,A,can,br=L; bad=report(R,A,br,f'{n} s{seed}'); m=measure(A,FN); print('SCORE',n,seed,bad+m['overlap_pairs']+m['names_touched_by_neighbour'],'t',round(time.time()-t)); pickle.dump(L,open(f'art/L_{n}_{seed}.pkl','wb')); draw(R,A,br,f'out/_L{n}_{seed}.png')
