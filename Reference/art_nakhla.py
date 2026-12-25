"""النخلة / الباسقة : one date palm, hand painted.   python engine/art_nakhla.py [k] [out.png]
   A frond = a grandson of the founder: his plaque, his childless sons, then for each of his other sons bare stem, that man's plaque and that man's own sons.
   Switches: OFF=verse,dates,dunes,word,frame,dua,count,guide,late   BLEED=6 (mm outside the trim)   LANG_ART=tr   FAM_N=35 (small family, test only)   TAG=_x"""
import sys,json,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from core import *
import nakhla_solve as ns, paint
from nakhla_solve import FR,R,A,N,ITEMS,TOT,cnt,start,grp,H,DS,M,SC,SCG,SON_W,SON_H,G_H,K_H,XS,RS,EMIN,toranj,TRK,TAGL,FAM
from nakhla_fit import pts,FN,FA
from paint import flow_col,paint_sheet
from shapely.geometry import Polygon,Point,LineString,box as sbox
from shapely.ops import unary_union
import shapely
OFF=set(filter(None,os.environ.get('OFF','').split(','))); on=lambda k:k not in OFF; TAG=os.environ.get('TAG',''); B=float(os.environ.get('BLEED','0') or 0)
_hx=paint.hexf; paint.hexf=lambda h:_hx('#5d4526' if h=='#7c3320' else h)      # the ground under worn gold is brown, never red
W,HH=700,1000; AB=F('Amiri-Bold.ttf'); AR=F('Amiri-Regular.ttf'); ALIF=ink('ا' if not TRK else 'l',FN).height()
INK='#22301f'; DEEP='#1d3a2c'; PEARL='#f4eddc'; SEPIA='#3a2415'; GROUND='#dab868'; BRONZE='#8a6124'; RIM='#2b5140'; DARK='#13231a'
GREENS=['#2e5642','#3a5f3c','#2a5350','#45623a','#33594a']
isl=lambda p:p.late and on('late')
RICH=max(0.,min(1.,(20-N)/7)) if len(A)<200 else 0.
# ------------------------------------------------------------------ pass machinery
class Pen:
    def __init__(s,c,mode): s.c=c; s.m=mode; s.a=0.; s.i=.5
    def dir(s,a,i=None): s.a=a; s.i=random.random() if i is None else i
    def paint(s,col,gold=False,a=1.):
        if s.m=='color': return skia.Paint(AntiAlias=True,Color=rgb(col,a))
        if s.m=='foil': return skia.Paint(AntiAlias=True,Color=rgb('#ffffff' if gold else '#000000',a if gold or a>.6 else 0))
        if s.m=='flow': return skia.Paint(AntiAlias=True,Color=rgb(flow_col(s.a,s.i),1 if a>.45 else 0))
        return None
    def fill(s,p,col,gold=False,a=1.):
        q=s.paint(col,gold,a)
        if q: s.c.drawPath(p,q)
    def line(s,p,col,w,gold=False,a=1.):
        if s.m in('text',) or (s.m=='flow'): return
        q=s.paint(col,gold,a); q.setStyle(skia.Paint.kStroke_Style); q.setStrokeWidth(w); q.setStrokeCap(skia.Paint.kRound_Cap); q.setStrokeJoin(skia.Paint.kRound_Join); s.c.drawPath(p,q)
    def text(s,p,col,gold=False):
        if gold:
            if s.m in('color','foil'): s.fill(p,'#b98a3a',True)
        elif s.m=='text': s.c.drawPath(p,skia.Paint(AntiAlias=True,Color=rgb(col),Style=skia.Paint.kStrokeAndFill_Style,StrokeWidth=.11,StrokeJoin=skia.Paint.kRound_Join))
        elif s.m=='foil': s.c.drawPath(p,skia.Paint(AntiAlias=True,Color=skia.ColorBLACK))
def warp(path,fn):
    q=skia.Path()
    for verb,pts in path:
        P=[fn(p.x(),p.y()) for p in pts]
        if verb==skia.Path.kMove_Verb: q.moveTo(*P[0])
        elif verb==skia.Path.kLine_Verb: q.lineTo(*P[1])
        elif verb==skia.Path.kQuad_Verb: q.quadTo(*P[1],*P[2])
        elif verb==skia.Path.kCubic_Verb: q.cubicTo(*P[1],*P[2],*P[3])
        elif verb==skia.Path.kConic_Verb: q.quadTo(*P[1],*P[2])
        elif verb==skia.Path.kClose_Verb: q.close()
    q.setFillType(path.getFillType()); return q
def flat(path,n=6):
    """skia path -> list of rings (np arrays)"""
    out=[];cur=[]
    for verb,pts in path:
        P=np.array([[p.x(),p.y()] for p in pts]) if len(pts) else None; t=np.linspace(0,1,n+1)[1:,None]
        if verb==skia.Path.kMove_Verb: 
            if len(cur)>2: out.append(np.array(cur))
            cur=[P[0]]
        elif verb==skia.Path.kLine_Verb: cur.append(P[1])
        elif verb in(skia.Path.kQuad_Verb,skia.Path.kConic_Verb): cur+=list((1-t)**2*P[0]+2*(1-t)*t*P[1]+t*t*P[2])
        elif verb==skia.Path.kCubic_Verb: cur+=list((1-t)**3*P[0]+3*(1-t)**2*t*P[1]+3*(1-t)*t*t*P[2]+t**3*P[3])
    if len(cur)>2: out.append(np.array(cur))
    return out
def topoly(path): return unary_union([Polygon(r).buffer(0) for r in flat(path)])
def mapper(b,u,sg,sag,L):
    """local blade coords (x along 0..L, y across) -> sheet; blade bends towards the frond tip"""
    ux,uy=u; fx,fy=-sg*uy,sg*ux; nx,ny=-uy,ux; side=1 if (nx*fx+ny*fy)>0 else -1
    def m(x,y):
        t=x/L; o=-sag*4*t*(1-t); do=-sag*4*(1-2*t)/L*side; k=1/math.hypot(1,do); yy=y*k+side*o; xx=x-y*do*k
        return (b[0]+ux*(1+xx)+nx*yy, b[1]+uy*(1+xx)+ny*yy)
    return m
def outline(L,Wd,j,lo=1.,hi=1.):
    up=[(x*L,-r*Wd/2*hi*(1+j.uniform(-.03,.03))) for x,r in zip(XS,RS)]; dn=[(x*L,r*Wd/2*lo*(1+j.uniform(-.03,.03))) for x,r in zip(XS,RS)]; return up,dn
def place(p,x,y,a=0,sx=1,sy=1):
    m=skia.Matrix(); m.setTranslate(float(x),float(y)); m.preRotate(a); m.preScale(sx,sy); q=skia.Path(); p.transform(m,q); return q
# ------------------------------------------------------------------ geometry
LAYF=f'{S}/nk/nakhla_{TAGL}.npz'
if not os.path.exists(LAYF): import nakhla_build; nakhla_build.search()
L_=np.load(LAYF); assert int(L_['fail'])==0 and len(L_['s'])==TOT; CC,PH=ns.stems(L_['par'],L_['O']); RMED=L_['par'][2*N:3*N]; ORG=L_['O']; sv,sd,th=L_['s'],L_['sd'],L_['th']; SG=np.arange(M)*DS
at=lambda i,s:(float(np.interp(s,SG,CC[i][:,0])),float(np.interp(s,SG,CC[i][:,1])))
rn=random.Random(11)
class Blade: pass
class Med: pass
def outline(L,Wd,j): return [(x*L,-r*Wd/2*(1+j.uniform(-.03,.03))) for x,r in zip(XS,RS)],[(x*L,r*Wd/2*(1+j.uniform(-.03,.03))) for x,r in zip(XS,RS)]
def seatname(name,L,Wd,em,flip,dim=1.0):
    """name inside its leaflet, every stroke and dot as far from the edge as possible -> path, margin in mm, em"""
    g=np.linspace(0,1,201); r=np.interp(g,XS,RS)*Wd/2; sl=np.sqrt(1+np.gradient(r,g*L)**2); best=None
    while True:
        t=text_path(name,FN,size=em,cx=0,cy=0); 
        if flip: m=skia.Matrix(); m.setRotate(180); q=skia.Path(); t.transform(m,q); t=q
        P=pts(t); best=(-9,)
        for dx in np.arange(.40,.581,.0125)*L:
            X=P[:,0]+dx
            if X.min()<.4 or X.max()>L-.4: continue
            rr,sc=np.interp(X,g*L,r),np.interp(X,g*L,sl)
            for dy in np.arange(-1.6,1.61,.2)*Wd/11.5:
                mg=((rr-abs(P[:,1]+dy))/sc).min()
                if mg>best[0]+.02: best=(mg,dx,dy)
        if best[0]>=dim or em<=EMIN*SC*.985: break
        em-=.08
    t.offset(float(best[1]),float(best[2])); return t,best[0],em
blades=[]; km=[]
for z,(i,it) in enumerate(ITEMS):
    if it[0]=='plaque': m=Med(); m.p=it[1]; m.f=i; m.s=sv[z]; m.item=z; m.x,m.y=at(i,m.s); m.w,m.h,m.em=it[2:5]; km.append(m); continue
    b=Blade(); b.item=z; b.p=it[1]; b.f=i; b.s=sv[z]; b.sd=int(sd[z]); b.th=th[z]; b.b=at(i,b.s); b.L,b.W=it[2],it[3]; b.u=(math.cos(b.th),-math.sin(b.th)); b.map=mapper(b.b,b.u,b.sd,1.8*rn.uniform(.85,1.1),b.L); b.seed=rn.random(); b.em0=it[4]; blades.append(b)
# leaflets stretch into the free room round them (slender like a palm's), never closer than 1 mm to a neighbour
def shape_(b,L): st=random.Random(b.item); b.L=L; b.map=mapper(b.b,b.u,b.sd,1.8*random.Random(b.item+7).uniform(.85,1.1),L); b.up,b.dn=outline(L,b.W,st); b.path=warp(smooth(b.up+b.dn[::-1][1:-1],True),b.map); b.poly=topoly(b.path); return b.poly
for b in blades: b.L0=b.L; shape_(b,b.L)
_plq=[sbox(m.x-m.w,m.y-m.h,m.x+m.w,m.y+m.h) for m in km]+[sbox(CC[i][int(RMED[i]/DS)][0]-FR[i].gw,CC[i][int(RMED[i]/DS)][1]-G_H,CC[i][int(RMED[i]/DS)][0]+FR[i].gw,CC[i][int(RMED[i]/DS)][1]+G_H) for i in range(N) if FR[i].g]+[sbox(x-SON_W,y-SON_H,x+SON_W,y+SON_H) for x,y in ORG]+[sbox(350-34,H[1]-10,350+34,H[1]+330)]+[Point(x,y).buffer(r) for x,y,r in ns.obstacles()[-8:]]
_stm=[LineString(CC[i][8:min(M,int((max([sv[z] for z in range(start[i],start[i]+cnt[i])]+[RMED[i]])+60)/DS))]).buffer(1.6) for i in range(N)]
for rnd_ in range(2):
    for b in sorted(blades,key=lambda b:b.L):
        c=b.poly.centroid; near=[o.poly for o in blades if o is not b and abs(o.b[0]-b.b[0])+abs(o.b[1]-b.b[1])<150]+_plq+[_stm[j] for j in range(N) if j!=b.f]; near=np.array([q for q in near if q.distance(c)<60]); L1=b.L; d0=np.minimum(.95,shapely.distance(near,b.poly)); a0=shapely.area(shapely.intersection(near,b.poly)); free=lambda q:(shapely.distance(near,q)>=d0-1e-6).all() and (shapely.area(shapely.intersection(near,q))<=a0+1e-3).all()   # every neighbour by itself, or one touching neighbour would open the way to all
        for f in (1.30,1.25,1.20,1.15,1.10,1.05):
            if b.L0*f<=L1: break
            q=shape_(b,b.L0*f); x0,y0,x1,y1=q.bounds
            if x0>43 and x1<657 and y0>180 and free(q): break
        else: shape_(b,L1)
        if b.L<L1: shape_(b,L1)
        elif b.L>L1 and not free(b.poly): shape_(b,L1)
for b in blades:
    t,b.mg,b.em=seatname(b.p.name,b.L,b.W,b.em0,math.cos(b.th)<0,1.15); b.text=warp(t,b.map); b.tpoly=topoly(b.text)
RIMS=dict(km=(.70,0),meds=(.85,0),sonm=(1.0,1.05),anc=(1.5,.9))
def label(m,name,em,kind,clear,cy=0.,font=FN,rows=None):
    """name set into the plaque so that every stroke and dot keeps `clear` mm from the inner rim; nudged first, then made smaller"""
    rim,band=RIMS[kind]; need=rim+.35+(band+.3 if band else 0)+clear; ring=topoly(toranj(m.w,m.h)).exterior; m.need=need
    while True:
        P=pts(text_path(name,font,size=em,cx=0,cy=0)); hull=shapely.multipoints(P).convex_hull; hull=P[[np.where((P==c).all(1))[0][0] for c in np.array(hull.exterior.coords)[:-1]]]; best=None
        for dy in(0,.3,-.3,.6,-.6,.9,-.9):
            for dx in(0,.5,-.5,1.,-1.):
                d=min(ring.distance(Point(x+dx,y+dy+cy)) if abs(y+dy+cy)<m.h else -1 for x,y in hull)
                if best is None or d>best[0]+.05: best=(d,dx,dy)
        if best[0]>=need or em<5: break
        em-=.1
    m.em=em; m.clear=best[0]-need+clear; return text_path(name,font,size=em,cx=m.x+best[1],cy=m.y+cy+best[2])
def finish(m):
    m.path=place(toranj(m.w,m.h),m.x,m.y); m.poly=topoly(m.path); m.tpoly=topoly(m.text); return m
for m in km: m.text=label(m,m.p.name,m.em,'km',1.1*min(SC,1.5)); finish(m)
meds=[]
for i,fr in enumerate(FR):
    if fr.g is None: continue
    m=Med(); m.p=fr.g; m.f=i; m.s=RMED[i]; m.x,m.y=CC[i][int(m.s/DS)]; m.w,m.h,m.em=fr.gw,G_H,fr.gem; m.text=label(m,fr.g.name,m.em,'meds',1.4); meds.append(finish(m))
sonm=[]
for (x,y),k in zip(ORG,R.kids):
    m=Med(); m.p=k; m.x,m.y=float(x),float(y); m.w,m.h=SON_W,SON_H; m.text=label(m,k.name,13.2*SCG**.8,'sonm',1.5); sonm.append(finish(m))
anc=Med(); anc.p=R; anc.x,anc.y=350,716.; anc.w,anc.h=48.,25.; anc.text=text_path('Hamdi Çınar' if TRK else 'حمد بن راشد',FN,width=70,height=19,cx=anc.x,cy=anc.y-6.6); anc.sub=text_path('رحمه الله',AB,size=11.6,cx=anc.x,cy=anc.y+11.9); finish(anc)
PLQ=meds+km+sonm+[anc]
def shut(m,s,pad=0.):
    """is point s of a frond's own stem under plaque m?"""
    x,y=at(m.f,s); return abs(x-m.x)<m.w+pad and abs(y-m.y)<m.h+pad
# how far each stem runs: past its last name, but never behind anybody else's leaflet, plaque or stem
ends=[]; LAST=[]
for i in range(N):
    own=[b.s for b in blades if b.f==i]+[m.s+m.w for m in km if m.f==i]+[RMED[i]+FR[i].gw]; last=max(own); LAST.append(last); foreign=shapely.unary_union([b.poly for b in blades if b.f!=i]+[m.poly for m in meds+km if m.f!=i]+[m.poly for m in sonm if m.p is not R.kids[FR[i].son]]+[LineString(CC[j][20:150]).buffer(1.2) for j in range(N) if j!=i]); shapely.prepare(foreign); e=last+8; top=max(last+40,318 if cnt[i] or RICH else 236)
    while e<min(top,(M-2)*DS):
        x,y=at(i,e+2)
        if not(58<x<642 and 200<y<806) or foreign.distance(Point(x,y))<1.4: break
        e+=2
    ends.append(e)
BARE=[]     # stretches of naked stem: before every father's plaque up to the first of his own sons
for i in range(N):
    seq=[(RMED[i],'m')]+[(sv[z],ITEMS[z][1][0]) for z in range(start[i],start[i]+cnt[i])]; q=[(0.,RMED[i]+(FR[i].gw if abs(math.cos(PH[i][int(RMED[i]/DS)]))>.5 else G_H)+2)]
    for (a,_),(s,k) in zip(seq,seq[1:]):
        if k=='plaque': q.append((a+1.5,s+K_H+3))
    BARE.append(q)
bare=lambda i,s:any(a<s<b for a,b in BARE[i])
def rach_w(s,e): return (.55+2.75*max(0,1-s/e)**1.25)*(1+.25*(SCG-1)/.3)
# ------------------------------------------------------------------ drawing
def wiggly(pts,r,a): return [(x+r.uniform(-a,a),y+r.uniform(-a,a)) for x,y in pts]
def thin_blade(P,b,u,sg,L,w,col,r,sag=2.2):
    m=mapper(b,u,sg,sag,L); xs=(0,.16,.42,.74,1.); hw=(.25,.8,1.,.62,0.); pts=[(x*L,-h*w/2) for x,h in zip(xs,hw)]+[(x*L,h*w/2) for x,h in list(zip(xs,hw))[-2:0:-1]]
    P.dir(math.atan2(u[1],u[0]),r.random()); q=warp(smooth(pts,True),m); P.fill(q,col)
    if P.m=='color' and w>3.4: v=skia.Path(); v.moveTo(1,0); v.quadTo(L*.5,0,L*.93,0); P.line(warp(v,m),mix(col,'#22331f',.45),.2,a=.6); P.line(q,mix(col,'#22331f',.5),.16,a=.55)
    return m
def fillers():
    """nameless fronds that stand between the named ones: a pale few for a big family, many full green ones for a small family"""
    O_=np.argsort(L_['par'][:N]); C=[CC[i][:155] for i in O_]; gr=grp[O_]; out=[]; slots=[[np.hypot(*(C[i][105]-C[i+1][105])),i,1] for i in range(N-1)]
    if RICH:
        while N+sum(s[2]-1 for s in slots)<21: s=max(slots,key=lambda s:s[0]/s[2]); s[2]+=1
    else:
        for s in slots:
            if s[0]>62: s[2]=2
    for d,i,k in slots:
        for q in range(1,k):       # a blend of its two neighbours never crosses them; choose the blend that stays clear of every plaque
            c=[]
            for dt in(0,.05,-.05,.10,-.10,.15,-.15): t=min(.88,max(.12,q/k+dt)); X=C[i]*(1-t)+C[i+1]*t; u=np.clip(np.arange(155)/34.,0,1)[:,None]; w=1-u*u*(3-2*u); X=X*(1-w)+((H if gr[i]!=gr[i+1] else ORG[gr[i]])+(X[34]-(H if gr[i]!=gr[i+1] else ORG[gr[i]]))*u*.96)*w; hit=[z for z in range(14,155) if PUN.contains(Point(X[z]))]; c.append((max(hit) if hit else 0,abs(dt),len(c),X))
            out.append(min(c,key=lambda z:z[:3]))
    return [(z[3],z[0]+2 if z[0] else 0) for z in out]
PUN=shapely.unary_union([m.poly.buffer(1.5) for m in meds+km+sonm]); shapely.prepare(PUN); FILL=fillers()
def backfronds(P):
    r=random.Random(9); pw=1+.9*RICH
    for C,k0 in FILL:
        k=min(len(C)-1,150)
        while k>k0+10 and not(58<C[k][0]<642 and 202<C[k][1]<812): k-=1
        if k<k0+20: continue
        d=np.gradient(C,axis=0); ph=np.arctan2(-d[:,1],d[:,0]); e=k*DS; J=np.r_[np.arange(k0,k-1,5),k]; Nn=np.c_[-np.gradient(C[:,1]),np.gradient(C[:,0])]; Nn/=np.hypot(*Nn.T)[:,None]; wd=(.5+(1.0+1.6*RICH)*np.clip(1-np.arange(len(C))/k,0,1)**1.2)[:,None]
        if k0: wd=wd*(np.clip((np.arange(len(C))-k0)*DS/42.,.02,1)**.8)[:,None]   # a stem that starts beside a plaque comes up as a thinning brush stroke, not a cut stick
        q=smooth(list((C-Nn*wd)[J])+list((C+Nn*wd)[J][::-1]),True); P.dir(-ph[k0+(k-k0)//4],r.random()); P.fill(q,mix('#b9b585','#85864a',RICH)); P.line(q,mix('#a5a077','#4a4a26',RICH),.2,a=.8); s_=max(k0*DS,96.)
        while s_<e:
            t=(s_-90)/(e-90); j=int(s_/DS)
            for sg in(1,-1):
                a=ph[j]+sg*math.radians(56-32*t+r.uniform(-4,4)); u=(math.cos(a),-math.sin(a)); L=(24+(26+12*RICH)*math.sin(math.pi*min(1,.16+t*.72)))*r.uniform(.88,1.08)*(1-.35*max(0,t-.8)/.2); tip=(C[j][0]+u[0]*L,C[j][1]+u[1]*L)
                z_=max(.35,min(1,(656-C[j][0])/max(1e-6,u[0]*L) if u[0]>0 else (C[j][0]-44)/max(1e-6,-u[0]*L),(C[j][1]-180)/max(1e-6,-u[1]*L) if u[1]<0 else 1)); L*=z_
                if 40<C[j][0]+u[0]*L<660: thin_blade(P,C[j],u,sg,L,r.uniform(2.2,3.0)*pw,mix(mix('#cfcfb2',r.choice(['#d9d3b0','#aab594']),r.uniform(0,.5)),r.choice(['#6f8f66','#5f8260','#7f9a68']),RICH*.86),r)
            s_+=(4.6+r.uniform(-.5,.5))*(1+.35*RICH)
        a=ph[k]
        for d_ in(-10,0,10): u=(math.cos(a+math.radians(d_)),-math.sin(a+math.radians(d_))); thin_blade(P,C[k],u,1 if d_>0 else -1,r.uniform(18,24),2.5*pw,mix('#c3c8a6','#6f8f66',RICH),r)
def ghost(P):
    """unnamed leaflets: the soft body of every frond, left out on the bare stem before a father"""
    r=random.Random(5); pw=1+.75*RICH
    for i in range(N):
        e=ends[i]; last=LAST[i] if cnt[i] else RMED[i]; C=CC[i]; s=60.
        while s<e-1:
            t=max(0,(s-90)/(e-90)); k=int(s/DS); b=C[k]
            for sg in(1,-1):
                if bare(i,s) or r.random()<.03: continue
                d=(58-34*t+r.uniform(-4,4)); L=(24+(26+10*RICH)*math.sin(math.pi*min(1,.16+t*.72))**1.0)*r.uniform(.88,1.08)*(1-.35*max(0,t-.8)/.2); a=PH[i][k]+sg*math.radians(d); u=(math.cos(a),-math.sin(a))
                f=max(0,min(1,(s-last-14)/22))*(1 if cnt[i] else .30+.70*RICH); f=max(f,.42*RICH); base=mix('#c3c4a3',mix('#6f8761','#4d7355',RICH),f*.88); col=mix(base,r.choice(['#d6cfa9','#93a27c','#b7bd97'] if not RICH else ['#93a27c','#5d8260','#7f9a68']),r.uniform(0,.45)*(1-f*.4))
                tip=(b[0]+u[0]*L,b[1]+u[1]*L)
                L*=max(.35,min(1,(656-b[0])/max(1e-6,u[0]*L) if u[0]>0 else (b[0]-44)/max(1e-6,-u[0]*L),(b[1]-179)/max(1e-6,-u[1]*L) if u[1]<0 else 1)); tip=(b[0]+u[0]*L,b[1]+u[1]*L)
                if not(38<tip[0]<662 and tip[1]>174): continue
                m=thin_blade(P,b,u,sg,L,r.uniform(2.3,3.3)*pw,col,r)
                if P.m=='color' and pw<1.3: q=skia.Path(); q.moveTo(1,0); q.quadTo(L*.5,0,L*.93,0); P.line(warp(q,m),mix(col,'#5d6b48',.5),.16,a=.7)
            s+=(4.3+r.uniform(-.5,.5))*(1+.30*RICH)
        a=PH[i][int(e/DS)-1]
        for d in(-9,2,12): u=(math.cos(a+math.radians(d)),-math.sin(a+math.radians(d))); thin_blade(P,C[int(e/DS)-1],u,1 if d>0 else -1,r.uniform(19,25),2.5*pw,'#7d9069',r)
def petioles(P):
    """the stout leaf base that carries each son of the founder out of the crown"""
    r=random.Random(8)
    for x,y in ORG:
        o=np.array([x,y]); v=o-H; L=np.hypot(*v); v/=L; n=np.array([-v[1],v[0]]); a=H+v*6; w=(15,13.2,11,10.4); q=smooth([a+n*w[0],a+v*L*.35+n*w[1],o-v*8+n*w[2],o+n*w[3],o-n*w[3],o-v*8-n*w[2],a+v*L*.35-n*w[1],a-n*w[0]],True); P.dir(math.atan2(v[1],v[0]),r.random()); P.fill(q,'#87894a')
        if P.m=='color':
            for z in range(13): t=(z+.5)/13*2-1; k=smooth([a+n*w[0]*t*.95,a+v*L*.4+n*w[1]*t*.95,o+n*w[3]*t*.95]); P.line(k,mix('#87894a','#2a2410',.5) if z%3 else mix('#87894a','#f0e6b4',.5),r.uniform(.18,.4),a=.7)
            P.line(q,'#2c2412',.42,a=.95)
def rachis(P):
    r=random.Random(6)
    for i in sorted(range(N),key=lambda i:-abs(math.cos(PH[i][20]))):
        e=ends[i]; k=int(e/DS)+1; C=CC[i][:k]; s=np.arange(k)*DS; d=np.gradient(C,axis=0); d/=np.hypot(d[:,0],d[:,1])[:,None]; Nn=np.c_[-d[:,1],d[:,0]]; w=np.array([rach_w(x,e) for x in s])*(1+.04*np.sin(s*.13+i)); idx=np.r_[np.arange(0,k-1,5),k-1]
        up=C-Nn*w[:,None]; dn=C+Nn*w[:,None]; P.dir(PH[i][30]*-1,r.random()); q=smooth(list(up[idx])+list(dn[idx][::-1]),True); P.fill(q,'#8f8a4c')
        if P.m=='color':
            lo=smooth(list((C+Nn*(w*.15)[:,None])[idx])+list(dn[idx][::-1]),True); P.fill(lo,'#6f6d38')
            P.line(smooth(list((C-Nn*(w*.45)[:,None])[idx])),'#c4bb7c',.35,a=.8); P.line(q,'#4a4a26',.26,a=.9)
def leafcol(b,r):
    son=FR[b.f].son; return mix('#d3ab58','#c79c4a',r.random()) if isl(b.p) else mix(mix(GREENS[son],r.choice(['#5b743f','#2b5344','#53704f']),r.uniform(.05,.42)),mix('#1d4033','#6f8453',r.random()),.14)
def blade(P,b,col,late,r):
    P.dir(math.atan2(b.u[1],b.u[0]),b.seed); P.fill(b.path,col)
    up_n=np.array(b.map(b.L/2,-3))-np.array(b.map(b.L/2,3)); shade=b.dn if (up_n@np.array([-.55,-.62]))>0 else b.up
    sh=smooth([(0,0)]+shade[1:-1]+[(b.L,0),(b.L*.5,0.0)],True); P.dir(math.atan2(b.u[1],b.u[0]),(b.seed+.31)%1); sw=warp(sh,b.map); sw=skia.Op(sw,b.path,skia.PathOp.kIntersect_PathOp) or sw; P.fill(sw,mix(col,'#7a5420',.20) if late else mix(col,'#0b1a12',.27))
    if P.m!='color': return
    for sgn in(-1,1):
        for j in range(1,4):
            y=sgn*b.W/2*(j/4.2)*r.uniform(.92,1.06); x0=b.L*(.10+.05*j); x1=b.L*(.93-.10*j); q=skia.Path(); q.moveTo(x0,y*.55); q.cubicTo(b.L*.3,y,b.L*.6,y,x1,y*.55); P.line(warp(q,b.map),mix(col,'#6d4a1c',.45) if late else mix(col,'#dcd9a6',.42 if j%2 else .25),.16 if late else r.uniform(.12,.20),a=.45 if late else .55)
    if not late:
        x=[(b.map(z*b.L,0)) for z in np.linspace(0,1,40)]; tp=getattr(b,'tpoly',None); seg=[]
        for pt,o in [(p,tp is None or Point(p).distance(tp)>1.0) for p in x]+[(None,False)]:
            if o: seg.append(pt)
            else:
                if len(seg)>2: P.line(smooth(seg),mix(col,'#dcd9a6',.55),.26,a=.9)
                seg=[]
    P.line(b.path,'#5b3b16' if late else mix(col,'#07110b',.72),.34 if late else .30)
def named(P):
    r=random.Random(7)
    for b in sorted(blades,key=lambda b:b.s): blade(P,b,leafcol(b,r),isl(b.p),r); P.text(b.text,'#241a0c' if isl(b.p) else '#fffaea')
def sample(P,x,y,sg):
    r=random.Random(3); b=Blade(); b.L,b.W,b.u,b.seed=16.,6.4,(float(sg),0.),.4; b.map=mapper((x-sg*b.L/2,y),b.u,1,.8,b.L); b.up,b.dn=outline(b.L,b.W,r); b.path=warp(smooth(b.up+b.dn[::-1][1:-1],True),b.map); blade(P,b,'#cfa653',True,r)
def cart(P,m,r,rim=.85,band=0,ink_c=None):
    """ivory with a green edge for the living, gold ground for those who passed away"""
    w,h=m.w,m.h; s=lambda k:place(toranj(w,h),m.x,m.y,0,(w+k)/w,(h+k)/h); late=isl(m.p); ln=SEPIA if late else DARK
    P.dir(0,r.random()); P.fill(s(.35),ln); P.fill(s(0),BRONZE if late else RIM); P.fill(s(-rim-.05),ln)
    if band: P.dir(0,r.random()); P.fill(s(-rim-.35),DEEP if late else '#b9b27a'); P.fill(s(-rim-.35-band),ln); rim+=band+.3
    P.dir(r.uniform(-.2,.2),r.random()); P.fill(s(-rim-.35),GROUND if late else PEARL); P.text(m.text,ink_c or ('#231a0c' if late else INK))
def dates(P):
    r=random.Random(21); T=[(-1,37,53,78,1),(-1,27,36,72,0),(1,33,51,80,1),(1,25,35,70,0)]
    for sx,y0,dx,ln,_ in sorted(T,key=lambda t:-t[2]):
        x0,y1=H[0]+sx*16,H[1]+y0; ex,ey=H[0]+sx*dx,H[1]+y0+6+dx*.14; st=smooth([(x0,y1),(H[0]+sx*(dx*.52),y1-9),(ex-sx*5,ey-8),(ex,ey+8)]); P.line(st,'#6d4513',3.6); P.line(st,'#dba748',2.7); P.line(st,'#f0cf86',.5,a=.7)
        n=11; items=[]
        for j in range(n):
            q=(j+.5)/n*2-1+r.uniform(-.05,.05); L=ln*(1-.30*abs(q)**1.8)*r.uniform(.90,1.04); y=ey+r.uniform(0,7); tx=ex+q*19+sx*2; xs=[ex+q*1.4,ex+q*12,tx,tx+q*.8]; ys=[y-2,y+L*.26,y+L*.64,y+L]
            C=np.array([[np.interp(z,[0,.30,.66,1],v) for v in(xs,ys)] for z in np.linspace(0,1,50)]); C[:,0]=np.convolve(np.pad(C[:,0],6,'edge'),np.ones(13)/13,'valid'); P.line(smooth(list(C[::7])+[C[-1]]),'#7a4f17',.85); P.line(smooth(list(C[::7])+[C[-1]]),'#d9a648',.55)
            m=int(L*.86/6.1)
            for z in range(m+1):
                p=C[min(49,int((.14+.86*z/m)*49))]; s2=1 if (z+j)%2 else -1; end=z==m
                items.append((p[1]+r.uniform(-.8,.8),p[0]+(0 if end else s2*r.uniform(1.5,2.3)),(0 if end else -s2*r.uniform(12,26)),r.uniform(.90,1.10),r.random()))
        for y,x,a,k,z in sorted(items):
            col=mix(mix('#e2ac45','#c9812b',min(1,z*1.3)),'#94481c',max(0,z-.72)*2.4); body=smooth([(0,-.6*k),(1.55*k,.4*k),(1.95*k,3.0*k),(1.35*k,5.6*k),(0,6.5*k),(-1.35*k,5.6*k),(-1.95*k,3.0*k),(-1.55*k,.4*k)],True)
            P.dir(math.radians(a+90),z); q=place(body,x,y,a); P.fill(q,col)
            if P.m=='color':
                P.fill(place(smooth([(.7*k,.3*k),(1.75*k,1.6*k),(1.7*k,4.0*k),(.9*k,5.9*k),(1.1*k,3.2*k)],True),x,y,a),mix(col,'#5a2a0e',.45),a=.60); P.fill(place(smooth([(-1.0*k,1.0*k),(-.55*k,1.3*k),(-.60*k,3.1*k),(-1.05*k,3.4*k),(-1.25*k,2.2*k)],True),x,y,a),'#fbe6b4',a=.72)
                P.fill(place(smooth([(-.9*k,-.7*k),(0,-1.2*k),(.9*k,-.7*k),(.6*k,.35*k),(0,.1*k),(-.6*k,.35*k)],True),x,y,a),'#8c6a2c')
            P.line(q,'#4b2a10',.24,a=.9)
TY0,TY1=H[1]+24,868.
def trunk_r(y): t=(y-TY0)/(TY1-TY0); return 25.5-2.8*math.sin(math.pi*min(1,t*1.05))+8.0*max(0,(t-.80)/.2)**1.8+5.0*max(0,(.13-t)/.13)**1.3
def trunk_x(y): return 350+1.6*math.sin((y-TY0)/92.)
def trunk(P):
    r=random.Random(31); ys=np.linspace(TY0-8,TY1,40); L=[(trunk_x(y)-trunk_r(y),y) for y in ys]; Rr=[(trunk_x(y)+trunk_r(y),y) for y in ys]; P.dir(math.pi/2,.4); P.fill(smooth(L+Rr[::-1],True),'#4a2f1c')
    row=0; y=TY0-14
    dphi=math.radians(33)
    while y<TY1-2:
        rad=trunk_r(y); off=(row%2)*.5
        for j in range(-3,4):
            ph=(j+off)*dphi+math.sin(row*.7)*.03
            if abs(ph)>1.62: continue
            cx=trunk_x(y)+rad*1.02*math.sin(ph); fw=max(.16,math.cos(ph)); w=rad*.345*fw+1.1; h=9.4*r.uniform(.94,1.06); lean=math.sin(ph)*3.2; tw=.60*r.uniform(.9,1.1)
            pts=wiggly([(cx-w*1.0,y+h*.30),(cx-w*.78+lean*.4,y-h*.35),(cx-w*tw+lean,y-h*.86),(cx+lean,y-h*1.0),(cx+w*tw+lean,y-h*.84),(cx+w*.80+lean*.4,y-h*.33),(cx+w*1.0,y+h*.32),(cx+w*.45,y+h*.86),(cx,y+h*1.12),(cx-w*.45,y+h*.86)],r,.28)
            light=.52-.48*math.sin(ph+.55)+r.uniform(-.09,.09); col=mix('#5d3c22','#b98d59',max(0,min(1,light))); P.dir(math.pi/2+math.sin(ph)*.3,r.random()); q=smooth(pts,True); P.fill(q,col)
            if P.m!='color': continue
            cut=smooth([pts[1],pts[2],pts[3],pts[4],pts[5],((pts[1][0]+pts[5][0])/2,y-h*.50)],True); P.fill(cut,mix(col,'#ead0a0',.42))
            for z in range(9):  # engraved grain
                u=(z+.5)/9*2-1+r.uniform(-.05,.05); x=cx+u*w*.84; a0=y-h*(.42-.12*abs(u))+r.uniform(0,2.0); a1=y+h*(1.0-.75*abs(u))-r.uniform(.4,3.0)
                if a1>a0+1.2: k=skia.Path(); k.moveTo(x+lean*.3,a0); k.quadTo(x+r.uniform(-.3,.3),(a0+a1)/2,cx+u*w*.52,a1); P.line(k,mix(col,'#241207',.62) if z%3 else mix(col,'#f0d9ae',.5),r.uniform(.16,.36),a=.8)
            P.line(q,'#2a170b',.42*r.uniform(.8,1.3),a=.95)
        y+=9.3; row+=1
def boots(P):
    """crown heart: the trunk's leaf bases open into a flared bud of fresh green ones"""
    r=random.Random(41); rows=[(-30,15,4,'#8f9a52'),(-19,25,5,'#8b9450'),(-7,32,6,'#8e8c4c'),(4,35,7,'#97834a')]
    base=smooth([(350-24,H[1]+24),(350-31,H[1]+14),(350-35,H[1]+2),(350-26,H[1]-20),(350-10,H[1]-38),(350+10,H[1]-38),(350+26,H[1]-20),(350+35,H[1]+2),(350+31,H[1]+14),(350+24,H[1]+24)],True); P.dir(math.pi/2,.3); P.fill(base,'#75773c')
    for k,(dy,rad,n,colr) in enumerate(rows):
        y=H[1]+dy; order=sorted(range(n),key=lambda j:-abs((j+.5)/n*2-1))
        for j in order:
            u=(j+.5)/n*2-1; ph=u*1.28; cx=350+rad*math.sin(ph); fw=.45+.55*math.cos(ph); w=(rad*1.28/n*1.25)*fw+2.2; h=13.5; ln=math.sin(ph)*(13-2.0*k); A=lambda px,py:(cx+px+ln*(-(py)/h*.75+.0),y+py)
            tw=.20+.40*k/6; pts=wiggly([A(-w*1.05,h*.80),A(-w*.90,h*.05),A(-w*(.38+tw*.5),-h*.80),A(-w*tw*.55,-h*1.10),A(w*tw*.55,-h*1.08),A(w*(.38+tw*.5),-h*.78),A(w*.90,h*.05),A(w*1.05,h*.80),A(w*.5,h*1.0),A(-w*.5,h*1.0)],r,.3); q=smooth(pts,True); li=.5-.42*math.sin(ph+.5)+r.uniform(-.08,.08); col=mix(mix(colr,'#3f3a1c',.55),mix(colr,'#d9cf94',.30),max(0,min(1,li))); P.dir(math.pi/2-ph*.6,r.random()); P.fill(q,col)
            if P.m=='color':
                for z in range(11):
                    v=(z+.5)/11*2-1; k_=smooth([A(v*w*.95,h*.75),A(v*w*.74,-h*.1),A(v*w*(.18+tw*.45),-h*(.98-.10*abs(v)))]); P.line(k_,mix(col,'#2a2410',.5) if z%3 else mix(col,'#f0e6b4',.5),r.uniform(.16,.38),a=.7)
                P.line(q,'#2c2412',.42*r.uniform(.8,1.25),a=.95)
X0,X1=(29,671) if on('frame') else (-B-3,W+B+3); YB=HH-29 if on('frame') else HH+B+3
def dunes(P):
    r=random.Random(51)
    for j,(y0,am,col,ph) in enumerate(((806,17,'#ebe0c8',.4),(834,14,'#e6d8b9',2.2))):
        xs=np.linspace(X0,X1,28); ys=y0+am*np.sin(xs/105+ph)+am*.45*np.sin(xs/47+ph*2); top=list(zip(xs,ys)); p=smooth(top)
        for x,y in((X1,YB),(X0,YB)): p.lineTo(x,y)
        p.close(); P.dir(.12*(-1)**j,.2+.3*j); P.fill(p,col)
        if P.m=='color':
            P.line(smooth(top),mix(col,'#8a6a3c',.55),.34,a=.8)
            for q in range(1,5):
                a=r.randrange(0,20); b=a+r.randrange(6,14); P.line(smooth([(xs[z],ys[z]+q*3.4+q*q*.3) for z in range(a,min(28,b))]),mix(col,'#8a6a3c',.38),.22,a=.7)
def foot(P):
    r=random.Random(52)
    if not on('dunes'):    # no desert: only the small mound the trunk stands on
        xs=np.linspace(240,460,24); ys=872-10*np.exp(-((xs-350)/52)**2)+1.2*np.sin(xs/21); lo=872+9*np.exp(-((xs-350)/70)**2)+1.0*np.sin(xs/33+2); p=smooth(list(zip(xs,ys))+list(zip(xs,lo))[::-1][1:-1],True); P.dir(.05,.6); P.fill(p,'#dccba4')
        if P.m=='color': P.line(smooth(list(zip(xs,ys))),'#a98a57',.36,a=.8)
        return
    xs=np.linspace(X0,X1,34); ys=869+7*np.sin(xs/118+4.4)+3*np.sin(xs/45+1)-9.5*np.exp(-((xs-350)/58)**2); top=list(zip(xs,ys)); p=smooth(top); p.lineTo(X1,YB); p.lineTo(X0,YB); p.close(); P.dir(.06,.62); P.fill(p,'#e0cfa9')
    if P.m=='color':
        P.line(smooth(top),'#a98a57',.36,a=.8)
        for z in range(26): y=r.uniform(880,966); x=r.uniform(36,560); L=r.uniform(50,110); P.line(smooth([(x,y),(x+L*.4,y-1.6),(x+L,y+.8)]),'#b89c68',.24,a=.45)
        for z in range(30): x=r.uniform(322,386); y=np.interp(x,xs,ys)+r.uniform(.6,3.4); P.line(smooth([(x,y),(x+r.uniform(5,16),y+r.uniform(.2,1.2))]),'#8a6a3c',.30,a=.45)
def border(P):
    """khoos: plaited palm-leaf band between two hand-ruled gold lines"""
    r=random.Random(61); o,w=17.,9.0
    def rule(ins,t,gold=True):
        q=skia.Path(); q.addRect(skia.Rect.MakeLTRB(ins,ins,W-ins,HH-ins)); P.line(q,'#b98a3a' if gold else SEPIA,t,gold)
    P.dir(0,.5); bg=skia.Path(); bg.addRect(skia.Rect.MakeLTRB(o,o,W-o,HH-o)); bg.addRect(skia.Rect.MakeLTRB(o+w,o+w,W-o-w,HH-o-w)); bg.setFillType(skia.PathFillType.kEvenOdd); P.fill(bg,'#d9c592')
    ST,GR,DK='#dcc78f','#6a7f55','#2f4d3c'; hw=w/2; seq=[ST,ST,GR,DK,GR,ST,ST,'#cdb374']
    for side in range(4):
        Ln=(W if side in(0,2) else HH)-2*o-2*w; n=int(round(Ln/3.3/8))*8; st=Ln/n; T=lambda u,v:{0:(u,v),1:(W-v,u),2:(W-u,HH-v),3:(v,HH-u)}[side]
        for i in range(-3,n+1):
            for half in(0,1):
                cl=lambda u:min(max(u,o+w),o+w+Ln); u0=o+w+i*st; j=lambda:r.uniform(-.12,.12); g=.20; sh=hw*.98
                va,vb=(o+.15,o+hw) if half==0 else (o+w-.15,o+hw); pts=[(cl(u0+g+j()),va),(cl(u0+st-g+j()),va),(cl(u0+st-g+sh+j()),vb),(cl(u0+g+sh+j()),vb)]
                if pts[1][0]-pts[0][0]+pts[2][0]-pts[3][0]<.8: continue
                P.dir({0:.8,1:-.8}[half]+(math.pi/2 if side in(1,3) else 0),r.random()); q=poly([T(*z) for z in pts]); P.fill(q,mix(seq[i%8],r.choice(['#efe2bd','#3a3a1c']),r.uniform(0,.16)))
                if P.m=='color': P.line(q,'#4a3d20',.17,a=.8); P.line(poly([T((pts[0][0]+pts[1][0])/2,va),T((pts[2][0]+pts[3][0])/2,vb)],False),mix(seq[i%8],'#fff4d0',.4),.18,a=.5)
    for x,y in((o+w/2,o+w/2),(W-o-w/2,o+w/2),(o+w/2,HH-o-w/2),(W-o-w/2,HH-o-w/2)):
        P.fill(poly([(x-w/2,y-w/2),(x+w/2,y-w/2),(x+w/2,y+w/2),(x-w/2,y+w/2)]),DEEP); P.fill(poly([(x,y-w*.40),(x+w*.40,y),(x,y+w*.40),(x-w*.40,y)]),'#b98a3a',True)
    rule(o-1.3,.9); rule(o+w+1.3,.9); rule(o+w+3.6,.28)
def bold(q,w):
    st=skia.Path(); skia.Paint(Style=skia.Paint.kStroke_Style,StrokeWidth=w,StrokeJoin=skia.Paint.kRound_Join).getFillPath(q,st); return skia.Op(q,st,skia.PathOp.kUnion_PathOp) or q
def headline(x,y,size,gap=.30,w=1.0,words=(('آل',()),('وارف',(('cv01',((3,4,5),)),)))):
    """New Madina, words set by hand on one baseline, right to left, with a real word space"""
    NM=F('NewMadina.otf'); out=skia.Path(); cur=0
    for t,ft in words: p,adv,b=shape(t,NM,ft); m=skia.Matrix(); m.setScale(size,size); q=skia.Path(); p.transform(m,q); bb=q.computeTightBounds(); q.offset(cur-bb.right(),0); out.addPath(q); cur-=bb.width()+gap*size
    b=out.computeTightBounds(); out.offset(x-(b.left()+b.right())/2,y-(b.top()+b.bottom())/2); return bold(out,w)
def mushajjara(size,cx,cy):
    """the word with its shadda seated one dot above the jeem"""
    import uharfbuzz as hb; from core import _font,_glyph_path
    f,up=_font(AB); b=hb.Buffer(); b.add_str('مشجّرة'); b.direction='rtl'; b.script='arab'; b.language='ar'; hb.shape(f,b,{}); x=0; G=[]
    for g,p in zip(b.glyph_infos,b.glyph_positions): q=_glyph_path(f,g.codepoint); q.offset(x+p.x_offset,-p.y_offset); G.append((g.codepoint,q)); x+=p.x_advance
    j=min((q for g,q in G if g!=97 and q.computeTightBounds().left()>600 and q.computeTightBounds().left()<700),key=lambda q:q.computeTightBounds().top()).computeTightBounds(); op=skia.OpBuilder()
    for g,q in G:
        bb=q.computeTightBounds()
        if bb.bottom()<-700: m=skia.Matrix(); m.setTranslate((bb.left()+bb.right())/2-10,j.top()-125); m.preScale(.80,.80); m.preTranslate(-(bb.left()+bb.right())/2,-bb.bottom()); t=skia.Path(); q.transform(m,t); q=t
        op.add(q,skia.PathOp.kUnion_PathOp)
    q=op.resolve(); bb=q.computeTightBounds(); m=skia.Matrix(); m.setTranslate(cx,cy); m.preScale(size/up,size/up); m.preTranslate(-(bb.left()+bb.right())/2,-(bb.top()+bb.bottom())/2); t=skia.Path(); q.transform(m,t); return t
HEAD=text_path('Çınar Ailesi',FA,width=214,cx=350,cy=96) if TRK else headline(350,95,58)
BAYT=('وَهَل يُنبِتُ الخَطِّيَّ إِلّا وَشيجُهُ','وَتُغرَسُ إِلّا في مَنابِتِها النَّخلُ')
DUA='رحم الله أمواتنا، وحفظ أحياءنا، وبارك في ذرياتنا'
def countline(n):
    if TRK: return f'Hamdi Çınar ve soyu, {n} isim. Recep 1448, Aralık 2026'
    ar=''.join('٠١٢٣٤٥٦٧٨٩'[int(c)] for c in str(n)); w='أسماء' if 3<=n%100<=10 else 'اسمًا' if 11<=n%100<=99 else 'اسم'; return f'شجرة حمد بن راشد وذريته، فيها {ar} {w}، حُرِّرت في رجب ١٤٤٨هـ'
LEG='Altın zeminli isimler, rahmete kavuşanlarımızdır' if TRK else 'الأسماء على خلفية ذهبية لمن انتقل إلى رحمة الله'
GUIDE=('Her dalda çerçeveli ilk isim babadır; sonraki çerçeveli isimler onun çocuklarıdır, yani kardeştir.','Her çerçeveli ismin ardından gelen yapraklar onun çocuklarıdır.') if TRK else ('أول اسم على كل سعفة هو الأب، والأسماء المؤطّرة بعده أبناؤه، فهم إخوة، والأوراق التي تلي كل اسم أولاد صاحبه',)
def footrows():
    """centre lines of the foot: dua, count, reading guide (one or two lines), gold line"""
    if not on('guide'): return 909,932,(),950.5
    return (903,924.5,(940.8,),957.2) if len(GUIDE)==1 else (896,917.5,(933.,944.4),959.)
def titles(P):
    if on('word'): P.text(text_path('Soyağacı',FN,size=15,cx=350,cy=46) if TRK else mushajjara(14.5,350,44),'#7a5a24')
    P.text(HEAD,DEEP)
    if on('verse'):
        for s,x in zip(BAYT,(350+90,350-90)): P.text(text_path(s,AB,size=12.4,cx=x,cy=149),INK)
        P.text(text_path('زهير بن أبي سلمى',AR,size=8.8,cx=350,cy=161.5),'#7a5a24'); P.fill(poly([(350,145.8),(352.9,149),(350,152.2),(347.1,149)]),'#b98a3a',True)
    y,yc,yg,yl=footrows()
    if on('dua'): P.text(text_path(DUA,AB,size=16.5,cx=350,cy=y),INK)
    if on('count'):
        P.text(text_path(countline(len(A)),FA,size=10.6,cx=350,cy=yc),'#4d3a1a'); hw=text_path(countline(len(A)),FA,size=10.6).computeTightBounds().width()/2
        for sx in(-1,1): P.line(smooth([(350+sx*(hw+12),yc-.5),(350+sx*(hw+44),yc-.2),(350+sx*(hw+82),yc-.5)]),'#7a5a24',.32)
    for g,q in zip(GUIDE,yg): P.text(text_path(g,FA,size=9.6 if len(yg)<2 else 8.5,cx=350,cy=q),'#4d3a1a')
    if on('late'):
        t=text_path(LEG,FA,size=9.6,cx=350,cy=yl); P.text(t,'#4d3a1a'); hw=t.computeTightBounds().width()/2
        for sg in(-1,1): sample(P,350+sg*(hw+14),yl,sg)
def scene(c,mode):
    P=Pen(c,mode); r=random.Random(71)
    if on('dunes'): dunes(P)
    backfronds(P); ghost(P)
    if on('dates'): dates(P)
    petioles(P); rachis(P); boots(P); trunk(P); foot(P); named(P)
    for m in km: cart(P,m,r,*RIMS['km'])
    for m in meds: cart(P,m,r,*RIMS['meds'])
    for m in sonm: cart(P,m,r,*RIMS['sonm'])
    cart(P,anc,r,*RIMS['anc']); P.text(anc.sub,'#231a0c' if isl(R) else INK)
    titles(P)
    if on('frame'): border(P)
color=lambda c:scene(c,'color'); foil=lambda c:scene(c,'foil'); text=lambda c:scene(c,'text'); flow=lambda c:scene(c,'flow')
def draw(c): color(c); text(c)
PASSES=dict(color=color,foil=foil,text=text,flow=flow)
def sheet(k,out,pdf=None,view=None,foil=None):
    """view=(x,y,w,h) paints only a detail"""
    x,y,w,h=view or (-B,-B,W+2*B,HH+2*B); sh=lambda f:(lambda c:(c.save(),c.translate(-x,-y),f(c),c.restore())); return paint_sheet({m:sh(f) for m,f in PASSES.items()},w,h,k,out,paper='pearl',pdf=pdf,foil_png=foil)
STEM=f"out/nakhla{'_tr' if TRK else ''}{'_f'+FAM if FAM else ''}{TAG}"
if __name__=='__main__':
    k=float(sys.argv[1]) if len(sys.argv)>1 else 2.; a=sys.argv[2:]
    if len(a)>=5: sheet(k,a[0],view=tuple(map(float,a[1:5])))
    elif k>=8:     # the print sheet: PNG, PDF at true size, gold mask, half-size PNG
        main=not(TRK or FAM or TAG or OFF or B); sheet(k,STEM+'_full.png',pdf=STEM+'.pdf',foil='out/nakhla_foil_full.png' if main else None)
        if main:
            from PIL import Image; Image.MAX_IMAGE_PIXELS=None
            for s,d in(('out/nakhla_full.png','out/nakhla.png'),('out/nakhla_foil_full.png','out/nakhla_foil.png')): im=Image.open(s); im.resize((2800,4000),Image.LANCZOS).save(d,dpi=(101.6,101.6))
    else: sheet(k,a[0] if a else STEM+'_v.png')
