import json,re,io,struct,numpy as np
from PIL import Image
G='/home/user/games-and-games/noite-de-luta/'
N=re.search(r'NATIONS := "([^"]+)"',open(G+'scripts/ui/components/nation_flag.gd').read()).group(1).split()
A=Image.open(G+'assets/ui/ranking/bandeiras.png').convert('RGB'); import os
I={f[:-4]:Image.open('png/'+f).convert('RGB') for f in sorted(os.listdir('png'))}
iso={c['code'] for c in json.load(open('package/country.json')) if c.get('iso')}|{'gb-eng','gb-sct','gb-wls','gb-nir','xk'}
K=[k for k in I if k in iso]; V=np.stack([np.array(I[k].resize((48,32),Image.LANCZOS),'f4') for k in K])
nat=json.load(open(G+'data/world/nations.json')); nat=nat.get('nations',nat)
names={c['code']:c['name'] for c in json.load(open('package/country.json'))}
M={};amb=[]
for i,c in enumerate(N):
    a=np.array(A.crop((104*(i%16)+4,72*(i//16)+4,104*(i%16)+100,72*(i//16)+68)).resize((48,32),Image.LANCZOS),'f4'); d=((V-a)**2).mean((1,2,3)); o=np.argsort(d)[:3]; M[c]=K[o[0]]
    if d[o[0]]>500 or d[o[1]]<d[o[0]]*1.6: amb.append((c,nat.get(c,{}).get('name'),[(names.get(K[j]),round(float(d[j]))) for j in o]))
json.dump(M,open('mapa.json','w'))
for x in amb: print(x)
print([c for c in nat if c not in N])
M.update(dict(AIA='ai',AND='ad',AUS='au',BOE='bq',CAY='ky',CHA='td',COK='ck',ECU='ec',FRA='fr',GLP='gp',GUF='gf',HON='hn',ISR='il',JOR='jo',KAZ='kz',KGZ='kg',LCA='lc',LES='ls',MEX='mx',NED='nl',NOR='no',SMN='mf',STP='st',SVK='sk',SVN='si',TJK='tj',TLS='tl',TPE='tw',USA='us',VGB='vg',VIN='vc',NCL='nc'))
a={x[0] for x in amb}
print('RESTO',' '.join(f"{c}={nat[c]['name']}:{names.get(M[c])};" for c in N if c not in a))
head={};blob=b''
for c in N:
    b=io.BytesIO(); I[M[c]].save(b,'WEBP',quality=82,method=6); head[c]=[len(blob),len(b.getvalue())]; blob+=b.getvalue()
h=json.dumps(head,separators=(',',':')).encode(); open(G+'data/world/bandeiras.bin','wb').write(b'CPB1'+struct.pack('<i',len(h))+h+blob); print(len(blob)//1024,'KB')
