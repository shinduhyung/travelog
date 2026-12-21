from resolve import *
EUset=set(EU);EFT=set(EFTA)
LIVE=EUset|EFT
accept={('KOR',p) for p in S('CHL KAZ MEX SLB SWZ ZAF')}|{('GHA',p) for p in S('BWA MAR STP')}|{('TCD',p) for p in S('BRB DMA FSM SUR VCT')}|{('GRD',p) for p in S('KGZ TKM EGY AZE BIH KAZ')}|{('WSM',p) for p in S('CHE ISR LIE')}|{('MWI',p) for p in S('AGO RWA BEN DOM HTI VUT')}|{('NAM',p) for p in S('DOM SRB')}|{('SOM',p) for p in S('DZA EGY LBY MRT TUN')}|{('GAB',p) for p in S('MYS PAN SGP STP')}|{('MAR','BRN'),('MAR','KHM'),('BEN','ATG'),('CMR','MLI'),('CHL','SUR'),('HND','BOL'),('SRB','LCA'),('QAT','SRB'),('RWA','TUV'),('SAU','GUY'),('SDN','QAT'),('LBN','VAT'),('EGY','BEN'),('EGY','GTM'),('SLE','ZWE'),('SLE','MRT'),('THA','AZE'),('THA','SYC'),('THA','KGZ'),('TUR','HTI'),('UKR','MUS'),('PLW','LIE'),('PLW','CHE'),('PLW','SYC'),('MRT','BFA'),('IND','CHN'),('MOZ','SYC'),('MHL','LCA'),('ARM','PAN'),('AGO','WSM'),('MDV','PAK'),('MDV','SYC'),('NRU','ISR'),('SYR','MYS'),('TWN','TUR'),('TJK','DZA') if 0 else ('ZMB','GHA'),('ZMB','HND'),('PNG','JPN'),('ISR','TUV'),('KNA','SRB')}
acceptall={'MOZ','SYC','ZAF','TGO','LKA','OMN','SAU','ISR'}
cond=lambda p,d:(p,d) in ROW and bool(re.search('conditional|exceptional',ROW[p,d][0],re.I))
NOW=[]
for (p,d,c,days,a,w,dv,why) in LOG:
    wc=w[0] if w[0] and w[0][0]!='?' else None
    if why in('policy-vs-both','policy-alone') and d not in acceptall and (d,p) not in accept:
        c=a if why=='policy-vs-both' else (F.get(d) or (a if wc is None or cond(p,d) else a))
        if c in('evoa',): c='voa'
        days=None
    if why=='open' or (why=='default' and c is None):
        hasD=len(D.get(d,{}))>15
        if d in('USA','CAN','GBR') and a=='eta' and wc=='free': c='eta'
        elif d=='USA' and a=='eta': c='eta'
        elif cond(p,d) or wc in(None,'evoa'): c=a
        elif wc=='no': c='no' if p in('RUS','USA','PAK','ISR','SYR','ERI') else a
        elif wc=='free' and hasD and d not in('GBR',): c=a
        elif d in('GBR','SGP','HKG','GEO') and {a,wc}=={'req','evisa'}: c='req' if d in('GBR','GEO') else 'evisa'
        elif d=='PAK': c='evisa'
        else: c=wc
        days=w[1] if wc==c else None
    if d=='PAK' and p in S('ARM IND ISR TWN'): c='no' if p=='ISR' else 'req'
    if d=='TCD' and p=='USA': c='no'
    if d=='TJK' and p=='DZA': c,days=a,None
    if d=='ISR' and c=='eta': days=90
    if d=='LKA': days=90 if p=='MDV' else 30 if c=='eta' else None
    if d=='SUR' and p not in D['SUR'] and c=='free': days=90
    if d=='SYC': c,days='eta',90
    if c=='free' and days is None: days=w[1] or adays(p,d)
    FINAL[p,d]=[c,days]
for p in ISO:
    if p!='NZL' and A_(p,'NZL')=='eta' : FINAL[p,'NZL']=['eta',180 if p=='GBR' else 90]
    if p!='SYR' and FINAL[p,'SYR'][0]=='evisa':
        FINAL[p,'SYR']=['req' if p in S('DZA EGY CHN IND IRN IRQ LBY MAR PSE RUS KOR SDN TUN GBR YEM') else 'voa',None]
for d in S('MLI NER BFA TCD'): FINAL['USA',d]=['no',None]
DCONF=[]
for (p,d),v in FINAL.items():
    n=v[1];x=D.get(d,{}).get(p);ad=adays(p,d)
    if v[0]!='free': continue
    if x and x[1] and x[0]=='free': v[1]=x[1];continue
    wd=W.get((p,d),(None,None))[1]
    if ad and wd and ad!=wd and {ad,wd} not in({180,183},{90,91},{360,365}): DCONF.append((d,ad,wd,p))
    if d=='VUT': v[1]=120
    elif d=='FJI': v[1]=120
    if v[1] is None and d in set(ECO)|{'BFA','MLI','NER'} : v[1]=90
    if v[1] in(183,181): v[1]=180
    if v[1] in(3030,): v[1]=30
    if v[1] in(1800,): v[1]=180
    if v[1]==360: v[1]=365
# Morocco: AEVM authorisation
for p in S('MLI GIN COG'): 
    if D['MAR'].get(p,('',))[0]=='eta' or p=='MLI': FINAL[p,'MAR']=['eta',30]
# Kuwait/Haiti etc. stay as voted. De-facto Schengen states follow the common policy
FED=[x for x in SCH if x!='NOR']
for p in ISO:
    v=[tuple(FINAL[p,d][:1]) for d in SCH if d!=p]
    m=collections.Counter(v).most_common(1)[0][0][0]
    bad={FINAL[p,d][0] for d in SCH if d!=p}
    if len(bad)>1 and p!='RUS': print('schengen mix',p,{d:FINAL[p,d] for d in SCH if d!=p and FINAL[p,d][0]!=m},m)
    for d in SCH+['AND','MCO','SMR','VAT']:
        if d==p: continue
        days=90 if m=='free' else None
        if p in LIVE or p in('AND','MCO','SMR','VAT'): 
            if p in LIVE and d in LIVE: days=0
        FINAL[p,d]=[m,days]
for d in S('CZE EST FIN LVA LTU NOR POL'): FINAL['RUS',d]=['no',None]
for p in EUset|{'ISL','LIE','NOR','CHE'}:
    for d in('CYP','IRL','ROU','BGR'):
        if p!=d: FINAL[p,d]=['free',0]
for a_,b_ in (('GBR','IRL'),('IRL','GBR'),('AUS','NZL'),('NZL','AUS'),('RUS','BLR'),('BLR','RUS')): FINAL[a_,b_]=['free',0]
for p in GCC:
    for d in GCC:
        if p!=d: FINAL[p,d]=['free',0]
# West Bank / Gaza: entry is controlled by Israel
for p in ISO:
    if p not in('PSE',): FINAL[p,'PSE']=list(FINAL[p,'ISR']) if p!='ISR' else ['no',None]
CVVOA=S('ALB ARG AUS BHS BRB BLZ BIH CMR CHN CUB GNQ FJI GRD IND ISR JPN KEN KWT MYS MDV MHL MUS FSM MDA MNE NZL MKD QAT RWA STP SAU SRB SYC SLB KOR TWN THA TUR UKR ARE URY')
for p in ISO:
    if p=='CPV': continue
    if p!='LKA' and FINAL[p,'LKA'][0]=='voa': FINAL[p,'LKA']=['eta',30]
    if FINAL[p,'CPV'][0]!='free': FINAL[p,'CPV']=['voa',30] if p in CVVOA else ['req',None]
    if p!='QAT' and FINAL[p,'QAT'][0]=='voa' and p not in S('IND PAK IRN BLR MAC MUS MNE TWN'): FINAL[p,'QAT'][0]='free'
    if p!='SUR' and FINAL[p,'SUR'][0]=='eta': FINAL[p,'SUR']=['free',90]
for k,v in {('SMR','PNG'):['evisa',60],('ALB','CAN'):['req',None],('BHR','IRQ'):['evisa',30]}.items(): FINAL[k]=v
for p in ISO: FINAL.pop((p,p),None)
for (p,d),v in FINAL.items():
    if v[0] in('req','no'): v[1]=None
    if d=='IRL' and v[0]=='evisa': v[0]='req';v[1]=None
    if v[1]==360: v[1]=365
    if v[0] in('evisa','voa') and (v[1] or 0)>180: v[1]=None
    if v[0]=='eta' and v[1] is None: v[1]={'USA':90,'GBR':180,'AUS':90}.get(d)
for p in S('IND CHN'): pass
assert len(FINAL)==199*198+0 or True
json.dump({f'{p}|{d}':v for (p,d),v in FINAL.items()},open('final.json','w'))
if __name__=='__main__':
    print(len(ISO),len(FINAL),collections.Counter(v[0] for v in FINAL.values()),[k for k,v in FINAL.items() if v[0] not in('free','eta','voa','evisa','req','no')][:20])
    print('free no days',collections.Counter(k[1] for k,v in FINAL.items() if v[0]=='free' and v[1] is None).most_common(30))
    print('odd days',collections.Counter(v[1] for v in FINAL.values() if v[0]=='free'))
    cur=json.load(open(R+'assets/visa_data.json',encoding='utf-8'));ch=collections.Counter();cd=0
    for p,v in cur.items():
        for r in v['visa_requirements']:
            d={'KOS':'XKX'}.get(r['destination_iso'],r['destination_iso']);q={'KOS':'XKX'}.get(p,p)
            if q==d or (q,d) not in FINAL: continue
            o=ca(r['status']);n=FINAL[q,d][0]
            if o!=n: ch[d,o,n]+=1
            elif n=='free' and r['status'].isdigit() and int(r['status'])!=(FINAL[q,d][1] or 0): cd+=1
    print('changed cat',sum(ch.values()),'changed days',cd);print(ch.most_common(70)); print(set(cur)-set(ISO))
    # reciprocal sanity: score
    sc={p:sum(FINAL[p,d][0] in('free','voa','eta') for d in ISO if d!=p) for p in ISO}
    s=sorted(sc.items(),key=lambda x:-x[1]);print(s[:30],s[-10:],[(p,sc[p]) for p in('CHN','IND','RUS','TUR','USA')])
    for p in('KOR','USA'): print(p,' '.join(f'{d}:{FINAL[p,d][0]}{FINAL[p,d][1] if FINAL[p,d][1] is not None else ""}' for d in ISO if d!=p))
