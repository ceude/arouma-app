"""Shared engine: Arabic shaping -> outlines, family data, PDF/PNG output. Units: millimetres."""
import os, json, math, random, functools
import uharfbuzz as hb, skia, numpy as np
S=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F=lambda n: f"{S}/fonts/core/{n}"
MM=72/25.4
@functools.lru_cache(None)
def _font(path, var=None):
    blob=hb.Blob.from_file_path(path); face=hb.Face(blob); f=hb.Font(face)
    if var: f.set_variations(dict(var))
    return f, face.upem
class _Pen:
    def __init__(s): s.p=skia.Path()
def _glyph_path(font, gid):
    p=skia.PathBuilder() if False else skia.Path()
    fn=hb.DrawFuncs()
    fn.set_move_to_func(lambda x,y,d: d.moveTo(x,-y))
    fn.set_line_to_func(lambda x,y,d: d.lineTo(x,-y))
    fn.set_cubic_to_func(lambda a,b,c,d_,x,y,d: d.cubicTo(a,-b,c,-d_,x,-y))
    fn.set_quadratic_to_func(lambda a,b,x,y,d: d.quadTo(a,-b,x,-y))
    fn.set_close_path_func(lambda d: d.close())
    font.draw_glyph(gid, fn, p)
    return p
@functools.lru_cache(8192)
def shape(text, path, feats=(), var=None, direction='rtl', script='arab', lang='ar', union=True):
    """returns (skia.Path at 1 em = 1 unit, advance, tight bounds). Outlines are united so overlaps never knock out."""
    import re as _re
    if not _re.search(r'[\u0600-\u06ff]',text) and _re.search(r'[A-Za-zÇĞİÖŞÜçğıöşü]',text): direction,script,lang='ltr','latn','tr'; feats=tuple(feats)+(('liga',False),('clig',False),('dlig',False))   # an fi ligature would swallow the dot of the i
    if direction=='rtl':   # minimal bidi: number runs read left-to-right inside right-to-left text
        import re; text=re.sub(r'[0-9٠-٩۰-۹]+(?:[.,:/٫٬][0-9٠-٩۰-۹]+)*',lambda m:m.group(0)[::-1],text)
    f,upem=_font(path,var); b=hb.Buffer(); b.add_str(text); b.direction=direction; b.script=script; b.language=lang
    hb.shape(f,b,{k:(list(v) if isinstance(v,tuple) else v) for k,v in feats}); out=skia.Path(); x=y=0
    op=skia.OpBuilder(); any_=False
    for i,p in zip(b.glyph_infos,b.glyph_positions):
        if i.codepoint==0: raise ValueError(f'missing glyph in {path} for {text!r}')
        g=_glyph_path(f,i.codepoint)
        g.offset(x+p.x_offset, -(y+p.y_offset)); 
        if not g.isEmpty(): op.add(g, skia.PathOp.kUnion_PathOp); out.addPath(g); any_=True
        x+=p.x_advance; y+=p.y_advance
        if lang=='tr' and text[i.cluster:i.cluster+2] in('fi','fî'): x+=upem*.10 if g.getBounds().width()>5 else .10   # the hook of f must not hide the dot of i
    if union and any_:
        r=op.resolve()
        if r and not r.isEmpty(): out=r
    m=skia.Matrix.Scale(1/upem,1/upem); q=skia.Path(); out.transform(m,q)
    return q, x/upem, q.computeTightBounds()
_LAT=__import__('re').compile(r'[A-Za-zÇĞİÖŞÜçğıöşü]'); _ARB=__import__('re').compile(r'[\u0600-\u06ff]')
@functools.lru_cache(8192)
def pen(text,path,grow=.013,wob=1.0):
    """Latin names written with the same reed-pen hand as the Arabic: letters are united, ink-swollen, and each one sits a little differently"""
    from shapely.geometry import Polygon; from shapely.ops import unary_union; from shapely import affinity
    p,adv,b=shape(text,path,union=False); rings=[]
    # flatten every contour densely enough for a 70x100 cm sheet
    q=skia.Path(); verbs=list(p); cur=None; ring=[]
    def close():
        nonlocal ring
        if len(ring)>2: rings.append(ring)
        ring=[]
    for v,pt in verbs:
        P=[(a.x(),a.y()) for a in pt]
        if v==skia.Path.kMove_Verb: close(); ring=[P[0]]
        elif v==skia.Path.kLine_Verb: ring.append(P[1])
        elif v in(skia.Path.kQuad_Verb,skia.Path.kConic_Verb):
            for t in np.linspace(0,1,9)[1:]: ring.append(tuple((1-t)**2*np.array(P[0])+2*t*(1-t)*np.array(P[1])+t*t*np.array(P[2])))
        elif v==skia.Path.kCubic_Verb:
            for t in np.linspace(0,1,13)[1:]: ring.append(tuple((1-t)**3*np.array(P[0])+3*t*(1-t)**2*np.array(P[1])+3*t*t*(1-t)*np.array(P[2])+t**3*np.array(P[3])))
    close(); area=lambda r:sum(r[i][0]*r[(i+1)%len(r)][1]-r[(i+1)%len(r)][0]*r[i][1] for i in range(len(r)))/2
    big=max(rings,key=lambda r:abs(area(r))); sg=1 if area(big)>0 else -1
    out=unary_union([Polygon(r).buffer(0) for r in rings if area(r)*sg>0]); 
    for r in rings:
        if area(r)*sg<0: out=out.difference(Polygon(r).buffer(0))
    xh=.47   # dots of i, ü, ö and İ must never melt into the stem: ı and i are different letters in Turkish
    parts=list(out.geoms) if hasattr(out,'geoms') else [out]
    def lift(g):
        x0,y0,x1,y1=g.bounds
        if g.area<.02 and (y1<-xh+.03): return affinity.translate(affinity.scale(g,1.22,1.22,origin='centroid'),0,-.055)
        return g
    out=unary_union([lift(g) for g in parts])
    out=out.buffer(-.004).buffer(.004+grow); rnd=random.Random(text); f=[rnd.uniform(0,6.28) for _ in range(4)]
    def w(x,y):
        x=np.asarray(x); y=np.asarray(y); return x+wob*.008*np.sin(y*7+f[0]),y+wob*(.013*np.sin(x*3.4+f[1])+.005*np.sin(x*9.5+f[2]))
    q=skia.Path(); q.setFillType(skia.PathFillType.kEvenOdd)
    for g in (out.geoms if hasattr(out,'geoms') else [out]):
        g=affinity.rotate(g.segmentize(.03),rnd.uniform(-1.5,1.5)*wob,origin='centroid'); g=affinity.scale(g,1+rnd.uniform(-.02,.02)*wob,1+rnd.uniform(-.025,.025)*wob,origin='centroid')
        for r in [g.exterior]+list(g.interiors):
            X,Y=w(*np.array(r.coords)[:,:2].T); q.moveTo(float(X[0]),float(Y[0])); [q.lineTo(float(a),float(c)) for a,c in zip(X[1:],Y[1:])]; q.close()
    return q,adv,q.computeTightBounds()
def text_path(text, font, size=None, width=None, height=None, cx=0, cy=0, feats=(), var=None, angle=0, anchor='bbox', **k):
    """Path centred at (cx,cy) in mm. size = em in mm; or fit into width/height box (ink)."""
    p,adv,b=pen(text,font) if _LAT.search(text) and not _ARB.search(text) else shape(text,font,tuple(feats),var,**k)
    s=size or 1e9
    if width: s=min(s,width/b.width())
    if height: s=min(s,height/b.height())
    m=skia.Matrix(); m.setTranslate(cx,cy)
    if angle: m.preRotate(angle)
    m.preScale(s,s)
    if anchor=='bbox': m.preTranslate(-(b.left()+b.right())/2,-(b.top()+b.bottom())/2)
    elif anchor=='base': m.preTranslate(-(b.left()+b.right())/2,0)
    q=skia.Path(); p.transform(m,q); return q
def ink(text,font,feats=(),var=None,**k): return shape(text,font,tuple(feats),var,**k)[2]
# ---------- path helpers
def poly(pts,close=True):
    p=skia.Path(); p.moveTo(*map(float,pts[0]))
    for q in pts[1:]: p.lineTo(float(q[0]),float(q[1]))
    if close: p.close()
    return p
def smooth(pts,close=False):
    """Catmull-Rom through pts -> cubic path"""
    P=[np.asarray(q,float) for q in pts]; n=len(P); p=skia.Path(); p.moveTo(*P[0])
    g=(lambda i:P[i%n]) if close else (lambda i:P[max(0,min(n-1,i))])
    for i in range(n if close else n-1):
        a,b,c,d=g(i-1),g(i),g(i+1),g(i+2); c1=b+(c-a)/6; c2=c-(d-b)/6
        p.cubicTo(*c1,*c2,*c)
    if close: p.close()
    return p
def rgb(h,a=1.0):
    h=h.lstrip('#'); return skia.Color(int(h[0:2],16),int(h[2:4],16),int(h[4:6],16),int(round(255*a)))
def mix(a,b,t):
    a=a.lstrip('#');b=b.lstrip('#'); A=[int(a[i:i+2],16) for i in(0,2,4)];B=[int(b[i:i+2],16) for i in(0,2,4)]
    return '#%02x%02x%02x'%tuple(int(round(x+(y-x)*t)) for x,y in zip(A,B))
def fill(c,a=1,shader=None):
    p=skia.Paint(AntiAlias=True,Color=rgb(c,a)); 
    if shader: p.setShader(shader)
    return p
def stroke(c,w,a=1,shader=None,cap='round'):
    p=skia.Paint(AntiAlias=True,Color=rgb(c,a),Style=skia.Paint.kStroke_Style,StrokeWidth=w)
    p.setStrokeCap(skia.Paint.kRound_Cap if cap=='round' else skia.Paint.kButt_Cap); p.setStrokeJoin(skia.Paint.kRound_Join)
    if shader: p.setShader(shader)
    return p
def lin(p0,p1,cols,pos=None): return skia.GradientShader.MakeLinear([skia.Point(*p0),skia.Point(*p1)],[rgb(c) if isinstance(c,str) else c for c in cols],pos)
def rad(c,r,cols,pos=None): return skia.GradientShader.MakeRadial(skia.Point(*c),r,[rgb(x) if isinstance(x,str) else x for x in cols],pos)
# ---------- output
def render(draw,w,h,out,png_px=None,pdf=True,title='',scale_list=()):
    """draw(canvas) in mm. Writes out.pdf (true size) and PNG(s)."""
    if pdf:
        st=skia.FILEWStream(out+'.pdf'); md=skia.PDF.Metadata(); md.fTitle=title; md.fCreator='Arouma'
        d=skia.PDF.MakeDocument(st,md); c=d.beginPage(w*MM,h*MM); c.scale(MM,MM); draw(c); d.endPage(); d.close(); st.flush()
    if png_px:
        k=png_px/h; s=skia.Surface(int(round(w*k)),int(round(h*k))); c=s.getCanvas(); c.clear(skia.ColorWHITE); c.scale(k,k); draw(c)
        s.makeImageSnapshot().save(out+'.png',skia.kPNG)
def crop_png(draw,x,y,w,h,px_w,out):
    k=px_w/w; s=skia.Surface(int(px_w),int(h*k)); c=s.getCanvas(); c.clear(skia.ColorWHITE); c.scale(k,k); c.translate(-x,-y); draw(c)
    s.makeImageSnapshot().save(out,skia.kPNG)
# ---------- family (invented)
MALE_W={'محمد':16,'عبدالله':14,'سعود':8,'فهد':9,'خالد':9,'عبدالعزيز':9,'عبدالرحمن':8,'سلطان':6,'فيصل':7,'ناصر':7,'تركي':6,'بندر':5,'سعد':6,'صالح':6,'إبراهيم':6,'أحمد':6,'علي':7,'يوسف':5,'ماجد':4,'نايف':5,'مشعل':4,'راشد':5,'حمد':6,'زيد':4,'عمر':4,'منصور':5,'وليد':4,'طلال':4,'بدر':4,'سلمان':5,'عبدالمحسن':3,'عبداللطيف':3,'حمود':3,'سليمان':5,'مطلق':2,'هشام':2,'رياض':2,'زياد':3,'فارس':3,'نواف':4,'مساعد':3,'عساف':2,'رائد':2,'ثامر':2,'حسام':2,'جاسم':2,'مبارك':3,'عثمان':3,'ريان':3,'سامي':2,'أنس':2,'معاذ':2,'مازن':2,'هاني':1,'بسام':2,'عادل':2,'طارق':2,'غانم':2,'شبيب':1,'دخيل':1,'هزاع':2,'متعب':3,'مقرن':2,'وارف':1,'لؤي':1,'أسامة':2,'حاتم':1,'جابر':2,'مشاري':3,'عبدالكريم':2,'عبدالإله':2,'عبدالمجيد':2,'عبدالملك':2,'يزيد':3,'أيمن':1,'باسل':1,'صقر':2,'ضاري':2,'نهار':1,'وائل':1,'أوس':1,'البراء':1,'قصي':1,'جراح':2,'حامد':1,'خليفة':3,'سيف':3,'زايد':2,'هلال':1,'سهيل':1}
FEMALE=['نورة','سارة','منيرة','لطيفة','هيا','الجوهرة','موضي','حصة','العنود','ريم','لولوة','مها','أمل','شيخة','مريم','فاطمة','عبير','دانة','جواهر','غادة','البندري','هند','عائشة','لمى','وضحى','مشاعل','ابتسام','نجلاء']
class P:
    __slots__=('name','sex','gen','kids','parent','late','id','x','y','r','ang','meta')
    def __init__(s,name,sex,gen,parent): s.name=name;s.sex=sex;s.gen=gen;s.parent=parent;s.kids=[];s.late=False;s.id=0;s.meta={}
    @property
    def sons(s): return [k for k in s.kids if k.sex=='m']
def family(seed=7,target=300,sons=(5,),root='عبدالله',gens=5,daughters=0.0):
    """male-line tree with ~target people, realistic repetition: grandsons named after grandfathers, no two living brothers share a name"""
    if os.environ.get('FAM_N'): target=int(os.environ['FAM_N']); sons=(5 if target>120 else 4 if target>45 else 3,); gens=5 if target>45 else 4   # small families for tests
    rnd=random.Random(seed); names=list(MALE_W); w=[MALE_W[n] for n in names]
    R=P(root,'m',1,None); R.late=True; cur=[R]; allp=[R]
    dist={1:[(sons[0],1)],2:[(3,2),(4,4),(5,3)],3:[(2,2),(3,4),(4,4),(5,2),(0,1)],4:[(0,3),(2,3),(3,4),(4,4),(5,3),(6,1)],5:[(0,5),(2,1),(3,1)]}
    for g in range(1,gens):
        nxt=[]
        for f in cur:
            if g>1 and len(allp)>=target: break
            o,ws=zip(*dist[g]); k=rnd.choices(o,ws)[0]; used={f.name}
            for i in range(k):
                if len(allp)>=target: break
                if i==(0 if rnd.random()<.5 else 1) and f.parent and f.parent.name not in used and rnd.random()<.55: n=f.parent.name
                else:
                    n=rnd.choices(names,w)[0]
                    while n in used: n=rnd.choices(names,w)[0]
                used.add(n); c=P(n,'m',g+1,f); f.kids.append(c); allp.append(c); nxt.append(c)
            if daughters and rnd.random()<daughters:
                c=P(rnd.choice(FEMALE),'f',g+1,f); f.kids.insert(rnd.randrange(len(f.kids)+1),c); allp.append(c)
        cur=nxt
    if seed==7: _canon(R)
    for i,p in enumerate(allp): p.id=i; p.late = p.gen<=2 or (p.gen==3 and rnd.random()<.55) or (p.gen==4 and rnd.random()<.08)
    if seed==7:
        cousin=R.kids[0].kids; cousin[0].late=True; cousin[1].late=False; cousin[2].late=False
        for q in cousin[2].kids+cousin[0].kids: q.late=False
    if os.environ.get('LANG_ART')=='tr': turkish(R,allp)
    return R,allp
def _canon(R):
    """the sample family used in every screen: حمد بن راشد ← ناصر ← راشد (رحمه الله)، خالد، سعد (father of the user); فهد is راشد's son"""
    def ren(p,n):
        for q in p.parent.kids if p.parent else []:
            if q is not p and q.name==n: q.name=p.name if p.name not in(n,) else 'هزاع'
        p.name=n
    R.name='حمد'; big=sorted(R.kids,key=lambda k:-sum(1 for _ in walk(k)))[0]; R.kids.remove(big); R.kids.insert(0,big)
    for k,n in zip(R.kids,['ناصر','سليمان','يوسف','علي','عمر']): k.name='_'
    for k,n in zip(R.kids,['ناصر','سليمان','يوسف','علي','عمر']): k.name=n
    N=R.kids[0]
    for k in N.kids: k.name='_'
    for k,n in zip(N.kids,['راشد','خالد','سعد','إبراهيم','مبارك','ماجد']): k.name=n
    f=N.kids[0]
    if f.kids:
        for k in f.kids: k.name='_'
        for k,n in zip(f.kids,['فهد','ناصر','عبدالعزيز','بندر','تركي','سلطان']): k.name=n
    for p in walk(R):   # no brother shares a name
        seen=set()
        for k in p.kids:
            if k.name in seen or k.name==p.name:
                k.name=next(n for n in ('نايف','مشعل','بدر','سيف','يزيد','ريان','طلال','ماجد','زياد','جابر') if n not in seen and n not in [q.name for q in p.kids] and n!=p.name)
            seen.add(k.name)
TR={'عبدالله':'Abdullah','محمد':'Mehmet','فيصل':'Feyzi','خالد':'Halit','فهد':'Fatih','سلطان':'Sultan','ناصر':'Nasuh','حمد':'Hamdi','علي':'Ali','جابر':'Cabir','سليمان':'Selman','يوسف':'Yusuf','راشد':'Raşit','سعد':'Sadık','عبدالعزيز':'Aziz','حمود':'Mahmut','سيف':'Seyfi','إبراهيم':'İbrahim','نواف':'Nuri','سعود':'Mesut','وليد':'Velit','عمر':'Ömer','عبدالرحمن':'Rahmi','بدر':'Bedri','عثمان':'Osman','ماجد':'Macit','أحمد':'Ahmet','زيد':'Zeyd','منصور':'Mansur','مبارك':'Mübarek','نايف':'Naim','مشاري':'Münir','صالح':'Salih','عادل':'Adil','عبدالإله':'Orhan','مشعل':'Kemal','وائل':'Vedat','عبدالمجيد':'Mecit','فارس':'Faris','حامد':'Hamit','أيمن':'Eymen','دخيل':'Halil','تركي':'Turgut','طلال':'Talat','زايد':'Ziya','البراء':'Bera','عبدالمحسن':'Muhsin','غانم':'Kasım','طارق':'Tarık','مازن':'Mazhar','عبدالملك':'Melik','صقر':'Şahin','رائد':'Rauf','هزاع':'Hasan','رياض':'Rıza','أوس':'Enver','عساف':'Asaf','لؤي':'Lütfi','ثامر':'Tahir','حسام':'Hüsam','مساعد':'Mustafa','عبدالكريم':'Kerim','خليفة':'Hüseyin','زياد':'Ziyad','سهيل':'Süheyl','ضاري':'Duran','هشام':'Haşim','حاتم':'Hatem','أنس':'Enes','شبيب':'Selim','جراح':'Cemal','عبداللطيف':'Latif','جاسم':'Cihan','نهار':'Nihat','متعب':'Mert','مقرن':'Murat','قصي':'Kadir'}
TR.update({k:v for k,v in {'هلال':'Hilmi','يزيد':'Yavuz','سامي':'Sami','سلمان':'Süleyman','وارف':'Vefa','أسامة':'Üsame','بندر':'Bülent','مطلق':'Mithat','معاذ':'Muaz','هاني':'Hanefi','ريان':'Rıdvan','بسام':'Bahri','باسل':'Basri'}.items() if k not in TR})   # names that only the small test families draw
TRF=['Ayşe','Fatma','Zeynep','Elif','Hatice','Emine','Meryem','Zehra','Esra','Hacer','Nermin','Leyla','Betül','Nur','Asiye','Rabia','Feride','Nesrin','Hatun','Melek','Selma','Kübra']
def turkish(R,A):
    """the same tree with Turkish names, daughters among the leaves"""
    r=random.Random(4)
    for p in A:
        p.name=TR[p.name]
        if p.name=='Sultan': p.name='Sinan'
    for p in A:
        if not p.kids and p.parent and r.random()<.42:
            used={q.name for q in p.parent.kids}; p.name=r.choice([n for n in TRF if n not in used]); p.sex='f'
    assert all(len({k.name for k in p.kids})==len(p.kids) for p in A)
def walk(p):
    yield p
    for k in p.kids: yield from walk(k)
def count(p): return sum(1 for _ in walk(p))
