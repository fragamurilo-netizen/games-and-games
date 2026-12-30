import re,sys
for l in open(sys.argv[1]):
    if 'dobra=' not in l: continue
    d=dict(re.findall(r'(\w+)=(-?[\d.]+)',l)); print(l[:32],min(float(v) for k,v in d.items() if k.endswith('dobra')),'encaixe',d.get('vao'),'troca',d.get('troca'),'salto',d.get('salto'))
