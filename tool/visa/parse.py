import json,re,collections,sys,csv
sys.stdout.reconfigure(encoding='utf-8')
P=json.load(open('wiki/pages.json',encoding='utf-8'))
R='C:/Users/ahnlee123/Desktop/jidoapp/'
A={(r['Passport'],r['Destination']):r['Requirement'] for r in csv.DictReader(open('src/imorte.csv'))}
B={(r['Passport'],r['Destination']):r['Requirement'] for r in csv.DictReader(open('src/ilyankou.csv'))}
fix=lambda m:{tuple({'KOS':'XKX'}.get(x,x) for x in k):v for k,v in m.items()}
A=fix(A);B=fix(B)
ISO=sorted({k[0] for k in A})
g=json.load(open(R+'assets/custom.geo.json',encoding='utf-8'))
N={}
for f in g['features']:
    p=f['properties'];i=p.get('iso_a3_eh') or p.get('iso_a3')
    for k in('name','name_long','admin','name_en','formal_en','brk_name','sovereignt','geounit'):
        if p.get(k) and (k!='sovereignt'): N.setdefault(p[k].lower(),i)
N.update({k.lower():v for k,v in {
'United States':'USA','USA':'USA','Cape Verde':'CPV','Czech Republic':'CZE','Czechia':'CZE','Ivory Coast':'CIV',"Côte d'Ivoire":'CIV','Eswatini':'SWZ','Swaziland':'SWZ','Timor-Leste':'TLS','East Timor':'TLS','North Macedonia':'MKD','Macedonia':'MKD','Republic of the Congo':'COG','Congo':'COG','Congo, Republic of the':'COG','Democratic Republic of the Congo':'COD','DR Congo':'COD','São Tomé and Príncipe':'STP','Sao Tome and Principe':'STP','Micronesia':'FSM','Federated States of Micronesia':'FSM','Vatican City':'VAT','Holy See':'VAT','Palestine':'PSE','State of Palestine':'PSE','Bahamas':'BHS','The Bahamas':'BHS','Gambia':'GMB','The Gambia':'GMB','Hong Kong':'HKG','Macau':'MAC','Macao':'MAC','Taiwan':'TWN','South Korea':'KOR','North Korea':'PRK','Kosovo':'XKX','Myanmar':'MMR','Burma':'MMR','Turkey':'TUR','Türkiye':'TUR','Russia':'RUS','Syria':'SYR','Laos':'LAO','Vietnam':'VNM','Brunei':'BRN','Iran':'IRN','Moldova':'MDA','Bolivia':'BOL','Venezuela':'VEN','Tanzania':'TZA','Saint Kitts and Nevis':'KNA','Saint Lucia':'LCA','Saint Vincent and the Grenadines':'VCT','Antigua and Barbuda':'ATG','Trinidad and Tobago':'TTO','Serbia':'SRB','South Sudan':'SSD','Central African Republic':'CAF','Dominican Republic':'DOM','Equatorial Guinea':'GNQ','Solomon Islands':'SLB','Marshall Islands':'MHL','Guinea-Bissau':'GNB','China':'CHN',"People's Republic of China":'CHN','UAE':'ARE','United Arab Emirates':'ARE','UK':'GBR','United Kingdom':'GBR','Great Britain':'GBR','Ireland':'IRL','Republic of Ireland':'IRL','Netherlands':'NLD','Kingdom of the Netherlands':'NLD','France':'FRA','Denmark':'DNK','Kingdom of Denmark':'DNK','Tuvalu':'TUV','Georgia':'GEO','Georgia (country)':'GEO','New Zealand':'NZL','Bosnia and Herzegovina':'BIH','Norway':'NOR','Portugal':'PRT'}.items()})
dem={'Central African':'CAF','Chinese citizens of Hong Kong':'HKG','Chinese citizens of Macau':'MAC','Democratic Republic of the Congo':'COD','Republic of the Congo':'COG','East Timorese':'TLS','citizens of North Macedonia':'MKD','Dominica':'DMA','Dominican Republic':'DOM'}
dl="""Afghan AFG,Albanian ALB,Algerian DZA,Andorran AND,Angolan AGO,Antigua and Barbuda ATG,Argentine ARG,Armenian ARM,Australian AUS,Austrian AUT,Azerbaijani AZE,Bahamian BHS,Bahraini BHR,Bangladeshi BGD,Barbadian BRB,Belarusian BLR,Belgian BEL,Belizean BLZ,Beninese BEN,Bhutanese BTN,Bolivian BOL,Bosnia and Herzegovina BIH,Botswana BWA,Brazilian BRA,British GBR,Bruneian BRN,Bulgarian BGR,Burkinabe BFA,Burundian BDI,Cambodian KHM,Cameroonian CMR,Canadian CAN,Cape Verdean CPV,Chadian TCD,Chilean CHL,Chinese CHN,Colombian COL,Comorian COM,Costa Rican CRI,Croatian HRV,Cuban CUB,Cypriot CYP,Czech CZE,Danish DNK,Djiboutian DJI,Dutch NLD,Ecuadorian ECU,Egyptian EGY,Emirati ARE,Equatorial Guinean GNQ,Eritrean ERI,Estonian EST,Ethiopian ETH,Fijian FJI,Finnish FIN,French FRA,Gabonese GAB,Gambian GMB,Georgian GEO,German DEU,Ghanaian GHA,Greek GRC,Grenadian GRD,Guatemalan GTM,Guinea-Bissauan GNB,Guinean GIN,Guyanese GUY,Haitian HTI,Honduran HND,Hungarian HUN,Icelandic ISL,Indian IND,Indonesian IDN,Iranian IRN,Iraqi IRQ,Irish IRL,Israeli ISR,Italian ITA,Ivorian CIV,Jamaican JAM,Japanese JPN,Jordanian JOR,Kazakhstani KAZ,Kenyan KEN,Kiribati KIR,Kosovar XKX,Kuwaiti KWT,Kyrgyzstani KGZ,Laotian LAO,Latvian LVA,Lebanese LBN,Lesotho LSO,Liberian LBR,Libyan LBY,Liechtenstein LIE,Lithuanian LTU,Luxembourgish LUX,Malagasy MDG,Malawian MWI,Malaysian MYS,Maldivian MDV,Malian MLI,Maltese MLT,Marshall Islands MHL,Mauritanian MRT,Mauritian MUS,Mexican MEX,Micronesian FSM,Moldovan MDA,Mongolian MNG,Montenegrin MNE,Monégasque MCO,Moroccan MAR,Mozambican MOZ,Myanmar MMR,Namibian NAM,Nauruan NRU,Nepalese NPL,New Zealand NZL,Nicaraguan NIC,Nigerian NGA,Nigerien NER,North Korean PRK,Norwegian NOR,Omani OMN,Pakistani PAK,Palauan PLW,Palestinian PSE,Panamanian PAN,Papua New Guinean PNG,Paraguayan PRY,Peruvian PER,Philippine PHL,Polish POL,Portuguese PRT,Qatari QAT,Romanian ROU,Russian RUS,Rwandan RWA,Saint Kitts and Nevis KNA,Saint Lucian LCA,Saint Vincent and the Grenadines VCT,Salvadoran SLV,Sammarinese SMR,Samoan WSM,Santomean STP,Saudi SAU,Senegalese SEN,Serbian SRB,Seychellois SYC,Sierra Leonean SLE,Singapore SGP,Slovak SVK,Slovenian SVN,Solomon Islands SLB,Somali SOM,South African ZAF,South Korean KOR,South Sudanese SSD,Spanish ESP,Sri Lankan LKA,Sudanese SDN,Surinamese SUR,Swazi SWZ,Swedish SWE,Swiss CHE,Syrian SYR,Taiwanese TWN,Tajikistani TJK,Tanzanian TZA,Thai THA,Togolese TGO,Tongan TON,Trinidad and Tobago TTO,Tunisian TUN,Turkish TUR,Turkmenistani TKM,Tuvaluan TUV,Ugandan UGA,Ukrainian UKR,United States USA,Uruguayan URY,Uzbekistan UZB,Vanuatu VUT,Vatican VAT,Venezuelan VEN,Vietnamese VNM,Yemeni YEM,Zambian ZMB,Zimbabwean ZWE"""
for x in dl.split(','): n,i=x.rsplit(' ',1);dem[n]=i
def strip(s):
    s=re.sub(r'<ref[^>]*/>','',s);s=re.sub(r'<ref.*?</ref>','',s,flags=re.S);s=re.sub(r'<!--.*?-->','',s,flags=re.S)
    return s
def iso(n):
    n=re.sub(r'\s+',' ',n.replace('&nbsp;',' ')).strip().lower()
    return N.get(n) or N.get(re.sub('^the ','',n))
flagre=re.compile(r'\{\{\s*(?:flagu?|flagcountry|flagdeco|flag icon|flagicon|flagg\|[a-z]+|country data)\s*\|\s*([^|}]+)',re.I)
def rows(t):
    for tb in re.split(r'\n\{\|',strip(t))[1:]:
        for r in re.split(r'\n\|-+[^\n]*',tb): yield r
def cells(r):
    c=re.split(r'\n\s*[|!]|\|\||(?<=\}\})\s*\|\s*(?=\{\{(?:yes|no|free))',('\n'+r.strip()))
    return [x.strip() for x in c if x.strip() or 1][1:]
def cat(s):
    s=s.lower();s=re.sub(r'\[\[[^\]|]*\|','',s)
    if re.search('admission refused|entry refused|not allowed|prohibited|admission rest|not admitted|no admission|entry not|refused',s):return 'no'
    if re.search('easy visitor permit|visitor permit|arrival',s) and 'permit' in s and 'visa' not in s:return 'voa'
    if re.search('electronic border',s):return 'eta'
    if 'id card valid' in s:return 'free'
    if re.search('not required|visa.?free|freedom of movement|free movement|visa exempt|no visa|unlimited|right of abode',s):return 'free'
    if re.search(r'\beta\b|e-?ta\b|travel authori[sz]ation|esta|k-eta|entry permit|nzeta|electronic travel|tourist card|evisitor|travel registration|electronic authorization|pre-enrol|e-?ticket',s):
        return 'eta'
    v='arrival' in s;e=bool(re.search(r'e-?\s?visa|electronic visa|online|e-?voa|e-?visitor|e-?tourist',s))
    if e and v:return 'evoa'
    if v:return 'voa'
    if e:return 'evisa'
    if 'required' in s or 'visa' in s:return 'req'
    return '?'+s[:60]
def dur(s):
    s=re.sub(r'\{\{[^}|]*\|([^}]*)\}\}',r'\1',s).lower()
    m=re.search(r'(\d+)\s*(day|month|week|year)',s)
    if not m:return None
    n=int(m[1]);return n*{'day':1,'week':7,'month':30,'year':360}[m[2]]
W={};ROW={};pg={}
for n,i in dem.items():
    for t in(f'Visa requirements for {n} citizens',f'Visa requirements for {n}'):
        if t in P: pg[i]=t
for i,t in pg.items():
    for r in rows(P[t]['text']):
        m=flagre.search(r[:400])
        if not m: continue
        d=iso(m[1])
        if not d or (i,d) in W or d==i: continue
        c=cells(r)
        k=next((j for j,x in enumerate(c) if flagre.search(x)),0)
        if len(c)<=k+1: continue
        st=c[k+1]; ct=cat(st)
        if ct[0]=='?' and not re.search('electronic border|visitor permit|authorization|ease|pre-enrol|id card|travel banned',st,re.I): continue
        W[i,d]=(ct,dur(c[k+2]) if len(c)>k+2 else None)
        ROW[i,d]=(st,c[k+2] if len(c)>k+2 else '',' '.join(c[k+3:])[:1500])
def ca(v):
    if v.isdigit() or v=='visa free':return 'free'
    return {'visa required':'req','e-visa':'evisa','eta':'eta','visa on arrival':'voa','no admission':'no','-1':'self'}.get(v,v)
