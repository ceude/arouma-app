"""جدارية: landscape wall piece, 3 x 2 m (drawn 1050x700 units, 1 unit = 2.857 mm)"""
import time; from parts import *
W,H=1050,700; LINE='#2a1608'; UP=float(os.environ.get('UP','2')); BASE=(525,630)
WD=['#1a0f08','#3a2413','#5f4024','#8a653e','#b58c5a','#dcbf90']; G5=['#23563f','#4a6530','#1f5250','#66692f','#35624c']
def draw(c):
    m=15; setdir(0,.2); hrule(c,m,m,W-2*m,H-2*m,2.2); ring(c,m+4.4,m+4.4,W-2*m-8.8,H-2*m-8.8,.6,fill('#8a2f20')); hrule(c,m+7,m+7,W-2*m-14,H-2*m-14,.6)
    c.save(); c.translate(0,UP); tree(c); c.restore()
    letter(c,text_path('Çınar Ailesi',FA,width=196,cx=908,cy=84) if TRK else headline(908,82,56,w=1.1),'#12372a')
    if on('dua'): letter(c,text_path('رحم الله أمواتنا، وحفظ أحياءنا،',AB,width=136,cx=140,cy=62),LINE); letter(c,text_path('وبارك في ذرياتنا',AB,width=72,cx=140,cy=80),LINE)
    if on('count'): small(c,COUNT,140,97,3.0,'#5c3d20')
    if on('late'): legend(c,'gold',140,110,'#6b471a',h=2.9,dark='#8f6222',light='#efd28c',line='#5a3a12')
def tree(c):
    fam={q:i for i,k in enumerate(R.kids) for q in walk(k)}; hwood(c,br,WD,gold='#f6dc9c'); (hwood(c,rt,WD,seed=5,bright=.92) if on('roots') else None)
    if on('twigs'): leafage(c,A,br,can,('#6f8a5c','#93a06a'),'#6a5836',lambda cc,x,y,a,L,Wd,col,**k:hleaf(cc,x,y,a,L,Wd,col,strokes=False,veins=0,seed=int(x*13+y*7),line=mix(col,'#4a5230',.5)),dict(maxn=150,minr=5.4,outer=-9,maxd=24,size=1.1))
    for p in sorted(A,key=lambda p:p.y):
        if p is R or p.meta['kind']!='leaf': continue
        r=random.Random(p.id); i=fam[p]
        if p.late and on('late'): hleaf(c,p.x,p.y,p.ang,p.meta['L'],p.meta['W'],'#c99a45',p.name,FN,p.meta['em'],ink_c='#2b1608',seed=p.id,dark='#8f6222',light='#efd28c',line='#5a3a12')
        else: hleaf(c,p.x,p.y,p.ang,p.meta['L'],p.meta['W'],mix(mix(G5[i],G5[(i+1)%5],r.random()*.25),'#0c2018',r.random()*.15),p.name,FN,p.meta['em'],seed=p.id)
    for p in A:
        if p is R or p.meta['kind']!='med': continue
        if p.late and on('late'): latecart(c,p,'#c99a45','#2b1608',band='#8c2f20' if p.gen==2 else None)
        else: hcart(c,p,'#8c2f20' if p.gen==2 else '#15392f',rim=.15)
    T=toranj(62,22.5); x,y=525,583; Q=lambda d:scale_about(T,x,y,1-d/62,1-d/22.5); setdir(0,.45); c.drawPath(Q(-.45),fill(LINE)); c.drawPath(Q(0),fill('#c79a45')); c.drawPath(Q(2.5),fill(LINE)); setdir(0,.7); c.drawPath(Q(2.9),fill('#7f2a1d')); c.drawPath(Q(4.6),stroke('#e9cb84',.35)); founder(c,x,y,88,'#f8edcf',scale=1.08)
def main():
    global R,A,can,br,rt
    R,A,can,br=cache_layout(os.environ.get('LAY') or ('mural_tr' if TRK else 'mural'),None); rt=[b for b in buttress(BASE,34,.8,spread=170,drop=5) if b[1][:,1].max()<664]
    k=float(sys.argv[1]) if len(sys.argv)>1 and sys.argv[1][0].isdigit() else 1.8; t=time.time()
    if k<=3: run(draw,W,H,k,f'out/mural{TAG}_p.png','pearl')
    else: run(draw,W,H,k,f'out/mural{TAG}.png','pearl',foil_png=f'out/mural{TAG}_foil.png')
    print('t',time.time()-t)
if __name__=='__main__': main()
