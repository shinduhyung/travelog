from parse import *
EU='AUT BEL BGR HRV CYP CZE DNK EST FIN FRA DEU GRC HUN IRL ITA LVA LTU LUX MLT NLD POL PRT ROU SVK SVN ESP SWE'.split()
ECO='BEN CPV CIV GMB GHA GIN GNB LBR NGA SEN SLE TGO'.split()
GCC='BHR KWT OMN QAT SAU ARE'.split()
ASEAN='BRN KHM IDN LAO MYS MMR PHL SGP THA VNM TLS'.split()
AU='DZA AGO BEN BWA BFA BDI CMR CPV CAF TCD COM COG COD CIV DJI EGY GNQ ERI SWZ ETH GAB GMB GHA GIN GNB KEN LSO LBR LBY MDG MWI MLI MRT MUS MAR MOZ NAM NER NGA RWA STP SEN SYC SLE SOM ZAF SSD SDN TZA TGO TUN UGA ZMB ZWE'.split()
CARI='ATG BHS BRB BLZ DMA GRD GUY HTI JAM KNA LCA VCT SUR TTO'.split()
EFTA='ISL LIE NOR CHE'.split()
pname={'CHN':'mainland China','BHS':'the Bahamas','MDV':'the Maldives','PHL':'the Philippines','GBR':'the United Kingdom','ARE':'the United Arab Emirates','USA':'the United States','COG':'the Republic of the Congo','COD':'the Democratic Republic of the Congo','CAF':'the Central African Republic','COM':'the Comoros','GMB':'the Gambia','DOM':'the Dominican Republic','MHL':'the Marshall Islands','SMR':'San Marino'}
PG={}
for t in P:
    if t.startswith('Visa policy of '):
        n=t[15:];i=iso(n)
        if i: PG.setdefault(i,t)
for k,v in pname.items(): PG[k]='Visa policy of '+v
def heads(t):
    path=[];cur=[];out=[]
    for l in t.split('\n'):
        m=re.match(r'^(=+)\s*(.*?)\s*\1\s*$',l)
        if m:
            out.append((list(path),cur));cur=[]
            lv=len(m[1]);path=[p for p in path if p[0]<lv]+[(lv,m[2])]
        else: cur.append(l)
    out.append((path,cur));return out
def scat(path):
    h=' > '.join(x[1] for x in path).lower();l=path[-1][1].lower() if path else ''
    if re.search('future|substitute|conditional|diplomatic|non-ordinary|histor|statist|transit|map|sponsor|restrict|refused|crew|special|former|previous|yellow|required in advance|proposed|suspen|see also|reference|mandatory|visa free zone|hainan|group|arrivals|responses|reciprocity|agreement signed|apec|residen|minor|airline|cruise|work|youth|other|banned|cancelled|abolished|temporary protection|official|type',h) and not re.search('visa exemption program|other countries and territ',h): return None
    if re.search('travel auth|eta\\b|esta\\b|evisitor',l): return 'eta'
    if re.search('arrival',l) and re.search('e-?visa|electronic',l): return 'evoa'
    if re.search('arrival',l): return 'voa'
    if re.search('electronic visa|e-?visa|online visa',l): return 'evisa'
    if re.search('exempt|waiver|visa.?free|freedom|ordinary|not required|unilateral|schengen|annex',l):
        if re.search('arrival',h):return 'voa'
        return 'free'
    if re.search('travel auth',h): return 'eta'
    if re.search('arrival',h): return 'voa'
    if re.search('exempt',h): return 'free'
fl=re.compile(r'\{\{\s*(?:flagu?|flagcountry|flagg\|[^|]*)\s*\|\s*([^|}]+)',re.I)
def extract(d):
    t=strip(P[PG[d]]['text'])
    o={}
    for path,ls in heads(t):
        c=scat(path)
        if not c: continue
        dd=None;hm=re.search(r'(\d+)[ -](day|month)',path[-1][1]);skipt=False
        if hm: dd=int(hm[1])*(30 if hm[2]=='month' else 1)
        for l in ls:
            if re.search(r'date of visa changes|signed on|non-ordinary|diplomatic',l,re.I) and not fl.search(l): skipt=True;hold=l
            if skipt:
                if re.match(r'\s*\|\}',l): skipt=False
                continue
            q=re.sub(r"[*'!;|:{}]|style=\S+|\[\[|\]\]",' ',re.sub(r'<[^>]+>','',l)).strip()
            m=re.match(r'^[\w =";:%-]{0,40}?(\d+) (day|month|week|year)',q)
            if m and len(q)<75 and not fl.search(l): dd=int(m[1])*{'day':1,'month':30,'week':7,'year':360}[m[2]]
            elif re.match('(freedom of mov|indefinite|unlimited)',q,re.I) and len(q)<60: dd=0
            if not(l.strip()[:1] in '*|{' ) : continue
            S=[iso(x) for x in fl.findall(l)]
            low=l.lower()
            for key,g in(('european union member',EU),('ecowas member',ECO),('cooperation council',GCC),('gcc member',GCC),('asean member',ASEAN),('african union member',AU),('caricom member',CARI)):
                if key in re.sub(r'\[\[[^\]|]*\||\[\[|\]\]','',low):
                    ex=re.search(r'\(?except(?: for)? ([^)]*)',re.sub(r'\[\[[^\]|]*\||\[\[|\]\]','',l))
                    exs=[iso(x) for x in re.split(r',| and ',ex[1])] if ex else []
                    S+=[x for x in g if x not in exs]
            for s in S:
                if s and s!=d and s not in o: o[s]=(c,dd)
    return o
D={d:extract(d) for d in ISO if d in PG}
if __name__=='__main__':
    print('no policy page',[d for d in ISO if d not in PG])
    for d in D:
        c=collections.Counter(v[0] for v in D[d].values())
        # agreement with A and W
        ag=sum(1 for p,v in D[d].items() if (p,d) in W and (W[p,d][0]==v[0] or 'evoa' in(W[p,d][0],v[0])))
        aa=sum(1 for p,v in D[d].items() if (p,d) in A and ca(A[p,d])==v[0])
        print(d,dict(c),f'W{ag} A{aa}/{len(D[d])}',end=' ; ')
