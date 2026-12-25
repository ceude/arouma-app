"""pieces shared by the four tree sheets: switches, legend, dua, spandrel scrolls, carved lettering, planks"""
from hand import *; from core import shape
TRK=os.environ.get('LANG_ART')=='tr'; TAG=os.environ.get('TAG',''); OFF=set(filter(None,os.environ.get('OFF','').split(','))); on=lambda k:k not in OFF
DUA='رحم الله أمواتنا، وحفظ أحياءنا، وبارك في ذرياتنا'; ROOT='Hamdi Çınar' if TRK else 'حمد بن راشد'; NN=int(os.environ.get('FAM_N','300')); AR_=lambda n:str(n).translate(str.maketrans('0123456789','٠١٢٣٤٥٦٧٨٩')); COUNT=f'Hamdi Çınar ve soyu, {NN} isim. Recep 1448, Aralık 2026' if TRK else f'شجرة حمد بن راشد وذريته، فيها {AR_(NN)} '+('اسمًا' if 10<NN%100<100 else 'اسم')+'، حُرِّرت في رجب ١٤٤٨هـ'
RK=F('ReemKufi-var.ttf') if os.path.exists(F('ReemKufi-var.ttf')) else F('ReemKufi.ttf'); AB=F('Amiri-Bold.ttf')
def late_line(kind): return {'gold':'Altın zeminli isimler, rahmete kavuşanlarımızdır','ivory':'Fildişi zeminli isimler, rahmete kavuşanlarımızdır','white':'Beyaz zeminli isimler, rahmete kavuşanlarımızdır'}[kind] if TRK else {'gold':'الأسماء على خلفية ذهبية لمن انتقل إلى رحمة الله','ivory':'الأسماء على خلفية عاجية لمن انتقل إلى رحمة الله','white':'الأسماء على خلفية بيضاء لمن انتقل إلى رحمة الله'}[kind]
def small(c,t,x,y,h,col):
    """small line set by letter height (alif), so every foot line has the same voice"""
    f=FA if TRK else AB; p=text_path(t,f,size=h/.62 if not TRK else h/.70,cx=x,cy=y); letter(c,p,col); return p.computeTightBounds().width()
def legend(c,kind,x,y,col,h=3.0,body='#c99a45',**leaf):
    w=small(c,late_line(kind),x,y,h,col)
    for sg in(-1,1): hleaf(c,x+sg*(w/2+13),y,0 if sg>0 else math.pi,16,7.2,body,seed=3,**leaf)
def founder(c,x,y,W_=74,col='#f8edcf',col2=None,dy=-4.4,scale=1.):
    letter(c,text_path(ROOT,FN,width=W_*scale,cx=x,cy=y+dy*scale),col); letter(c,text_path('رحمه الله',AB,width=24*scale,cx=x,cy=y+9.6*scale),col2 or col)
def volute(o,cx,cy,R,a0,s,bloom=None,accent=None,turn=1.93,small_=False,keep=None):
    """one curl of the vine: enters on the circle at angle a0, winds inward (s=+1 clockwise on screen) and opens into a flower"""
    n=64; f=np.linspace(0,1,n); a=a0+s*f*turn*math.pi; r=R*(1-.54*f**1.05); sp=np.c_[cx+r*np.cos(a),cy+r*np.sin(a)]; W=max(.9,R*.075); o.stem(sp,W*1.1,W*.72)
    L=((.07,-1,.40,None),(.15,1,.50,accent),(.24,-1,.42,None),(.33,1,.48,None),(.42,-1,.38,accent),(.52,1,.44,None),(.61,-1,.34,None),(.70,1,.38,accent),(.80,-1,.28,None),(.88,1,.30,None)) if not small_ else((.15,1,.46,accent),(.42,-1,.34,None),(.65,1,.34,None))
    for q,side,k,col in L:
        j=int(q*(n-1)); d=sp[min(n-1,j+1)]-sp[max(0,j-1)]; t=math.atan2(d[1],d[0]); v=(sp[j,0],sp[j,1],t+side*s*.50,R*k*(.80 if side<0 else 1),R*k*.50,side*s,col); (keep.append((o.r.getstate(),v)) if col and keep is not None else None); o.leaf(*v)
    e=sp[-1]; g=math.atan2(cy-e[1],cx-e[0])+s*.10; o.palmette(e[0]+math.cos(g)*R*.03,e[1]+math.sin(g)*R*.03,g,R*.80,cols=bloom); return sp
def over_leaf(o,keep,A,w):
    """a side shoot that starts on a coloured leaf comes out from under it: the leaf to lay over the start of the shoot, or None"""
    for st,v in keep:
        m=skia.Matrix(); m.setTranslate(float(v[0]),float(v[1])); m.preRotate(math.degrees(v[2])); q=skia.Path(); orn.rumi(v[3],v[4],v[5]).transform(m,q)
        if Polygon([(p.x(),p.y()) for p in (skia.PathMeasure(q,False).getPosTan(skia.PathMeasure(q,False).getLength()*i/40)[0] for i in range(40))]).buffer(w*.45).contains(Point(*A)): return st,v
def pack_circles(poly_,Rmax,Rmin,n,start=None,inset=1.6,step=.8):
    """largest free circles one after another, each touching an earlier one: the curls of one vine"""
    P=poly_.buffer(-inset); x0,y0,x1,y1=P.bounds; X,Y=np.meshgrid(np.arange(x0,x1,step),np.arange(y0,y1,step)); pts=np.c_[X.ravel(),Y.ravel()]; ins=np.array([P.contains(Point(*p)) for p in pts]); pts=pts[ins]; d=np.array([P.exterior.distance(Point(*p)) for p in pts]); out=[]
    for i in range(n):
        r=np.minimum(d,Rmax)
        if out:
            e=np.min([np.hypot(pts[:,0]-c[0],pts[:,1]-c[1])-c[2] for c in out],0); r=np.minimum(r,e)
            tight=r>=e-.9; r=np.where(tight,r,0)   # touches a neighbour
        elif start is not None: r=np.where(np.hypot(*(pts-start).T)<r.max()*1.2,r,0)
        j=int(np.argmax(r-0.0*d)); R=float(r[j])
        if R<Rmin: break
        q=None
        if out: q=int(np.argmin([abs(math.hypot(pts[j,0]-c[0],pts[j,1]-c[1])-c[2]-R) for c in out]))
        out.append((float(pts[j,0]),float(pts[j,1]),R,q))
    return out
def vine(o,poly_,Rmax=48,Rmin=7,n=14,start=None,inset=2.,blooms=None,accent=None,fill_=True,seed=1):
    """one composed scroll for one corner: big curl first, smaller ones run on into the narrow ends; nothing is cut by the edge"""
    C=pack_circles(poly_,Rmax,Rmin,n,start,inset); S=[]; r_=random.Random(seed)
    for i,(x,y,R,q) in enumerate(C):
        if q is None: a0=math.radians(225); s=1; o.palmette(x+R*.965*math.cos(a0),y+R*.965*math.sin(a0),a0,min(14,R*.36),cols=blooms[1] if blooms else None)
        else:
            qx,qy,QR,_=C[q]; a0=math.atan2(qy-y,qx-x); s=-S[q][0]
            sp=S[q][1]; ang=math.atan2(y-qy,x-qx); k=np.argmin([abs((math.atan2(p[1]-qy,p[0]-qx)-ang+s*-1*.0+math.pi)%(2*math.pi)-math.pi) for p in sp[:56]]); k0=max(0,k-6); d=sp[min(63,k0+1)]-sp[max(0,k0-1)]; d=d/np.hypot(*d); E=np.array([x+R*.965*math.cos(a0),y+R*.965*math.sin(a0)]); t_=np.array([-math.sin(a0),math.cos(a0)])*s; A=sp[k0]; L=np.hypot(*(E-A)); u=np.linspace(0,1,24)[:,None]; B=(1-u)**3*A+3*(1-u)**2*u*(A+d*L*.42)+3*(1-u)*u*u*(E-t_*L*.42)+u**3*E; lf=over_leaf(o,S[q][2],A,QR*.07); o.stem(B,max(.9,QR*.07),max(.9,R*.08))
            if lf: now=o.r.getstate(); o.r.setstate(lf[0]); o.leaf(*lf[1]); o.r.setstate(now)
        K=[]; S.append((s,volute(o,x,y,R*.965,a0,s,bloom=blooms[i%len(blooms)] if blooms else None,accent=accent,small_=R<13,keep=K),K))
    if fill_:   # little sprays only where they fit whole
        P=poly_.buffer(-inset*.8); U=P
        for x,y,R,_ in C: U=U.difference(Point(x,y).buffer(R*1.0))
        got=[]; x0,y0,x1,y1=P.bounds; X,Y=np.meshgrid(np.arange(x0,x1,1.),np.arange(y0,y1,1.)); pts=[(a,b) for a,b in zip(X.ravel(),Y.ravel()) if U.contains(Point(a,b))]; dd=np.array([U.boundary.distance(Point(*p)) for p in pts]); pts=np.array(pts)
        for j in np.argsort(-dd):
            if dd[j]<2.6 or len(got)>40: break
            if any(math.hypot(pts[j,0]-g[0],pts[j,1]-g[1])<dd[j]+g[2]+.8 for g in got): continue
            got.append((*pts[j],dd[j])); near=min(C,key=lambda c:abs(math.hypot(pts[j,0]-c[0],pts[j,1]-c[1])-c[2])); a=math.atan2(pts[j,1]-near[1],pts[j,0]-near[0]); r=float(dd[j]); st0=np.array([near[0]+near[2]*.93*math.cos(a),near[1]+near[2]*.93*math.sin(a)]); st1=pts[j]-np.array([math.cos(a),math.sin(a)])*r*.8; (o.stem(np.array([st0*(1-u)+st1*u+np.array([-math.sin(a),math.cos(a)])*math.sin(u*math.pi)*np.hypot(*(st1-st0))*.12 for u in np.linspace(0,1,8)]),.8,.6) if np.hypot(*(st1-st0))<26 else None); x,y=pts[j]-np.array([math.cos(a),math.sin(a)])*r*.95
            o.leaf(x,y,a,r*1.75,r*.95,flip=1 if r_.random()<.5 else -1,col=accent if len(got)%2 else None)
            if r>4.2: o.leaf(x,y,a+.75,r*1.25,r*.62,flip=1); o.leaf(x,y,a-.75,r*1.25,r*.62,flip=-1)
    return C
def slab_title(x,y,width,font,var=(('wght',700),)):
    """family name set letter by letter with open joints and a plain thick madda: made for cutting in plaster"""
    L=[]; cur=0; unit=None; out=skia.Path(); st=.118
    G=[('ا',0),('ل',.17),('و',.40),('ا',.135),('ر',.135),('ف',.15)]
    for t,g in G:
        p,adv,b=shape(t,font,(),var); cur-=g; q=skia.Path(p); q.offset(cur-b.right(),0); out.addPath(q); L.append((cur-b.width(),cur,b.top(),b.bottom())); cur-=b.width()
    a=L[0]; w=.30; cx=(a[0]+a[1])/2+.0; top=a[2]; m=skia.Path(); h=st*.62; yy=top-.10; m.moveTo(cx-w/2,yy); m.lineTo(cx-w/2+.03,yy-h); m.lineTo(cx+w/2,yy-h*1.25); m.lineTo(cx+w/2-.03,yy-h*.25); m.close(); out.addPath(m)
    b=out.computeTightBounds(); s=width/b.width(); mm=skia.Matrix(); mm.setTranslate(x-(b.left()+b.right())/2*s,y-(b.top()+b.bottom())/2*s); mm.preScale(s,s); q=skia.Path(); out.transform(mm,q); return q
def plank(w,h,teeth=3,d=None):
    """athl-wood name board: straight edges, both ends cut into triangles"""
    d=d or h*.42; P=[(-w+d,-h)]; P.append((w-d,-h))
    for i in range(teeth): y0=-h+2*h*i/teeth; y1=-h+2*h*(i+1)/teeth; P+=[(w-(0 if teeth==1 else abs((i+.5)/teeth-.5)*2*d*.55),(y0+y1)/2),(w-d,y1)]
    P[-1]=(w-d,h); P.append((-w+d,h))
    for i in range(teeth-1,-1,-1): y0=-h+2*h*i/teeth; y1=-h+2*h*(i+1)/teeth; P+=[(-w+(0 if teeth==1 else abs((i+.5)/teeth-.5)*2*d*.55),(y0+y1)/2),(-w+d,y0)]
    return poly(P[:-1])

def leafage(c,A,br,can,cols,stem,leaf,twig_kw={},**k):
    """hundreds of names: small sprigs in the gaps. small family: whole unnamed boughs, so the crown is as full as a large family's"""
    import foliage as fo; big=len(A)>150
    if big and os.environ.get('FOL')=='0': twigs(c,A,br,can,cols,stem,draw=leaf,**twig_kw); return
    fo.foliage(c,A,br,can,cols,stem,leaf,size=.86 if big else 1.0 if len(A)>70 else 1.15,**(dict(pt=7.4,step=3.,kill=5.4,gap=1.5,rmax=.7,infl=24) if big else {}),**k)
