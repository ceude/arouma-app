import time; from parts import *
W,H=700,1000; UP=float(os.environ.get('UP','0'))
R,A,can,br=cache_layout(os.environ.get('LAY') or ('mahtut_tr' if TRK else 'mahtut'),None); BASE=(350,822); rt=buttress(BASE,30,.7,spread=185,drop=24)
WD=['#1a0f08','#3a2413','#5f4024','#8a653e','#b58c5a','#dcbf90']
G5=['#23563f','#4a6530','#1f5250','#66692f','#35624c']; fam={}
for i,k in enumerate(R.kids if R else []):
    for q in walk(k): fam[q]=i
LINE='#2a1608'
def draw(c):
    if on('frame'): frame(c)
    random.seed(21)
    if on('halo'): c.drawCircle(350,446,284,stroke(LINE,1.75)); c.drawCircle(350,446,284,hstroke('#c79a45',1.25)); c.drawCircle(350,446,287.6,hstroke('#c79a45',.35))
    c.save(); c.translate(0,UP); tree(c); random.seed(24); ancestor(c,350,756); c.restore(); random.seed(22); title(c,350,111); random.seed(23); foot(c,350,899)
def border(c,x,y,w,h,t,ground,o,bloom,accent):
    """four scrolls growing from the middle of each side; every leaf ends inside the rule, one palmette sits on each seam"""
    ring(c,x,y,w,h,t,fill(ground)); T=t*.80; Lx=w-2*t; Ly=h-2*t; q=skia.Path(); q.addRect(skia.Rect.MakeXYWH(x+.7,y+.7,w-1.4,h-1.4)); q.addRect(skia.Rect.MakeXYWH(x+t-.7,y+t-.7,w-2*t+1.4,h-2*t+1.4)); q.setFillType(skia.PathFillType.kEvenOdd); c.save(); c.clipPath(q,doAntiAlias=True)
    for px,py,ang,L in((x+t,y+t/2,0,Lx),(x+w-t/2,y+t,90,Ly),(x+w-t,y+h-t/2,180,Lx),(x+t/2,y+h-t,270,Ly)):
        n=max(1,int(round(L/(t*.86)/2)))
        for m in(0,1):
            c.save(); c.translate(px,py); c.rotate(ang); (c.translate(L,0),c.scale(-1,1)) if m else None; rinceau(o,L/2,T,n=n,bloom=bloom,accent=accent); c.restore()
        c.save(); c.translate(px,py); c.rotate(ang); c.translate(L/2,0); c.drawOval(skia.Rect(-7.4,-t*.43,7.4,t*.43),fill(ground)); o.palmette(0,t*.30,-math.pi/2,t*.62,cols=bloom[0]); [o.leaf(sg*1.5,t*.30,-math.pi/2+sg*1.15,t*.34,t*.17,flip=sg,col=accent) for sg in(-1,1)]; c.restore()
    c.restore()
    for cx,cy in((x+t/2,y+t/2),(x+w-t/2,y+t/2),(x+w-t/2,y+h-t/2),(x+t/2,y+h-t/2)): c.save(); c.translate(cx,cy); orn.corner_star(o,t*.86,ground,None); c.restore()
def frame(c):
    o=HOrn(c,lw=.14,line=LINE); m=13; hrule(c,m,m,W-2*m,H-2*m,2.0); m+=2.2; ring(c,m,m,W-2*m,H-2*m,1.1,fill('#8a2f20')); m+=1.1; hrule(c,m,m,W-2*m,H-2*m,.6); m+=.8
    setdir(0,.2); border(c,m,m,W-2*m,H-2*m,29,'#133a30',o,bloom=[[None,'#f1e6cc',None,'#b04a30'],['#f1e6cc',None,'#b04a30',None]],accent='#86ad91'); m+=29
    hrule(c,m,m,W-2*m,H-2*m,.6); m+=4.2; hrule(c,m,m,W-2*m,H-2*m,1.3); m+=1.6; ring(c,m,m,W-2*m,H-2*m,.35,fill('#8a2f20'))
def tree(c):
    c.save()
    if not on('roots'): c.clipRect(skia.Rect(0,0,W,BASE[1]-48))
    hwood(c,br,WD,gold='#f6dc9c'); (hwood(c,rt,WD,seed=5,bright=.92) if on('roots') else None); c.restore(); random.seed(25)
    if on('twigs'): leafage(c,A,br,can,('#6f8a5c','#93a06a'),'#6a5836',lambda cc,x,y,a,L,Wd,col,**k:hleaf(cc,x,y,a,L,Wd,col,strokes=False,veins=0,seed=int(x*13+y*7),line=mix(col,'#4a5230',.5)),dict(maxn=190,minr=4.4,outer=-5,maxd=26))
    for p in sorted(A,key=lambda p:p.y):
        if p is R or p.meta['kind']!='leaf': continue
        r=random.Random(p.id); i=fam[p]
        if p.late and on('late'): hleaf(c,p.x,p.y,p.ang,p.meta['L'],p.meta['W'],'#c99a45',p.name,FN,p.meta['em'],ink_c='#2b1608',seed=p.id,dark='#8f6222',light='#efd28c',line='#5a3a12')
        else: hleaf(c,p.x,p.y,p.ang,p.meta['L'],p.meta['W'],mix(mix(G5[i],G5[(i+1)%5],r.random()*.25),'#0c2018',r.random()*.15),p.name,FN,p.meta['em'],seed=p.id)
    for p in A:
        if p is R or p.meta['kind']!='med': continue
        if p.late and on('late'): latecart(c,p,'#c99a45','#2b1608',band='#8c2f20' if p.gen==2 else None); continue
        hcart(c,p,'#8c2f20' if p.gen==2 else '#15392f',rim=.15)
def gold_letter(c,path,line='#0b1f18',w=.55):
    if M['mode'] in('color','foil'): c.drawPath(path,hstroke(line,w*2)); 
    letter(c,path,'',gold=True)
def panel(c,x,y,w,h,ground,seed=4,fl=True,motif='#24584a',motif2='#336b57',dk='#0b241d',n=6):
    T=toranj(w,h); Q=lambda d:scale_about(T,x,y,1-d/w,1-d/h); setdir(0,.45); c.drawPath(Q(-.45),fill(LINE)); c.drawPath(Q(0),fill('#c79a45')); c.drawPath(Q(2.3),fill(LINE)); setdir(0,.7); c.drawPath(Q(2.6),fill(ground))
    if fl:
        c.save(); c.clipPath(Q(3.4),doAntiAlias=True); oo=HOrn(c,seed=seed,lw=.12,line=dk,gold=[motif]*5); oo.paint=lambda path,cx,cy,r,col=None:(c.drawPath(path,hfill(col or motif)),c.drawPath(path,hstroke(dk,.12))); oo.stem=lambda pts,w0,w1=None:c.drawPath(smooth(pts[::3]),hstroke(motif,w0*.9)); c.translate(x-w*.93,y); rinceau(oo,w*1.86,h*1.72,n=n,accent=motif2); c.restore()
    c.drawPath(Q(4.6),stroke('#e9cb84',.35))
def title(c,x,y):
    q=text_path('Çınar Ailesi',FA,width=232,cx=x,cy=y+1) if TRK else headline(x,y-.5,55)
    if on('panel'): panel(c,x,y,172,42,'#123629',motif='#1c4c3d',motif2='#25594a'); gold_letter(c,q)
    else: letter(c,q,'#143a2f')
def ancestor(c,x,y): panel(c,x,y,54,20.5,'#7f2a1d',fl=False); founder(c,x,y,78,'#f8edcf')
def foot(c,x,y):
    if on('dua'):
        letter(c,text_path(DUA,AB,width=258,cx=x,cy=y),'#2a1608')
        for sg in(-1,1):
            o=HOrn(c,seed=9,lw=.12,line=LINE); c.save(); c.translate(x+sg*147,y); c.scale(sg,1); o.leaf(0,0,0,15,8); o.leaf(1,0,.7,11,6,flip=-1); o.leaf(1,0,-.7,11,6); c.drawCircle(0,0,1.4,fill('#8a2f20')); c.restore()
    if on('count'): small(c,COUNT,x,y+17,3.2,'#5c3d20')
    if on('late'): legend(c,'gold',x,y+31,'#6b471a',h=3.1,dark='#8f6222',light='#efd28c',line='#5a3a12')
if __name__=='__main__':
    import multiprocessing as mp; k=float(sys.argv[1]) if len(sys.argv)>1 and sys.argv[1][0].isdigit() else 2.4; t=time.time()
    if k<=5: run(draw,W,H,k,f'out/mahtut{TAG}_p.png','ivory').resize((1190,1700),Image.LANCZOS).save(f'out/mahtut{TAG}_v.png')
    else: run(draw,W,H,k,f'out/mahtut{TAG}_full.png','ivory',pdf=f'out/mahtut{TAG}.pdf',foil_png=f'out/mahtut{TAG}_foil.png',title='المذهّبة 70 x 100')
    print('t',time.time()-t)
