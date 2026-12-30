import json,hashlib
P=json.load(open('prod/pessoas.json')); H=json.load(open('prod/cabelos.json')); V=json.load(open('/home/user/games-and-games/noite-de-luta/data/retratos/rostos.json'))['pessoas']
S=lambda s:int(hashlib.md5(s.encode()).hexdigest()[:7],16)
hom=[dict(id=x['id'],semente=x['semente']) for x in P if not x['fem']]; mul=[dict(id=x['id'],semente=x['semente']) for x in P if x['fem']]
novos=[]; 
for k in range(max(len(hom),len(mul))):
    novos+=hom[k:k+1]
    if k%2==0: novos+=mul[k//2:k//2+1]
novos+= [m for m in mul if m not in novos]
cab=[dict(id=h['id'],ref=[f"/opt/w/prod/img/{h['base']}.png"],semente=S(h['id'])) for h in H]
hm=[c for c in cab if c['id'][1]=='m']; hw=[c for c in cab if c['id'][1]=='w']; cabs=[]
for k in range(72): cabs+=hm[k*29%72:k*29%72+1]; cabs+= hw[(k//2)*13%40:(k//2)*13%40+1] if k%2==0 else []
ids={c['id'] for c in cabs}; cabs+=[c for c in cab if c['id'] not in ids]
velho=[dict(id=f"v{i:03d}",emb="careca_f" if p['fem'] else "careca_m",ref=[f"/opt/w/velhos/todo_{i:03d}.png"],semente=1000+i) for i,p in enumerate(V)]
import collections
ordem=[]; g=collections.defaultdict(list)
for k,v in enumerate(velho): ordem.append(v)
X=[l['id'] for l in json.load(open('prod/expr.json'))]
bases=json.load(open('prod/bases_expr.json')) if __import__('os').path.exists('prod/bases_expr.json') else []
ex=[dict(id=f"x_{b}_{e}",emb=e,ref=[f"/opt/w/prod/img/{b}.png"],semente=S(b)) for b in bases for e in X]
fila=novos[:30]+cabs[:14]+novos[30:]+cabs[14:60]+ex+ordem[:60]+cabs[60:]+ordem[60:]
json.dump(fila,open('prod/fila.json','w')); print(len(fila),len({f['id'] for f in fila}))
