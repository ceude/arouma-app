"""السدو: hand-woven family tree. Raster cloth, 700x1000 mm. The tree itself is woven: every band, patch and motif is a cell of sadu_weave (one yarn x one pick);
only the family name (couched wool cord), the names (thread) and the tassels lie on top.
Switches: OFF=bands,motifs,tassels,title,dua,count,late (all on by default)   BLEED=6 (mm outside the trim)   LANG_ART=tr   FAM_N=35 (small family, test only)   TAG=_x
usage: art_sadu.py final | full PP OUT | crop X Y W H PP OUT | check"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from sadu_weave import *; import sadu_tree as ST; from weave import *; import cv2, json, time
OFF=set(filter(None,os.environ.get('OFF','').split(','))); on=lambda k:k not in OFF; B=float(os.environ.get('BLEED','0') or 0)
NAME='sadu'+('_tr' if TRK else '')+('_f%d'%FAM if os.environ.get('FAM_N') else '')+os.environ.get('TAG','')
PAL=np.array([hexlin(PALH[k]) for k in KEYS],np.float32)
R,A=family(seed=7,target=300)
if not on('late'):
    for p in A: p.late=False
SOL=layout(R)
THREAD='#f3e9d2'; GOLD='#efb845'
def bar(pts,w,c0='b',c1='b'):
    """thick polyline (45/90 deg) with mitred joints; ends butt ('b') or slant ('s'/'z')"""
    P=np.array(pts,float); D=np.diff(P,axis=0); T=D/np.hypot(*D.T)[:,None]; N=np.c_[-T[:,1],T[:,0]]; l=[];r=[]
    for i in range(len(P)):
        if i==0: m=N[0]; k=1; e=T[0]*(0 if c0=='b' else (w/2 if c0=='s' else -w/2)); l.append(P[0]+m*w/2+e*-1); r.append(P[0]-m*w/2+e)
        elif i==len(P)-1: m=N[-1]; e=T[-1]*(0 if c1=='b' else (w/2 if c1=='s' else -w/2)); l.append(P[-1]+m*w/2+e); r.append(P[-1]-m*w/2-e)
        else: m=N[i-1]+N[i]; m/=np.hypot(*m); k=1/(m@N[i]); l.append(P[i]+m*k*w/2); r.append(P[i]-m*k*w/2)
    return poly(np.r_[np.array(l),np.array(r)[::-1]])
def head_path(cx=350,base=104,T=11.4,A=5.5):
    """آل وارف drawn for this cloth: chamfered geometric Kufic, x grows to the LEFT in letter space"""
    X=lambda x,y: (x,y); op=skia.OpBuilder(); U=lambda p: op.add(p,skia.PathOp.kUnion_PathOp); B=lambda pts,w=1,c0='b',c1='b': U(bar([(-x*T,-y*T) for x,y in pts],w*T,c0,c1))
    def ring(x,h=2.9,w=2.75):   # closed eye with chamfered corners, right edge at x
        c=.55; pts=[(x+.5+c,.5),(x+w-.5-c,.5),(x+w-.5,.5+c),(x+w-.5,h-.5-c),(x+w-.5-c,h-.5),(x+.5+c,h-.5),(x+.5,h-.5-c),(x+.5,.5+c)]
        Q=[pts[-1]]+pts+[pts[0]]; 
        for i in range(8): B([pts[i],pts[(i+1)%8]])
        for p in pts: U(skia.Path().addCircle(-p[0]*T,-p[1]*T,T*.5)) if False else None
        o=[(x+c+.29,0),(x+w-c-.29,0),(x+w,c+.29),(x+w,h-c-.29),(x+w-c-.29,h),(x+c+.29,h),(x,h-c-.29),(x,c+.29)]; i_=[(x+1+.26,1),(x+w-1-.26,1),(x+w-1,1.26),(x+w-1,h-1.26),(x+w-1.26,h-1),(x+1.26,h-1),(x+1,h-1.26),(x+1,1.26)]
        return o,i_
    x=0
    B([(x+.5,0),(x+.5,A)],1,'b','s')                                              # alif
    B([(x-.75,A+1.02),(x-.15,A+1.02),(x+.25,A+1.02),(x+1.75,A+1.02)],.52,'z','z')   # madda
    x+=1.95; B([(x+.5,A),(x+.5,1.0),(x+1.0,.5),(x+2.55,.5),(x+3.05,1.0),(x+3.05,2.0)],1,'s','s')   # lam
    x+=5.35; o,i1=ring(x); U(poly([(-a*T,-b*T) for a,b in o])); B([(x+.5,1.2),(x+.5,-.35),(x+1.05,-.9),(x+3.05,-.9)],1,'b','s'); xw=x
    x+=3.75; B([(x+.5,0),(x+.5,A)],1,'b','s')                                    # alif
    x+=1.95; B([(x+.5,2.7),(x+.5,-.35),(x+1.05,-.9),(x+2.7,-.9)],1,'s','s'); xr=x   # ra
    x+=2.05; o,i2=ring(x); U(poly([(-a*T,-b*T) for a,b in o])); B([(x+1.0,.5),(x+6.0,.5),(x+6.5,1.0),(x+6.5,2.0)],1,'b','s'); q=x+1.37; h=4.15; U(poly([(-(q+d[0]*.80)*T,-(h+d[1]*.80)*T) for d in((1,0),(0,1),(-1,0),(0,-1))]))
    p=op.resolve(); 
    for i_ in(i1,i2): p=skia.Op(p,poly([(-a*T,-b*T) for a,b in i_]),skia.PathOp.kDifference_PathOp)
    b=p.computeTightBounds(); p.offset(cx-(b.left()+b.right())/2,base); return p

if TRK: import sadu_latin as LT
def fit_box(p,cx,cy,w=None,h=None):
    b=p.computeTightBounds(); k=min([v for v in((w or 1e9)/b.width(),(h or 1e9)/b.height())]); q=skia.Path(p); q.transform(skia.Matrix().setScale(k,k)); b=q.computeTightBounds(); q.offset(cx-(b.left()+b.right())/2,cy-(b.top()+b.bottom())/2); return q
HEAD=fit_box(LT.title('Çınar Ailesi') if TRK else head_path(),350,(T_TOP+T_H/2)*PH,w=330 if TRK else 250,h=T_H*PH) if on('title') else skia.Path()
# ---- the lines at the foot
def ar_count(n): m=n%100; return ''.join('٠١٢٣٤٥٦٧٨٩'[int(d)] for d in str(n))+(' أسماء' if 3<=m<=10 else ' اسمًا' if m>10 else ' اسم')
ARF=lambda t,z,cy: text_path(t,FN,size=z,cx=350,cy=cy,var=VAR,feats=rf(t))
FT=[]
if on('dua'): FT.append(('ar','رحم الله أمواتنا، وحفظ أحياءنا، وبارك في ذرياتنا',13.0))
if on('count'): FT.append(('tr','Hamdi Çınar ve soyu, %d isim. Recep 1448, Aralık 2026'%len(A),9.2) if TRK else ('ar','شجرة حمد بن راشد وذريته، فيها '+ar_count(len(A)).replace(' ','  ',1)+'، حُرِّرت في رجب ١٤٤٨هـ',9.2))
if on('late'): FT.append(('tr','Altın iplikle yazılanlar, rahmete kavuşanlarımızdır',9.2) if TRK else ('ar','الأسماء بالخيط الذهبي لمن انتقل إلى رحمة الله',9.2))
F0=(YROOT+ROOT_ROWS)*PH+(42 if on('tassels') else 12); F1=(NR-HBH)*PH-5; STEP_=[0,17.5,15.0]; hh_=sum(STEP_[1:len(FT)]); fy=F0+(F1-F0-hh_)/2+(0 if len(FT)<3 else 1.0); FOOT=[]; FW=[]
for i,(k,t,z) in enumerate(FT): fy+=STEP_[i]; FOOT.append(ARF(t,z,fy) if k=='ar' else LT.line(t,350,fy,z)); FW.append(FOOT[-1].computeTightBounds())
BOX=[]
if on('title'): b=HEAD.computeTightBounds(); BOX.append((int(b.left()/PW)-8,HBH,int(b.right()/PW)+9,int(b.bottom()/PH)+4))
if on('tassels'): BOX.append((437-60,YROOT+ROOT_ROWS,437+60,YROOT+ROOT_ROWS+35))
for b in FW: BOX.append((int(b.left()/PW)-8,int(b.top()/PH)-3,int(b.right()/PW)+9,int(b.bottom()/PH)+4))
CLO=weave(SOL,R,YROOT,OFF=OFF,boxes=BOX); GRID=CLO.A; SW_=ST
# ---- the loom: columns sit exactly on the grid, each yarn a little thicker or thinner than its neighbour
class Loom(Cloth):
    def __init__(s,seed=5):
        r=np.random.default_rng(seed); n=NC+2*BX; s.n=n+1; s.ph=PH; s.pw=PW; s.x0=-BX*PW; s.e=s.x0+PW*np.arange(n+1)+np.r_[0,r.normal(0,.050,n-1),0]; s.off=(np.arange(n+1)%2)*.5-.25+r.normal(0,.045,n+1); s.dye=r.normal(0,1,n+1).astype(np.float32); s.seed=seed; s.tw=r.uniform(0,1,n+1)
        s.lut=np.searchsorted(s.e,np.arange(s.x0-2,s.e[-1]+2,.01),side='right')-1
CL=Loom()
for q,(_,_,fl) in enumerate(SIDE):          # bars of the horse-teeth are not staggered
    if fl: CL.off[BX+q]=CL.off[BX+NC-1-q]=0.0
def seat(x,y):
    """where the loom really put this point of the plan"""
    X=np.float32([[x]]); Y=np.float32([[y]])
    for _ in range(3): a,b=CL.warp0(X,Y); X=X+(x-a); Y=Y+(y-b)
    return float(X[0,0]),float(Y[0,0])
# ---- thread
TXT=[]; NAMES=[]
for z in CLO.P:
    if z.kind=='root': continue
    x,y=z.centre(); x,y=seat(x+z.dx,y+z.dy); p=name_path(z.p.name,z.kind,SCL[z.p.name,z.kind],x,y) if not TRK else LT.stitches(z.p.name,ST.K[z.kind]*SCL[z.p.name,z.kind],x,y,z.p.id); TXT.append((p,GOLD if z.p.late else THREAD)); NAMES.append((p,z))
rx,ry=seat(*CLO.root.centre()); RK=(ROOT_ROWS-10)/23
if on('late'):
    RN=fit_box(LT.stitches('Hamdi Çınar',1) if TRK else text_path('حمد بن راشد',FN,size=20,cx=0,cy=0,var=(('wght',620),)),rx,ry-4.6*RK,w=84*RK,h=(13.2 if TRK else 14.6)*RK); TXT.append((RN,GOLD)); TXT.append((fit_box(text_path('رحمه الله',FN,size=10,cx=0,cy=0,var=VAR,feats=rf('رحمه الله')),rx,ry+8.6*RK,h=8.0*RK**.5),THREAD))
else: RN=fit_box(LT.stitches('Hamdi Çınar',1) if TRK else text_path('حمد بن راشد',FN,size=20,cx=0,cy=0,var=(('wght',620),)),rx,ry,w=88*RK,h=17*RK); TXT.append((RN,THREAD))
for p in FOOT: TXT.append((p,'#4a1416'))
# ---- braided warp ends under the founder
BR=[]; bw=[b-a for r,a,b in CLO.root.rows()][-1]*PW; nb=int((bw-6)/7.2)//2*2+1
if on('tassels'):
    for i in range(nb):
        q=(i-(nb-1)/2); x0=350+q*7.2; y1=(YROOT+ROOT_ROWS)*PH-1.6; L=30-abs(q)*.9; dx=q*.55
        BR.append((np.array([(x0,y1),(x0+dx*.35,y1+L*.5),(x0+dx,y1+L)],float),4.4,['red','black','orange','red','green','black','madder','red','black'][abs(int(q))%9],i))
def seg_iter(P):
    n=len(P); D=np.diff(P,axis=0); L=np.hypot(*D.T); T=D/L[:,None]; N=np.c_[-T[:,1],T[:,0]]; s=np.r_[0,np.cumsum(L)]
    for i in range(n-1):
        a=T[i] if i==0 else (T[i]+T[i-1]); b=T[i] if i==n-2 else (T[i]+T[i+1]); yield P[i],P[i+1],T[i],N[i],a/np.hypot(*a),b/np.hypot(*b),s[i]
# headline: wool cords laid side by side following the outline of the letters (couched filling)
HQ=10; HT=1.16
if on('title'):
    _hb=HEAD.computeTightBounds(); HX,HY=int(_hb.left())-6,int(_hb.top())-6; HW,HH_=int(_hb.width())+13,int(_hb.height())+13
    def _hf():
        s=skia.Surface(skia.ImageInfo.Make(HW*HQ,HH_*HQ,skia.kGray_8_ColorType,skia.kOpaque_AlphaType)); c=s.getCanvas(); c.clear(skia.ColorBLACK); c.scale(HQ,HQ); c.translate(-HX,-HY); c.drawPath(HEAD,skia.Paint(AntiAlias=False,Color=skia.ColorWHITE))
        m=s.makeImageSnapshot().toarray(colorType=skia.kGray_8_ColorType).reshape(HH_*HQ,HW*HQ,-1)[...,0]; d=cv2.distanceTransform((m>127).astype(np.uint8),cv2.DIST_L2,5)/HQ
        g=cv2.GaussianBlur(d,(0,0),3); gx=cv2.Sobel(g,cv2.CV_32F,1,0); gy=cv2.Sobel(g,cv2.CV_32F,0,1); n=np.hypot(gx,gy)+1e-6; return d.astype(np.float32),(gx/n).astype(np.float32),(gy/n).astype(np.float32)
    HD=_hf()
HAIR=None
def hairtile(pp,B=90):
    global HAIR
    if HAIR is None or HAIR[0]!=pp:
        h=fuzz(0,0,int(B*pp),int(B*pp),pp,dens=.75); HAIR=(pp,h)
    return HAIR[1]
def tile(x0,y0,wpx,hpx,pp,want_h=False):
    """render a window; x0,y0 in mm"""
    m=int(4*pp); W=wpx+2*m; Hh=hpx+2*m; X0=x0-m/pp; Y0=y0-m/pp
    X,Y=np.meshgrid(X0+(np.arange(W)+.5)/pp,Y0+(np.arange(Hh)+.5)/pp); X=X.astype(np.float32);Y=Y.astype(np.float32)
    c,k,u,v,Xw,Yw=CL.coords(X,Y); h,pl,a,f,ins=yarn2(u,v,Xw,Yw,CL.tw[c].astype(np.float32),pw=PW)
    lab=GRID[np.clip(k+BY,0,GRID.shape[0]-1),np.clip(c,0,GRID.shape[1]-1)].astype(np.int32)
    col=PAL[lab]; rs=samp(N1,c*7.0+3,k*5.0+11); g0=(lab==0)
    tone=1+.045*CL.dye[c]+.075*f+.045*rs+np.where(g0,.022,.05)*samp(N12,Xw*2,Yw*3)+np.where(g0,.020,.085)*samp(N40,c*.9,Yw*3.2)
    fl=samp(N1,c*3.7+41,k*2.9+7); tone=tone*np.where(g0&(fl>2.15),.84,1)*np.where(g0,1+.030*samp(N40,Xw*.25+90,Yw*.9),1); h=h*(1+.16*np.clip(samp(N12,c*1.9+17,Yw*1.3)-1.0,0,1.5))
    ao=(.30+.70*np.clip(h/.25,0,1)**.75)*(.80+.20*pl); H=h.copy(); shade=np.ones_like(h)
    cellmask=None
    vis=lambda x1,y1,x2,y2: not(x2<X0 or x1>X0+W/pp or y2<Y0 or y1>Y0+Hh/pp)
    def win(x1,y1,x2,y2): return slice(max(0,int((y1-Y0)*pp)),min(Hh,int((y2-Y0)*pp)+2)),slice(max(0,int((x1-X0)*pp)),min(W,int((x2-X0)*pp)+2))
    cover=np.zeros((Hh,W),np.float32)
    def lay(sl,M,hh,colr,tn,ao_,lift):
        if not M.any(): return
        H[sl]=np.where(M,lift+hh,H[sl]); col[sl]=np.where(M[...,None],colr,col[sl]); tone[sl]=np.where(M,tn,tone[sl]); ao[sl]=np.where(M,ao_,ao[sl]); cover[sl]=np.where(M,1,cover[sl])
    if on('title') and vis(HX,HY,HX+HW,HY+HH_):
        sl=win(HX,HY,HX+HW,HY+HH_); xx=X[sl]; yy=Y[sl]; wa=.16*samp(N40,xx*1.6,yy*1.6)+.07*samp(N12,xx*2.5,yy*2.5+70); wb=.16*samp(N40,xx*1.6+400,yy*1.6)+.07*samp(N12,xx*2.5+90,yy*2.5)
        mx=((xx-HX+wa)*HQ).astype(np.float32); my=((yy-HY+wb)*HQ).astype(np.float32); D,gx_,gy_=[cv2.remap(z,mx,my,cv2.INTER_LINEAR) for z in HD]
        M=D>.08; ti=np.floor(D/HT); uu=((D/HT-ti)*2-1).astype(np.float32); sv=(xx*-gy_+yy*gx_).astype(np.float32); hh,pl2,a2,f2,_=yarn2(uu,None,uu*0,sv,(ti*.37).astype(np.float32),pw=HT,depth=.42,pitch=1.15)
        r3=samp(N1,ti*5.3+3,ti*0+9); ck=np.where((ti==0)[...,None],PAL[KI['madder']]*1.12,PAL[KI['black']]*(1-.45)+PAL[KI['black2']]*.45+PAL[KI['black2']]*(.18*r3)[...,None]); tn=1+.10*f2+.06*samp(N12,sv*1.3,ti*6)
        lay(sl,M,hh,ck,tn,(.42+.70*np.clip(a2,0,1)**.8)*(.72+.34*pl2),.30)
    for P,w,key,sd in BR:
        P_=P; LL=np.hypot(*np.diff(P_,axis=0).T).sum()
        for p0,p1,T,N,b0,b1,s0 in seg_iter(P_):
            x1,x2=sorted((p0[0],p1[0])); y1,y2=sorted((p0[1],p1[1])); e=w*1.6
            if not vis(x1-e,y1-e,x2+e,y2+e+16): continue
            last=np.allclose(p1,P_[-1]); sl=win(x1-e,y1-e,x2+e,y2+e+(16 if last else 0)); xx=X[sl]; yy=Y[sl]
            if xx.size==0: continue
            rx=xx-p0[0]; ry=yy-p0[1]; off=rx*N[0]+ry*N[1]+.12*samp(N40,xx*2+sd*7,yy*2); sv=rx*T[0]+ry*T[1]+s0
            inside=((rx*b0[0]+ry*b0[1])>=-.02)&((((xx-p1[0])*b1[0]+(yy-p1[1])*b1[1])<=.02)|last)&(yy>=P_[0][1])
            # three-strand plait
            per=6.4; best=np.full(xx.shape,-1,np.float32); bi=np.zeros(xx.shape,np.int32); bu=np.zeros(xx.shape,np.float32); bt=np.zeros(xx.shape,np.float32)
            endz=LL-1.5
            for j in range(3):
                ph=2*np.pi*(sv/per+j/3); cxj=w*.27*np.sin(ph); zz=.5*np.cos(2*ph)*.35; wj=w*.27; ds=np.cos(ph)*w*.27*2*np.pi/per; uu=(off-cxj)/(wj*np.sqrt(1+ds*ds)); hz=np.where(np.abs(uu)<1,np.sqrt(np.clip(1-uu*uu,0,1))*.85+zz+.45,-1)
                M=hz>best; best=np.where(M,hz,best); bi=np.where(M,j,bi); bu=np.where(M,uu,bu); bt=np.where(M,sv+uu*ds*wj,bt)
            M=(best>0)&inside&(sv<endz)
            nt=4; q=(bu*.5+.5)*nt; ti=np.clip(np.floor(q),0,nt-1); uu=((q-ti)*2-1).astype(np.float32); hh,pl2,a2,f2,_=yarn2(uu,None,uu*0,bt.astype(np.float32),(ti*.31+bi*.2+sd).astype(np.float32),depth=.22,pitch=1.1)
            pk=[key,'black' if key!='black' else 'red','ivory']; cc=np.stack([PAL[KI[z]] for z in pk])[bi]; tn=1+.08*f2+.05*samp(N1,ti*5+bi*9,ti*0+sd)
            lay(sl,M,hh+best*.75,cc,tn,(.40+.60*np.clip(a2,0,1)**.8)*(.45+.55*np.clip(best/1.2,0,1)),.15)
            if last:   # wrapped knot + loose ends
                z=sv-endz; M=(z>=0)&(z<3.0)&(np.abs(off)<w*.44); q=z/.55; ti=np.floor(q); uu=((q-ti)*2-1).astype(np.float32); hh,pl2,a2,f2,_=yarn2(uu,None,uu*0,(off+20).astype(np.float32),(ti*.4+sd).astype(np.float32),depth=.25,pitch=.8); cr_=np.sqrt(np.clip(1-(off/(w*.44))**2,0,1)); lay(sl,M,hh+cr_*1.0,PAL[KI['ivory']],1+.08*f2,(.4+.6*a2)*(.5+.5*cr_),.15)
                z2=z-3.0; fl=w*(.40+.055*z2); len_=9+1.4*samp(N1,np.floor((off/np.maximum(fl,.1)+1)*7)*7.7+sd*3,z*0+3); M=(z2>=0)&(z2<len_)&(np.abs(off)<fl); nt=14; q=(off/np.maximum(fl,.1)*.5+.5)*nt+.35*samp(N12,off*3+sd*30,z2*2); ti=np.clip(np.floor(q),0,nt-1); uu=((q-ti)*2-1).astype(np.float32); hh,pl2,a2,f2,_=yarn2(uu,None,uu*0,z2.astype(np.float32),(ti*.37+sd).astype(np.float32),depth=.28,pitch=.9); cr_=np.sqrt(np.clip(1-(off/np.maximum(fl,.1))**2,0,1)); r3=samp(N1,ti*7.1+sd*5,ti*0+2); ck=np.where((r3>.75)[...,None],PAL[KI['ivory']],PAL[KI[key]]); lay(sl,M,hh+cr_*.6,ck,1+.10*r3+.08*f2,(.35+.65*a2)*(.6+.4*cr_),.1)
    # soft contact shadow of everything laid on top
    sh=cv2.GaussianBlur(cover,(0,0),.55*pp); M_=np.float32([[1,0,.45*pp],[0,1,.55*pp]]); sh=cv2.warpAffine(sh,M_,(W,Hh)); shade*=1-.42*np.clip(sh-cover,0,1)
    # embroidery
    s=skia.Surface(W,Hh); cv=s.getCanvas(); cv.clear(skia.ColorTRANSPARENT); cv.scale(pp,pp); cv.translate(-X0,-Y0); anyt=False
    for p,cc in TXT:
        b=p.getBounds()
        if vis(b.left()-1,b.top()-1,b.right()+1,b.bottom()+1): cv.drawPath(p,fill(cc)); anyt=True
    if anyt:
        im=s.makeImageSnapshot().toarray(colorType=skia.kRGBA_8888_ColorType,alphaType=skia.kUnpremul_AlphaType).astype(np.float32)/255; al=im[...,3]; big=al>0
        ta=math.radians(64); ct,st_=math.cos(ta),math.sin(ta); pit=.34; tt=(X*st_-Y*ct)/pit; ti=np.floor(tt); jit=.055*samp(N1,ti*3.7+1,ti*0+5)*pp
        mx=(np.arange(W)[None]+jit*ct).astype(np.float32); my=(np.arange(Hh)[:,None]+jit*st_).astype(np.float32); al=cv2.remap(al,mx,my,cv2.INTER_LINEAR); rgbm=cv2.dilate(im[...,:3]*(im[...,3:]>0),np.ones((3,3)))
        inside=(al>.5).astype(np.uint8); dt=cv2.distanceTransform(inside,cv2.DIST_L2,5)/pp; dome=1-(1-np.clip(dt/.55,0,1))**2
        uu=((tt-ti)*2-1).astype(np.float32); av=np.sqrt(np.clip(1-uu*uu,0,1)); sl_=samp(FIB,tt*2.3,(X*ct+Y*st_)*2.0)
        hh=.20+.22*dome+.105*av+.008*sl_; al2=np.clip((al-.5)*1.6+.5,0,1); H=H*(1-al2)+(H.mean()*.4+hh)*al2
        tl=srgb2lin(rgbm); col=col*(1-al2[...,None])+tl*al2[...,None]; tone=tone*(1-al2)+(1.0+.035*sl_+.04*samp(N1,ti*1.7,ti*0+9))*al2; ao=ao*(1-al2)+(.52+.48*av)*(.80+.20*dome)*1.06*al2
        sh=cv2.GaussianBlur(al,(0,0),.28*pp); sh=cv2.warpAffine(sh,np.float32([[1,0,.25*pp],[0,1,.32*pp]]),(W,Hh)); shade*=1-.55*np.clip(sh-al2,0,1)
        cover=np.maximum(cover,al2)
    S=light(H,pp); o=col*(np.clip(tone,.5,1.6)*ao*S*shade)[...,None]*1.27
    ht=hairtile(pp); n=ht.shape[0]; ix=(np.floor(X[0]*pp).astype(int))%n; iy=(np.floor(Y[:,0]*pp).astype(int))%n; fz=ht[np.ix_(iy,ix)]*(1-.75*cover)
    hs=cv2.GaussianBlur(fz,(0,0),.08*pp); hs=np.roll(hs,(max(1,int(.12*pp)),max(1,int(.1*pp))),(0,1)); base=cv2.GaussianBlur(col,(0,0),.3*pp); o=o*(1-.28*hs)[...,None]; o=o+(base*1.35+.02-o)*(fz*.45)[...,None]
    img=(lin2srgb(o[m:m+hpx,m:m+wpx])*255+.5).astype(np.uint8)
    return (img,H[m:m+hpx,m:m+wpx]) if want_h else img
def crop(x,y,w,h,pp,out): cv2.imwrite(out,tile(x,y,int(w*pp),int(h*pp),pp)[...,::-1])
def _strip(a):
    y,n,pp,wh=a; cv2.setNumThreads(1); return y,tile(-B,-B+y/pp,int(round((W_+2*B)*pp)),n,pp,wh)
def full(pp,strip=250,want_h=False,procs=1):
    Wp,Hp=int(round((W_+2*B)*pp)),int(round((H_+2*B)*pp)); O=np.empty((Hp,Wp,3),np.uint8); HH=np.empty((Hp,Wp),np.uint16) if want_h else None; J=[(y,min(strip,Hp-y),pp,want_h) for y in range(0,Hp,strip)]
    def put(y,r):
        n=min(strip,Hp-y)
        if want_h: O[y:y+n]=r[0]; HH[y:y+n]=(np.clip(r[1]/1.6,0,1)*65535).astype(np.uint16)
        else: O[y:y+n]=r
    if procs==1:
        for a in J: put(*_strip(a))
    else:
        import multiprocessing as mp
        with mp.get_context('spawn').Pool(procs) as P:
            for y,r in P.imap_unordered(_strip,J): put(y,r)
    return O,HH
if __name__=='__main__':
    t=time.time(); a=sys.argv; out=S+'/out/'
    if a[1]=='crop': crop(*map(float,a[2:6]),float(a[6]),a[7])
    if a[1]=='full': cv2.imwrite(a[3] if len(a)>3 else out+NAME+'_v.png',full(float(a[2]))[0][...,::-1])
    if a[1]=='check': import sadu_check as CK; CK.report(CLO,SOL,R,A,NAMES,out+NAME+'.json')
    if a[1]=='final':
        k=float(a[2]) if len(a)>2 else 10; N=out+NAME+('_bleed' if B else ''); O,HH=full(k,want_h=not B,procs=int(os.environ.get('PROCS','2'))); print('rendered',round(time.time()-t,1),flush=True); cv2.imwrite(N+'_full.jpg',O[...,::-1],[cv2.IMWRITE_JPEG_QUALITY,91])
        if not B: cv2.imwrite(N+'.png',cv2.resize(O,(2800,4000),interpolation=cv2.INTER_AREA)[...,::-1]); cv2.imwrite(N+'_height.png',cv2.resize(HH,(2800,4000),interpolation=cv2.INTER_AREA))
        import sadu_pdf; sadu_pdf.write(N+'.pdf',N+'_full.jpg',W_,H_,B,'السدو'); print('done',N,round(time.time()-t,1))
