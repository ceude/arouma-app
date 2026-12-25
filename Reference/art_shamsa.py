"""الشمسة: the family laid out like a round palm-leaf tray, 700x1000 mm. python art_shamsa.py <k> ; k<=5 preview, k=8 final.
Switches: OFF=frame,panel,scroll,braid,dua,count,late (all on by default). BLEED=6 adds 6 mm of paper on every side. LANG_ART=tr Turkish names. TAG= name suffix."""
import sys,os,time,types; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from shamsa_orn import *; from shamsa_layout import *; import hand
OFF=set(filter(None,os.environ.get('OFF','').split(','))); on=lambda k:k not in OFF; TAG=os.environ.get('TAG',('_tr' if TRK else '')+('_f'+NFAM if NFAM else '')); BL=float(os.environ.get('BLEED','0'))
W,H=700,1000; CX,CY=350.0,533.0
NIGHT='#14233c'; LAPIS='#1b3963'; BLUE='#33608f'; IVO='#f7efdc'; INK='#1d1610'; GROUND='#d9c08d'
AMB,AMR=F('Amiri-Bold.ttf'),F('Amiri-Regular.ttf'); FA=F('Fondamento-Regular.ttf') if TRK else AMR; HF=f'{S}/fonts/digitalkhatt-oldmadina/oldmadina.otf'
TAN=dict(fl='tan',cen=(CX,CY)); CELL={}; TXT=[]; STROKES=[]      # filled while drawing, read by shamsa_check.py
def pt(th,r): return np.array([CX+r*math.cos(RAD_(th)),CY-r*math.sin(RAD_(th))])
def at(th): m=skia.Matrix(); m.setTranslate(CX,CY); m.preRotate(-th); return m
def W2(p,th): q=skia.Path(); p.transform(at(th),q); return q
def rec(p,q):
    if M.mode=='text': TXT.append((p,q))
def disc(c,r,col,**k): put(c,circ(CX,CY,r),col,**{**TAN,**k})
# ---------------------------------------------------------------- names
def tag(r,hw,d=0.):
    """hexagon tag along +x: pointed foot, two radial sides, a plain Najdi gable on top. d = inset"""
    r0,r1,r2,r3=r; t=math.tan(RAD_(hw)); s=lambda x: max(.4,x*t-d); k=1.25*d; p=skia.Path(); w1=s(r1); w2=s(r2)
    n=min(.98,.42*w1); p.moveTo(r0+k,-n+d*.3); p.lineTo(r1+k*.2,-w1); p.lineTo(r2-k*.1,-w2); p.lineTo(r3-k,-.25); p.lineTo(r3-k,.25); p.lineTo(r2-k*.1,w2); p.lineTo(r1+k*.2,w1); p.lineTo(r0+k,n-d*.3); p.close(); return p
def geo(p):
    from shapely.geometry import Polygon; from shapely.ops import unary_union
    cs=[];cur=[]; T=np.linspace(0,1,9)[1:]
    for v,q in p:
        q=[(t.x(),t.y()) for t in q]
        if v==skia.Path.kMove_Verb: (cs.append(cur) if len(cur)>2 else None); cur=[q[0]]
        elif v==skia.Path.kLine_Verb: cur.append(q[1])
        elif v in(skia.Path.kQuad_Verb,skia.Path.kConic_Verb): cur+=[tuple((1-t)**2*a+2*t*(1-t)*b+t*t*c for a,b,c in zip(*q[:3])) for t in T]
        elif v==skia.Path.kCubic_Verb: cur+=[tuple((1-t)**3*a+3*t*(1-t)**2*b+3*t*t*(1-t)*c+t**3*d for a,b,c,d in zip(*q)) for t in T]
        elif v==skia.Path.kClose_Verb and len(cur)>2: cs.append(cur); cur=[]
    return unary_union([Polygon(c).buffer(0) for c in cs])
FIT={}
def fit(p,cell,rm,emmax,emmin,flip,m0):
    """largest even size and quietest place inside the tag, on true outlines"""
    from shapely import affinity; from shapely.prepared import prep
    if p in FIT: return FIT[p]
    G=geo(text_path(p.name,FN,size=1.0,angle=180 if flip else 0)); C=geo(cell); best=None; mid=(cell.getBounds().left()+cell.getBounds().right())/2+rm
    soft=emmin+.62*(emmax-emmin) if emmax-emmin<4 else emmin+2       # first a comfortable margin, then a slightly smaller margin before the letters shrink any further
    for m,e0,e1 in((m0,emmax,soft),(m0*.62,soft+.6,emmin+.2),(m0*.45,emmin+.6,emmin)):
        I=C.buffer(-m); Ip=prep(I)
        for em in np.arange(e0,e1-1e-6,-.1):
            g=affinity.scale(G,em,em,origin=(0,0))
            for dx in(0,1,2,3,-1,4,5,-2,6):
                for dy in(0,.3,-.3,.6,-.6,.9,-.9):
                    if Ip.contains(affinity.translate(g,mid+dx,dy)): best=(em,mid+dx,dy); break
                if best: break
            if best: break
        if best: break
    if not best: print('TIGHT',p.name,p.gen); best=(emmin,mid,0)
    FIT[p]=best; return best
def label(c,p,th,cell,rm,emmax,emmin,col,m0=.95):
    flip=math.cos(RAD_(th))<-1e-6; em,x,dy=fit(p,cell,rm,emmax,emmin,flip,m0); q=W2(tr(text_path(p.name,FN,size=em,angle=180 if flip else 0),x,dy),th); put(c,q,col,txt=True); rec(p,q)
def plate(c,p,shape_,th,living,edge=None,late=None,w=.5):
    """living: colour of the ground. The gold ground is kept for those who have passed away"""
    fr=dict(fl=-RAD_(th)); q=W2(shape_(0),th); CELL[p]=q; L_=p.late and on('late')
    put(c,q,INK if living==IVO else NIGHT,w=.9)
    if L_: put(c,q,gold=True,**fr); put(c,W2(shape_(1.05),th),UMBERL,w=.3)
    else:
        put(c,q,living,jit=.05,**fr)
        if living==IVO: put(c,W2(shape_(.95),th),'#c9a86a',w=.2,a=.9)
        else: put(c,q,gold=True,w=.42); put(c,W2(shape_(1.05),th),'#7f9fc4',w=.18,a=.8)
    return L_
# ---------------------------------------------------------------- links: radial stems and concentric arcs, nothing else
def bar(c,th,r0,r1,w,col,key):
    n=max(6,int(abs(r1-r0)/1.2)); r=np.linspace(r0,r1,n); P=np.array([pt(th,x) for x in r]); a=RAD_(th); N=np.tile([[math.sin(a),math.cos(a)]],(n,1)); ww=w*(1+.10*np.sin(np.linspace(0,3,n)*2+M.r.uniform(0,6))); q=ribbon(P,N,np.zeros(n),ww); put(c,q,col or '#000000',gold=col is None,fl=-a)
    if M.mode=='text': STROKES.append((key,q))
def bow(c,a0,a1,r,w,col,key):
    n=max(8,int(abs(a1-a0)*2)); A_=np.linspace(a0,a1,n); P=np.array([pt(x,r) for x in A_]); N=np.array([[math.cos(RAD_(x)),-math.sin(RAD_(x))] for x in A_]); ww=w*(1+.10*np.sin(np.linspace(0,4,n)*2+M.r.uniform(0,6))); q=ribbon(P,N,np.zeros(n),ww); put(c,q,col or '#000000',gold=col is None,**TAN)
    if M.mode=='text': STROKES.append((key,q))
def bead(c,th,r,s,col,key):
    q=circ(*pt(th,r),s*(1+M.r.gauss(0,.04))); put(c,q,col or '#000000',gold=col is None)
    if M.mode=='text': STROKES.append((key,q))
def near_(a,b): return b+((a-b+180)%360-180)
def tree(c,father,r0,r_arc,kids,foot,w,col,drop,junction=True,under=0.):
    """stem from the father's tip, one arc over his sons, one drop to each son. kids: angles, foot: radius where each one is met"""
    t=ANG[father]; K=[near_(ANG[k],t) for k in kids]; lo,hi=min(K+[t]),max(K+[t]); bar(c,t,r0,r_arc,w*1.15,col,father)
    if hi-lo>1e-3: bow(c,lo-D(w*.5/r_arc),hi+D(w*.5/r_arc),r_arc,w,col,father)
    for k,a in zip(kids,K): bar(c,a,r_arc,foot(k)+under,w*.92,col,father); bead(c,a,foot(k),drop,col,father)
    bead(c,t,r_arc,drop*1.45,col,father)
    if junction: put(c,circ(*pt(t,r_arc),drop*.92),gold=True)
# ---------------------------------------------------------------- rings
INNER={}
def round_name(c,p,x,y,ring_,emcap,col,gap):
    """an upright name inside the fine inner line of its medallion: the farthest point of the letters stays gap mm away from it"""
    from shapely.geometry import Point
    I=geo(ring_); INNER[p]=ring_; rin=I.exterior.distance(Point(x,y))-gap; g=geo(text_path(p.name,FN,size=1.0)); P=np.array([q for h in (g.geoms if hasattr(g,'geoms') else [g]) for q in h.exterior.coords])
    b=min(((np.hypot(P[:,0],P[:,1]-dy).max(),dy) for dy in np.arange(-.12,.13,.02)),key=lambda t:t[0]+abs(t[1])*.35); em=min(emcap,rin/b[0]); q=text_path(p.name,FN,size=em,cx=x,cy=y-b[1]*em); put(c,q,col,txt=True); rec(p,q); FIT[p]=(em,)
def medal(c,p,x,y,R_,living,ink_l,emcap,rim=1.15,pad=4.1,rot=RAD_(18)):
    """round lobed medallion with an upright name"""
    L_=p.late and on('late'); sh_=lambda r: scallop(x,y,r,10,.055,rot=rot); f=dict(fl=M.r.uniform(-.5,.5)); k=R_/16.4; dark=living!=IVO; rim*=k**.5; CELL[p]=sh_(R_)
    put(c,sh_(R_),NIGHT if dark else INK,w=1.0); put(c,sh_(R_),gold=True,**f); put(c,sh_(R_-rim),NIGHT if dark else INK); i0=rim+.45
    if L_: put(c,sh_(R_-i0),gold=True,dab=16,**f); put(c,sh_(R_-i0-.9*k**.5),UMBERL,w=.28)
    else: put(c,sh_(R_-i0),living,jit=.05,dab=16,**f); put(c,sh_(R_-i0-.9*k**.5),'#7f9fc4' if dark else '#c9a86a',w=.22,a=.85)
    round_name(c,p,x,y,sh_(R_-i0-.9*k**.5),emcap,INK if L_ else ink_l,.8*k**.5)
def foot_r(k):
    r=ROWS[ROW[k]]; return r[0]+.25 if TAG_ else r[0]-r[1]*.995
def outer(c):
    small=KIND in('med1','med2','tag1'); disc(c,r_rim1+1.0,UMBER); disc(c,r_rim0,GROUND,dab=30); w=min(r_rim1-r_rim0,12.0 if r_rim1-r_rim0<16 else (r_rim1-r_rim0)*.60); r0=r_rim1-w
    weave(c,ring_xy(CX,CY,(r0+r_rim1)/2+.2),2*math.pi*(r0+r_rim1)/2,w-1.6,rows=max(4,2*round(w/6)),step=3.15); ring(c,CX,CY,r0,.8,UMBER)
    if r0-r_rim0>4:       # fewer rings: two rows of Najdi triangles take the place of the missing one
        h=r0-r_rim0; ring_=lambda col,r: disc(c,r,col); put(c,_annulus(r_rim0,r0-.4),GREEN,jit=0,dab=26,**TAN); rm=(r_rim0+r0)/2; Lg=2*math.pi*rm; n=round(Lg/(h*1.02)); triangles(c,ring_xy(CX,CY,rm),Lg,h*.62,Lg/n,SAND,o0=-h/2+.9,up=1,fill_=.90,inner=GREEN); xy=ring_xy(CX,CY,rm); triangles(c,lambda s,o: xy(np.asarray(s)+Lg/n/2,o),Lg,h*.50,Lg/n,UMBERL,o0=h/2-.9,up=-1,fill_=.80); ring(c,CX,CY,r_rim0,.8,UMBER); ring(c,CX,CY,r0-.1,.8,UMBER)
    wl=.80 if KIND=='tag2' else 1.25; 
    for f in FAM: tree(c,f,r_e-.4,r_l,f.kids,foot_r,wl,UMBER,wl,under=0 if TAG_ else 1.8)
    for k in far+near:
        a=ANG[k]
        if TAG_:
            r=ROWS[ROW[k]]; jr=M.r.gauss(0,.25); r=(r[0],r[1],r[2]+jr,r[3]+jr*.5); hw=HWO[k]; T=lambda d,r=r,hw=hw: tag(r,hw,d); plate(c,k,T,a,IVO); label(c,k,a,T(0),.4,EMOUT[ROW[k]],6.9 if KIND=='tag2' else 9,INK,m0=.85 if KIND=='tag2' else 1.3)
        else: medal(c,k,*pt(a,ROWS[ROW[k]][0]),ROWS[ROW[k]][1],IVO,INK,18.5)
    if on('scroll'): fill_outer(c)
def _annulus(a,b): p=skia.Path(); p.addCircle(CX,CY,b); p.addCircle(CX,CY,a); p.setFillType(skia.PathFillType.kEvenOdd); return p
def grove(c,a,r0,r1): s=(r1-r0)/46.5; c.save(); c.translate(CX,CY); c.rotate(90-a); c.translate(0,-r0); palm(c,s,line=UMBER,cols=(GREEN,'#2f6350'),rib=UMBERL); c.restore()
def ray(c,a,r0,r1,L=8.0,w=1.7,dark=False,n=None):
    c.save(); c.concat(at(a)); frond(c,np.c_[np.linspace(r0,r1,60),np.zeros(60)],n or max(7,int((r1-r0)/3.0*8/L)),L,w,cols=(SAGE,SAGED) if dark else (GREEN,'#2f6350'),rib=SAND2 if dark else UMBERL,rw=(1.1*L/8,.4*L/8),open_=(40,22),foot=.05); c.restore()
def holes(items,least):
    """empty stretches of a ring: items = (angle, half width) in degrees"""
    B=sorted((a%360,h) for a,h in items); o=[]
    for i,(a,h) in enumerate(B): b,h2=B[(i+1)%len(B)]; lo,hi=a+h,(b if i<len(B)-1 else b+360)-h2; (hi-lo>=least) and o.append((lo,hi))
    return o
def fill_outer(c):
    """between two houses stands one frond, straight along the radius. A longer empty stretch is planted at an even step: fronds, or palms where there is room for them"""
    r_out=r_rim0-(4 if KIND!='tag2' else 7); r_in=r_l+(4.5 if KIND=='tag2' else 5); half=lambda k: HWO[k] if TAG_ else D(ROWS[ROW[k]][1]/ROWS[ROW[k]][0]); pw=D(43*(r_out-r_in)/46.5/rO); fw=D({'tag2':26,'tag1':22,'med2':30,'med1':24}[KIND]/rO)
    for lo,hi in holes([(ANG[k],half(k)) for k in OUT],fw*.80):
        n=int((hi-lo)/pw+.12)
        if n>={'med1':1,'tag2':3}.get(KIND,2): [grove(c,lo+(hi-lo)*(j+.5)/n,r_in,r_out) for j in range(n)]; continue
        n=max(1,round((hi-lo)/fw/1.12)); [ray(c,lo+(hi-lo)*(j+.5)/n,r_in,r_out,L=12.5 if KIND=='tag2' else 13.0 if KIND=='med2' else 11.5,w=2.1 if KIND=='tag2' else 2.3) for j in range(n)]
def fourth(c):
    disc(c,r_e+.9,UMBER); disc(c,r_e,LAPIS,jit=0,dab=26); ring(c,CX,CY,r_e-.55,.7,gold=True)
    if G==4:
        for f in FAM: bar(c,ANG[f],r_3+g_R*.92,r_e-.2,1.3,None,f)
        return
    k_=1 if KIND=='tag2' else 1.3
    for g in G3:
        if g.kids: tree(c,g,r_3+g_R*.92,r_b,g.kids,lambda k:r4[0]+.2,.95*k_,None,1.0*k_)
    for p in LV[4]:
        a=ANG[p]; T=lambda d,hw=HW4[p]: tag((r4[0],r4[1],r4[2],r4[3]),hw,d); L_=plate(c,p,T,a,BLUE); label(c,p,a,T(0),.2,EM4*L['mode'][0]+.3,min(7.2,EM4*L['mode'][0]-1.2),INK if L_ else IVO,m0=1.15)
        if p.kids: bar(c,a,r4[3]-.4,r_e-.2,.95*k_,None,p)
    if on('scroll') and KIND!='tag2':
        for lo,hi in holes([(ANG[p],HW4[p]) for p in LV[4]],D(13*k_/rm4)):
            n=max(1,int((hi-lo)*RAD_(rm4)/(15*k_))); [ray(c,lo+(hi-lo)*(j+.5)/n,r4[0]+2,r4[3]-3,L=6.2*k_,w=1.5*k_,dark=True) for j in range(n)]
def grandsons(c):
    for s in SONS: tree(c,s,r_s+s_R-.3,r_a,s.kids,lambda k:r_3-g_R*.995,1.15*g_R/16.4 if g_R<20 else 1.5,None,1.15 if g_R<20 else 1.5,under=1.6)
    if on('scroll') and KIND!='tag2':      # wide gaps between the medallions carry a slender frond, so the ring stays even
        B=sorted(ANG[g]%360 for g in G3); h=D(g_R/r_3)
        for i,a in enumerate(B):
            b=B[i+1] if i<len(B)-1 else B[0]+360; lo,hi=a+h,b-h; n=int((hi-lo)*RAD_(1)*r_3/(15 if g_R<20 else 19))
            for j in range(n): ray(c,lo+(hi-lo)*(j+.5)/n,r_3-g_R*.80,r_3+g_R*.86,L=6.0*(g_R/16.4)**.8,w=1.45*(g_R/16.4)**.6,dark=True)
    for g in G3: medal(c,g,*pt(ANG[g],r_3),g_R,BLUE,IVO,12.4 if g_R<17 else 17.5)
def plait_ring(c):
    disc(c,r_b1+.6,NIGHT); w=r_b1-r_b0
    if on('braid'): ring(c,CX,CY,r_b0+.1,.7,gold=True); ring(c,CX,CY,r_b1-.1,.7,gold=True); r=(r_b0+r_b1)/2; plait(c,ring_xy(CX,CY,r),2*math.pi*r,4,w*.31,round(30*(r/101)*(10/w)),.12*w,n_per=24,ow=.3)
    else: disc(c,r_b1-.1,LAPIS)
def field(c):
    disc(c,r_b0-.3,'#1a4135',jit=0,dab=26); h=r_b0-r_c-4.4
    if on('scroll'):
        S_=sorted(ANG[s]%360 for s in SONS)
        for i,a in enumerate(S_):
            b=S_[i+1] if i<NS-1 else S_[0]+360; k=min(1.,(b-a-D(2*s_R/r_s))/(360/NS-D(2*s_R/r_s))); 
            if k>.55: c.save(); c.translate(CX,CY); c.rotate(90-(a+b)/2); c.translate(0,-(r_c+2.6)); palm(c,h/48.0*(.98 if NS==5 else 1.)*k**.5,line=GREEND); c.restore()
    for s in SONS: bar(c,ANG[s],r_c-.6,r_s-s_R+.4,1.5*s_R/21.6,None,R)
def sons(c):
    k=s_R/21.6
    for s in SONS:
        a=ANG[s]; x,y=pt(a,r_s); T=dict(fl='tan',cen=(x,y)); L_=s.late and on('late'); CELL[s]=circ(x,y,s_R)
        put(c,circ(x,y,s_R+.6),GREEND,**T); put(c,circ(x,y,s_R),gold=True,**T); put(c,circ(x,y,s_R-1.3*k),NIGHT,**T)
        for j in range(36): t=2*math.pi*j/36+M.r.gauss(0,.006); put(c,circ(x+(s_R-2.55*k)*math.cos(t),y+(s_R-2.55*k)*math.sin(t),.62*k*(1+M.r.gauss(0,.07))),SAND2)
        rot=RAD_(18); q=scallop(x,y,s_R-3.9*k,10,.07,rot=rot); put(c,q,NIGHT,w=.9)
        if L_: put(c,q,gold=True,fl=M.r.uniform(-.5,.5),dab=16)
        else: put(c,q,BLUE,dab=16)
        put(c,scallop(x,y,s_R-5.0*k,10,.07,rot=rot),UMBERL if L_ else '#7f9fc4',w=.28*k)
        round_name(c,s,x,y,scallop(x,y,s_R-5.0*k,10,.07,rot=rot),18.5*k**.7,INK if L_ else IVO,.9*k)
def founder(c):
    k=r_c/38; CELL[R]=circ(CX,CY,r_c); disc(c,r_c+.6,GREEND); disc(c,r_c,'#000000',gold=True); disc(c,r_c-1.2*k,NIGHT); rr=r_c-1.9*k
    triangles(c,lambda s,o: ring_xy(CX,CY,rr)(s,-o),2*math.pi*rr,4.6*k,2*math.pi*rr/40,SAND2,o0=.1,up=1,fill_=.86)     # Najdi row, teeth toward the name
    q=scallop(CX,CY,r_c-7.2*k,10,.06,rot=RAD_(18)); put(c,q,NIGHT,w=1.0); put(c,q,gold=True,fl=.25,dab=16); put(c,scallop(CX,CY,r_c-8.5*k,10,.06,rot=RAD_(18)),UMBERL,w=.3)
    if TRK: L_=[('Hamdi',FN,37,-9.4),('Çınar',FN,33,5.2)]
    else: L_=[('حمد',HF,30,-9.6),('بن راشد',HF,31,5.0)]
    for t,f,w,dy in L_: q=text_path(t,f,width=w*k,height=(17.5 if TRK else 15.5)*k,cx=CX,cy=CY+dy*k); put(c,q,INK,txt=True); rec(R,q)
    q=text_path('رحمه الله',AMB,width=19.5*k,cx=CX,cy=CY+18.2*k); put(c,q,INK,txt=True); rec(R,q)
# ---------------------------------------------------------------- title, foot, frame
def rect(l,t,r,b): p=skia.Path(); p.addRect(skia.Rect.MakeLTRB(l,t,r,b)); return p
def lxy(x0,y0,ang=0): ca,sa=math.cos(ang),math.sin(ang); return lambda s,o: np.c_[x0+np.asarray(s)*ca-np.asarray(o)*sa,y0+np.asarray(s)*sa+np.asarray(o)*ca]
def cartouche(xc,ym,cw,ch,d=0.):
    """long plate with stepped ends, like the crenels of a Najdi wall"""
    a,b=cw/2-d,ch/2-d; st=[(a-26,b),(a-26,b*.0+ch*.30-d*.6),(a-12,ch*.30-d*.6),(a-12,ch*.115-d*.35),(a,0)]; P=[(xc-(a-26),ym-b)]+[(xc+x,ym-y) for x,y in st]+[(xc+x,ym+y) for x,y in st[::-1][1:]]+[(xc-x,ym+y) for x,y in st]+[(xc-x,ym-y) for x,y in st[::-1][1:]]; return poly(P)
def headword(x,y,size,w): return text_path('Çınar Ailesi',FA,width=size*4.05,cx=x,cy=y) if TRK else hand.headline(x,y,size,gap=.30,w=w)
def title(c):
    x0,x1,y0,y1=80,620,54,156; ym=(y0+y1)/2; xc=W/2; r=lambda d: rect(x0+d,y0+d,x1-d,y1-d)
    if not on('panel'): q=headword(xc,ym,56,1.1); put(c,q,'#16294a',txt=True); rec(None,q); return
    put(c,r(-1.0),UMBER); put(c,r(-.4),gold=True); put(c,r(.7),UMBER); bw=8.6; m=.9+bw/2
    for (xa,ya,Ln,an) in ((x0+.9,y0+m,x1-x0-1.8,0),(x0+.9,y1-m,x1-x0-1.8,0),(x0+m,y0+.9+bw,y1-y0-1.8-2*bw,math.pi/2),(x1-m,y0+.9+bw,y1-y0-1.8-2*bw,math.pi/2)): weave(c,lxy(xa,ya,an),Ln,bw,rows=3,step=3.15,closed=False)
    d=.9+bw+.4; put(c,r(d),gold=True); put(c,r(d+1.0),LAPIS,jit=0,dab=26)
    c.save(); c.clipPath(r(d+1.0),skia.ClipOp.kIntersect,True); iw=d+1.0
    for sg in(1,-1):      # Najdi triangles on the inner edge, teeth inward
        triangles(c,lambda s,o,sg=sg: np.c_[x0+iw+np.asarray(s),(y0+iw if sg>0 else y1-iw)+sg*np.asarray(o)],x1-x0-2*iw,5.4,8.0,SAND,up=1,fill_=.9)
    cw,ch=266,66
    if on('scroll'):
        for sg in(-1,1):  # one palm frond on either side of the name
            c.save(); c.translate(xc,ym); c.scale(sg,1); xs=np.linspace(cw/2+7,(x1-x0)/2-iw-12,70); u=np.linspace(0,1,70); frond(c,np.c_[xs,2.0-9.0*u**1.6+4.0*u],27,25.0,3.3,cols=(SAGE,SAGED),rib=SAND2,line=NIGHT,rw=(2.0,.6),open_=(46,20),foot=.03); c.restore()
    c.restore()
    q=cartouche(xc,ym,cw,ch); put(c,q,NIGHT,w=3.4); put(c,q,gold=True,w=2.2); put(c,q,IVO,jit=0,fl=0); put(c,cartouche(xc,ym,cw,ch,2.2),'#b98f4c',w=.35)
    q=headword(xc,ym-.3,48.5,1.1); put(c,q,'#16294a',txt=True); rec(None,q)
def ar_count(n): m=n%100; return ''.join('٠١٢٣٤٥٦٧٨٩'[int(d)] for d in str(n))+(' أسماء' if 3<=m<=10 else ' اسمًا' if m>10 else ' اسم')
def foot(c):
    y=905 
    if on('dua'):
        q=text_path('رحم الله أمواتنا، وحفظ أحياءنا، وبارك في ذرياتنا',AMB,width=252,cx=W/2,cy=y-9); put(c,q,'#16294a',txt=True); rec(None,q)
        if on('scroll'):
            for sg in(-1,1): c.save(); c.translate(W/2+sg*141,y-9); c.scale(sg,1); u=np.linspace(0,1,40); frond(c,np.c_[34*u,1.2-3.2*u**1.5+1.6*u],14,7.2,1.35,cols=(GREEN,'#2f6350'),rib=UMBERL,rw=(.8,.3),open_=(44,20),foot=.04); c.restore()
    if on('count'): q=text_path(f'Hamdi Çınar ve soyu, {len(A)} isim. Recep 1448, Aralık 2026' if TRK else f'شجرة حمد بن راشد وذريته، فيها {ar_count(len(A))}، حُرِّرت في رجب ١٤٤٨هـ',FA,width=158,cx=W/2,cy=y+13); put(c,q,'#4a321d',txt=True); rec(None,q)
    if on('late'):
        w=122 if not TRK else 128; q=text_path('Altın zeminli isimler, rahmete kavuşanlarımızdır' if TRK else 'الأسماء على خلفية ذهبية لمن انتقل إلى رحمة الله',FA,width=w,cx=W/2,cy=y+28); put(c,q,'#4a321d',txt=True); rec(None,q)
        for sg in(-1,1):   # small sample tag on both sides
            c.save(); c.translate(W/2+sg*(w/2+18),y+28); T=lambda d: poly([(-9.5+d*1.2,0),(-6.4+d*.4,-4.0+d),(6.4-d*.4,-4.0+d),(9.5-d*1.2,0),(6.4-d*.4,4.0-d),(-6.4+d*.4,4.0-d)]); put(c,T(0),INK,w=.9); put(c,T(0),gold=True,fl=0); put(c,T(.95),UMBERL,w=.28); c.restore()
def frame(c):
    fr=lambda d,**k: put(c,rect(d,d,W-d,H-d),**k)
    fr(20.4,col=UMBER,w=2.5); fr(20.4,gold=True,w=1.7); fr(23.4,col=LAPIS,w=.8); fr(25.2,col=UMBER,w=.3)
def paintall(c,mode):
    M.mode=mode; M.r=random.Random(5)
    if mode=='text': TXT.clear(); STROKES.clear(); CELL.clear()
    c.save(); c.translate(BL,BL)
    for fn in((frame,) if on("frame") else ())+(outer,fourth,plait_ring,field,sons_links,grandsons,sons,founder,title,foot): fn(c)
    c.restore()
def sons_links(c):
    """where a son's line crosses the plaited ring it runs through a small clasp, so the eye never loses it"""
    if not on('braid'): return
    for s in SONS:
        a=ANG[s]; k=s_R/21.6; p=skia.Path(); r0,r1=r_b0-1.6,r_b1+1.6; p.addRoundRect(skia.Rect.MakeLTRB(r0,-3.4*k,r1,3.4*k),1.6,1.6); q=W2(p,a); put(c,q,NIGHT,w=1.4); put(c,q,gold=True,w=.8); put(c,q,LAPIS)
def draw_pic(mode):
    r=skia.PictureRecorder(); paintall(r.beginRecording(skia.Rect.MakeWH(W+2*BL,H+2*BL)),mode); return r.finishRecordingAsPicture()
_P={}
def P_(mode):
    if mode not in _P: _P[mode]=draw_pic(mode)
    return _P[mode]
PS={m:(lambda c,m=m: c.drawPicture(P_(m))) for m in('color','foil','text','flow')}
from paint import paint_sheet      # the shared finish keeps wear and dark specks away from letters
if __name__=='__main__':
    t=time.time(); k=float(sys.argv[1]) if len(sys.argv)>1 else 2.4; ps=paint_sheet; nm='shamsa'+TAG
    nm_pdf=dict(bleed=BL,title='Çınar Ailesi' if TRK else 'شجرة آل وارف'); full=nm=='shamsa' and not BL; nm+='_bleed' if BL else ''
    if len(sys.argv)>2:     # crop: x0,x1,y0,y1 in mm at print finish
        x0,x1,y0,y1=map(float,sys.argv[2].split(',')); ps({m:(lambda c,f=f:(c.translate(-x0,-y0),f(c))) for m,f in PS.items()},x1-x0,y1-y0,k,f'out/{nm}_z.png',wob=.6)
    elif k<=5: im=ps(PS,W+2*BL,H+2*BL,k,f'out/{nm}_p.png',wob=.6,bleed=BL); im.resize((1190,1700)).save(f'out/{nm}_v.png')
    else: ps(PS,W+2*BL,H+2*BL,k,'out/_shamsa_full.png' if full else f'out/{nm}_full.png',pdf=f'out/{nm}.pdf',foil_png='out/_shamsa_foil_full.png' if full else f'out/{nm}_foil.png',wob=.6,**nm_pdf)
    print(nm,'k',k,'t %.1f'%(time.time()-t))
