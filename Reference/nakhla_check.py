"""Proves the palm: every person hangs on his own father.   LANG_ART=tr FAM_N=35 python engine/nakhla_check.py
Reads the geometry that is really drawn (art_nakhla), not the solver's plan. Exit code 1 when anything is wrong."""
import sys,json; from art_nakhla import *
V={}
def bad(rule,*a): V.setdefault(rule,[]).append(' '.join(map(str,a)))
RULES=['every person drawn exactly once','leaflet or plaque sits on the stem of its own grandfather line','every son after his father\'s plaque and before the next father','childless sons of the grandson only between his plaque and the first father','bare stem of 12 mm or more before every father','every stem starts under its own father\'s plaque','no stem passes behind a foreign plaque','no stem passes behind a foreign leaflet','no two stems cross','leaflets and plaques do not overlap','name inside its leaflet or plaque (1 mm or more)','brothers\' plaques 12 mm or more apart','gold ground only and always for the departed','clear angle between the groups of the five sons','nameless fronds keep clear of plaques']
LN=[LineString(CC[i][:int(ends[i]/DS)+1]) for i in range(N)]; NAME=lambda i:FR[i].g.name if FR[i].g else '-'
drawn=[b.p for b in blades]+[m.p for m in PLQ]
for p in A:
    n=sum(q is p for q in drawn)
    if n!=1: bad(RULES[0],p.name,n)
if len(drawn)!=len(A): bad(RULES[0],len(drawn),len(A))
def gf(p):                       # the grandson of the founder whose stem p belongs to
    while p.gen>3: p=p.parent
    return p
near=[]
for i in range(N):
    seq=sorted([(b.s,'leaf',b) for b in blades if b.f==i]+[(m.s,'plaque',m) for m in km if m.f==i],key=lambda t:t[0]); cur=FR[i].g; end=None; seen=[]
    for s,k,o in seq:
        if gf(o.p) is not FR[i].g: bad(RULES[1],o.p.name,NAME(i))
        base=Point(o.b) if k=='leaf' else Point(o.x,o.y)
        if base.distance(LN[i])>.6: bad(RULES[1],o.p.name,'base off stem',round(base.distance(LN[i]),2))
        if k=='leaf':
            if o.p.parent is not cur: bad(RULES[2] if cur is not FR[i].g else RULES[3],o.p.name,'son of',o.p.parent.name,'hangs after',cur.name)
            for j in range(N):
                if j!=i and base.distance(LN[j])<3 and LN[j].project(base)>40: bad(RULES[1],o.p.name,'also touches',NAME(j))
            end=max(end or 0,s)
        else:
            if o.p.parent is not FR[i].g: bad(RULES[1],o.p.name)
            if o.p in seen: bad(RULES[2],o.p.name,'twice')
            # bare stretch, measured along the stem from the last leaflet's foot to the edge of the plaque
            t=s
            while t>0 and shut(o,t): t-=.25
            prev=end if end is not None else None
            if prev is None:
                g=[m for m in meds if m.f==i][0]; prev=g.s
                while shut(g,prev): prev+=.25
            near.append(t-prev)
            if t-prev<12-.3: bad(RULES[4],o.p.name,round(t-prev,1))
            cur=o.p; seen.append(o.p); end=None
            after=[b for b in blades if b.f==i and b.p.parent is o.p]
            if len(after)!=len(o.p.kids): bad(RULES[2],o.p.name,'sons',len(after),len(o.p.kids))
    kid=[p for p in (FR[i].g.kids if FR[i].g else []) if p.kids]
    if len(kid)!=len(seen): bad(RULES[2],NAME(i),'fathers',len(seen),len(kid))
    m=sonm[FR[i].son]
    if FR[i].g and FR[i].g.parent is not m.p: bad(RULES[5],NAME(i))
    if not m.poly.contains(Point(CC[i][0])): bad(RULES[5],NAME(i),'starts outside',m.p.name)
clear=[]
for i in range(N):
    own=[sonm[FR[i].son]]
    for m in PLQ:
        if m is own[0] or getattr(m,'f',None)==i: continue
        d=m.poly.distance(LN[i]); clear.append(d)
        if d<=0.5: bad(RULES[6],'stem of',NAME(i),'behind',m.p.name,round(d,2))
    for b in blades:
        if b.f!=i and b.poly.distance(LN[i])<=.05: bad(RULES[7],'stem of',NAME(i),'touches',b.p.name)
    for j in range(i+1,N):
        a,c=(LineString(CC[z][12 if FR[i].son==FR[j].son else 0:int(ends[z]/DS)+1]) for z in(i,j))
        if a.crosses(c): bad(RULES[8],NAME(i),NAME(j))
P_=[b.poly for b in blades]+[m.poly for m in PLQ]; T_=[b.tpoly for b in blades]+[m.tpoly for m in PLQ]; O_=blades+PLQ; tr=shapely.STRtree(P_); gaps=[]
for i,p in enumerate(P_):
    for j in tr.query(p.buffer(1)):
        if j<=i: continue
        a=p.intersection(P_[j]).area
        if a>.02: bad(RULES[9],O_[i].p.name,O_[j].p.name,round(a,2))
marg=[]
for o,p,t in zip(O_,P_,T_):
    d=min(p.exterior.distance(Point(q)) for g in (t.geoms if hasattr(t,'geoms') else [t]) for q in g.exterior.coords) if t.within(p) else -1
    if isinstance(o,Blade): marg.append(d)
    if isinstance(o,Blade) and d<1.0-.06: bad(RULES[10],o.p.name,round(d,2))
    if not isinstance(o,Blade) and o is not anc and o.clear<.95: bad(RULES[10],o.p.name,'plaque',round(o.clear,2))
sib=[]
bx=lambda m:sbox(m.x-m.w,m.y-m.h,m.x+m.w,m.y+m.h)
for a in range(len(meds)):
    for b in range(a+1,len(meds)):
        if meds[a].p.parent is meds[b].p.parent:
            d=meds[a].poly.distance(meds[b].poly); sib.append(d)
            if d<12-.05: bad(RULES[11],meds[a].p.name,meds[b].p.name,round(d,1))
if on('late') and any(isl(p)!=p.late for p in A): bad(RULES[12],'colour rule')
ang=lambda i:math.degrees(math.atan2(H[1]-CC[i][60][1],CC[i][60][0]-H[0])+math.pi/2)%360
G=[[ang(i) for i in range(N) if FR[i].son==j] for j in range(len(R.kids))]; sep=[min(b)-max(a) for a,b in zip(G,G[1:])]; mins=min(sep) if sep else 0
if sep and mins<6: bad(RULES[13],[round(x,1) for x in sep])
for C,k0 in FILL:
    q=LineString(C[max(k0,14):])
    for m in meds+km+sonm:
        if q.distance(m.poly)<=0: bad(RULES[14],m.p.name)
REP=dict(tag=TAGL,people=len(A),leaflets=len(blades),father_plaques=len(km),violations={r:len(V.get(r,[])) for r in RULES},total=sum(map(len,V.values())),min_name_margin_mm=round(min(marg),2),min_letter_mm=round(min(b.em for b in blades)*ALIF,2),typical_letter_mm=round(float(np.median([b.em for b in blades]))*ALIF,2),min_plaque_letter_mm=round(min(m.em for m in km+meds)*ALIF,2),min_plaque_clear_mm=round(min(m.clear for m in km+meds+sonm),2),min_bare_stem_mm=round(min(near),1) if near else None,min_brothers_gap_mm=round(min(sib),1) if sib else None,min_stem_to_foreign_plaque_mm=round(min(clear),1),group_gap_deg=[round(x,1) for x in sep])
if __name__=='__main__':
    print(json.dumps(REP,ensure_ascii=False,indent=1)); [print('  !',r,':',v[:12]) for r,v in V.items()]; json.dump(REP,open(f'out/nakhla_check_{TAGL}.json','w'),ensure_ascii=False,indent=1); sys.exit(1 if V else 0)
