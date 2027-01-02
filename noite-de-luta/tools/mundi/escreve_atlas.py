# Passo 3. escreve_atlas.py DIR: escreve data/world/atlas.json.
import json,re,sys
AQUI=__import__('pathlib').Path(__file__).resolve().parent
D=sys.argv[1]
R=str(__import__('pathlib').Path(__file__).resolve().parents[2])+'/'
src=open(AQUI/'casa_dados.py').read(); i=src.index('ISO=dict'); j=src.index("split())",i)+8; exec(src[i:j])
h=json.load(open(D+'/hit.json')); nat=json.load(open(R+'data/world/nations.json'))['nations']; ne=json.load(open(D+'/ne_places.json'))
fix={('Hamilton','SCO'):(-4.04,55.78),('Bethel','USA'):(-73.41,41.37),('Avellaneda','ARG'):(-58.37,-34.66)}
out={}
for c,n,x,y in h:
    x,y=fix.get((c,n),(x,y)); out.setdefault(n,{})[c]=[x,y]
big={}
for r in ne:
    a=r['ADM0_A3']; p=float(r['POP_MAX'] or 0)
    if p>=big.get(a,(0,))[0]: big[a]=(p,round(float(r['LONGITUDE']),2),round(float(r['LATITUDE']),2))
hand={'GLP':(-61.55,16.25),'MTQ':(-61.07,14.61),'GUF':(-52.33,4.94),'TAH':(-149.57,-17.53),'ANT':(-61.85,17.12),'BOE':(-68.28,12.15),'SMN':(-63.08,18.07),'SMA':(-63.05,18.03),'MSR':(-62.21,16.79),'AIA':(-63.05,18.21),'TCA':(-71.14,21.46),'VGB':(-64.62,18.43),'GIB':(-5.35,36.14),'COK':(-159.78,-21.21),'ASA':(-170.70,-14.27),'NMI':(145.75,15.18),'GUM':(144.75,13.47),'PLE':(35.20,31.90),'WAL':(-3.18,51.48),'SCO':(-4.25,55.86),'NIR':(-5.93,54.60),'ENG':(-0.12,51.51),'HKG':(114.17,22.32),'MAC':(113.54,22.20),'NCL':(166.45,-22.27),'CUW':(-68.93,12.12),'ARU':(-70.03,12.52),'FRO':(-6.77,62.01),'CAY':(-81.38,19.29),'BER':(-64.78,32.29),'PUR':(-66.11,18.47),'VIR':(-64.93,18.34),'KOS':(21.17,42.66),'SSD':(31.60,4.85),'BAN':(90.41,23.81),'SAM':(-171.77,-13.83),'NCA':(-86.25,12.13)}
pais={};no=[]
for n,v in nat.items():
    cs=v.get('cities',[])
    if cs:
        b=max(cs,key=lambda c:c[1]); pais[n]=out[n][b[0]]
    elif n in hand: pais[n]=list(hand[n])
    elif ISO.get(n,n) in big: pais[n]=list(big[ISO.get(n,n)][1:])
    else: no.append(n)
print('sem',no,len(pais))
d={"_doc":"Onde fica cada cidade do jogo: [longitude, latitude]. 960 cidades saem da Natural Earth (domínio público) e as outras da GeoNames (CC BY 4.0) ou à mão; feito por tools/mundi/casa_cidades.py. Em `paises`, a cidade que vale para o país quando a cidade não está na lista.","cidades":{n:dict(sorted(v.items())) for n,v in sorted(out.items())},"paises":dict(sorted(pais.items()))}
s=json.dumps(d,ensure_ascii=False,separators=(',',':')).replace('},"','},\n"').replace('{"ALB"','{\n"ALB"')
open(R+'data/world/atlas.json','w').write(s+'\n'); print(len(s))
