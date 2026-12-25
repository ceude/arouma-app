"""export_ref.py <art> : request + placement of the reference engine as JSON -> refjson/<art><tag>.request.json, refjson/<art><tag>.layout.json   (LANG_ART=tr, FAM_N=35, LAY=... as usual)"""
import sys,os,json,pickle; sys.setrecursionlimit(5000); from parts import *;
art=sys.argv[1]; T=('_tr' if TRK else '')+(f"_f{os.environ['FAM_N']}" if os.environ.get('FAM_N') else '')
f=os.environ.get('LAY') or art+('_tr' if TRK else ''); tree=art in('mahtut','layl','najd','mural')
R,A=family(); can=br=None
if tree and os.path.exists(f'{S}/art/{f}.pkl'): R,A,can,br=pickle.load(open(f'{S}/art/{f}.pkl','rb'))
def j(p): return dict(id=p.id,name=p.name,sex=p.sex,late=bool(p.late),kids=[j(k) for k in p.kids])
KIND={'mahtut':'gold','layl':'ivory','najd':'white','mural':'gold','nakhla':'gold','shamsa':'gold','sadu':'gold'}[art]
w=dict(art=art,script='latn' if TRK else 'arab',title='Çınar Ailesi' if TRK else 'آل وارف',founder=ROOT,founder_note='رحمه الله',dua=DUA,verse='',verse_source='',count=COUNT,late_line=late_line(KIND),guide_line='',off=[],seed=0)
json.dump(dict(family=j(R),wishes=w),open(f'refjson/{art}{T}.request.json','w'),ensure_ascii=False)
if can is not None: json.dump(dict(canopy=[[float(a),float(b)] for a,b in can.P],trunk=R.meta.get('tk'),scale=R.meta.get('sc'),people=[dict(id=p.id,kind=p.meta.get('kind','none') if p is not R else 'none',x=float(p.x),y=float(p.y),r=float(getattr(p,'r',0) or 0),ang=float(getattr(p,'ang',0) or 0),**{k:float(p.meta[k]) for k in('w','mem','L','W','em','w8') if k in p.meta}) for p in A]),open(f'refjson/{art}{T}.layout.json','w'))
print(art+T,len(A),'names')
