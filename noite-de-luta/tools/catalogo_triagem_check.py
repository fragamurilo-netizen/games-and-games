#!/usr/bin/env python3
"""Verifies each claim about the bounded third cohort without network or name merging."""

import hashlib

from catalogo_audit import classify_inputs, fold
from catalogo_coortes import check_cohort, digest, historical, historical_bytes, read


src = check_cohort("triagem")
man = read("tools/catalogo_real/coorte_20261219_triagem.json")
tri = read("tools/catalogo_real/triagem_20261219.json")
records, groups, baseline, aliases = classify_inputs(historical)
assert (len(records), len(groups), len(baseline), len(aliases)) == (3007, 2076, 886, 10)
assert len(man["preserved"]["athletes"]["keys"]) == 26
assert len(man["preserved"]["teams"]["keys"]) == 10
for category, record in man["preserved"].items():
    old = {key: src[category][key] for key in record["keys"]}
    assert digest(old) == record["sha256"], category
    assert set(src[category]) - old.keys() == set(man["added"][category]), category
for path, expected in man["unchanged_files_sha256"].items():
    assert hashlib.sha256(historical_bytes(path)).hexdigest() == expected, path

all_conflicts = {row["name_key"]: row for row in baseline if row["classification"] == "conflito_id_ou_ano"}
only_name = {row["name_key"] for row in baseline if row["classification"] == "candidato_por_nome_sem_merge"}
assert set(tri["conflicts"]) == all_conflicts.keys()
assert set(tri["no_merge_name_intersection"]) <= only_name
counts = tri["confirmed_catalog_gap_counts"]
assert (
    len(only_name) - len(tri["no_merge_name_intersection"])
    == counts["remaining_name_only_candidates_not_reviewed_in_this_pass"]
)
assert not any(v["status"] == "aposentado_mma" for v in tri["no_merge_name_intersection"].values())
by_token = [
    {token for row in record["rows"] for token in row["refs"].items()} for record in all_conflicts.values()
]
same_local = [
    r
    for r in all_conflicts.values()
    if len(r["rows"]) == 2 and r["rows"][0]["refs"] and r["rows"][0]["refs"] == r["rows"][1]["refs"]
]
assert len(same_local) == tri["shared_local_reference_count"]
partial = [
    r for r, tokens in zip(all_conflicts.values(), by_token) if len(r["rows"]) == 3 and len(tokens) == 2
]
assert len(partial) == tri["additional_partial_shared_reference_count"]
assert (
    len(all_conflicts) - len(same_local) - len(partial) == tri["whole_group_without_shared_reference_count"]
)


def check_cards(read, name_only):
    hist = read("data/world/historia_real.json")["lendas"]
    roster = read("data/world/mundo_real.json")["categorias"]
    regional = read("data/world/elenco_regional.json")["categorias"]
    scout = read("data/world/scout.json")["athletes"]
    leagues = read("data/world/perfis_ligas.json")["atletas"]
    ufc = read("data/world/perfis_ufc.json")["atletas"]
    retirements = read("tools/historia_real/aposentadorias.json")
    entity_names = {fold(v["n"] + " " + v["s"]) for v in hist.values()}
    entity_names |= {
        fold(v["nome"] + " " + v["sobrenome"])
        for cat in (roster, regional)
        for group in cat.values()
        for v in group
    }
    entity_names |= {fold(v["name"]) for v in scout.values()}
    entity_names |= {
        fold(v.get("nome") or k.replace("-", " ")) for table in (leagues, ufc) for k, v in table.items()
    }
    entity_names |= {fold(v["n"] + " " + v["s"]) for sec in ("lendas", "novos") for v in retirements[sec]}
    assert len(man["added"]["athletes"]) == counts["new_factual_cards"]
    reuse, lookup_existing, lookup_new = 0, 0, []
    seen = {}
    for key, a in src["athletes"].items():
        for alias in set(map(fold, a["aliases"])):
            assert alias not in seen or seen[alias] == key, (key, seen.get(alias), alias)
            seen[alias] = key
        if key not in man["added"]["athletes"]:
            continue
        assert a["status"] == "aposentado_mma" and a["factual_only"] and not a["match_ids"]["ufcstats"]
        names = set(map(fold, a["aliases"]))
        assert a["sources"] and all(s in src["sources"] for s in a["sources"])
        assert all(
            s in src["sources"] for row in a["post_career"] + a["career_milestones"] for s in row["sources"]
        )
        if a["match_ids"]["history"]:
            assert len(a["match_ids"]["history"]) == 1
            first = hist[a["match_ids"]["history"][0]]
            assert first["nasc"][0] == a["born"] and fold(first["n"] + " " + first["s"]) in names
            reuse += 1
        elif a.get("archive_refs"):
            for ref in a["archive_refs"]:
                space, token = ref.split(":", 1)
                name = scout[token]["name"] if space == "scout" else leagues[token]["nome"]
                assert fold(name) in names, (key, ref)
            assert names & entity_names, key
            lookup_existing += 1
        else:
            assert not names & entity_names, key
            lookup_new.append(key)
    assert reuse == counts["historical_fighter_reused"]
    assert lookup_existing == counts["existing_scout_or_league_profile_covered_as_lookup"]
    assert sorted(lookup_new) == sorted(counts["no_prior_entity_names"])
    assert len(lookup_new) == counts["previously_no_entity_in_inputs_covered_as_lookup"]
    seed = tri["non_exhaustive_primary_list"]
    assert set(seed["mma_confirmed_gaps"]) <= set(man["added"]["athletes"])
    assert len(seed["mma_confirmed_gaps"]) + len(seed["excluded"]) == seed["checked_entries"]
    seed_names = {fold(src["athletes"][k]["name"]) for k in seed["mma_confirmed_gaps"]} | seed[
        "excluded"
    ].keys()
    assert seed_names & name_only == set(seed["name_only_group_intersection"])


check_cards(historical, only_name)

# A classificação de 3.49 contém um novo conflito e mais grupos sem ID.
records, groups, present, aliases = classify_inputs(read)
assert (len(records), len(groups), len(present), len(aliases)) == (3369, 2410, 905, 10)
latest = read("tools/catalogo_real/identidade_pendencias.json")
assert present == latest["candidates"] and aliases == latest["external_id_aliases"]
new_conflicts = {r["name_key"]: r for r in present if r["classification"] == "conflito_id_ou_ano"}
assert set(new_conflicts) == set(all_conflicts) | {"magomed magomedov"}
assert {x["born"] for x in new_conflicts["magomed magomedov"]["rows"]} == {1991, 1995}
unlinked = {r["name_key"] for r in present if r["classification"] == "candidato_por_nome_sem_merge"}
assert len(unlinked) == 150 and set(tri["no_merge_name_intersection"]) <= unlinked
check_cards(read, unlinked)
current = read("tools/catalogo_real/revisados.json")
for kind in ("athletes", "teams"):
    owners = {}
    for key, entry in current[kind].items():
        for name in [entry["name"]] + entry.get("aliases", []):
            alias = fold(name)
            assert owners.setdefault(alias, key) == key, (kind, alias, key)

doc = read("data/world/catalogo_verificado.json")
scout = read("data/world/scout.json")["athletes"]
history = read("data/world/historia_real.json")["lendas"]
assert (len(current["athletes"]), len(current["teams"]), len(current["sources"])) == (63, 14, 123)
assert {k for k, p in doc["athletes"].items() if p["verified"]} == current["athletes"].keys()
for key, legacy, ufcstats in (
    ("anderson-silva", "anderson", "1f454354805b6f75"),
    ("chael-sonnen", "sonnen", "48d1f690b763934c"),
):
    p = current["athletes"][key]
    assert p["match_ids"] == {"history": [legacy], "ufcstats": [ufcstats]}
    assert history[legacy]["nasc"][0] == p["born"]
    assert fold(scout[ufcstats]["name"]) == fold(p["name"])
    assert set(p["sources"]) <= current["sources"].keys()
    assert doc["identity_refs"]["history:" + legacy] == key
    assert doc["identity_refs"]["ufcstats:" + ufcstats] == key
print(
    "TRIAGEM OK · Base histórica · 7 conflitos, 145 grupos por nome, 23 fichas (15 IDs, 6 consultas e 2 novas)."
)
print("TRIAGEM OK · 3.49 · 8 conflitos, 150 grupos por nome, 63 fichas, 14 equipes, 123 fontes.")
