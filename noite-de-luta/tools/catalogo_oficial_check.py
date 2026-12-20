"""Fourth bounded cohort: no changes to previous facts, roster, IDs, save logic."""
from catalogo_coortes import check_cohort, historical_bytes
from pathlib import Path
import json,hashlib,unicodedata
R=Path(__file__).resolve().parents[1]
def read(p):return json.loads((R/p).read_text())
def digest(o):return hashlib.sha256(json.dumps(o,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode()).hexdigest()
def fold(s):return ' '.join(''.join(c if c.isalnum() else ' ' for c in unicodedata.normalize('NFKD',s.lower()) if not unicodedata.combining(c)).split())
src = check_cohort("oficial");m=read('tools/catalogo_real/coorte_20261219_oficial.json');h=read('data/world/historia_real.json')['lendas'];scout=read('data/world/scout.json')['athletes']
for category,old in m['preserved'].items():
 assert digest({k:src[category][k]for k in old['keys']})==old['sha256']
 assert set(src[category])-set(old['keys'])==set(m['added'][category])
for p,expected in m['unchanged_files_sha256'].items():assert hashlib.sha256(historical_bytes(p)).hexdigest()==expected,p
assert len(m['added']['athletes'])==5 and len(m['added']['teams'])==2
links,lookups=0,0
for k in m['added']['athletes']:
 a=src['athletes'][k];assert a['factual_only'] and a['status']=='aposentado_mma'
 assert all(s in src['sources']for s in a['sources'])
 if a['match_ids']['history']:
  links+=1;key=a['match_ids']['history'][0];r=h[key];assert r['nasc'][0]==a['born'] and fold(r['n']+' '+r['s'])==fold(a['name'])
 else:
  lookups+=1;assert a['archive_refs']==['scout:523fa774700d7d3f'];assert scout['523fa774700d7d3f']['name']==a['name']
 for x in a['affiliations']:
  assert x['team'] in src['teams'] and x['observed_at']=='2026-12-19'
  assert x['kind']=='academia_base' and x['sources']
assert (links,lookups)==(4,1)
for kind in ['athletes','teams']:
 seen={}
 for k,a in src[kind].items():
  for alias in a.get('aliases',[])+[a['name']]:
   token=fold(alias);assert token not in seen or seen[token]==k,(token,k);seen[token]=k
assert set(m['exclusions'])=={'benson-henderson','jim-miller'}
assert not set(m['exclusions']) & src['athletes'].keys()
for key in ['matt-brown','uriah-hall']:assert src['athletes'][key]['status_date_basis']=='observacao_do_perfil'
assert len(src['athletes'])==54 and len(src['teams'])==12
print('COORTE OFICIAL OK: 5 lacunas factuais, 4 IDs históricos, 1 Scout, 2 academias; 49 fichas e 10 academias anteriores intactas; nenhum Fighter/Team/save reescrito.')
