"""Fourth bounded cohort: no changes to previous facts, roster, IDs, save logic."""
from catalogo_coortes import check_cohort, historical_bytes
from pathlib import Path
import json,hashlib,unicodedata
R=Path(__file__).resolve().parents[1]
def read(p):return json.loads((R/p).read_text())
def digest(o):return hashlib.sha256(json.dumps(o,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode()).hexdigest()
def fold(s):return ' '.join(''.join(c if c.isalnum() else ' ' for c in unicodedata.normalize('NFKD',s.lower()) if not unicodedata.combining(c)).split())
src = check_cohort("veteranos");m=read('tools/catalogo_real/coorte_20261219_veteranos.json');h=read('data/world/historia_real.json')['lendas'];scout=read('data/world/scout.json')['athletes']
for category,old in m['preserved'].items():
 assert digest({k:src[category][k]for k in old['keys']})==old['sha256']
 assert set(src[category])-set(old['keys'])==set(m['added'][category])
for p,expected in m['unchanged_files_sha256'].items():assert hashlib.sha256(historical_bytes(p)).hexdigest()==expected,p
assert len(m['added']['athletes'])==4 and len(m['added']['teams'])==1
links,lookups=0,0
for k in m['added']['athletes']:
 a=src['athletes'][k];assert a['factual_only'] and a['status']=='aposentado_mma'
 assert all(s in src['sources']for s in a['sources'])
 if a['match_ids']['history']:
  links+=1;key=a['match_ids']['history'][0];r=h[key];assert r['nasc'][0]==a['born'] and fold(r['n']+' '+r['s'])==fold(a['name'])
 else:
  lookups+=1;assert a['archive_refs']==['scout:179f1948dc234f1f'];assert scout['179f1948dc234f1f']['name']==a['name']
 for x in a['affiliations']:
  assert x['team'] in src['teams'] and x['observed_at']=='2026-12-19'
  assert x['kind']=='academia_base' and x['sources']
assert (links,lookups)==(3,1)
for kind in ['athletes','teams']:
 seen={}
 for k,a in src[kind].items():
  for alias in a.get('aliases',[])+[a['name']]:
   token=fold(alias);assert token not in seen or seen[token]==k,(token,k);seen[token]=k
assert len(src['athletes'])==58 and len(src['teams'])==13
print('VETERANOS CHECK OK: 4 fichas,3 identidades,1 Scout,1 academia; base preservada')
