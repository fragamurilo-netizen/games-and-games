#!/usr/bin/env python3
"""Auditoria offline de candidatos, não um merge por nome. Não altera fichas ou IDs de saves."""

import collections, json, pathlib, unicodedata, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]


def read(p):
    return json.loads((ROOT / p).read_text())


def fold(s):
    return " ".join(
        "".join(
            c if c.isalnum() else " "
            for c in unicodedata.normalize("NFKD", s.lower())
            if not unicodedata.combining(c)
        ).split()
    )


def classify_inputs(read):
    records = []

    def add(source, key, name, born=None, refs=None):
        records.append(dict(source=source, key=key, name=name, born=born, refs=refs or {}))

    history = read("data/world/historia_real.json")["lendas"]
    for key, r in history.items():
        add("historico", key, r["n"] + " " + r["s"], r["nasc"][0], {"history": key})
    ap = read("tools/historia_real/aposentadorias.json")
    for group in ("lendas", "novos"):
        for i, r in enumerate(ap[group]):
            key = r.get("chave") or "arquivo_" + "_".join(fold(r["n"] + " " + r["s"]).split())
            add(
                "aposentadorias_" + group,
                str(i),
                r["n"] + " " + r["s"],
                r.get("nasc", [None])[0],
                {"history": key} if key in history else {},
            )
    for path, source in [
        ("data/world/mundo_real.json", "elenco_ufc"),
        ("data/world/elenco_regional.json", "elenco_regional"),
    ]:
        for div, rows in read(path)["categorias"].items():
            for i, r in enumerate(rows):
                add(
                    source,
                    div + ":" + str(i),
                    r["nome"] + " " + r["sobrenome"],
                    r.get("nascimento"),
                    {"ufcstats": r["ufcstats"]} if r.get("ufcstats") else {},
                )
    for path, source in [
        ("data/world/perfis_ufc.json", "perfil_ufc"),
        ("data/world/perfis_ligas.json", "perfil_ligas"),
    ]:
        for k, r in read(path)["atletas"].items():
            year = r.get("nascimento")
            year = int(str(year)[:4]) if year else None
            add(
                source,
                k,
                r.get("nome") or k.replace("-", " "),
                year,
                {"ufcstats": r["ufcstats"]} if r.get("ufcstats") else {},
            )
    groups = collections.defaultdict(list)
    for r in records:
        groups[fold(r["name"])].append(r)
    candidates = []
    for name, rows in sorted(groups.items()):
        if len(rows) < 2:
            continue
        namespaces = collections.defaultdict(set)
        for r in rows:
            for ns, v in r["refs"].items():
                namespaces[ns].add(v)
        conflict = (
            any(len(v) > 1 for v in namespaces.values()) or len({r["born"] for r in rows if r["born"]}) > 1
        )
        common = bool(set.intersection(*[{ns + ":" + v for ns, v in r["refs"].items()} for r in rows]))
        kind = (
            "conflito_id_ou_ano"
            if conflict
            else ("mesmo_id_em_fontes" if common else "candidato_por_nome_sem_merge")
        )
        candidates.append(dict(name_key=name, classification=kind, rows=rows))
    # ID é autoritativo dentro de seu namespace; grafias diferentes ligadas ao mesmo ID ficam visíveis.
    external = collections.defaultdict(list)
    for r in records:
        for ns, v in r["refs"].items():
            external[ns + ":" + v].append(r)
    aliases = [
        dict(reference=k, rows=rows)
        for k, rows in sorted(external.items())
        if len({fold(r["name"]) for r in rows}) > 1
    ]
    return records, groups, candidates, aliases


def main():
    records, groups, candidates, aliases = classify_inputs(read)
    doc = read("data/world/catalogo_verificado.json")
    verified = {k: a for k, a in doc["athletes"].items() if a["verified"]}
    assert len({a["canonical_id"] for a in verified.values()}) == len(verified)
    for key, a in verified.items():
        for ns, ids in a["match_ids"].items():
            for id_ in ids:
                assert doc["identity_refs"][ns + ":" + id_] == key
    assert len([a for a in verified.values() if "aldo" in a["match_ids"]["history"]]) == 1
    assert len([t for t in doc["teams"] if t == "fighting-nerds"]) == 1
    assert "freestyle-fighting-gym" not in doc["teams"] and "freestyle-mma" in doc["teams"]
    summary = dict(
        input_rows=len(records),
        normalized_name_keys=len(groups),
        repeated_name_groups=len(candidates),
        same_shared_id_groups=sum(c["classification"] == "mesmo_id_em_fontes" for c in candidates),
        conflict_groups=sum(c["classification"] == "conflito_id_ou_ano" for c in candidates),
        name_only_review_groups=sum(
            c["classification"] == "candidato_por_nome_sem_merge" for c in candidates
        ),
        external_id_alias_groups=len(aliases),
        verified_people=len(verified),
        verified_people_with_runtime_id=sum(any(a["match_ids"].values()) for a in verified.values()),
    )
    report = dict(
        schema=1,
        checked_at=doc["checked_at"],
        summary=summary,
        note="Linhas repetidas entre fontes são esperadas. Este relatório aponta candidatos; não prova duplicação de pessoas, não resolve homônimos e não altera IDs/equipes/saves. IDs de equipe simulada Freestyle Fighting Gym/Freestyle MMA ficam preservados; só o arquivo factual usa alias explícito.",
        candidates=candidates,
        external_id_aliases=aliases,
    )
    text = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    p = ROOT / "tools/catalogo_real/identidade_pendencias.json"
    if "--check" in sys.argv:
        assert p.read_text() == text, "Auditoria desatualizada"
    else:
        p.write_text(text)
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    print("CATALOGO IDENTIDADE OK: sem merge automático por nome; coorte canônica única.")


if __name__ == "__main__":
    main()
