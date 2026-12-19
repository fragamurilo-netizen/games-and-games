#!/usr/bin/env python3
"""Revisão incremental, offline e determinística. Nunca transforma legado em fato verificado.
python3 tools/catalogo_build.py [--check]
"""
import json,pathlib,unicodedata,sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
def read(path):return json.loads((ROOT/path).read_text())
def slug(s):return '-'.join(''.join(c for c in unicodedata.normalize('NFKD',s.lower()) if not unicodedata.combining(c)).replace("'",'').split())
src=read('tools/catalogo_real/revisados.json'); hist=read('data/world/historia_real.json'); roster=read('data/world/mundo_real.json'); ap=read('tools/historia_real/aposentadorias.json')
athletes={}; names={}
for key,r in hist['lendas'].items():
 k=slug(r['n']+' '+r['s']);names[k]=(r['nasc'][0],r['p'])
 assert k not in athletes, 'Homônimo no arquivo legado: exige ID separado '+k
 athletes[k]={'canonical_id':'legacy-history:'+key,'match_ids':{'history':[key],'ufcstats':[]},'name':r['n']+' '+r['s'],'born':r['nasc'][0],'nation':r['p'],'history_key':key,'legacy_archive':True,'status':'nao_revisado','sources':[],'bio':[],'events':[],'affiliations':[],'post_career':[],'verified':False}
for k,r in src['athletes'].items():
 assert k==slug(r['name']),k
 assert r['sources'] and all(s in src['sources'] for s in r['sources'])
 if k in athletes:
  assert athletes[k]['born']==r['born'] and athletes[k]['history_key'] in r['match_ids']['history'], 'União não autorizada por ID: '+k
 athletes.setdefault(k,{}).update(r,verified=True)
 for a in r['affiliations']:
  assert a['team'] in src['teams'] and a['sources'] and all(s in src['sources'] for s in a['sources'])
  assert a['kind'] in ['equipe','camp','academia_base','afiliada']
teams={slug(k):{'name':k,'aliases':[],'kind':'nao_revisado','nation':v['pais'],'city':v['cidade'],'verified':False,'sources':[],'bio':'Registro legado do jogo. Tipo, filiações e equipe atual ainda não revisados com fonte primária.'} for k,v in roster['academias'].items()}
for k,t in src['teams'].items():
 for alias in t['aliases']:
  teams.pop(slug(alias),None)
 teams[k]=t
catalog=set(athletes)
identity_refs={}
for k,a in athletes.items():
 for ns,ids in a['match_ids'].items():
  for external in ids:
   token=ns+':'+external
   assert token not in identity_refs, 'ID externo repetido '+token
   identity_refs[token]=k
assert len({a['canonical_id'] for a in athletes.values()})==len(athletes)
for path,field in [('data/world/mundo_real.json','categorias'),('data/world/elenco_regional.json','categorias')]:
 d=read(path)
 for rows in d[field].values():
  for r in rows:catalog.add(slug(str(r.get('nome',''))+' '+str(r.get('sobrenome',''))))
for path in ['data/world/perfis_ufc.json','data/world/perfis_ligas.json']:
 for k in read(path)['atletas']:catalog.add(k)
coverage={'catalog_identity_keys':len(catalog),'legacy_legends':len(hist['lendas']),'legacy_retirement_rows':len(ap['lendas'])+len(ap['novos']),'legacy_gyms':len(roster['academias']),'verified_athletes':len(src['athletes']),'verified_teams':len(src['teams']),'canonical_teams':len(teams),'unreviewed_catalog_keys':len(catalog-set(src['athletes'])),'warning':'Chaves normalizadas, não censo de pessoas: homônimos e divergências de grafia ainda exigem revisão. Legado não revisado não comprova aposentadoria.'}
doc={'schema':1,'checked_at':src['checked_at'],'scope':src['scope'],'coverage':coverage,'sources':src['sources'],'identity_refs':identity_refs,'memorial_keys':[k for k,a in athletes.items() if a.get('verified') and a.get('status')=='falecido'],'athletes':dict(sorted(athletes.items())),'teams':dict(sorted(teams.items()))}
text=json.dumps(doc,ensure_ascii=False,indent=2)+'\n';out=ROOT/'data/world/catalogo_verificado.json'
if '--check' in sys.argv:assert out.read_text()==text,'Catálogo desatualizado: execute tools/catalogo_build.py'
else:out.write_text(text)
print(json.dumps(coverage,ensure_ascii=False,indent=2))
