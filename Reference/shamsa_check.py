"""Proof of descent for الشمسة, read from the drawn shapes themselves and not from the family table:
every connected piece of connector line may touch one father's cell and that man's own children, all of them, and nobody else. Also: every name inside its own cell, no name on a line, no names touching."""
import json; from art_shamsa import *
from shapely.ops import unary_union; from shapely.strtree import STRtree
def run_check():
    P_('text'); cells={p:geo(q) for p,q in CELL.items()}; assert len(cells)==len(A),(len(cells),len(A)); ppl=list(cells); tree_=STRtree([cells[p] for p in ppl])
    pieces=unary_union([geo(q).buffer(.02) for _,q in STROKES]); pieces=list(pieces.geoms) if hasattr(pieces,'geoms') else [pieces]; bad=[]; found={}; pairs=0
    for g in pieces:
        T=[ppl[i] for i in tree_.query(g) if cells[ppl[i]].intersects(g)]
        F_=[p for p in T if all(q is p or q.parent is p for q in T)]
        if len(F_)!=1 or len(T)<2: bad.append(('piece touches',[(t.name,t.gen,t.id) for t in T])); continue
        found.setdefault(F_[0],set()).update(q for q in T if q is not F_[0]); pairs+=len(T)-1
    for p in A:
        want=set(p.kids); have=found.get(p,set())
        if want!=have: bad.append(('children',p.name,p.gen,'missing',[q.name for q in want-have],'extra',[q.name for q in have-want]))
    # only radial lines and arcs of the circle
    names=[(p,geo(q)) for p,q in TXT if p is not None]; lines=unary_union([geo(q) for _,q in STROKES]); out_=[];low=(9,'')
    for p,g in names:
        c=geo(INNER[p]) if p in INNER else cells[p]       # inside the fine inner line, not only inside the plate
        if g.difference(c).area>1e-3: out_.append(p.name)
        d=g.distance(c.exterior); low=min(low,(round(d,2),p.name,p.gen))
    on_line=[p.name for p,g in names if g.intersects(lines)]
    N=[g for _,g in names]; t=STRtree(N); touch=sum(1 for i,g in enumerate(N) for j in t.query(g) if j>i and g.intersects(N[j]) and names[i][0] is not names[j][0])
    cc=[cells[p] for p in ppl]; over=[(ppl[i].name,ppl[j].name) for i,g in enumerate(cc) for j in tree_.query(g) if j>i and g.intersection(cc[j]).area>.01]
    al=[(round((G_.bounds[3]-G_.bounds[1]) if False else 0,2)) for G_ in ()]
    ems=sorted((FIT[p][0]*(-ink('ا',FN).top() if not TRK else .9),p.name,p.gen) for p in FIT)
    r=dict(artwork='الشمسة'+(' (tr)' if TRK else ''),people=len(A),fathers=sum(1 for p in A if p.kids),connector_pieces=len(pieces),father_child_joins=pairs,expected_joins=len(A)-1,violations=len(bad),names_outside_cell=out_,names_on_a_line=on_line,names_touching=touch,cells_overlapping=over,closest_name_to_rim_mm=low[0],closest_name=low[1:],smallest_alif_mm=round(ems[0][0],2),smallest=ems[0][1],median_alif_mm=round(ems[len(ems)//2][0],2))
    json.dump(r,open(f"out/shamsa{TAG}.json",'w'),ensure_ascii=False,indent=1); print(json.dumps(r,ensure_ascii=False,indent=1)); [print('BAD',b) for b in bad[:20]]; return r
if __name__=='__main__': r=run_check(); sys.exit(1 if r['violations'] or r['names_outside_cell'] or r['names_on_a_line'] or r['names_touching'] or r['cells_overlapping'] else 0)
