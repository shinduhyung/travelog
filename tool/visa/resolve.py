from policy import *
S=lambda s:set(s.split())
F={}   # default category for passports not listed on the destination's policy page
for d in 'AFG CIV GHA DJI ISR GUY PNG QAT IRN VEN IDN AGO TTO KNA TCD VUT CUB NAM NIC ARE FJI SRB KAZ BOL MDA SLE IRQ SOM SLB THA MRT TGO GIN GNQ CMR BWA UGA SSD ZMB BEN COD LBY GAB AUS STP ZWE'.split(): F[d]='evisa'
for d in 'OMN KOR LSO SLV CPV TKM NZL GMB ZAF COG SWZ CAF MLI NER DZA SDN YEM PRK ERI HND GTM CRI JAM BGD'.split(): F[d]='req'
for d in 'RWA SYR COM TUV TLS MDG BDI GNB KHM WSM MDV'.split(): F[d]='voa'
F['MOZ']='voa';F['KEN']='eta';F['SUR']='free';F['SYC']='eta';F['LKA']='eta';F['MWI']='voa'
# named exceptions read from the policy pages / official notices
X={}
def ex(d,c,s):
    for p in S(s): X[p,d]=c
ex('LKA','req','CMR GHA CIV XKX NGA PRK SYR TWN')
ex('ISR','req','IRN IRQ LBN PSE SYR')
ex('IRN','req','AFG BGD CAN COL JOR PAK SOM GBR USA');ex('IRN','voa','LBN');ex('IRN','no','ISR')
ex('IDN','req','AFG ISR LBR NGA PRK SOM')
ex('CUB','req','AFG BGD CMR ERI ETH GHA GIN HTI IRQ KEN NPL NGA PAK PHL SLE SOM LKA SYR UZB YEM')
ex('KAZ','req','AFG CPV COD GNQ IRQ JOR LBY PAK PSE SLB SOM SSD SDN SYR TWN TLS YEM');ex('KAZ','no','XKX')
ex('BOL','req','AFG AGO BTN KHM TCD COG COD IDN IRQ LAO LBY NGA PRK PAK RWA SOM SDN SYR TLS YEM')
ex('MOZ','req','BGD ETH NPL NGA PAK SOM');ex('MOZ','evisa','ERI IND LKA')
ex('MWI','evisa','AFG DZA BGD BFA BDI CMR CAF TCD CHN COD DJI EGY ERI ETH IND IRN IRQ KAZ XKX LBN LBR LBY MLI MRT MAR NPL NER NGA OMN PAK PSE QAT RUS SEN SRB SOM SSD LKA SDN SYR TJK TGO TUN TUR TKM UKR UZB YEM')
ex('LBR','req','BEL CMR CHN COD EGY ETH FRA DEU ITA JPN KWT MAR QAT SAU ZAF GBR USA')
for p in ISO:
    if p not in D['LBR'] and (p,'LBR') not in X: X[p,'LBR']='evisa'
ex('SUR','no','HTI');ex('SUR','evisa','DOM')
ex('SAU','eta','GBR');ex('SAU','evisa','BGD EGY IND IDN JOR PAK')
ex('TTO','voa','AUS NZL PHL');ex('GMB','voa','USA');ex('GHA','voa','ARE')
ex('OMN','evisa','AZE BTN CRI CUB SLV GTM HND IND KGZ LAO MDV MEX MAR NIC PAN PER TJK TKM VNM')
ex('VEN','free','PAN')
ex('MDV','no','ISR');ex('MDV','free','')
FULL='AFG BFA TCD COG GNQ ERI HTI IRN LAO LBY MLI MMR NER PSE SLE SOM SSD SDN SYR YEM'
PART='AGO ATG BEN BDI CUB DMA GAB GMB CIV MWI MRT NGA SEN TZA TGO TON VEN ZMB ZWE'
ex('USA','no',FULL+' '+PART)
SCH='AUT BEL BGR CHE CZE DEU DNK ESP EST FIN FRA GRC HRV HUN ISL ITA LIE LTU LUX LVA MLT NLD NOR POL PRT ROU SVK SVN SWE'.split()
DST=[d for d in ISO]
def norm(c): return c
FINAL={};LOG=[]
def A_(p,d): return ca(A[p,d])
def adays(p,d):
    v=A.get((p,d));return int(v) if v and v.isdigit() else None
for d in DST:
    for p in ISO:
        if p==d: continue
        a=A_(p,d);w=W.get((p,d),(None,None));dv=D.get(d,{}).get(p)
        wc=w[0] if w[0] and w[0][0]!='?' else None
        why=''
        if d=='ISR' and dv: dv=('eta' if dv[0]=='free' else dv[0],90)
        if d in('GBR','CAN','NZL','USA') : dv=None   # multi-scheme pages: handled by votes
        if d=='SYC': dv=('eta',90)
        if d=='KOR' and dv and p=='GBR': dv=('free',90)
        if d=='IND' : pass
        if (p,d) in X: c,why=X[p,d],'policy-exception'
        elif dv:
            c=dv[0]
            if c=='evoa': c='voa'
            votes=[x for x in (a,wc) if x]
            if votes and all(x!=c and not(x=='evoa' and c in('voa','evisa')) for x in votes):
                why='policy-alone'
            else: why='majority'
            if len(votes)==2 and votes[0]==votes[1] and votes[0]!=c: why='policy-vs-both'
        elif wc and (wc==a or(wc=='evoa' and a in('voa','evisa'))): c,why=a,'both'
        elif d in F: c,why=F[d],'default'
        elif wc is None: c,why=a,'index-only'
        else: c,why=None,'open'
        days=(dv[1] if dv and dv[1] else None) or (w[1] if wc==c else None)
        if c=='free' and not days: days=adays(p,d)
        if c=='free' and dv and dv[1]==0: days=0
        FINAL[p,d]=[c,days];
        LOG.append((p,d,c,days,a,w,dv,why))
if __name__=='__main__':
    print(collections.Counter(x[7] for x in LOG))
    for k in('policy-vs-both','policy-alone','open','index-only'):
        g=collections.defaultdict(list)
        for p,d,c,n,a,w,dv,why in LOG:
            if why==k: g[d,a,w[0],dv and dv[0]].append(p)
        print('=====',k);print(' ; '.join(f'{x[0]} idx={x[1]} wiki={x[2]} pol={x[3]}: {" ".join(v[:45])}' for x,v in sorted(g.items(),key=lambda z:str(z[0]))))
    # defaults that contradict both
    g=collections.Counter()
    for p,d,c,n,a,w,dv,why in LOG:
        if why=='default' and c not in(a,w[0]): g[d,a,w[0],c]+=1
    print('default contradicts',g)
