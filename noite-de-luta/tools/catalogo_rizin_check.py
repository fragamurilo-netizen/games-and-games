"""Sixth factual cohort: no runtime roster/ID/save mutation or inferred homonym merge."""
from catalogo_coortes import check_cohort, historical_bytes
from pathlib import Path
import json,hashlib,unicodedata
R=Path(__file__).resolve().parents[1]
def read(p):return json.loads((R/p).read_text())
def digest(o):return hashlib.sha256(json.dumps(o,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode()).hexdigest()
def fold(s):return ' '.join(''.join(c if c.isalnum() else ' ' for c in unicodedata.normalize('NFKD',s.lower()) if not unicodedata.combining(c)).split())
src = check_cohort("rizin");m=read('tools/catalogo_real/coorte_20261219_rizin.json');h=read('data/world/historia_real.json')['lendas'];scout=read('data/world/scout.json')['athletes']
for category,old in m['preserved'].items():
 assert digest({k:src[category][k]for k in old['keys']})==old['sha256']
 assert set(src[category])-set(old['keys'])==set(m['added'][category])
for p,expected in m['unchanged_files_sha256'].items():assert hashlib.sha256(historical_bytes(p)).hexdigest()==expected,p
assert len(m['added']['athletes'])==3 and len(m['added']['teams'])==1
links,lookups=0,0
for k in m['added']['athletes']:
 a=src['athletes'][k];assert a['factual_only'] and a['status']=='aposentado_mma'
 assert all(s in src['sources']for s in a['sources'])
 if a['match_ids']['history']:
  links+=1;key=a['match_ids']['history'][0];r=h[key];assert r['nasc'][0]==a['born'] and fold(r['n']+' '+r['s'])==fold(a['name'])
 else:
  lookups+=1
  if k=='masanori-kanehara':
   assert a['archive_refs']==['scout:f3a078277b3b8ff4','regional:M66:14']
   assert scout['f3a078277b3b8ff4']['name']==a['name']
   assert str(scout['f3a078277b3b8ff4']['dob']).startswith('1982-11-19')
   assert scout['eda579d906cf0ca2']['name']=='Hiromitsu Kanehara'
   assert str(scout['eda579d906cf0ca2']['dob']).startswith('1970-')
   row=read('data/world/elenco_regional.json')['categorias']['M66'][14]
   assert row['nome']+' '+row['sobrenome']==a['name']
  else:assert k=='miyuu-yamamoto' and not a.get('archive_refs')
 for x in a['affiliations']:
  assert x['team'] in src['teams'] and x['observed_at']=='2026-12-19'
  assert x['kind']=='academia_base' and x['sources']
assert (links,lookups)==(1,2)
assert src['athletes']['miyuu-yamamoto']['status_at']=='2023-12-31'
assert src['athletes']['miyuu-yamamoto']['nation']=='CAN'
assert 'boxe' in src['athletes']['miyuu-yamamoto']['post_career'][0]['text']
for kind in ['athletes','teams']:
 seen={}
 for k,a in src[kind].items():
  for alias in a.get('aliases',[])+[a['name']]:
   token=fold(alias);assert token not in seen or seen[token]==k,(token,k);seen[token]=k
assert len(src['athletes'])==61 and len(src['teams'])==14
print('RIZIN CHECK OK: 3 fichas,1 identidade histórica,2 consultas,1 academia; 58 atletas e 13 academias anteriores preservados')
