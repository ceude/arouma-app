"""pieces shared by the organic-tree artworks"""
from oak import *; from orn import *
FN=F('Amiri-Bold.ttf'); FH=F('ArefRuqaa-Bold.ttf'); FA=F('Amiri-Regular.ttf')
if os.environ.get('LANG_ART')=='tr': FN=F('Fondamento-Italic.ttf'); FA=F('Fondamento-Regular.ttf')
HN={2:11.5,3:8.2,4:6.6,5:6.0}   # alif height (mm) on medallions by generation, before scale
def toranj(w,h,k=.0):
    """pointed lobed cartouche, centre 0, half sizes w,h"""
    s=min(1,h/w*1.05); a=h*.62; p=skia.Path(); p.moveTo(-w,0)
    p.cubicTo(-w+h*.20,-h*.10,-w+h*.24,-h*.42,-w+h*.52,-h*.60); p.cubicTo(-w+h*.62,-h*.96,-w+h*1.0,-h,-w+h*1.18 if w>h*1.3 else -h*.12,-h)
    if w>h*1.3: p.lineTo(w-h*1.18,-h)
    else: p.lineTo(h*.12,-h)
    p.cubicTo(w-h*1.0,-h,w-h*.62,-h*.96,w-h*.52,-h*.60) if w>h*1.3 else p.cubicTo(h*.5,-h,w-h*.62,-h*.96,w-h*.52,-h*.60)
    p.cubicTo(w-h*.24,-h*.42,w-h*.20,-h*.10,w,0); q=skia.Path(p); m=skia.Matrix.Scale(1,-1); r=skia.Path(); p.transform(m,r)
    a=skia.Path(); a.addPath(p); a.close(); b=skia.Path(); b.addPath(r); b.close(); return skia.Op(a,b,skia.PathOp.kUnion_PathOp) or a
def medw(sc):
    def f(p,r):
        em=HN.get(p.gen,6)*sc/.62; b=ink(p.name,FN); p.meta['mem']=em; h=max(b.height()*em*.5+3.0*sc,HN.get(p.gen,6)*sc*.98); p.r=h; return max(b.width()*em/2+h*.62,h*1.12)
    return f
def place(path,x,y,s=1): q=skia.Path(); m=skia.Matrix(); m.setTranslate(x,y); m.preScale(s,s); path.transform(m,q); return q
def scale_about(path,x,y,sx,sy): q=skia.Path(); m=skia.Matrix(); m.setTranslate(x,y); m.preScale(sx,sy); path.transform(m,q); return q
def enamel(c,p,cols,rim=GOLD,ink_c='#fbf0d2',dot=None,shadow=True,flat=None):
    w,h=p.meta['w'],p.r; T=toranj(w,h)
    if flat: 
        c.drawPath(place(T,p.x,p.y),fill(flat[0])); c.drawPath(scale_about(T,p.x,p.y,1-h*.13/w,.87),fill(flat[1])); c.drawPath(text_path(p.name,FN,size=p.meta['mem'],cx=p.x,cy=p.y),fill(flat[0])); return
    if shadow: c.drawPath(place(T,p.x+.7,p.y+1.1),fill('#1c1206',.30))
    c.drawPath(place(T,p.x,p.y),fill(rim[1],1,lin((p.x-w*.7,p.y-h),(p.x+w*.7,p.y+h),rim,[0,.28,.5,.74,1]))); c.drawPath(place(T,p.x,p.y),stroke('#4a3210',.14,.8))
    I=scale_about(T,p.x,p.y,1-h*.15/w,.85); c.drawPath(I,fill(cols[1],1,rad((p.x-w*.25,p.y-h*.4),w*1.5,cols))); c.drawPath(I,stroke('#4a3210',.12,.8))
    c.drawPath(scale_about(T,p.x,p.y,1-h*.27/w,.73),stroke(rim[2],.18,.85))
    c.drawPath(text_path(p.name,FN,size=p.meta['mem'],cx=p.x,cy=p.y),fill(ink_c))
def fit_kids_first(R): pass
def dome(cx,cy,rx,rt,rb,p=.86,notch=85,depth=.5,pt=0):
    th=np.linspace(0,2*np.pi,300,endpoint=False); X=cx+rx*np.sign(np.cos(th))*abs(np.cos(th))**p; Y=cy-np.where(np.sin(th)>0,rt*abs(np.sin(th))**p,-rb*abs(np.sin(th))**p)
    if pt: Y=np.where(Y<cy,Y-pt*np.exp(-abs(X-cx)/(rx*.32)),Y)
    return np.c_[X,np.where(Y>cy,Y-np.exp(-((X-cx)/notch)**2)*rb*depth*np.clip((Y-cy)/rb,0,1)*1.0,Y)]
def twigs(c,A,br,can,leaf_c,stem_c,seed=11,minr=5.2,maxn=120,draw=draw_leaf,alpha=1,outer=2,size=1.0,leafkw={},maxd=30):
    """small unnamed olive sprays filling true gaps: a curved stem with alternating slim leaves"""
    rnd=np.random.default_rng(seed); fl=fillers(A,br,can,minr=minr,outer=outer,maxn=maxn)
    for g,rr,w in fl:
        v=g-w; dist=np.hypot(*v)
        if dist>maxd: continue
        a=math.atan2(v[1],v[0]); L=min(dist+rr*1.2,34); 
        st=g-np.array([math.cos(a),math.sin(a)])*min(dist,L*.55); en=g+np.array([math.cos(a),math.sin(a)])*rr*.95; bend=np.array([-math.sin(a),math.cos(a)])*rnd.uniform(-.18,.18)*np.hypot(*(en-st)); t=np.linspace(0,1,12)[:,None]; C=(1-t)**2*st+2*(1-t)*t*((st+en)/2+bend)+t**2*en
        c.drawPath(smooth(C),stroke(stem_c,.42*size)); m=max(3,int(np.hypot(*(en-st))/4.2)); 
        for k in range(m+1):
            f=k/m; i=min(10,int((.18+.82*f)*11)); d=C[min(11,i+1)]-C[max(0,i-1)]; b=math.atan2(d[1],d[0]); LL=rr*rnd.uniform(.95,1.25)*(1-.25*f)*size; 
            for sg in ((-1,1) if k<m else (0,)): 
                bb=b+sg*rnd.uniform(.55,.85); draw(c,C[i][0]+math.cos(bb)*LL*.5,C[i][1]+math.sin(bb)*LL*.5,bb,LL,LL*.30,mix(leaf_c[0],leaf_c[1],rnd.random()),edge=None,blank=True,veins=0,shadow=None,**leafkw)
def verse(key,part=None):
    d=json.load(open(f'{S}/research/quran.json')); return d[key]
def cache_layout(name,fn):
    import pickle; f=f'{S}/art/{name}.pkl'
    sys_=__import__('sys'); sys_.setrecursionlimit(5000)
    if os.path.exists(f) and '--fresh' not in sys_.argv: return pickle.load(open(f,'rb'))
    r=fn(); pickle.dump(r,open(f,'wb')); return r
