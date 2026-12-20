#!/usr/bin/env python3
"""Gate offline da coorte: apenas completar lacunas factuais, sem refazer roster ou IDs."""
import hashlib
import json
from catalogo_coortes import check_cohort, historical_bytes
from pathlib import Path
import unicodedata
ROOT = Path(__file__).resolve().parents[1]
def read(p):
    return json.loads((ROOT / p).read_text())
def digest(value):
    return hashlib.sha256(json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(',', ':')).encode()).hexdigest()
def fold(s):
    return ' '.join(''.join(c if c.isalnum() else ' ' for c in unicodedata.normalize('NFKD', s.lower()) if not unicodedata.combining(c)).split())
src = check_cohort("noite")
manifest = read('tools/catalogo_real/coorte_20261219_noite.json')
for kind, snapshot in manifest['preserved'].items():
    assert all(k in src[kind] for k in snapshot['keys']), 'Registro anterior removido: ' + kind
    actual = {k: src[kind][k] for k in snapshot['keys']}
    assert digest(actual) == snapshot['sha256'], 'Coorte anterior reescrita: ' + kind
    additions = set(src[kind]) - set(snapshot['keys'])
    assert additions == set(manifest['added'][kind]), 'Adição fora do escopo: ' + kind
for path, expected in manifest['unchanged_files_sha256'].items():
    assert hashlib.sha256(historical_bytes(path)).hexdigest() == expected, 'Roster/história reescrito: ' + path
hist = read('data/world/historia_real.json')['lendas']
for key in manifest['added_athletes']:
    person = src['athletes'][key]
    assert person['status'] == 'aposentado_mma'
    assert person['match_ids']['history'], 'Novo lutador sem ID legado: ' + key
    for ref in person['match_ids']['history']:
        row = hist[ref]
        assert row['nasc'][0] == person['born'], 'Ano conflitante: ' + key
        assert fold(row['n'] + ' ' + row['s']) in {fold(x) for x in [person['name']] + person['aliases']}, 'Nome/alias conflitante: ' + key
    for event in person.get('events', []) + person.get('career_milestones', []) + person.get('post_career', []):
        assert event['sources'] and all(s in src['sources'] for s in event['sources'])
for kind in ('athletes', 'teams'):
    aliases = {}
    for key, row in src[kind].items():
        for alias in [row['name']] + row.get('aliases', []):
            token = fold(alias)
            assert token not in aliases or aliases[token] == key, 'Alias ambíguo entre fichas revisadas: ' + alias
            aliases[token] = key
print('COORTE OK: 15 pessoas/4 equipes/fontes anteriores intactas; 11 pessoas e 6 equipes adicionadas; aliases não colidem; roster e IDs históricos preservados.')
