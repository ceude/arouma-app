"""السدو: the solved lineage turned into cloth, one palette index per yarn and pick, plus who owns every cell (for the checker)."""
from sadu_tree import *; import sadu_tree as ST, sadu_bands as SB
KEYS=['ivory','red','black','orange','green','madder','red2','orange2','black2','green2','madder2','bor','bre','orange3','camel','red3','black3','green3','madder3','ivory2']; KI={k:i for i,k in enumerate(KEYS)}
IV,BK=KI['ivory'],KI['black']
def dress(n):
    """one colour per son of the founder"""
    return {3:['red','black','green'],2:['red','green'],1:['red'],4:['red','orange','black','green']}.get(n,['red','orange','black','green','madder'])
# ---------------------------------------------------------------- frame
_uw=lambda a,b,f=False,w=8:('العويرجان',w,SB.uwairjan(w,a,b,f),0); _t=('ضروس الخيل',2,SB.dhurs(SB.BK,SB.IV),1); _p=lambda c,n:('سادة',n,SB.plain(c),0); _s=('الشجرة',19,SB.shajara,0)
def frame(level):
    """side stripes from the selvedge inwards (yarns) and end bands from the edge inwards (picks). fewer names -> wider weaving"""
    BO,BR,GR=KI['bor'],KI['bre'],KI['green']; O=BK
    a=[_p(BK,11),_t,_p(BR,4),_uw(BK,BO,True),_p(BR,3),_t,_s,_t,_p(BR,3),_uw(BK,BO)]
    if level==0: a+=[_p(BR,4),_t,_p(BK,2)]
    if level==1: a+=[_p(BR,3),_t,_p(GR,4),_uw(BK,IV),_p(BK,3),_t,_p(BR,3)]
    if level==2: a+=[_p(BR,3),_t,_p(GR,4),_t,_s,_t,_p(GR,4),_t,_p(BR,3),_uw(BK,BO,True),_p(BR,4),_t,_p(BK,3)]
    bk,rd,gr,iv=[lambda i,c=c:c for c in(BK,BR,GR,IV)]; tooth=lambda i:BK if (i//2)%2 else IV
    def tri(n,per,c1,c2,up=True): return [(lambda r:lambda i:c1 if abs((i+per*50)%per-(per-1)/2)<=(per/2-1)*(1-(r if up else n-1-r)/n)+.01 else c2)(r) for r in range(n)]
    def chain(h,w,per):      # latticed lozenges side by side
        m=(h-1)//2
        def f(r):
            def q(i):
                j=(i+per*50)%per-per//2; b=abs(r-m); a_=abs(j)
                if a_/w+b/m<=1.001: return BK if (a_/w+b/m>1-1.7/m) or ((j+r-m)%4==0 or (j-r+m)%4==0) else IV
                j2=(i+per*50+per//2)%per-per//2; e=abs(j2)+b*1.6; return BK if e<=w*.55 and (int(abs(j2))+b)%2==0 and b<m-1 else IV
            return q
        return [f(r) for r in range(h)]
    h=[bk]*10+[tooth]+[rd]*2+tri(6,20,BK,BO)+[rd]*2+[tooth]
    if level==0: h+=[bk]*2
    if level==1: h+=[iv]+chain(13,9,24)+[iv,tooth]+[rd]*2+[bk]*2
    if level==2: h+=[iv]*2+chain(17,12,32)+[iv]*2+[tooth]+[rd]*2+tri(6,20,BK,BO,False)+[rd]*2+[tooth]+[bk]*2
    return SB.band(a),h
def _phase():
    """start of the side pattern: both ends open on a whole motif and the two halves meet on plain ground"""
    blank_=[set(r)=={'.'} for r in SB.SHAJ]; n=SB.PERIOD; c=NR//2-10; best=[]
    for p in range(n):
        if not blank_[p] or blank_[(p-1)%n] and blank_[(p+1)%n] is False and 0: continue
        a=next(i for i in range(n) if not blank_[(p+i)%n]); q=(p+c)%n; b=next((i for i in range(n) if not blank_[(q-i)%n]),0); best.append((abs(a-2)*3+abs(b-2),p%8!=0,p))
    return min(best)[2]
PHASE=_phase()
LEVEL=0 if FAM>90 else 1 if FAM>45 else 2
SIDE,HB=frame(LEVEL); SBW,HBH=len(SIDE),len(HB)
OWN_KEYS=[None]
def own(k):
    OWN_KEYS.append(k); return len(OWN_KEYS)-1
class Cloth2: pass
def rims(z,D):
    r=ST.RING[z.kind]
    if z.kind=='leaf': return [D]*r
    if z.kind=='root': return ['black','black','ivory','black','bre'][:r]
    if z.kind=='g2': return [D,'ivory',D] if r==3 else [D,D,'ivory','ivory',D]
    return [D]*(r//2)+['ivory']*(r-r//2)
def weave(sol,R,yroot,OFF=(),boxes=()):
    """boxes: (col0,row0,col1,row1) kept free of motifs (title, foot, tassels)"""
    on=lambda k:k not in OFF; A=np.zeros((NR+2*BY,NC+2*BX),np.uint8); O=np.zeros(A.shape,np.int32); del OWN_KEYS[1:]; DC=dress(len(R.kids)); SW,STEM,TG=ST.SW,ST.STEM,ST.TG
    SON_D=DC; SON_M=[c+'2' for c in DC]; SON_X=[c+'3' for c in DC]; DEAD=[c+'3' for c in DC]
    def put(r,a,b,v,o=None): 
        A[r+BY,a+BX:b+BX]=v
        if o is not None: O[r+BY,a+BX:b+BX]=o
    f=own(('frame',))
    if on('bands'):
        for q,(fn,i,_) in enumerate(SIDE):
            v=np.array([fn(i,int(min(k,NR-1-k))-10+PHASE) for k in range(-BY,NR+BY)]); A[:,BX+q]=v; A[:,BX+NC-1-q]=v
        a,b=BX+SBW,BX+NC-SBW
        for r,fn in enumerate(HB):
            v=np.array([fn(i-437) for i in range(SBW,NC-SBW)]); A[BY+r,a:b]=v; A[BY+NR-1-r,a:b]=v
        A[:BY+10]=BK; A[BY+NR-10:]=BK; A[:,:BX+11]=BK; A[:,BX+NC-11:]=BK
        O[:,:a]=f; O[:,b:]=f; O[:BY+HBH]=f; O[BY+NR-HBH:]=f
    # ---- trunk
    S,G=sol['S'],sol['G']; dep={M.g:M.yb for M in sol['limbs']}; foot=yroot+HGT['root']//2
    for s,q in enumerate(R.kids):
        a,b=S[q]; o=own(('trunk',q.id)); m=np.zeros(A.shape,bool)
        if not q.kids: m[[z for z in sol['sons'] if z.p is q][0].r0+HGT['g2']//2+BY:foot+BY,a+BX:b+BX]=True
        for g in q.kids: c0,c1=G[g]; m[dep[g]+BY:foot+BY,c0+BX:c1+BX]=True
        A[m]=KI[SON_D[s]]; O[m]=o
        for g in q.kids:                                  # a toothed lighter line in every grandson's strand
            c0,c1=G[g]; h=SW-2; p=2*max(4,h)
            for r in range(dep[g],foot):
                t=r%p; w=int(round(h*min(t,p-t)/(p/2))); w-=(h-w)%2
                if w>0: put(r,c0+(SW-w)//2,c0+(SW-w)//2+w,KI[SON_M[s]])
        edge(A,m)
    od=ST.order(R)
    for s in range(len(od)-1):                            # teeth between neighbouring sons
        a=S[R.kids[od[s]]][0]; tp=[min([dep[g] for g in R.kids[od[s+i]].kids] or [foot]) for i in(0,1)]; gf=own(('gap',s))
        for r in range(max(tp),foot): put(r,a-TG,a,BK if r%2 else IV,gf)
    # ---- limbs
    for M in sol['limbs']:
        g=M.g; s=M.son; o=own(('limb',g.id)); m=np.zeros(A.shape,bool); C=band_cells(M)
        for u,(y,t) in C.items():
            c=M.inner+u if M.sg>0 else M.inner-1-u; m[M.yb+y+BY:M.yb+y+t+BY,c+BX]=True
        A[m]=KI[SON_D[s]]; O[m]=o
        for u,a_,b_ in M.twig: c=M.inner+u if M.sg>0 else M.inner-u-STEM; m[M.yb+a_+BY:M.yb+b_+BY+1,c+BX:c+STEM+BX]=True
        A[m]=KI[SON_D[s]]; O[m]=o
        for u,(y,t) in C.items():
            c=M.inner+u if M.sg>0 else M.inner-1-u; h=t-2; p=4*h; k=u%p; w=int(round(h*min(k,p-k)/(p/2))) 
            for q in range(w): put(M.yb+y+t-2-q,c,c+1,KI[SON_M[s]])
        mm=m.copy(); c0,c1=G[g]; mm[M.yb+BY:foot+BY,c0+BX:c1+BX]=True; edge(A,m,mm)
        for u,uc,r0,r1 in M.stem:
            c=M.inner+uc if M.sg>0 else M.inner-uc-STEM; os_=own(('stem',u.id)); e=max(1,STEM//4)
            for r in range(M.yb+r0,M.yb+r1): put(r,c,c+STEM,KI[SON_D[s]],os_); put(r,c+e,c+STEM-e,IV if r%2 else BK)
    # ---- patches
    P=patches(sol,R); Lr=ST.ROOTL; rt=Patch(R,'root',0,437-Lr//2,yroot,Lr,HGT['root'],0,0); P.append(rt)
    for z in P:
        o=own(('patch',z.p.id)); s=z.son; D=SON_D[s] if z.kind!='root' else 'black'; base=BK if z.kind=='root' else KI[SON_X[s]] if z.kind!='leaf' else KI[SON_M[s]]
        if z.p.late and z.kind=='leaf': base=KI[DEAD[s]]
        m=np.zeros(A.shape,bool)
        for r,a,b in z.rows(): m[r+BY,a+BX:b+BX]=True
        O[m]=o; q=m
        for c in rims(z,D): A[q]=KI[c]; q=erode(q)
        A[q]=base
    C2=Cloth2(); C2.A=A; C2.O=O; C2.P=P; C2.root=rt; C2.nmot=0
    if on('motifs'): motifs(C2,R,yroot,boxes)
    return C2
def erode(m,n=1):
    for _ in range(n): m=m&np.roll(m,1,0)&np.roll(m,-1,0); m=m&np.roll(m,1,1)&np.roll(m,-1,1)
    return m
def dilate(m,r,c):
    import cv2; return cv2.dilate(m.astype(np.uint8),np.ones((2*r+1,2*c+1),np.uint8))>0
def edge(A,m,whole=None):
    """black and white pick edge round a band"""
    w=m if whole is None else whole; e=m&~erode(w); r,c=np.nonzero(e); up=~w[r-1,c]|~w[np.minimum(r+1,w.shape[0]-1),c]
    A[r,c]=np.where(np.where(up,(c//2)%2==0,r%2==0),IV,BK)
# ---------------------------------------------------------------- the empty cloth: small lozenges on a half-drop, larger ones where there is room
def loz(h,cols,par=0):
    """stepped lozenge, 2h+1 picks high; cols = colour of each ring from outside, None = ground. par: parity of its middle yarn, because neighbouring yarns sit half a pick apart"""
    w=round(h*1.6); G=np.full((2*h+3,2*w+1),255,np.uint8)
    for x in range(-w,w+1):
        sh=.25 if (x+par)%2==0 else -.25
        for r in range(-h-1,h+2):
            d=h+.55-(abs(x)/1.6+abs(r+sh))
            if d<0: continue
            v=cols[min(len(cols)-1,int(d))]
            if v is not None: G[r+h+1,x+w]=KI[v]
    return G
def motifs(C2,R,yroot,boxes):
    import cv2
    A,O=C2.A,C2.O; busy=O>0
    for a,b,c,d in boxes: busy[max(0,b+BY):d+BY,max(0,a+BX):c+BX]=True
    o=own(('motif',)); z=ST.Cfg.z; 
    def stamp(G,r,c,mr,mc):
        h,w=G.shape; r0,c0=r-h//2+BY,c-w//2+BX
        if r0-mr<0 or c0-mc<0 or r0+h+mr>A.shape[0] or c0+w+mc>A.shape[1]: return False
        g=G!=255; full=cv2.dilate(g.astype(np.uint8),np.ones((2*mr+1,2*mc+1),np.uint8),borderType=cv2.BORDER_CONSTANT) if 0 else None
        pad=np.zeros((h+2*mr,w+2*mc),np.uint8); pad[mr:mr+h,mc:mc+w]=_solid(G); pad=cv2.dilate(pad,np.ones((2*mr+1,2*mc+1),np.uint8))>0
        if (busy[r0-mr:r0+h+mr,c0-mc:c0+w+mc]&pad).any(): return False
        sub=A[r0:r0+h,c0:c0+w]; sub[g]=G[g]; sol=_solid(G)>0; O[r0:r0+h,c0:c0+w][sol]=o; busy[r0:r0+h,c0:c0+w][sol]=True; C2.nmot+=1; return True
    px,py=22,14
    if LEVEL==0: sizes=[(10,4),(7,3),(5,3)]
    else: sizes=[(17,4),(12,4),(8,3),(5,3)]
    def ringed(h,par):
        if h<=3: return loz(h,['black','camel','camel'],par)
        q=['black',None,'camel','camel',None,'bre','bre',None,'black','black',None,'bor','bor',None,'black','black']; n={5:4,4:2}.get(h,h-2); return loz(h,q[:n]+['bre'],par)
    pts=[(r,437+c*px//2) for ri,r in enumerate(range(HBH+6,NR-HBH-5,py//2)) for c in range(-45,46) if (c+ri)%2==0]
    for h,m in sizes:
        P=sorted(pts,key=lambda q:(abs(q[1]-437)*.0+q[0]*1.0,abs(q[1]-437))) 
        for r,c in P:
            if h>=7 and ((r-HBH-6)//(py//2))%2: continue
            stamp(ringed(h,(c+BX)%2),r,c,m,int(m*1.6))
    for r,c in pts: stamp(loz(2,['camel','camel','bre'],(c+BX)%2),r,c,2,4)
def _solid(G):
    g=(G!=255).astype(np.uint8); o=np.zeros_like(g)
    for i in range(g.shape[0]):
        j=np.nonzero(g[i])[0]
        if len(j): o[i,j[0]:j[-1]+1]=1
    return o
PALH=dict(ivory='#e8dcc4',red='#8c1a1f',black='#211b1a',orange='#98420f',green='#2b4635',madder='#5f151d',orange3='#7a3208',bor='#c2521b',bre='#8c1a1f',red2='#a32a2b',orange2='#ad5420',black2='#37302d',green2='#3d5c47',madder2='#7b2430',
 camel='#b08a5e',red3='#74141a',black3='#1a1514',green3='#213a2b',madder3='#4c0f17',ivory2='#d9c9a8')
def preview(C2,names=True,sc=1.5,gold='#ecb649',iv='#f1e6cd',extra=()):
    from PIL import Image
    pal=np.array([[int(PALH[k][i:i+2],16) for i in(1,3,5)] for k in KEYS],np.uint8); a=pal[C2.A[BY:BY+NR,BX:BX+NC]]; w,h=int(W_*sc),int(NR*PH*sc)
    im=Image.fromarray(a).resize((w,h),Image.NEAREST if sc>=3 else Image.BILINEAR).convert('RGBA'); s=skia.Surface(w,h); c=s.getCanvas(); c.drawImage(skia.Image.fromarray(np.array(im),colorType=skia.kRGBA_8888_ColorType),0,0); c.scale(sc,sc)
    if names:
        for z in C2.P:
            if z.kind=='root': continue
            x,y=z.centre(); c.drawPath(name_path(z.p.name,z.kind,SCL[z.p.name,z.kind],x+z.dx,y+z.dy),fill(gold if z.p.late else iv))
    for p,cl in extra: c.drawPath(p,fill(cl))
    return s
ROOT_ROWS={0:33,1:37,2:41}[LEVEL]; ST.ROOTL={0:140,1:160,2:180}[LEVEL]
T_TOP=HBH+(8 if LEVEL==0 else 9); T_H=62; TOP=T_TOP+T_H+7; YROOT=NR-HBH-{0:118,1:116,2:118}[LEVEL]
BOXES=[(437-152,HBH,437+152,T_TOP+T_H+3),(437-52,YROOT+ROOT_ROWS,437+52,YROOT+ROOT_ROWS+40),(437-230,YROOT+ROOT_ROWS+38,437+230,NR-HBH)]
def layout(R,**k): return plan(R,NC-SBW-(7 if LEVEL==0 else 9),YROOT,TOP,root_rows=ROOT_ROWS,**k)
if __name__=='__main__':
    R,A=family(seed=7,target=300); t=time.time(); q=layout(R,budget=float(sys.argv[2]) if len(sys.argv)>2 else 30); print('z',q['z'],'air',q['air'],'top',q['top'],TOP,'ends',q['ends'],round(time.time()-t,1)); C=weave(q,R,YROOT,OFF=os.environ.get('OFF','').split(','),boxes=BOXES); print(C.nmot); preview(C,sc=1.4).makeImageSnapshot().save(sys.argv[1],skia.kPNG)
