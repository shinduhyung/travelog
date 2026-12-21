import json,re,sys,collections
import io,contextlib
with contextlib.redirect_stdout(io.TextIOWrapper(io.BytesIO(),encoding="utf-8")):
    import terr
from terr import FINAL,ISO,T,OUT,enc
from notes import N
sys.stdout.reconfigure(encoding='utf-8')
import os,time
def save(path,obj,**kw):
    open(path+'.new','w',encoding='utf-8',newline='\n').write(json.dumps(obj,ensure_ascii=False,**kw))
    for i in range(10):
        try: os.replace(path+'.new',path); return
        except OSError: time.sleep(1)
    raise SystemExit('locked '+path)
R='C:/Users/ahnlee123/Desktop/jidoapp/assets/'
old=json.load(open('visa_old.json',encoding='utf-8'))
k=lambda p:{'XKX':'KOS'}.get(p,p)
pp={}
for p in sorted(ISO):
    pp[k(p)]={'name':old.get(k(p),old.get(p))['passport_name'],'rules':{k(d):enc(FINAL[p,d]) for d in sorted(ISO) if d!=p}}
sml={k(d):'req' for d in sorted(ISO)}
sml.update(ETH='voa',DJI='voa',RWA='voa',UGA='evisa',SSD='evisa',KEN='eta:90')
pp['SML']={'name':'Somaliland','rules':sml}
for g in OUT.values():
    g['exceptions'].pop('SML',None)
OUT['SML']['exceptions']={'SML':'free:0'}
save(R+'visa_data.json',{'updated':'2026-12-21','passports':pp},separators=(',',':'))
save(R+'territory_rules.json',OUT,indent=1)
allp=set(ISO)|set(T); notes=collections.defaultdict(list); unused=[]
def st(p,d): return 'free' if p==d else (T[d][p][0] if d in T else FINAL[p,d][0])
for ds,s,t,o,e in N:
    for d in ds.split():
        assert d in allp,d
        o_,e_=o.split(),e.split(); bad=[x for x in o_+e_ if x not in ISO]; assert not bad,(d,bad)
        hit=[p for p in ISO if p!=d and st(p,d) in s.split() and (not o_ or p in o_) and p not in e_]
        if not hit: unused.append((d,s,t)); continue
        x={'for':s.split(),'text':t}
        if o_: x['only']=[k(i) for i in o_]
        if e_: x['except']=[k(i) for i in e_]
        notes[k(d)].append(x)
save(R+'visa_notes.json',{'updated':'2026-12-21','notes':dict(sorted(notes.items()))},indent=1)
print('notes',len({t for *_,t,_,_ in N}),'dest',len(notes)); print('unused',unused)
for d,s in (('CHN','free'),('KOR','free'),('TGO','free')): print(d,s,[p for p in ISO if p!=d and st(p,d)==s][:90])
sc={p:sum(FINAL[p,d][0] in('free','voa','eta') for d in ISO if d!=p) for p in ISO}; print(sorted(sc.items(),key=lambda x:-x[1])[:12])
