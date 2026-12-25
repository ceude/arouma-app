"""الزمرّد: gold leaf on a deep emerald board. One pointed arch that springs out of the frame itself; the family name at the foot. 700x1000 mm
OFF=arch,vine,twigs,roots,late,dua,count,rules switches parts off"""
import time; from parts import *
W,H=700,1000; UP=float(os.environ.get('UP','-14')); G='#c79a45'; GL='#e9cb84'; INK='#0c1d17'; PALE='#f3dfa6'; IV='#efe3c6'; DK='#0a1c15'
X0,X1,YS,YA,YB=31,669,398,68,969
def sidecurve(x0,ys,ya,n=80,k=(.50,.40,.24)):
    t=np.linspace(0,1,n)[:,None]; h=ys-ya; w=350-x0; P=[np.array(p,float) for p in((x0,ys),(x0,ys-h*k[0]),(x0+w*k[1],ya+h*k[2]),(350,ya))]; return (1-t)**3*P[0]+3*(1-t)**2*t*P[1]+3*(1-t)*t*t*P[2]+t**3*P[3]
def field(d=0,close=True):
    """the arch-shaped field, d mm inside the frame"""
    L=sidecurve(X0,YS,YA); T=np.gradient(L,axis=0); T/=np.hypot(*T.T)[:,None]; N=np.c_[-T[:,1],T[:,0]]; L=L+N*d; L=L[L[:,0]<=350] if d else L; q=skia.Path(); q.moveTo(X0+d,YB-d); [q.lineTo(float(a),float(b)) for a,b in L]
    ya=L[-1,1]-(350-L[-1,0])*.42; q.lineTo(350,ya); [q.lineTo(700-float(a),float(b)) for a,b in L[::-1]]; q.lineTo(X1-d,YB-d); q.close(); return q
def draw(c):
    m=18; setdir(0,.2); hrule(c,m,m,W-2*m,H-2*m,1.8,line='#07110d'); hrule(c,m+4.4,m+4.4,W-2*m-8.8,H-2*m-8.8,.45,line='#07110d')
    if on('arch'):
        A0=field(); box=skia.Path(); box.addRect(skia.Rect(X0,X0,X1,YS)); sp=skia.Op(box,A0,skia.PathOp.kDifference_PathOp); setdir(0,.35); c.drawPath(sp,fill('#133a2d')); c.drawPath(sp,hstroke(G,.5))
        if on('vine'):
            L=sidecurve(X0,YS,YA); P=Polygon([(X0,X0),(322,X0)]+[(float(a),float(b)) for a,b in L[::-1] if a<322])
            for sg in(-1,1):
                c.save(); c.translate(350,0); c.scale(sg,1); c.translate(-350,0); o=HOrn(c,seed=3,lw=.16,line='#0b2119'); vine(o,P,Rmax=41,Rmin=6,n=24,start=np.array([80,80]),inset=3.4,blooms=[[None,'#f3e6c6',None,'#9c3a27'],['#f3e6c6',None,'#9c3a27',None]],accent='#6fa088'); c.restore()
            o=HOrn(c,seed=8,lw=.16,line='#0b2119'); o.palmette(350,60.5,-math.pi/2,25,cols=[None,'#f3e6c6',None,'#9c3a27']); [o.leaf(350+s_*3,59,-math.pi/2+s_*1.25,17,8,flip=s_,col='#6fa088') for s_ in(-1,1)]
        for w_,col in((3.6,'#07110d'),(2.7,G),(1.25,'#07110d'),(.62,G)): c.drawPath(A0,hstroke(col,w_))
        c.drawPath(field(8.),hstroke(G,.34))
    c.save(); c.translate(0,UP); tree(c); c.restore(); foot(c)
def tree(c):
    B=['#0a1511','#3b2a12','#6a4a1d','#97702f','#c59a4c','#ecd08f']; 
    c.save(); (None if on('roots') else c.clipRect(skia.Rect(0,0,W,rt_y-48))); hwood(c,br,B,gold='#f6dc9c',outline='#050c09'); (hwood(c,rt,B,seed=5,bright=.95,outline='#050c09') if on('roots') else None); c.restore()
    if on('twigs'): leafage(c,A,br,can,('#2f6b52','#3f7d5f'),'#8a6a30',lambda cc,x,y,a,L,Wd,col,**k:hleaf(cc,x,y,a,L,Wd,col,strokes=False,veins=0,seed=int(x*13+y*7),line=DK),dict(maxn=190,minr=4.4,outer=-5,maxd=25))
    PAL=['#25694f','#2f7050','#1f6257','#376c45','#226a5c']; fam={q:i for i,k in enumerate(R.kids) for q in walk(k)}
    for p in sorted(A,key=lambda p:p.y):
        if p is R or p.meta['kind']!='leaf': continue
        r=random.Random(p.id); i=fam[p]
        if p.late and on('late'): hleaf(c,p.x,p.y,p.ang,p.meta['L'],p.meta['W'],IV,p.name,FN,p.meta['em'],ink_c='#2b1a08',seed=p.id,dark='#c2aa78',light='#fffaf0',line='#d2ac5f')
        else: hleaf(c,p.x,p.y,p.ang,p.meta['L'],p.meta['W'],mix(PAL[i],'#0d2a20',r.random()*.16),p.name,FN,p.meta['em'],ink_c='#fbeec6',seed=p.id,line='#d2ac5f',light='#8cc0a0')
    for p in A:
        if p is R or p.meta['kind']!='med': continue
        if p.late and on('late'): latecart(c,p,IV,'#2b1a08',line='#07110d',band='#7a2a1c' if p.gen==2 else None)
        else: hcart(c,p,'#7a2a1c' if p.gen==2 else '#0f3a2c',rim=.15,line='#07110d',ink_c='#fbeecb')
    T=toranj(54,20.5); x,y=350,rt_y-64; Q=lambda d:scale_about(T,x,y,1-d/54,1-d/20.5); c.drawPath(Q(-.6),fill('#050c09')); c.drawPath(Q(0),fill(G)); c.drawPath(Q(2.2),fill('#07110d')); setdir(0,.5); c.drawPath(Q(2.7),fill('#7a2a1c')); c.drawPath(Q(4.0),stroke(GL,.3)); founder(c,x,y,78,'#fbeecb')
def foot(c):
    letter(c,text_path('Çınar Ailesi',FA,width=212,cx=350,cy=872) if TRK else headline(350,871,60,w=1.1),'',gold=True)
    if on('rules'):
        for sg in(-1,1):
            hx=350+sg*130; ex=350+sg*282; c.drawPath(poly([(hx,871),(ex,871)],False),hstroke(G,.5)); o=HOrn(c,seed=9,lw=.12,line='#07110d'); c.save(); c.translate(hx,871); c.scale(sg,1); o.leaf(0,0,0,17,9); o.leaf(1,0,.7,12,7,flip=-1); o.leaf(1,0,-.7,12,7); c.restore(); c.drawCircle(ex,871,1.5,fill(G))
    if on('dua'): letter(c,text_path(DUA,AB,width=224,cx=350,cy=925),PALE)
    if on('count'): small(c,COUNT,350,941.5,3.1,'#dcc68f')
    if on('late'): legend(c,'ivory',350,955,'#dcc68f',body=IV,line='#d2ac5f',light='#fffaf0',dark='#c2aa78')
def main():
    global R,A,can,br,rt,rt_y
    R,A,can,br=cache_layout(os.environ.get('LAY') or ('layl_tr' if TRK else 'layl'),None); rt_y=792; rt=buttress((350,rt_y),28,.62,spread=185,drop=10)
    k=float(sys.argv[1]) if len(sys.argv)>1 and sys.argv[1][0].isdigit() else 2.4; t=time.time(); NP=dict(base='#1b4133',warm='#11312a',fibre=.055,tooth=.060,mottle=.20,edge=.24)
    if k<=5: run(draw,W,H,k,f'out/layl{TAG}_p.png',NP).resize((1190,1700),Image.LANCZOS).save(f'out/layl{TAG}_v.png')
    else: run(draw,W,H,k,f'out/layl{TAG}_full.png',NP,pdf=f'out/layl{TAG}.pdf',foil_png=f'out/layl{TAG}_foil.png',title='الزمرّد 70 x 100')
    print('t',time.time()-t)
if __name__=='__main__': main()
