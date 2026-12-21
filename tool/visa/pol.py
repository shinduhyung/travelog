from parse import *
def clean(s):
    s=strip(s)
    s=re.sub(r'\[\[(?:File|Image):(?:[^\[\]]|\[\[[^\]]*\]\])*\]\]','',s,flags=re.S)
    s=re.sub(r'\{\{flag[a-z ]*\|([^}|]+)[^}]*\}\}',lambda m:iso(m[1]) or m[1],s,flags=re.I)
    s=re.sub(r'\{\{(?:legend|yes2?|no2?|free|partial|sort|nowrap)\|([^{}]*)\}\}',r'\1',s,flags=re.I)
    for _ in range(4): s=re.sub(r'\{\{[^{}]*\}\}','',s)
    s=re.sub(r'\[\[(?:[^\]|]*\|)?([^\]]*)\]\]',r'\1',s);s=re.sub(r"''+|<[^>]+>|\[https?:\S+ ?|\]",'',s)
    s=re.sub(r'(style|class|width|valign|align|colspan|rowspan|data-sort[a-z-]*|cellpadding|cellspacing|scope)\s*=\s*("[^"]*"|\S+)','',s)
    s=re.sub(r'\n[ \t]*[|!{}*\-\s]+','\n',s);s=re.sub(r'\n+','\n',s)
    # join iso lines
    s=re.sub(r'\n(?=[A-Z]{3}\b)',' ',s)
    return s
def skip(s):
    # drop irrelevant sections
    parts=re.split(r'\n(?=={2,4}[^=])',s);o=[];drop=0
    for p in parts:
        m=re.match(r'(=+)\s*(.*?)\s*=+',p)
        if m:
            l=len(m[1])
            if drop and l>drop: continue
            drop=0
            if re.search('map|statistic|histor|non-ordinary|diplomatic|see also|reference|external|note|gallery|transit|visitor arrival|types of|special passport|official',m[2],re.I): drop=l;continue
        o.append(p)
    return '\n'.join(o)
if __name__=='__main__':
    lim=int(sys.argv[1])
    for n in sys.argv[2:]:
        t='Visa policy of '+n; p=P[t]
        x=skip(clean(p['text']))
        print('#####',n,p['ts'][:10],len(x));print(x[:lim])
