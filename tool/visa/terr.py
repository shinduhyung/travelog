import json,re,sys,collections
sys.stdout.reconfigure(encoding='utf-8')
from final import FINAL,ISO,N,S
from pol import P,clean
import unicodedata
_N=N
class NN:
    def get(s,k,d=None): return _N.get(k) or _N.get(k.lower()) or d
    def __getitem__(s,k):
        v=s.get(k)
        if not v: print('!!',k)
        return v
N=NN()
EU=S('AUT BEL BGR HRV CYP CZE DNK EST FIN FRA DEU GRC HUN IRL ITA LVA LTU LUX MLT NLD POL PRT ROU SVK SVN ESP SWE')
EFTA=S('ISL LIE NOR CHE'); NORDIC=S('DNK FIN ISL NOR SWE')
bot=P['Visa policies of British Overseas Territories']['text']; tab=bot[bot.find('==Summary'):]
COL=['UK','GIB','BMU','TCA','CYM','VGB','AIA','MSR','SHN','FLK','PCN']
BOT={}
for line in tab.split('\n'):
    m=re.match(r'\|\{\{flag\|([^}|]+)[^}]*\}\}',line)
    if not m: continue
    cells=line.split('||')[1:]
    n=m.group(1).strip()
    v=[('y' if re.search(r'\{\{(yes|free)\|?(Yes|ETA)?\}?',c) and not 'yes2' in c else 'e' if 'eVisa' in c else 'n') for c in cells]
    if len(v)!=11: print('cols',n,len(v));continue
    ps=list(EU|EFTA) if n=='EU' else [N.get(n)]
    if ps==[None]: print('?',n);continue
    for p in ps:
        if n=='EU' and p in('HRV','IRL'): continue
        BOT[p]=dict(zip(COL,v))
print('BOT',len(BOT),[p for p in EU|EFTA|{'KOR','USA','GBR'} if p not in BOT])
fr=P['Visa policies of Overseas France']['text']; a=fr.find('===Short stays==='); b=fr.find('This exemption also applies',a)
FR={N[x.strip()] for x in re.findall(r'\*\{\{flag\|([^}|]+)\}\}',fr[a:b])}; print('FR',len(FR))
nl=clean(P['Visa policy of the Kingdom of the Netherlands in the Caribbean']['text']); m=re.search(r'EU All European Union member states ([A-Z ]+)',nl)
NLC=set(m.group(1).split())|EU|EFTA; NLC.discard('NLD'); print('NLC',len(NLC))
nz=clean(P['Visa policy of New Zealand']['text']); i=nz.find('visitor permit on arrival:',nz.find('===Niue')); NIU={x for x in re.findall(r'\b[A-Z]{3}\b',nz[i:nz.find('All other passport',i)]) if x in ISO}; print('NIU',len(NIU),sorted(NIU))
VWP={p for p in ISO if p!='USA' and FINAL[p,'USA'][0]=='eta'}; print('VWP',len(VWP))
GNMI=S('AUS BRN HKG JPN MYS NRU NZL PNG SGP KOR TWN GBR'); COFA=S('MHL FSM PLW')
T=collections.defaultdict(dict)
def f(p,d): return ['free',0] if p==d else list(FINAL[p,d])
for p in ISO:
    us=f(p,'USA')
    T['PRI'][p]=us;T['VIR'][p]=us
    for g in('GUM','MNP'): T[g][p]=['eta',45] if p in GNMI and us[0]!='eta' else us
    if p=='CHN': T['MNP'][p]=['eta',14]
    T['ASM'][p]=['free',0] if p=='USA' else ['eta',30] if p in VWP|COFA|{'CAN'} else ['eta',10] if p=='WSM' else ['req',None]
    for g in('GGY','IMN','JEY'): T[g][p]=['free',0] if p in('GBR','IRL') else f(p,'GBR')
    T['NFK'][p]=f(p,'AUS'); T['ESH'][p]=f(p,'MAR'); T['ALA'][p]=f(p,'FIN')
    s=f(p,'DNK')
    for g in('FRO','GRL'): T[g][p]=['free',0] if p in NORDIC else ['free',90] if s[0]=='free' else ['req',None]
    s=f(p,'ESP'); T['GIB'][p]=['free',0] if p in EU|EFTA|{'GBR'} else s
    T['COK'][p]=['free',90 if p in('NZL','AUS') else 31]
    T['NIU'][p]=['free',0] if p=='NZL' else ['free',30] if p in NIU else ['req',None]
    T['PCN'][p]=['free',14]; T['SML'][p]=['voa',None]
    for g,dys,oth in(('BMU',180,'req'),('TCA',90,'req'),('CYM',180,'req'),('VGB',30,'req'),('AIA',90,'evisa'),('MSR',180,'evisa'),('SHN',183,'evisa'),('FLK',30,'req')):
        c=BOT.get(p,{}).get(g,'e' if oth=='evisa' else 'n'); T[g][p]=['free',dys] if c=='y' else [oth,None]
    for g in('GUF','GLP','MTQ','MAF','BLM','SPM','MYT','REU','NCL','PYF','WLF'):
        v=['free',0] if p in EU|EFTA else ['free',90] if p in FR else ['req',None]
        if v[0]=='free' and p in('DMA','LCA') and g in('GUF','GLP','MTQ','MAF','BLM'): v=['free',15]
        if p=='BRA' and g=='GUF': v=['free',30]
        if p=='VEN' and g in('MAF','BLM'): v=['req',None]
        if p=='ECU' and g in('GUF','GLP','MTQ') or p=='MOZ' and g in('MYT','REU') or p=='ZAF' and g=='REU' or p in('FJI','PNG') and g in('NCL','PYF','WLF'): v=['free',90]
        T[g][p]=v
    for g in('ABW','CUW','SXM','BES'):
        v=['free',180] if p=='NLD' else ['free',90] if p in NLC else ['req',None]
        if p=='GUY' and g=='SXM' or p=='JAM' and g!='CUW': v=['req',None]
        T[g][p]=v
    for g in('ATA','ATF','HMD','IOT','SGS'): T[g][p]=['req',None]
enc=lambda v:v[0]+('' if v[1] is None else f':{v[1]}')
NAMES={k:v['name'] for k,v in json.load(open('C:/Users/ahnlee123/Desktop/jidoapp/assets/territory_rules.json.bak' if False else 'terr_old.json',encoding='utf-8')).items()}
NAMES.update(BMU='Bermuda',ATA='Antarctica',ATF='French Southern and Antarctic Lands',HMD='Heard Island and McDonald Islands',IOT='British Indian Ocean Territory',SGS='South Georgia and the South Sandwich Islands',GLP='Guadeloupe')
OUT={}
for g,r in sorted(T.items()):
    d=collections.Counter(enc(v) for v in r.values()).most_common(1)[0][0]
    OUT[g]={'name':NAMES[g],'default':d,'exceptions':{{'XKX':'KOS'}.get(p,p):enc(v) for p,v in sorted(r.items()) if enc(v)!=d}}
for p in('KOR','USA','GBR','IND','CHN','ZAF','BRA'): print(p,' '.join(f'{g}={enc(T[g][p])}' for g in sorted(T)))
for g in sorted(T): print(g,collections.Counter(enc(v) for v in T[g].values()).most_common(5))
json.dump(OUT,open('territory.json','w',encoding='utf-8'),ensure_ascii=False)
