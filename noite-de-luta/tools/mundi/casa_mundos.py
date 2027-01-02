# Segunda volta: os nomes que aparecem nos mundos em jogo e no código (ligas), fora da lista de dados.
# Passo 4. casa_mundos.py DIR MUNDOS: completa o atlas com os nomes que só aparecem em carreiras salvas (MUNDOS/*.json) e no código.
import json,re,glob,sys
AQUI=__import__('pathlib').Path(__file__).resolve().parent
D,MUNDOS=sys.argv[1:3]
src=open(AQUI/'casa_dados.py').read(); exec(src[:src.index("nat=json.load")].replace('AQUI=','_='))
R=str(__import__('pathlib').Path(__file__).resolve().parents[2])+'/'
at=json.load(open(R+'data/world/atlas.json')); C=at['cidades']
need={}
for f in glob.glob(MUNDOS+'/*.json'):
    def walk(o):
        if isinstance(o,dict):
            if isinstance(o.get('city'),str) and isinstance(o.get('nation'),str) and o['city'] and o['city'] not in C.get(o['nation'],{}): need[(o['city'],o['nation'])]=need.get((o['city'],o['nation']),0)+1
            for v in o.values(): walk(v)
        elif isinstance(o,list):
            for v in o: walk(v)
    walk(json.load(open(f)))
for p in glob.glob(R+'scripts/**/*.gd',recursive=True):
    s=open(p,encoding='utf-8').read()
    for c,n in re.findall(r'\["([^"\]]{3,30})", "([A-Z]{3})"[,\]]',s):
        if n in at['paises'] and c[0].isupper() and c not in C.get(n,{}): need.setdefault((c,n),0)
iso2=json.load(open(D+'/iso2.json')); iso2.update({'GBR':'GB','FRA':'FR','PSX':'PS','KOS':'XK','SSD':'SS','PRI':'PR'})
pop={}
g=json.load(open(D+'/gn/package/cities.json')); gb={}
for r in g: gb.setdefault((r['country'],norm(r['name'])),[]).append((float(r['lng']),float(r['lat'])))
s=open(R+'scripts/systems/pauta.gd',encoding='utf-8').read(); i=s.index('const CITY'); al=dict((b,a) for a,b in re.findall(r'"([^"]+)": "([^"]+)"',s[i:s.index('}',i)]))
s=open(R+'scripts/systems/trivia.gd',encoding='utf-8').read(); i=s.index('const TOWNS'); al.update((b,a) for a,b in re.findall(r'"([^"]+)": "([^"]+)"',s[i:s.index('}',i)]))
rev={v:k for k,v in al.items()}
H=json.load(open(AQUI/'hand3.json'))
ok=0;left=[]
for (c,n),k in sorted(need.items()):
    key=f'{c}|{n}'
    if key in H:
        if H[key]: C.setdefault(n,{})[c]=H[key]; ok+=1
        continue
    names=[c,al.get(c),rev.get(c)]+re.split(r' ?[/(,] ?',c)
    got=None
    for x in names:
        if not x: continue
        if x in C.get(n,{}): got=C[n][x]; break
        r=by.get((ISO.get(n,n),norm(x)))
        if r: got=[round(float(r['LONGITUDE']),2),round(float(r['LATITUDE']),2)]; break
    if not got:
        for x in names:
            v=gb.get((iso2.get(ISO.get(n,n),''),norm(x))) if x else None
            if v and (len(v)==1 or n not in('USA','RUS','CHN','BRA','MEX')): got=[round(v[0][0],2),round(v[0][1],2)]; break
    if got: C.setdefault(n,{})[c]=got; ok+=1
    else: left.append(f'{c}|{n}:{k}')
print(len(need),ok,len(left)); print(' ; '.join(left))
at['cidades']={n:dict(sorted(v.items())) for n,v in sorted(C.items())}
t=json.dumps(at,ensure_ascii=False,separators=(',',':')).replace('},"','},\n"').replace('{"ALB"','{\n"ALB"')
open(R+'data/world/atlas.json','w').write(t+'\n'); print(sum(len(v) for v in C.values()),len(t))
