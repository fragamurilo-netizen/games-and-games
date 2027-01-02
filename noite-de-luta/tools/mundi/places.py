# Passo 1. places.py ne_10m_populated_places.dbf DIR/ne_places.json : as cidades da Natural Earth em JSON
import sys,struct,json,re,unicodedata
def dbf(path):
    b=open(path,'rb').read(); n,h,r=struct.unpack('<IHH',b[4:12]); f=[];p=32
    while b[p]!=13:
        f.append((b[p:p+11].split(b'\0')[0].decode(),b[p+16])); p+=32
    for i in range(n):
        q=h+i*r+1; row={}
        for nm,l in f: row[nm]=b[q:q+l].decode('utf-8','replace').strip(); q+=l
        yield row
def norm(s): return re.sub(r'[^a-z0-9]','',unicodedata.normalize('NFKD',s.lower()).encode('ascii','ignore').decode())
ne=list(dbf(sys.argv[1])); print(len(ne), list(ne[0].keys())[:12], [k for k in ne[0] if 'PT' in k or 'A3' in k][:12])
json.dump([{k:r.get(k,'') for k in ('NAME','NAMEASCII','NAMEALT','NAME_PT','NAME_EN','NAME_ES','NAME_DE','NAME_FR','ADM0_A3','SOV_A3','LATITUDE','LONGITUDE','POP_MAX')} for r in ne],open(sys.argv[2],'w'),ensure_ascii=False)
