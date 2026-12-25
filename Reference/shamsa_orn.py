"""Ornament for الشمسة in Gulf dress: palm fronds, palm trees, woven palm-leaf band (سفيف), rows of Najdi triangles. All drawn through veg_shamsa.put, so every pass (colour, foil, flow, text) is served."""
from veg_shamsa import *
SAND='#dcc38f'; SAND2='#e6d3a8'; SANDD='#c3a164'; GREEN='#1f4a3b'; GREEND='#163529'; SAGE='#8fa878'; SAGED='#6f8f68'; UMBER='#3b2414'; UMBERL='#6b4526'; DATE='#a4562a'
r_=lambda: M.r
def quad(P): return poly(P)
def curve(P,n=60):
    p=smooth(P); m=skia.PathMeasure(p,False); L=m.getLength(); return np.array([(lambda q:(q.x(),q.y()))(m.getPosTan(L*t)[0]) for t in np.linspace(0,1,n)])
def blade(c,x,y,a,L,w,col,line=None,bend=0.):
    """one leaflet: slim, pointed, drawn with a single loaded stroke"""
    ca,sa=math.cos(a),math.sin(a); T=lambda u,v:(x+u*ca-v*sa,y+u*sa+v*ca); p=skia.Path(); b=bend*L
    p.moveTo(*T(0,-w*.18)); p.cubicTo(*T(L*.22,-w*.62+b*.1),*T(L*.62,-w*.50+b*.5),*T(L,b)); p.cubicTo(*T(L*.60,w*.42+b*.5),*T(L*.24,w*.50+b*.1),*T(0,w*.18)); p.close()
    if line: put(c,p,line,w=.32)
    put(c,p,col,fl=a,jit=.09)
def frond(c,pts,n,L,w,cols=(SAGE,SAGED),rib=SAND,line=None,rw=(.95,.35),open_=(58,24),foot=.10,k=1.0,taper=True):
    """a palm frond along pts: paired leaflets, long in the lower middle, closing up toward the tip"""
    P=np.asarray(pts,float); d=np.gradient(P,axis=0); N=len(P); S=[]
    for i in range(n):
        t=foot+(1-foot)*(i+.5)/n
        for sg in(-1,1):
            tt=min(.995,max(0,t+M.r.gauss(0,.10/n)+sg*.12/n)); j=tt*(N-1); a_=int(j); f=j-a_; b_=min(N-1,a_+1); x,y=P[a_]*(1-f)+P[b_]*f; an=math.atan2(d[a_][1],d[a_][0]); op=math.radians(open_[0]+(open_[1]-open_[0])*tt**1.2)*(1+M.r.gauss(0,.04))
            prof=(math.sin(math.pi*min(1,.16+.84*tt)**.78)**.62 if taper else 1)*(1-.18*tt); ll=L*max(.24,prof)*(1+M.r.gauss(0,.035)); S.append((x,y,an+sg*op,ll,w*(.72+.28*prof),cols[(i+(sg>0))%len(cols)],-sg*.10*k))
        
    for x,y,a,ll,ww,col,b in S: blade(c,x,y,a,ll,ww,col,line,b)
    e=math.atan2(d[-1][1],d[-1][0]); blade(c,*P[-1],e,L*.42,w*.8,cols[0],line)
    st=np.asarray(P); g=np.gradient(st,axis=0); g/=np.hypot(g[:,0],g[:,1])[:,None]+1e-9; Nn=np.c_[-g[:,1],g[:,0]]; put(c,ribbon(st,Nn,np.zeros(len(st)),np.linspace(*rw,len(st))),rib,fl=math.atan2(*(st[-1]-st[0])[::-1]))
def palm(c,s=1.0,line=NIGHT,cols=(SAGE,SAGED),rib=SAND2):
    """a date palm standing at 0,0 and growing to -y; total height about 46*s"""
    tw=lambda t:(4.6-1.7*t)*s; h=24.5*s; Y=np.linspace(0,-h,20); sw=.5*s*np.sin(np.linspace(0,2.6,20)); p=skia.Path(); tt=np.linspace(0,1,20)
    Pl=[(sw[i]-tw(tt[i])/2,Y[i]) for i in range(20)]; Pr=[(sw[i]+tw(tt[i])/2,Y[i]) for i in range(20)][::-1]; tr_=poly(Pl+Pr); put(c,tr_,line,w=.8*s); put(c,tr_,UMBERL,fl=math.pi/2)
    for i in range(8):       # the stubs of old fronds, laid like tiles
        y=-h*(i+.35)/8.1; w=tw(i/8)/2; x0=.5*s*math.sin(2.6*i/8)
        for sg in(-1,1): put(c,poly([(x0,y-1.0*s),(x0+sg*w*1.10,y-2.5*s),(x0+sg*w*1.02,y-.7*s),(x0,y+.75*s)]),SANDD if (i%2) else SAND,fl=sg*.7,jit=.06)
    top=(sw[-1],-h); 
    for sg in(-1,1):         # hanging date clusters
        q=curve([(top[0],top[1]+.6*s),(top[0]+sg*3.6*s,top[1]-1.6*s),(top[0]+sg*6.0*s,top[1]+2.6*s),(top[0]+sg*6.3*s,top[1]+5.6*s)],24); put(c,ribbon(q,np.c_[np.ones(24),np.zeros(24)]*0+_nrm(q),np.zeros(24),np.full(24,.6*s)),SANDD)
        for j in range(15):
            rr=3.1*s*math.sqrt((j+.5)/15); a=j*2.4; put(c,circ(top[0]+sg*6.3*s+rr*.62*math.cos(a),top[1]+8.6*s+rr*1.05*math.sin(a),.62*s*(1+M.r.gauss(0,.08))),DATE if j%3 else '#c98a3c',jit=.10)
    for a,L_ in((118,15.5),(92,17.5),(64,19.0),(37,20.5),(12,21.5)):
        for sg in(-1,1):
            a0=math.radians(a*.62)*sg; e=math.radians(a)*sg; X=lambda r,an:(top[0]+r*s*math.sin(an),top[1]-r*s*math.cos(an)); pts=curve([top,X(L_*.36,a0*.92),X(L_*.72,a0*1.16),(X(L_,e)[0],X(L_,e)[1]+(1.5 if a>50 else 0)*s)],40)
            frond(c,pts,11,5.6*s,1.35*s,cols=cols if a!=64 else cols[::-1],rib=rib,line=line,rw=(.75*s,.28*s),open_=(56,26),foot=.16)
    frond(c,curve([top,(top[0]+.3*s,top[1]-11*s),(top[0],top[1]-22*s)],30),11,5.4*s,1.35*s,cols=cols,rib=rib,line=line,rw=(.75*s,.28*s),open_=(50,24),foot=.18)
    put(c,circ(top[0],top[1]+.2*s,1.5*s),UMBERL)
def _nrm(P): d=np.gradient(np.asarray(P,float),axis=0); d/=np.hypot(d[:,0],d[:,1])[:,None]+1e-9; return np.c_[-d[:,1],d[:,0]]
def weave(c,xy,Lg,w,rows=4,step=3.3,line=UMBER,closed=True,cols=None,base=SAND):
    """سفيف: flat plait of palm-leaf strips. Rows of slanted strips, leaning by turns, with dyed strips that run through as a zigzag"""
    n=int(round(Lg/step)); n-=n%12 if closed else 0; st=Lg/n; h=w/rows; g=.13; PAL=cols or {0:GREEN,1:GREEN,6:UMBERL}
    put(c,poly(np.r_[xy(np.linspace(0,Lg,400),np.full(400,-w/2)),xy(np.linspace(Lg,0,400),np.full(400,w/2))]),line)
    for j in range(rows):
        o0,o1=-w/2+j*h+g*.6,-w/2+(j+1)*h-g*.6; le=1 if j%2 else -1; sl=h*.92
        for i in range(n):
            s0=i*st+M.r.gauss(0,.05); a,b=(s0,s0+sl) if le>0 else (s0+sl,s0); q=[(a+g/2,o0),(a+st-g/2,o0),(b+st-g/2,o1),(b+g/2,o1)]
            if not closed and (min(t[0] for t in q)<0 or max(t[0] for t in q)>Lg): q=[(min(Lg,max(0,t[0])),t[1]) for t in q]
            Q=xy(np.array([t[0] for t in q]),np.array([t[1] for t in q])); col=PAL.get(i%12); an=math.atan2(Q[3][1]-Q[0][1],Q[3][0]-Q[0][0])
            put(c,poly(Q),col or [base,SAND2,mix(base,SANDD,.45)][(i*7+j*3)%3],fl=an,jit=.10)
def triangles(c,xy,Lg,h,step,col,o0=0.,up=1,line=None,closed=True,fill_=.92,inner=None):
    """a row of Najdi triangles standing on the line o=o0"""
    n=int(round(Lg/step)); st=Lg/n
    for i in range(n):
        s=(i+.5)*st; hw=st*fill_/2; j=lambda: M.r.gauss(0,.045*h*.6); q=xy(np.array([s-hw+j(),s+hw+j(),s+j()]),np.array([o0+j()*.3,o0+j()*.3,o0+up*h*(1+M.r.gauss(0,.025))])); p=poly(q)
        if line: put(c,p,line,w=.3)
        put(c,p,col if isinstance(col,str) else col[i%len(col)],fl=math.atan2(q[1][1]-q[0][1],q[1][0]-q[0][0]),jit=.07)
        if inner: k=.42; m=q.mean(0)*.0+(q[0]+q[1])/2*.62+q[2]*.38; put(c,poly(m+(q-q.mean(0))*k),inner)
def rosette(c,x,y,r,n=8,col=SAND2,heart=SANDD,rot=0):
    """compass rosette as cut in Najdi plaster"""
    for i in range(n): a=rot+2*math.pi*i/n; blade(c,x+r*.14*math.cos(a),y+r*.14*math.sin(a),a,r*.86,r*.52,col)
    put(c,circ(x,y,r*.20),heart)
def dots3(c,x,y,r=.62,g=1.9,col=SAND2,rot=None):
    rot=-math.pi/2 if rot is None else rot
    for i in range(3): t=2*math.pi*i/3+rot; put(c,circ(x+g*.62*math.cos(t),y+g*.62*math.sin(t),r*(1+M.r.gauss(0,.07))),col)
