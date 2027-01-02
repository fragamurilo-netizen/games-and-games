# Passo 2. casa_dados.py DIR: cruza as cidades dos dados do jogo com a Natural Earth e a GeoNames. Escreve DIR/hit.json.
import json,re,unicodedata,sys
AQUI=__import__('pathlib').Path(__file__).resolve().parent
D=sys.argv[1]
R=str(__import__('pathlib').Path(__file__).resolve().parents[2])+'/'
def norm(s): return re.sub(r'[^a-z0-9]','',unicodedata.normalize('NFKD',s.lower().replace('ł','l').replace('ø','o').replace('ı','i').replace('đ','d').replace('ß','ss')).encode('ascii','ignore').decode())
ISO=dict(l.split('=') for l in '''GER=DEU POR=PRT NED=NLD SUI=CHE CRO=HRV DEN=DNK GRE=GRC SVN=SVN URU=URY CHI=CHL PAR=PRY CRC=CRI HON=HND ENG=GBR SCO=GBR WAL=GBR NIR=GBR RSA=ZAF NGA=NGA ALG=DZA GUI=GIN BFA=BFA ANG=AGO ZIM=ZWE KSA=SAU UAE=ARE BUL=BGR LTU=LTU LVA=LVA KOS=KOS FRO=FRO TAN=TZA ZAM=ZMB BOT=BWA CTA=CAF CHA=TCD CGO=COG EQG=GNQ GAM=GMB LES=LSO LBY=LBY MAD=MDG MWI=MWI MTN=MRT MRI=MUS NIG=NER STP=STP SEY=SYC SOM=SOM SSD=SSD SDN=SDN TOG=TGO BHU=BTN BRU=BRN CAM=KHM TPE=TWN HKG=CHN MAC=CHN IDN=IDN KUW=KWT LBN=LBN MAS=MYS MDV=MDV MNG=MNG MYA=MMR NEP=NPL OMA=OMN PLE=PSX PHI=PHL SRI=LKA VIE=VNM FIJ=FJI SOL=SLB TAH=PYF VAN=VUT TGA=TON HAI=HTI TRI=TTO GUA=GTM PUR=PRI BER=BMU BRB=BRB SKN=KNA ESA=SLV SLV=SLV BAH=BHS VIR=VIR MSR=MSR VGB=VGB ANT=ATG ATG=ATG ARU=ABW GRN=GRD VIN=VCT BLZ=BLZ CUW=CUW GLP=FRA MTQ=FRA GUF=FRA NCL=NCL COD=COD'''.split())
ne=json.load(open(D+'/ne_places.json'))
by={}
for r in ne:
    for c in {r['ADM0_A3'],r['SOV_A3']}:
        for k in ('NAME','NAMEASCII','NAME_PT','NAME_EN','NAME_ES','NAME_DE','NAME_FR','NAMEALT'):
            for part in re.split(r'[|;,]',r[k]):
                if norm(part): 
                    o=by.get((c,norm(part)))
                    if o is None or float(r['POP_MAX'] or 0)>float(o['POP_MAX'] or 0): by[(c,norm(part))]=r
nat=json.load(open(R+'data/world/nations.json'))['nations']
want={}
def add(c,n,s):
    if c: want.setdefault((c,n),set()).add(s)
for n,v in nat.items():
    for c in v.get('cities',[]): add(c[0],n,'nation')
o=json.load(open(R+'data/world/competicoes_reais.json'))['orgs']
for v in o.values():
    for t in v.get('cidades',[]): add(t[0],t[1],'org')
s=open(R+'scripts/systems/calendar.gd',encoding='utf-8').read()
for m in re.findall(r'\[[\d.]+, "([^"]+)", "([A-Z]{3})"\]',s): add(m[0],m[1],'turne')
i=s.index('const CIDADES_EUA'); 
for c in re.findall(r'"([^"]+)"',s[i:s.index(']',i)]): add(c,'USA','turne')
add('Las Vegas','USA','turne')
a=json.load(open(R+'data/world/academias_reais.json'))['teams']
for k,t in a.items():
    if isinstance(t,dict) and t.get('city'): add(t['city'],t.get('nation',t.get('country','')),'academia')
m=json.load(open(R+'data/world/mundo_real.json'))['academias']
for k,t in m.items():
    if isinstance(t,dict) and t.get('cidade'): add(t['cidade'],t.get('nacao',t.get('pais','')),'mundo')
miss=[];hit={}
for (c,n),src in want.items():
    r=by.get((ISO.get(n,n),norm(c)))
    if r is None:
        for p in re.split(r'[/(,-]',c):
            r=r or by.get((ISO.get(n,n),norm(p)))
    if r: hit[(c,n)]=(round(float(r['LONGITUDE']),2),round(float(r['LATITUDE']),2))
    else: miss.append((c,n,sorted(src)))
print(len(want),len(hit),len(miss))
from collections import Counter
print(Counter(s for _,_,x in miss for s in x))
json.dump([[c,n,x] for c,n,x in miss],open(D+'/miss.json','w'),ensure_ascii=False)
json.dump([[c,n,*v] for (c,n),v in hit.items()],open(D+'/hit.json','w'),ensure_ascii=False)
print([f'{c}|{n}' for c,n,x in miss if 'nation' not in x][:150])
iso2=json.load(open(D+'/iso2.json')); iso2.update({'GBR':'GB','FRA':'FR','PSX':'PS','KOS':'XK','SSD':'SS','PRI':'PR','GUM':'GU','MTQ':'MQ'})
extra={'MTQ':'MQ','GUF':'GF','GLP':'GP','HKG':'HK','MAC':'MO','GUM':'GU','ASA':'AS','NMI':'MP','COK':'CK','AIA':'AI','SMA':'SX','SMN':'MF','BOE':'BQ','TCA':'TC','CAY':'KY','GIB':'GI','COM':'KM','DJI':'DJ','CPV':'CV','KOS':'XK','SUR':'SR','SMR':'SM','SYR':'SY','SRI':'LK'}
g=json.load(open(D+'/gn/package/cities.json'))
gb={}
for r in g: gb.setdefault((r['country'],norm(r['name'])),[]).append((float(r['lng']),float(r['lat'])))
ALT=json.load(open(AQUI/'alt.json'))
left=[]
for c,n,x in miss:
    a2=extra.get(n) or iso2.get(ISO.get(n,n),'')
    names=[c]+re.split(r' ?[/(,] ?',c)
    k=f'{c}|{n}'
    if k in ALT:
        v=ALT[k]
        if isinstance(v,list): hit[(c,n)]=tuple(v); continue
        names=[v]
    got=None
    for p in names:
        got=got or gb.get((a2,norm(p)))
    if got and len(got)==1: hit[(c,n)]=(round(got[0][0],2),round(got[0][1],2))
    elif got and 'nation' in x and n not in('USA','RUS','CHN','BRA','MEX'): hit[(c,n)]=(round(got[0][0],2),round(got[0][1],2))
    else: left.append((c,n,len(got or []),x))
print(len(hit),len(left)); print(' ; '.join(f'{c}|{n}:{k}' for c,n,k,x in left))
json.dump([[c,n,*v] for (c,n),v in sorted(hit.items(),key=lambda t:(t[0][1],t[0][0]))],open(D+'/hit.json','w'),ensure_ascii=False)
