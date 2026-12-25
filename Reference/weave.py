"""Procedural hand-woven wool. All coordinates global (mm) so tiles join seamlessly. Warp runs vertically (warp-faced, as in al-Sadu)."""
import numpy as np, cv2, math
rng=np.random.default_rng(11)
def _tile_noise(n,sig,seed,sy=None):
    r=np.random.default_rng(seed).normal(0,1,(n,n)).astype(np.float32)
    f=np.fft.rfft2(r); ky=np.fft.fftfreq(n)[:,None]; kx=np.fft.rfftfreq(n)[None]; sy=sy or sig
    f*=np.exp(-2*np.pi**2*((kx*sig)**2+(ky*sy)**2)); o=np.fft.irfft2(f,s=(n,n)); o-=o.mean(); return (o/o.std()).astype(np.float32)
N1=_tile_noise(1024,1.0,1); N3=_tile_noise(1024,3.0,2); N12=_tile_noise(1024,12.0,3); FIB=_tile_noise(1024,.75,4,sy=7.0); N40=_tile_noise(1024,40.,5)
def samp(T,x,y): # wrap bilinear, x,y in texels
    n=T.shape[0]; return cv2.remap(T,(np.mod(x,n)).astype(np.float32),(np.mod(y,n)).astype(np.float32),cv2.INTER_LINEAR,borderMode=cv2.BORDER_WRAP)
def srgb2lin(c): c=np.asarray(c,np.float32); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def lin2srgb(c): c=np.clip(c,0,1); return np.where(c<=.0031308,c*12.92,1.055*np.power(c,1/2.4)-.055)
def hexlin(h): h=h.lstrip('#'); return srgb2lin([int(h[i:i+2],16)/255 for i in(0,2,4)])
class Cloth:
    """column table with irregular yarn widths"""
    def __init__(s,x0,x1,pw=.80,ph=1.75,seed=5,irr=.13):
        r=np.random.default_rng(seed); n=int((x1-x0)/pw)+4; w=pw*(1+irr*np.clip(r.normal(0,1,n),-2,2)*.7); w*= (x1-x0)/w[:n-4].sum(); s.e=x0+np.r_[0,np.cumsum(w)]; s.n=n; s.ph=ph; s.pw=pw
        s.off=(np.arange(n)%2)*.5+r.normal(0,.045,n); s.dye=r.normal(0,1,n).astype(np.float32); s.seed=seed; s.x0=x0; s.tw=r.uniform(0,1,n)
        s.lut=np.searchsorted(s.e,np.arange(x0-2,x1+2,.01),side='right')-1
    per=None
    def warp(s,X,Y):
        if s.per is None: return s.warp0(X,Y)
        y0,P=s.per; f=np.clip((Y-(y0+P-60))/60,0,1); f=f*f*(3-2*f); a,b=s.warp0(X,Y); c,d=s.warp0(X,Y-P); return a*(1-f)+c*f,b*(1-f)+(d+P)*f
    def warp0(s,X,Y):
        """tiny misalignments of the hand loom"""
        dx=.16*samp(N40,X*1.7+31*s.seed,Y*1.1)+.05*samp(N12,X*3+5,Y*2.2); dy=.55*samp(N40,X*1.2+400,Y*.6+90*s.seed)+.10*samp(N12,X*5,Y*4+300); return X+dx,Y+dy
    def coords(s,X,Y):
        Xw,Yw=s.warp(X,Y); i=np.clip(((Xw-(s.x0-2))*100).astype(np.int32),0,len(s.lut)-1); c=np.clip(s.lut[i],0,s.n-2); a=s.e[c]; b=s.e[c+1]; u=((Xw-a)/(b-a)*2-1).astype(np.float32)
        t=Yw/s.ph+s.off[c]; k=np.floor(t).astype(np.int32); v=((t-k)*2-1).astype(np.float32); return c,k,u,v,Xw,Yw
    def centre(s,c,k): return (s.e[c]+s.e[c+1])/2,(k+.5-s.off[c])*s.ph
def yarn(u,v,Xw,Yw,rowseed,ply=2,twist=.95,pw=.8,depth=.30,float_dip=.62):
    """height in mm + fibre modulation for a 2-ply yarn float. u across [-1,1], v along float [-1,1]"""
    a=np.sqrt(np.clip(1-u*u,0,1)); dip=1-float_dip*np.power(np.abs(v),3.2) if v is not None else 1.0
    ph=(Yw/twist+np.arcsin(np.clip(u,-1,1))/np.pi*.9+rowseed)*np.pi   # plied diagonal grooves
    g=np.abs(np.sin(ph)); ply_h=np.power(g,.55)
    h=depth*a*dip*(.80+.20*ply_h); return h,ply_h,a
def light(H,ppmm,L=(-.52,-.58,.63),amb=.34,gain=1.0):
    gx=cv2.Scharr(H,cv2.CV_32F,1,0)*(ppmm/32); gy=cv2.Scharr(H,cv2.CV_32F,0,1)*(ppmm/32); gx*=gain; gy*=gain
    n=1/np.sqrt(gx*gx+gy*gy+1); L=np.array(L)/np.linalg.norm(L); d=np.clip((-gx*L[0]-gy*L[1]+L[2])*n,0,None)/L[2]; return amb+(1-amb)*np.minimum(d,1.75)
def yarn2(u,v,Xw,Yw,rs,pw=.8,depth=.30,pitch=.62,taper=.55,dip=.75,hairy=1.0):
    """spun 2-ply wool float: rounded ends, diagonal ply grooves, fibres following the twist"""
    if v is not None:
        w=np.sqrt(np.clip(1-taper*np.power(np.abs(v),3.0),.05,1)); uu=u/w; d=1-dip*np.power(np.abs(v),3.6)
    else: uu=u; d=1.0
    a=np.sqrt(np.clip(1-uu*uu,0,1)); th=np.arcsin(np.clip(uu,-1,1))
    ph=Yw/pitch+th/np.pi*1.25+rs; g=np.abs(np.sin(ph*np.pi)); ply_=np.power(g,.7)
    # fibre coordinates: across the twist (fast) and along it (slow)
    ac=(Yw*.80+th*.26)*34+rs*211; al=(th*.9-Yw*.55)*9+rs*77
    f=samp(FIB,ac,al); f2=samp(N1,ac*1.7+91,al*2.3)
    h=depth*a*d*(.74+.26*ply_)+hairy*(.0085*f+.004*f2)*a
    return h,ply_,a,f,(np.abs(uu)<1)
_HAIR={}
def fuzz(X0,Y0,W,Hh,ppmm,dens=1.1,seed=3,L=(1.2,4.2),w=(.022,.05)):
    """stray wool fibres as an 8-bit coverage map; deterministic per 20 mm block"""
    import skia
    s=skia.Surface(skia.ImageInfo.Make(W,Hh,skia.kGray_8_ColorType,skia.kOpaque_AlphaType)); cv=s.getCanvas(); cv.clear(skia.ColorBLACK); cv.scale(ppmm,ppmm); cv.translate(-X0,-Y0)
    B=20
    for bx in range(int((X0-5)//B),int((X0+W/ppmm+5)//B)+1):
        for by in range(int((Y0-5)//B),int((Y0+Hh/ppmm+5)//B)+1):
            r=np.random.default_rng(abs(hash((bx,by,seed)))%2**32); n=int(B*B*dens)
            P=r.uniform(0,B,(n,2))+[bx*B,by*B]; A=r.normal(np.pi/2,.75,n); LL=r.uniform(*L,n); K=r.normal(0,.55,n); WW=r.uniform(*w,n); G=r.uniform(60,210,n)
            for i in range(n):
                p=skia.Path(); x,y=P[i]; a=A[i]; l=LL[i]/3; p.moveTo(x,y); a1=a+K[i]; a2=a1+K[i]*1.3
                q1=(x+l*math.cos(a),y+l*math.sin(a)); q2=(q1[0]+l*math.cos(a1),q1[1]+l*math.sin(a1)); q3=(q2[0]+l*math.cos(a2),q2[1]+l*math.sin(a2)); p.cubicTo(*q1,*q2,*q3)
                g=int(G[i]); pt=skia.Paint(AntiAlias=True,Color=skia.Color(g,g,g),Style=skia.Paint.kStroke_Style,StrokeWidth=float(WW[i])); pt.setBlendMode(skia.BlendMode.kLighten); cv.drawPath(p,pt)
    return s.makeImageSnapshot().toarray(colorType=skia.kGray_8_ColorType).reshape(Hh,W,-1)[...,0].astype(np.float32)/255
