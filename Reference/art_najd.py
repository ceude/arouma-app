"""باب نجد: carved gypsum tree on a mud-plaster wall, painted-door frieze below, crenellated band above. 700x1000 mm"""
import time; from parts import *
W,H=700,1000; UP=float(os.environ.get('UP','-16'))
GY,GY2='#efe5d0','#dccbaa'; WOOD='#3a2416'; INK='#2a180d'; RED='#8f3320'; YEL='#d29a35'; GRN='#3f5a3a'; BLK='#1d1410'; CLAY='#b98a5e'
# ---------- Najdi vocabulary
def tri(x,y,w,h,up=1): return poly([(x-w/2,y),(x+w/2,y),(x,y-h*up)])
def saw(c,x0,x1,y,h,n,col,up=1,z=1.0):
    seth(z); w=(x1-x0)/n; r=random.Random(int(y*7)); 
    for i in range(n): setdir(math.pi/2,r.random()); c.drawPath(tri(x0+w*(i+.5)+r.gauss(0,.15),y+r.gauss(0,.12),w*r.uniform(.93,.99),h*r.uniform(.95,1.03),up),fill(col))
    seth(0)
def petal6(R,w=.5):
    q=skia.Path(); q.moveTo(0,0); q.quadTo(R*.5,-R*w*.62,R,0); q.quadTo(R*.5,R*w*.62,0,0); q.close(); return q
def rot(path,x,y,a,s=1): q=skia.Path(); m=skia.Matrix(); m.setTranslate(x,y); m.preRotate(math.degrees(a)); m.preScale(s,s); path.transform(m,q); return q
def roundel(c,x,y,R,cols,n=6,seed=1):
    """compass rosette of painted doors: drawn with a cord and a nail, filled by hand"""
    r=random.Random(seed); a0=r.uniform(-.05,.05)
    for q,(f,col) in enumerate([(1,cols[0]),(.90,cols[1]),(.80,cols[2]),(.74,cols[3])]): setdir(.6+q,r.random()); c.drawCircle(x+r.gauss(0,.1),y+r.gauss(0,.1),R*f,fill(col))
    for i in range(n): 
        a=a0+2*math.pi*i/n-math.pi/2; setdir(a,r.random()); c.drawPath(rot(petal6(R*.72,.52),x,y,a+r.gauss(0,.015)),fill(cols[4]))
        b=a+math.pi/n; c.drawPath(rot(petal6(R*.70,.24),x,y,b+r.gauss(0,.015)),fill(cols[5]))
    for i in range(n*4): b=a0+2*math.pi*(i+.5)/(n*4); c.drawCircle(x+math.cos(b)*R*.85,y+math.sin(b)*R*.85,R*.028*r.uniform(.8,1.2),fill(cols[5]))
    c.drawCircle(x,y,R*.12,fill(cols[1])); c.drawCircle(x,y,R*.06,fill(cols[5]))
def lattice(c,x0,y0,w,h,n,m,a,b,line):
    """hand-cut lozenge field"""
    r=random.Random(int(x0+y0)); dx,dy=w/n,h/m; setdir(0,.3); c.drawRect(skia.Rect(x0,y0,x0+w,y0+h),fill(line))
    for i in range(n):
        for j in range(m):
            cx,cy=x0+dx*(i+.5),y0+dy*(j+.5); g=.42; 
            for (px,py),(qx,qy) in zip([(0,-g),(g,0),(0,g),(-g,0)],[(g,0),(0,g),(-g,0),(0,-g)]): setdir(math.atan2(qy-py,qx-px),r.random()); c.drawPath(poly([(cx,cy),(cx+px*dx,cy+py*dy),(cx+qx*dx,cy+qy*dy)]),fill(a if (px*qy-py*qx>0) and (px+qx)*(py+qy)>0 else b))
def planks(c,x0,y0,x1,y1,n,cols,horiz=False):
    r=random.Random(3); L=(y1-y0)/n if horiz else (x1-x0)/n
    for i in range(n): setdir(0 if horiz else math.pi/2,r.random()); col=mix(cols[0],cols[1],r.random()); c.drawRect(skia.Rect(x0,y0+L*i,x1,y0+L*(i+1)-.5) if horiz else skia.Rect(x0+L*i,y0,x0+L*(i+1)-.5,y1),fill(col))
def door_frieze(c,y0,y1):
    m=26; seth(.55); setdir(0,.2); c.drawRect(skia.Rect(m,y0,W-m,y1),fill(BLK)); seth(.55); planks(c,m+1.2,y0+1.2,W-m-1.2,y1-1.2,7,('#4a2d1a','#5d3a20'),True); h=y1-y0
    for yy in(y0+6.2,y1-6.2): 
        setdir(0,.5); c.drawRect(skia.Rect(m+3,yy-3.8,W-m-3,yy+3.8),fill(BLK)); n=66; w=(W-2*m-8)/n; r=random.Random(int(yy))
        for i in range(n): x=m+4+w*(i+.5); setdir(1.2,r.random()); c.drawPath(tri(x,yy+3.1,w*.92,6.0,1),fill(GY if i%2 else YEL))
    P=[]; N=9; cw=(W-2*m-10)/N
    for i in range(N):
        cx=m+5+cw*(i+.5); cy=(y0+y1)/2; R=min(cw,h-25)/2-1.4
        if i%2==0: roundel(c,cx,cy,R,[BLK,YEL if i%4 else GY,RED if i%4 else GRN,GY2 if i%4 else GY,BLK if i%4 else RED,YEL if i%4==0 else RED],seed=i)
        else: lattice(c,cx-R*.94,cy-R*.94,R*1.88,R*1.88,3,3,GY if i%4==1 else YEL,RED if i%4==1 else GRN,BLK)
        if i: 
            x=m+5+cw*i; setdir(math.pi/2,.4); c.drawRect(skia.Rect(x-1.7,y0+11.5,x+1.7,y1-11.5),fill(BLK)); 
            for j in range(7): c.drawCircle(x,y0+16+(h-32)*j/6,.95,fill(GY))
    seth(0)
def parapet(c):
    """crenellations and a carved gypsum band with the three-triangle vents"""
    seth(.9); setdir(0,.4); c.drawRect(skia.Rect(26,58,W-26,64),fill(GY)); n=18; w=(W-52)/n
    for i in range(n):
        x=26+w*(i+.5); r=random.Random(i); 
        for s_,dy in((1,0),(.66,9.5),(.34,19)): setdir(math.pi/2,r.random()); c.drawPath(poly([(x-w*.47*s_,58.4-dy),(x+w*.47*s_,58.4-dy),(x+w*.47*s_*.80,48.9-dy),(x-w*.47*s_*.80,48.9-dy)]),fill(GY))
    seth(0); saw(c,42,W-42,68.2,7.2,52,GY,up=-1,z=.8)
def jambs(c,y0=64,y1=898):
    for sg in(-1,1):
        x=350+sg*317; seth(.8); setdir(math.pi/2,.4); c.drawRect(skia.Rect(x-7,y0-1,x+7,y1),fill(GY)); seth(.35); n=int((y1-y0-16)/13.7); st=(y1-y0-16)/n
        for i in range(n): y=y0+8+st*(i+.5); c.drawPath(tri(x,y+5.4,9.6,10.6),fill(CLAY))
    seth(0)
def title(c):
    cy=120; seth(1.0); q=text_path('Çınar Ailesi',FA,width=262,cx=350,cy=cy+2) if TRK else bold(slab_title(350,cy,202,RK),1.2); c.drawPath(q,fill(GY)); b=q.computeTightBounds()
    if on('bands'):
        for sg in(-1,1):
            x0=350+sg*(b.width()/2+20); x1=350+sg*296; seth(.8); n=max(3,int(round(abs(x1-x0)/20.5))); w=abs(x1-x0)/n
            for yy in(cy-13,cy+13): setdir(0,.2); c.drawRect(skia.Rect(min(x0,x1),yy-.9,max(x0,x1),yy+.9),fill(GY))
            for i in range(n):
                x=x0+sg*w*(i+.5); 
                for a,b_ in((0,5.0),(-w*.26,-5.2),(w*.26,-5.2)): setdir(math.pi/2,(i*.37)%1); c.drawPath(tri(x+a,cy+(8.6 if b_<0 else -.8),w*.40,8.2),fill(GY))
    seth(0)
def board(c,p):
    """name board of athl wood; whitewashed for those who passed away; the founder's sons carry a red band"""
    r=random.Random(p.id); w,h=p.meta['w'],p.r*.94; late=p.late and on('late'); g2=p.gen==2; K=lambda d:place(plank(w-d,h-d,3,d=h*.40),p.x,p.y); setdir(0,r.random()); seth(1.)
    c.drawPath(K(-.35),fill(BLK)); c.drawPath(K(.5),fill(RED if g2 else GY if late else '#8a5a34')); d=.5+(h*.15 if g2 else h*.09); c.drawPath(K(d),fill(BLK)); setdir(0,r.random()); c.drawPath(K(d+.45),fill('#f4ecdb' if late else '#4a2c18'))
    s_=plate_scale(p.name,FN,p.meta['mem'],w-h*.42,h,(d+.7)/h); letter(c,text_path(p.name,FN,size=p.meta['mem']*s_,cx=p.x,cy=p.y),'#2a180d' if late else '#f8eed6'); seth(0)
def ancestor(c,x,y):
    """the founder's board: a wide plank with the painted triangles of a Najdi door at both ends"""
    w,h=64,20; K=lambda d:place(plank(w-d,h-d,3,d=9),x,y); seth(1.); setdir(0,.4); c.drawPath(K(-.6),fill(BLK)); c.drawPath(K(.4),fill(YEL)); c.drawPath(K(2.2),fill(BLK)); setdir(0,.7); c.drawPath(K(2.8),fill(RED)); seth(0)
    for sg in(-1,1):
        x0=x+sg*(w-13.5); setdir(math.pi/2,.3); c.drawRect(skia.Rect(x0-4.6,y-h+3.4,x0+4.6,y+h-3.4),fill(BLK)); n=5; st=(2*h-8.4)/n
        for i in range(n): yy=y-h+4.2+st*(i+.5); c.drawPath(poly([(x0-sg*4.0,yy-st*.46),(x0-sg*4.0,yy+st*.46),(x0+sg*3.4,yy)]),fill(GY if i%2 else YEL))
    founder(c,x,y,76,'#f8eed6',dy=-4.6)
def ground(c,y):
    """low carved ground line instead of roots"""
    if not on('ground'): return
    seth(.8); setdir(0,.3); c.drawRect(skia.Rect(94,y,606,y+2.0),fill(GY)); seth(0); saw(c,94,606,y+3.6,6.6,44,GY,up=-1,z=.7)
def draw(c):
    setdir(0,.3); (parapet(c) if on('parapet') else None); title(c); (jambs(c) if on('jambs') else None); (door_frieze(c,898,970) if on('frieze') else None)
    ground(c,828+UP); c.save(); c.translate(0,UP); tree(c); c.restore()
    if on('dua'): letter(c,text_path(DUA,AB,width=262,cx=350,cy=847),INK)
    if on('count'): small(c,COUNT,350,865,3.2,'#4a2c17')
    if on('late'): legend(c,'white',350,880,'#4a2c17',h=3.1,body='#f7f0e0',light='#ffffff',line='#6b4a2a',dark='#cdb48c')
def tree(c):
    B=['#20130b','#4b2f1a','#74502f','#9a7348','#c09a68','#e2c696']; seth(.75); hwood(c,br,B); hwood(c,rt,B,seed=5,bright=.95); seth(0)
    if on('twigs'): seth(.8); leafage(c,A,br,can,('#7c8a55','#8f9a62'),'#6b4a2c',lambda cc,x,y,a,L,Wd,col,**k:hleaf(cc,x,y,a,L,Wd,col,strokes=False,veins=0,seed=int(x*13+y*7),line='#4d5a34'),dict(maxn=170,minr=4.6,outer=-6,maxd=24))
    PAL=['#4f6b3c','#5c6f38','#456743','#677238','#51704a']; fam={q:i for i,k in enumerate(R.kids) for q in walk(k)}; seth(1.0)
    for p in sorted(A,key=lambda p:p.y):
        if p is R or p.meta['kind']!='leaf': continue
        r=random.Random(p.id); i=fam[p]
        if p.late and on('late'): hleaf(c,p.x,p.y,p.ang,p.meta['L'],p.meta['W'],'#f7f0e0',p.name,FN,p.meta['em'],ink_c=INK,seed=p.id,dark='#cdb48c',light='#ffffff',line='#6b4a2a')
        else: hleaf(c,p.x,p.y,p.ang,p.meta['L'],p.meta['W'],mix(PAL[i],'#2c3f22',r.random()*.20),p.name,FN,p.meta['em'],ink_c='#fbf3dc',seed=p.id,dark=mix(PAL[i],'#1c2a14',.45),light='#a9b87c',line='#22301a')
    for p in A:
        if p is not R and p.meta['kind']=='med': board(c,p)
    seth(0); ancestor(c,350,760)
def main():
    global R,A,can,br,rt
    R,A,can,br=cache_layout(os.environ.get("LAY") or ("najd_tr" if TRK else "najd"),None); rt=[b for b in buttress((350,828),26,.5,spread=60,drop=2,W=11) if b[0].meta['w8']==12]; [b[1].__setitem__((slice(None),1),np.minimum(b[1][:,1],829.5)) for b in rt]
    k=float(sys.argv[1]) if len(sys.argv)>1 and sys.argv[1][0].isdigit() else 2.4; t=time.time(); CL=dict(base='#c9a27a',warm='#a8794f',fibre=.05,tooth=.085,mottle=.12,edge=.12)
    if k<=5: run(draw,W,H,k,f'out/najd{TAG}_p.png',CL,relief=True,wob=.8).resize((1190,1700),Image.LANCZOS).save(f'out/najd{TAG}_v.png')
    else: run(draw,W,H,k,f'out/najd{TAG}_full.png',CL,relief=True,wob=.8,pdf=f'out/najd{TAG}.pdf',foil_png=f'out/najd{TAG}_foil.png',title='باب نجد 70 x 100')
    print('t',time.time()-t)
if __name__=='__main__': main()
