"""HAND-MADE FINISH. Turns skia passes into a painted sheet: cotton paper, gouache with brush streaks and pooling, reed ink, cracked gold leaf over red bole.
Usage:  from paint import *
  paint_sheet(passes, W_mm, H_mm, k, out_png, paper='ivory', dark=False, pdf=None, foil_png=None)
passes = dict(color=fn, foil=fn, text=fn, flow=fn)  each fn(canvas) draws in mm on a transparent canvas.
  color : flat gouache colours, transparent where the paper stays bare. NO shadows, NO gradients.
  foil  : gold = white, everything painted over gold = black, rest transparent/black.
  text  : lettering only (transparent elsewhere). Gold lettering goes into foil instead.
  flow  : same shapes as color, filled with rgb via flow_col(angle_rad, rnd01): brush direction + per-shape id (missing = isotropic).
paper: 'ivory','pearl','clay','night' or a dict(base='#..',tone=..,fibre=..). k = px per mm (2.4 preview, 8 = 203 dpi, 10 = 254 dpi).
Everything is tiled, so memory stays small."""
import numpy as np, cv2, skia, math, os
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
def flow_col(a,rnd=.5): return '#%02x%02x%02x'%(int(127.5+127*math.cos(2*a)),int(127.5+127*math.sin(2*a)),int(20+215*(rnd%1)))
_N=1024
def _fftnoise(seed,filt):
    r=np.random.default_rng(seed); f=np.fft.rfft2(r.normal(size=(_N,_N))); y=np.fft.fftfreq(_N)[:,None]; x=np.fft.rfftfreq(_N)[None]; n=np.fft.irfft2(f*filt(x,y),s=(_N,_N)); n-=n.mean(); return (n/n.std()).astype(np.float32)
def iso(seed,lo,hi): return _fftnoise(seed,lambda x,y:np.exp(-((x*x+y*y))*(lo**2)*8)*(1-np.exp(-((x*x+y*y))*(hi**2)*8)))
def fbm(seed,wl,oct=4):
    def f(x,y): r=np.sqrt(x*x+y*y)+1e-6; return np.where(r<1/wl/3,0,1/(r**1.55))*np.exp(-(r*1.6)**2)
    return _fftnoise(seed,f)
_streak={}
def streaks(px_w,px_l,K=12,seed=50):
    key=(round(px_w,2),round(px_l,1))
    if key not in _streak:
        out=[]
        for i in range(K):
            t=math.pi*i/K; ct,st=math.cos(t),math.sin(t)
            out.append(_fftnoise(seed+i,lambda x,y:np.exp(-((x*ct+y*st)**2)*px_l**2*8)*np.exp(-((-x*st+y*ct)**2)*px_w**2*8)*(1-np.exp(-((-x*st+y*ct)**2)*(px_w*7)**2*8))))
        _streak[key]=np.stack(out)
    return _streak[key]
class NoiseF:
    """periodic noise sampled at global pixel coords"""
    def __init__(s,a,scale=1.0): s.a=a;s.sc=scale
    def __call__(s,y0,y1,w,sy=0,sx=0):
        yy=np.arange(y0,y1); xx=np.arange(w)
        if s.sc==1: return s.a[np.ix_((yy+sy)%_N,(xx+sx)%_N)]
        Y=((yy+sy)*s.sc)%_N; X=((xx+sx)*s.sc)%_N; m=np.meshgrid(X.astype(np.float32),Y.astype(np.float32)); return cv2.remap(s.a,m[0],m[1],cv2.INTER_LINEAR,borderMode=cv2.BORDER_WRAP)
def hexf(h): h=h.lstrip('#'); return np.array([int(h[i:i+2],16) for i in(0,2,4)],np.float32)/255
PAPERS={'ivory':dict(base='#f3e8d0',warm='#e3cfa6',fibre=.030,tooth=.030,mottle=.055,edge=.16),'pearl':dict(base='#efe9dd',warm='#d9cbb2',fibre=.026,tooth=.030,mottle=.040,edge=.10),'clay':dict(base='#c79d74',warm='#a87449',fibre=.030,tooth=.05,mottle=.10,edge=.14),'night':dict(base='#16211d',warm='#0c1512',fibre=.020,tooth=.030,mottle=.10,edge=.22)}
GOLD_RAMP=np.array([hexf(x) for x in('#3d250b','#7a5119','#a97a2c','#cfa24c','#ecd08a','#fff3cd')])
def ramp_np(R,t): t=np.clip(t,0,.9999)*(len(R)-1); i=t.astype(np.int32); f=(t-i)[...,None]; return R[i]*(1-f)+R[i+1]*f
def paint_sheet(passes,W,H,k,out,paper='ivory',pdf=None,foil_png=None,tile=900,wob=1.0,rough=1.0,seed=0,jpgq=95,streak=1.0,rows=None,cols=None,gold_ramp=None,text_gloss=0,quiet=True,bleed=0.,title=None):
    P=dict(PAPERS[paper]) if isinstance(paper,str) else paper; w,h=int(round(W*k)),int(round(H*k)); GR=GOLD_RAMP if gold_ramp is None else gold_ramp
    f=max(k/8.0,.55)**.8  # features are tuned at 8 px/mm
    px=lambda mm:max(.35,mm*k)
    nf_fine=NoiseF(iso(seed+1,px(.05),px(.25))); nf_gran=NoiseF(iso(seed+2,px(.10),px(.45))); nf_mid=NoiseF(iso(seed+3,px(.5),px(2.2))); nf_blot=NoiseF(iso(seed+4,px(1.6),px(6)))
    big=NoiseF(fbm(seed+5,700),1/(k*1.1)); wx=NoiseF(iso(seed+6,24,90),1/(k*.30)); wy=NoiseF(iso(seed+7,24,90),1/(k*.30)); wx2=NoiseF(iso(seed+8,px(.9),px(3))); wy2=NoiseF(iso(seed+9,px(.9),px(3)))
    fib=_fibres(seed+10,k); st=streaks(px(.075),px(3.6)); st2=streaks(px(.22),px(7),seed=90)
    ridge=1-np.abs(NoiseF(iso(seed+11,px(.7),px(2.6))).a); crk=np.abs(iso(seed+12,px(.55),px(2.0)))
    res=np.zeros((h,w,3),np.uint8); fo=np.zeros((h,w),np.uint8) if foil_png else None; pad=int(6*k)+4
    y0r,y1r=(0,h) if rows is None else (int(rows[0]*k),int(rows[1]*k))
    def grab(fn,a,b):
        s=skia.Surface(w,b-a); c=s.getCanvas(); c.clear(0); c.translate(0,-a); c.scale(k,k); fn(c); arr=s.makeImageSnapshot().toarray(colorType=skia.kRGBA_8888_ColorType,alphaType=skia.kUnpremul_AlphaType) if hasattr(s,'makeImageSnapshot') else None; return arr
    for ty in range(y0r,y1r,tile):
        a,b=max(0,ty-pad),min(h,min(ty+tile,y1r)+pad); n=b-a; yy,xx=np.mgrid[a:b,0:w].astype(np.float32); G=lambda nf,sy=0,sx=0: nf(a,b,w,sy,sx)
        dx=(G(wx)*.115+G(wx2)*.030)*k*wob; dy=(G(wy)*.115+G(wy2)*.030)*k*wob; mx=xx+dx; my=yy-a+dy
        rm=lambda arr: cv2.remap(arr,mx,my,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
        C=rm(grab(passes['color'],a,b)).astype(np.float32)/255; al=C[...,3]; col=C[...,:3]
        fine=G(nf_fine); gran=G(nf_gran); mid=G(nf_mid); blot=G(nf_blot); bg=G(big)
        # organic contour: blur coverage a hair, then threshold with noise
        ab=cv2.GaussianBlur(al,(0,0),max(.4,.045*k)); solid=np.clip((ab+.10*rough*(fine*.6+mid*.5)-.5)*3.2+.5,0,1); al=np.where(al>.02,np.minimum(1,solid*np.clip(al*1.15,0,1)),0) if k>4 else al
        if passes.get('flow'):
            Fm=rm(grab(passes['flow'],a,b)); th=(np.arctan2(Fm[...,1].astype(np.float32)-127.5,Fm[...,0].astype(np.float32)-127.5)/2)%math.pi; idc=Fm[...,2]
            K=st.shape[0]; q=th/math.pi*K; i0=q.astype(np.int32)%K; i1=(i0+1)%K; fr=q-np.floor(q); Y,X=(yy.astype(np.int32)+idc.astype(np.int32)*37)%_N,(xx.astype(np.int32)+idc.astype(np.int32)*91)%_N
            s1=st[i0,Y,X]*(1-fr)+st[i1,Y,X]*fr; s2=st2[i0,Y,X]*(1-fr)+st2[i1,Y,X]*fr
            gx=cv2.morphologyEx(idc,cv2.MORPH_GRADIENT,np.ones((3,3),np.uint8)); edge=((gx>5)|(cv2.morphologyEx(Fm[...,3],cv2.MORPH_GRADIENT,np.ones((3,3),np.uint8))>90)).astype(np.uint8); dist=cv2.distanceTransform(1-edge,cv2.DIST_L2,3)/k; idn=(idc.astype(np.float32)/255-.5)
        else: s1,s2=gran,mid; dist=np.full_like(al,9); idn=0; Y,X=yy.astype(np.int32)%_N,xx.astype(np.int32)%_N
        pool=np.exp(-dist/.28)-.45*np.exp(-((dist-.9)/.55)**2)
        D=1+streak*(.070*s1+.085*s2)+.11*blot+.060*gran+.26*pool+.16*idn; D=np.clip(D,.42,1.75)
        lum=col.mean(2,keepdims=True); body=np.clip(col,.012,.985)**np.where(lum>.62,1+(D[...,None]-1)*.55,D[...,None]); 
        # paper
        base=hexf(P['base']); warm=hexf(P['warm']); ex=np.maximum(np.minimum(np.minimum(xx,w-xx),np.minimum(yy,h-yy))/k-bleed,0); ed=np.exp(-ex/46)*P['edge']; mot=np.clip(.5+.5*np.tanh(bg*.55),0,1)
        fb=fib[np.ix_(np.arange(a,b)%fib.shape[0],np.arange(w)%fib.shape[1])]
        t=np.clip(mot*P['mottle']*4+ed+blot*P['mottle']*.22,0,1)[...,None]; pap=base*(1-t)+warm*t; pap=pap*(1+(fb*P['fibre']*1.6+fine*P['tooth']*.18)[...,None])
        # dry brush: the paper tooth breaks thin coverage at stroke ends
        toothH=.55*gran+.45*mid; dry=np.clip((-(s2)*.55-toothH*.5-.95)*1.6,0,1)*np.clip(1-dist*0+.0,0,1); cov=al*(1-.38*dry)
        img=pap*(1-cov[...,None])+body*cov[...,None]
        # ink / lettering
        gm=np.zeros_like(al)
        F=rm(grab(passes['foil'],a,b)) if passes.get('foil') else None
        if F is not None: gm=(F[...,0].astype(np.float32)/255)*(F[...,3].astype(np.float32)/255); gb=cv2.GaussianBlur(gm,(0,0),max(.4,.04*k)); gm=np.clip((gb+.09*rough*(fine*.6+mid*.4)-.5)*3+.5,0,1) if k>4 else gm
        # relief from paper tooth, paint body and raised gold
        hgt=(.55*gran+.35*fine+.25*mid)*P['tooth']*3.0*(1-gm*.8)+cov*(.07*s1+.09*s2)*.75
        gs=np.zeros_like(gm)
        if gm.max()>0:
            bev=cv2.GaussianBlur(gm,(0,0),max(.6,.16*k)); rid=ridge[np.ix_(np.arange(a,b)%_N,np.arange(w)%_N)]; wr=.34*mid+.10*gran+.45*blot; gh=bev*2.1+wr*.16; gy,gx_=np.gradient(gh*k/8*1.0); 
            nl=(-gx_*.62-gy*.78)/f; env=.60+.40*np.tanh(nl*1.5)+.15*np.tanh(bg*1.3)+.045*s2+.04*gran+.05*blot; g=ramp_np(GR,env); bl_=nf_blot.a[Y,X]; ck=crk[Y,(X+333)%_N]; broad=cv2.distanceTransform((gm>.5).astype(np.uint8),cv2.DIST_L2,3)/k; broad=cv2.dilate((broad>1.5).astype(np.uint8),np.ones((int(2*1.5*k)|1,)*2,np.uint8)); lt=np.clip((F[...,0].astype(np.float32)-F[...,1])/255,0,1); keep=broad*(1-lt); crack=np.clip((.030-ck)*26,0,1)*np.clip(bl_*.9-.25,0,1)*keep; loss=np.clip((nf_gran.a[Y,X]*.6+bl_*.8-2.75)*2.2,0,1)*keep; bole=hexf('#5b3a1c'); mixb=np.clip(crack*.6+loss,0,.80)[...,None]; g=g*(1-mixb)+bole*mixb
            rimd=np.clip(cv2.GaussianBlur(gm,(0,0),max(.5,.10*k))-gm,0,1); img=img*(1-.42*rimd[...,None]); img=img*(1-gm[...,None])+g*gm[...,None]
        gy,gx_=np.gradient(hgt); sh=np.clip(1+(-(gx_*.55+gy*.80))*.62/f*(1-gm*.7),.72,1.30); img=img*sh[...,None]
        if passes.get('relief'):   # carved plaster: bevel and a soft cast shadow, light from the upper left
            R_=rm(grab(passes['relief'],a,b)); hr=(R_[...,0].astype(np.float32)/255)*(R_[...,3].astype(np.float32)/255); so=cv2.GaussianBlur(hr,(0,0),max(.6,.20*k)); ry,rx=np.gradient(so); s_=(rx*.60+ry*.80)*.30*k; wide=cv2.GaussianBlur(hr,(0,0),max(.8,.75*k)); M_=np.float32([[1,0,1.05*k],[0,1,1.5*k]]); cs=np.clip(cv2.warpAffine(wide,M_,(w,n),borderMode=cv2.BORDER_REPLICATE)-so,0,1); img=img*np.clip(1+s_,.62,1.32)[...,None]*(1-cs[...,None]*np.array([.50,.56,.62],np.float32))
        if passes.get('text'):
            T=grab(passes['text'],a,b); mx2=xx+(G(wx)*.115*wob+G(wx2)*.013)*k; my2=yy-a+(G(wy)*.115*wob+G(wy2)*.013)*k; T=cv2.remap(T,mx2,my2,cv2.INTER_LINEAR).astype(np.float32)/255; ta=T[...,3]; 
            if k>5: ta=np.clip((cv2.GaussianBlur(ta,(0,0),max(.35,.022*k))+.05*fine-.5)*3+.5,0,1)
            di=1+.10*blot+.07*gran+.05*mid; tc=T[...,:3]; tl=tc.mean(2,keepdims=True); tc=np.where(tl>.5,np.clip(tc*(1+(di[...,None]-1)*.45),0,1),np.clip(tc,.01,1)**np.clip(di,.6,1.4)[...,None]); img=img*(1-ta[...,None])+tc*np.clip(1+(sh-1)*.6,.8,1.2)[...,None]*ta[...,None]
        o0=ty-a; o1=o0+min(tile,y1r-ty); res[ty:ty+o1-o0]=np.clip(img[o0:o1]*255+np.random.default_rng(ty).uniform(-.5,.5,(o1-o0,w,1)),0,255).astype(np.uint8)
        if fo is not None: fo[ty:ty+o1-o0]=np.clip(gm[o0:o1]*255,0,255).astype(np.uint8)
    im=Image.fromarray(res[y0r:y1r]); 
    if cols: im=im.crop((int(cols[0]*k),0,int(cols[1]*k),im.height))
    im.save(out,**({'quality':jpgq} if out.endswith('.jpg') else {}))
    if foil_png: Image.fromarray(fo[y0r:y1r]).save(foil_png)
    if pdf:
        import fitz; j=out+'.tmp.jpg'; im.save(j,quality=94,subsampling=0,dpi=(k*25.4,k*25.4),icc_profile=_srgb()); d=fitz.open(); pg=d.new_page(width=W*72/25.4,height=H*72/25.4); pg.insert_image(pg.rect,filename=j); bb=bleed*72/25.4; pg.set_bleedbox(pg.rect); pg.set_trimbox(fitz.Rect(bb,bb,pg.rect.width-bb,pg.rect.height-bb)); d.set_metadata(dict(title=title or '',creator='Arouma')); d.save(pdf); os.remove(j)
    return im
def _srgb():
    from PIL import ImageCms; return ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes()
def _fibres(seed,k):
    """tileable field of paper fibres"""
    r=np.random.default_rng(seed); n=1536; acc=np.zeros((n,n),np.float32); m=int(2600*(n/k/192)**2) if k<8 else 2600; m=min(m,9000)
    lay=np.zeros((n*1,n*1),np.uint8); lay2=lay.copy()
    for L_,cnt in((lay,m),(lay2,m)):
        for _ in range(cnt):
            x,y=r.uniform(0,n,2); a=r.uniform(0,6.28); L=r.uniform(.6,4.2)*k; b=r.normal(0,.5); t=np.linspace(0,1,7); px=x+np.cos(a+b*t)*L*t; py=y+np.sin(a+b*t)*L*t; cv2.polylines(L_,[np.round(np.c_[px,py]*16).astype(np.int32)],False,int(r.uniform(60,255)),1,cv2.LINE_AA,4)
    return cv2.GaussianBlur(lay.astype(np.float32)-lay2.astype(np.float32),(0,0),max(.4,.05*k))/160
