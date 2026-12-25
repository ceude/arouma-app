// Palm layout. Every frond = one grandson of the founder: his plaque, his childless sons, then for each of his other sons: bare stem, plaque, that man's own sons.
#include <cmath>
#include <cstring>
#include <cstdlib>
#include <vector>
#include <random>
#include <chrono>
#include <algorithm>
using namespace std;
#define NU 9
static const double UK[NU]={.07,.17,.28,.40,.52,.64,.76,.87,.955}, RK0[NU]={.40,.76,.96,1.,1.,.96,.80,.52,.24};
static const double DS=2.0; static const int M=186; static const double R2D=57.29577951;
struct Conf{ double hx,hy,rx,ry,box[4],lim,gap,bare,after,shw,shh,ggap,smax,sibgap,rmlo,rmhi,sk,step,anch; }; static double TH0[64],D0[64],RM0[64];
struct In{ int n,ni; const int*grp,*start,*cnt,*type; const double*A,*B,*gw; double gh; const double*obs; int nobs; Conf c; };
struct Out{ double cost; int fail; vector<double> s,dl,th; vector<int> sd; vector<double> ox,oy; };
static inline double rd(double px,double py,double cx,double cy,double w,double h){ double dx=fabs(px-cx)-w,dy=fabs(py-cy)-h; if(dx<0)dx=0; if(dy<0)dy=0; return sqrt(dx*dx+dy*dy); }
static inline double rr(double ax,double ay,double aw,double ah,double bx,double by,double bw,double bh){ double dx=fabs(ax-bx)-aw-bw,dy=fabs(ay-by)-ah-bh; double ex=dx>0?dx:0,ey=dy>0?dy:0; if(dx<0&&dy<0) return max(dx,dy); return sqrt(ex*ex+ey*ey); }
static double Cx[64][M],Cy[64][M],Ph[64][M]; static double PCx[600][NU],PCy[600][NU],PR[600][NU],PMx[600],PMy[600],PL[600]; static double Qx[200],Qy[200],Qw[200],Qh[200]; static int Qf[200];
static void geom(const In&I,const double*th,const double*D,Out&o){
  static double PW[M]; static bool pw=false; if(!pw){for(int k=0;k<M;k++)PW[k]=pow(k*DS/330.,1.7);pw=true;}
  int G=0; for(int i=0;i<I.n;i++) G=max(G,I.grp[i]+1); o.ox.assign(G,0);o.oy.assign(G,0);
  for(int g=0;g<G;g++){ double a=1e9,b=-1e9; for(int i=0;i<I.n;i++) if(I.grp[i]==g){a=min(a,th[i]);b=max(b,th[i]);} double m=(a+b)/2/R2D; double z=(m*R2D-90)/26; o.ox[g]=I.c.hx+I.c.rx*cos(m); o.oy[g]=I.c.hy-(I.c.ry+15*exp(-z*z))*sin(m); }
  for(int i=0;i<I.n;i++){ double sg=cos(th[i]/R2D)>=0?1:-1; double x=o.ox[I.grp[i]],y=o.oy[I.grp[i]],pc=0,ps=0; for(int k=0;k<M;k++){ double p=(th[i]-sg*D[i]*PW[k])/R2D; double c=cos(p),s=-sin(p); if(k){x+=(c+pc)/2*DS;y+=(s+ps)/2*DS;} pc=c;ps=s; Cx[i][k]=x;Cy[i][k]=y;Ph[i][k]=p; } } }
// raster of what is already on the sheet, 1 mm cells: GO = leaflets, plaques, trunk, dates (grown by their clearance); GS = stems (owner + 1, 255 = two owners)
#define GW 720
#define GH 860
static unsigned char GB[GH*GW],GO[GH*GW],GS[GH*GW]; static bool baseok=false;
static inline void disk(unsigned char*g,double x,double y,double r){ int y0=max(0,(int)ceil(y-r)),y1=min(GH-1,(int)floor(y+r)); for(int j=y0;j<=y1;j++){ double h=r*r-(j-y)*(j-y); if(h<0)continue; h=sqrt(h); int a=max(0,(int)ceil(x-h)),b=min(GW-1,(int)floor(x+h)); if(b>=a)memset(g+j*GW+a,1,b-a+1); } }
static inline void rect(unsigned char*g,double x,double y,double w,double h){ int y0=max(0,(int)ceil(y-h)),y1=min(GH-1,(int)floor(y+h)),a=max(0,(int)ceil(x-w)),b=min(GW-1,(int)floor(x+w)); for(int j=y0;j<=y1;j++)memset(g+j*GW+a,1,b-a+1); }
static inline void stemdisk(double x,double y,double r,int id){ int y0=max(0,(int)ceil(y-r)),y1=min(GH-1,(int)floor(y+r)); for(int j=y0;j<=y1;j++){ double h=r*r-(j-y)*(j-y); if(h<0)continue; h=sqrt(h); int a=max(0,(int)ceil(x-h)),b=min(GW-1,(int)floor(x+h)); for(int i=a;i<=b;i++){unsigned char&v=GS[j*GW+i]; if(v==0)v=id; else if(v!=id)v=255;} } }
static inline bool hitp(double x,double y,int id){ int i=(int)(x+.5),j=(int)(y+.5); if(i<0||j<0||i>=GW||j>=GH) return true; int k=j*GW+i; if(GO[k])return true; unsigned char v=GS[k]; return v&&v!=id; }
#define NT 13
static const double UT[NT]={.05,.12,.20,.28,.36,.44,.52,.60,.68,.76,.84,.91,.97}, RT[NT]={.31,.55,.81,.95,.99,1.,1.,.98,.92,.79,.62,.40,.15};
static double solve(const In&I,const double*th,const double*D,const double*rm,Out&o,double lim_){
  const Conf&c=I.c; int n=I.n; geom(I,th,D,o); double cost=0; int np=0,nq=0,fail=0; int G=o.ox.size();
  o.s.assign(I.ni,-1);o.dl.assign(I.ni,0);o.th.assign(I.ni,0);o.sd.assign(I.ni,0);
  for(int g=0;g<G;g++){Qx[nq]=o.ox[g];Qy[nq]=o.oy[g];Qw[nq]=c.shw;Qh[nq]=c.shh;Qf[nq]=-1-g;nq++;}
  int q0=nq; for(int i=0;i<n;i++){int k=rm[i]/DS; Qx[nq]=Cx[i][k];Qy[nq]=Cy[i][k];Qw[nq]=I.gw[i];Qh[nq]=I.gh;Qf[nq]=i;nq++;}
  for(int g=0;g<G;g++) for(int h=g+1;h<G;h++){ double d=rr(o.ox[g],o.oy[g],c.shw,c.shh,o.ox[h],o.oy[h],c.shw,c.shh); if(d<7) cost+=(7-d)*25; }
  // plaques of the grandsons: siblings well apart, nobody on a foreign stem
  for(int i=0;i<n;i++){ for(int j=i+1;j<n;j++){ double d=rr(Qx[q0+i],Qy[q0+i],Qw[q0+i],Qh[q0+i],Qx[q0+j],Qy[q0+j],Qw[q0+j],Qh[q0+j]),need=I.grp[i]==I.grp[j]?c.sibgap:9; if(d<need) cost+=(need-d)*22; }
    for(int g=0;g<G;g++){ double d=rr(Qx[q0+i],Qy[q0+i],Qw[q0+i],Qh[q0+i],o.ox[g],o.oy[g],c.shw,c.shh),need=I.grp[i]==g?13:9; if(d<need) cost+=(need-d)*22; }
    for(int b=0;b<I.nobs;b++){ double d=rd(I.obs[3*b],I.obs[3*b+1],Qx[q0+i],Qy[q0+i],Qw[q0+i],Qh[q0+i])-I.obs[3*b+2]; if(d<2) cost+=(2-d)*15; } }
  for(int i=0;i<n;i++) for(int j=0;j<nq;j++){ if(Qf[j]==i||Qf[j]==-1-I.grp[i]) continue; double m=1e9; for(int k=0;k<150;k+=2) m=min(m,rd(Cx[i][k],Cy[i][k],Qx[j],Qy[j],Qw[j],Qh[j])); if(m<4) cost+=12+(4-m)*28+(m<1.2?420+(1.2-m)*60:0); }
  if(cost>lim_) return cost;
  // stems never cross or crowd
  for(int i=0;i<n;i++) for(int j=i+1;j<n;j++){ bool same=I.grp[i]==I.grp[j]; double w=0; for(int k=(same?20:6);k<152;k+=6){ double s=k*DS,need=same?min(11.,s*.13):min(15.,6+s*.12); double m=1e9; for(int z=(same?16:0);z<160;z+=4){ double dx=Cx[i][k]-Cx[j][z],dy=Cy[i][k]-Cy[j][z],d=dx*dx+dy*dy; if(d<m)m=d; else if(d>m+40000)break; } m=sqrt(m); if(m<need) w+=(need-m)*(need-m)*.7; } cost+=w; if(cost>lim_) return cost; }
  for(int i=0;i<n;i++){ for(int k=20;k<150;k+=4){ double x=Cx[i][k],y=Cy[i][k],e=max(max(c.box[0]+14-x,x-c.box[1]+14),max(c.box[2]+10-y,y-c.box[3]-6)); if(e>0) cost+=e*e*(.05+c.anch*2); for(int b=0;b<I.nobs;b++){double d=hypot(x-I.obs[3*b],y-I.obs[3*b+1])-I.obs[3*b+2]; if(d<0&&k*DS>30) cost+=d*d*.03;} } }
  double ma=-1e9; for(int i=0;i<n;i++) for(int j=i+1;j<n;j++){ int gd=I.grp[j]-I.grp[i]; if(gd>1)break; double d=gd?th[j]-th[i]:fabs(th[j]-th[i]),need=gd?c.ggap:6.5; if(d<need) cost+=(need-d)*(need-d)*3; }
  for(int i=0;i<n;i++){ if(D[i]<26) cost+=(26-D[i])*(26-D[i])*.15; if(c.anch>0) cost+=c.anch*((th[i]-TH0[i])*(th[i]-TH0[i])+.25*(D[i]-D0[i])*(D[i]-D0[i])+.02*(rm[i]-RM0[i])*(rm[i]-RM0[i])); }
  if(cost>lim_) return cost;
  if(!baseok){ memset(GB,0,sizeof GB); for(int b=0;b<I.nobs;b++) disk(GB,I.obs[3*b],I.obs[3*b+1],I.obs[3*b+2]); baseok=true; }
  memcpy(GO,GB,sizeof GB); memset(GS,0,sizeof GS); for(int j=0;j<nq;j++) rect(GO,Qx[j],Qy[j],Qw[j]+1.1,Qh[j]+1.1); for(int f=0;f<n;f++) for(int z=8;z<164;z++) if(z<80||(z&1)==0) stemdisk(Cx[f][z],Cy[f][z],1.5+c.sk*2.6*pow(1-z/165.,1.25),f+1);
  // greedy, all stems grow together
  static int nx[64]; static double last[64],cur[64][2],pdl[64][2]; static bool done[64];
  for(int i=0;i<n;i++){ nx[i]=0; done[i]=I.cnt[i]==0; int k=rm[i]/DS; double p=Ph[i][k]; double e=min(I.gw[i]/max(.02,fabs(cos(p))),I.gh/max(.02,fabs(sin(p)))); cur[i][0]=cur[i][1]=rm[i]+e+3; last[i]=rm[i]+e; pdl[i][0]=pdl[i][1]=-1; }
  while(true){
    if(cost+fail*260.>lim_) return cost+fail*260.; int i=-1; for(int k=0;k<n;k++) if(!done[k]&&(i<0||last[k]<last[i])) i=k; if(i<0)break; int it=I.start[i]+nx[i];
    if(I.type[it]){ double w=I.A[it],h=I.B[it]; bool ok=false; double s0=last[i]+c.bare; if(nx[i]>0&&I.type[it-1]) s0=last[i]+c.bare;
      for(double s=ceil((s0+min(w,h)*.8)/DS)*DS;s<c.smax;s+=DS){ int k=(int)(s/DS+.01); double p=Ph[i][k],e=min(w/max(.02,fabs(cos(p))),h/max(.02,fabs(sin(p)))); if(s-e<s0) continue; double x=Cx[i][k],y=Cy[i][k]; if(x-w<c.box[0]+2||x+w>c.box[1]-2||y-h<c.box[2]||y+h>c.box[3]) continue; bool bad=false; int na=max(3,(int)(2*w/3)+1),nb=6; for(int u=0;u<nb&&!bad;u++) for(int v=0;v<na;v++) if(hitp(x-w-1.6+(2*w+3.2)*v/(na-1),y-h-1.6+(2*h+3.2)*u/(nb-1),i+1)){bad=true;break;}
        if(bad)continue; ok=true; o.s[it]=s; Qx[nq]=x;Qy[nq]=y;Qw[nq]=w;Qh[nq]=h;Qf[nq]=i;nq++; rect(GO,x,y,w+1.1,h+1.1); last[i]=s+e; cur[i][0]=cur[i][1]=s+e+c.after; pdl[i][0]=pdl[i][1]=-1; double g=s-e-s0; cost+=g*g*.01; break; }
      if(!ok){ for(int z=nx[i];z<I.cnt[i];z++)fail++; done[i]=true; continue; }
      if(++nx[i]==I.cnt[i])done[i]=true; continue; }
    double L=I.A[it],W=I.B[it],best=1e9,bdl=0,bth=0; int bsd=-1; double BX[NU],BY[NU]; bool first=nx[i]==0||I.type[it-1]; double smin=first?max(cur[i][0],0.):last[i]+c.step;
    for(int sd=0;sd<2;sd++){ int sg=sd==0?1:-1; double st=max(cur[i][sd],smin);
      for(double s=ceil(st/DS-1e-6)*DS;s<c.smax&&s<best-1e-6;s+=DS){ int k=(int)(s/DS+.01); double p=Ph[i][k],bx=Cx[i][k],by=Cy[i][k]; double pref=54-18*min(1.,max(0.,(s-100)/220)); if(pdl[i][sd]>0)pref=.35*pref+.65*pdl[i][sd]; bool ok=false;
        for(int q=0;q<13&&!ok;q++){ double dl=pref+((q&1)?1:-1)*((q+1)/2)*5.; if(dl<24||dl>80)continue; double t=p+sg*dl/R2D; double a=fmod(t*R2D+90+3600,180)-90; if(fabs(a)>c.lim)continue; double ux=cos(t),uy=-sin(t),fx=-sg*uy,fy=sg*ux; bool bad=false; // fx,fy: towards the frond tip
          fx=sg*uy*-1; fy=sg*ux;
          double nxn=-uy,nyn=ux; for(int e=NT-1;e>=0;e--){ double B=-1.8*4*UT[e]*(1-UT[e]),r=RT[e]*W/2; double x=bx+ux*(1+UT[e]*L)+fx*B,y=by+uy*(1+UT[e]*L)+fy*B; if(x-r<c.box[0]||x+r>c.box[1]||y-r<c.box[2]||y+r>c.box[3]||hitp(x+nxn*r,y+nyn*r,i+1)||hitp(x-nxn*r,y-nyn*r,i+1)||hitp(x,y,i+1)||hitp(x+nxn*r*.5,y+nyn*r*.5,i+1)||hitp(x-nxn*r*.5,y-nyn*r*.5,i+1)){bad=true;break;} }
          if(bad)continue; ok=true; best=s;bsd=sd;bdl=dl;bth=t; for(int e=0;e<NU;e++){ double B=-1.8*4*UK[e]*(1-UK[e]); BX[e]=bx+ux*(1+UK[e]*L)+fx*B; BY[e]=by+uy*(1+UK[e]*L)+fy*B; } }
        if(ok)break; } }
    if(bsd<0){ for(int z=nx[i];z<I.cnt[i];z++)fail++; done[i]=true; continue; }
    for(int e=0;e<NU;e++) disk(GO,BX[e],BY[e],RK0[e]*W/2+c.gap); for(int e=0;e+1<NU;e++) disk(GO,(BX[e]+BX[e+1])/2,(BY[e]+BY[e+1])/2,(RK0[e]+RK0[e+1])*W/4+c.gap);
    double g=best-(first?smin:last[i]); double ex=max(0.,g-10); cost+=ex*ex*.05; o.s[it]=best;o.sd[it]=bsd==0?1:-1;o.dl[it]=bdl;o.th[it]=bth; if(!first&&pdl[i][bsd]>0)cost+=fabs(bdl-pdl[i][bsd])*.05; cur[i][bsd]=best+3; last[i]=best; pdl[i][bsd]=bdl; if(++nx[i]==I.cnt[i])done[i]=true; }
  for(int i=0;i<n;i++) if(I.cnt[i]){ cost+=max(0.,last[i]-298)*1.2+last[i]*.10; }
  o.fail=fail; cost+=fail*260.; o.cost=cost; return cost; }
extern "C" double anneal(int n,int ni,const int*grp,const int*start,const int*cnt,const int*type,const double*A,const double*B,const double*gw,double gh,const double*obs,int nobs,const double*conf,double secs,double T0,int seed,double*par,double*os,int*osd,double*odl,double*oth,double*oxy,int*info){
  In I; I.n=n;I.ni=ni;I.grp=grp;I.start=start;I.cnt=cnt;I.type=type;I.A=A;I.B=B;I.gw=gw;I.gh=gh;I.obs=obs;I.nobs=nobs; memcpy(&I.c,conf,sizeof(Conf));
  mt19937_64 r(seed); normal_distribution<double> N(0,1); uniform_real_distribution<double> U(0,1); for(int i=0;i<n;i++){TH0[i]=par[3*n+i];D0[i]=par[4*n+i];RM0[i]=par[5*n+i];} vector<double> p(par,par+3*n),b=p,q; Out o; double c=solve(I,&p[0],&p[n],&p[2*n],o,1e18),bc=c; auto t0=chrono::steady_clock::now(); vector<int> hot; long ev=0; double el=0;
  while(el<secs){ if((ev&15)==0) el=chrono::duration<double>(chrono::steady_clock::now()-t0).count(); double T=T0*pow(1-min(1.,el/secs),2.)+.25; q=p; int m=1+r()%3;
    for(int z=0;z<m;z++){ int i=(hot.size()&&U(r)<.45)?hot[r()%hot.size()]:r()%n; double u=U(r),sc=(U(r)<.3?2.2:.8); if(u<.45)q[i]+=N(r)*2*sc; else if(u<.75)q[n+i]=min(115.,max(18.,q[n+i]+N(r)*6*sc)); else q[2*n+i]=min(conf[18],max(conf[17],q[2*n+i]+N(r)*8*sc)); }
    if(U(r)<.12){ int g=grp[r()%n]; double d=N(r)*2; for(int i=0;i<n;i++) if(grp[i]==g) q[i]+=d; }
    if(U(r)<.05){ double d=N(r)*1.5; for(int i=0;i<n;i++) q[i]+=d; }
    if(U(r)<.06){ int i=r()%n,j=r()%n; if(i!=j&&grp[i]==grp[j]&&conf[21]==0) for(int z=0;z<3;z++) swap(q[z*n+i],q[z*n+j]); }
    if(U(r)<.06){ int g=grp[r()%n]; double a=0,k=0; for(int i=0;i<n;i++) if(grp[i]==g){a+=q[i];k++;} a/=k; double f=1+N(r)*.07; for(int i=0;i<n;i++) if(grp[i]==g) q[i]=a+(q[i]-a)*f; }
    if(U(r)<.06){ int g=r()%5; double d=N(r)*2.5; for(int i=0;i<n;i++) if(grp[i]>=g) q[i]+=d; }
    for(int i=0;i<n;i++) q[i]=min(236.,max(-56.,q[i]));
    double lm=c-T*log(U(r)+1e-12); double cq=solve(I,&q[0],&q[n],&q[2*n],o,lm); ev++; if(cq<=lm){p=q;c=cq; hot.clear(); for(int i=0;i<n;i++) if(cnt[i]&&o.s[start[i]+cnt[i]-1]<0){ hot.push_back(i); if(i) hot.push_back(i-1); if(i<n-1) hot.push_back(i+1);} } if(c<bc){bc=c;b=p;} }
  solve(I,&b[0],&b[n],&b[2*n],o,1e18); copy(b.begin(),b.end(),par); for(int i=0;i<ni;i++){os[i]=o.s[i];osd[i]=o.sd[i];odl[i]=o.dl[i];oth[i]=o.th[i];} for(size_t g=0;g<o.ox.size();g++){oxy[2*g]=o.ox[g];oxy[2*g+1]=o.oy[g];} info[0]=o.fail;info[1]=(int)ev; return o.cost; }
