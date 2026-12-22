"""Auditoria local do catálogo. Rode python3 tools/elencos_ligas_test.py na pasta do jogo."""
import json
import tempfile
from collections import Counter
from datetime import date
from pathlib import Path

import lutas_ligas as ligas


def load(filename):
    return json.loads((ligas.WORLD / filename).read_text(encoding="utf8"))


def main():
    reg = load("elenco_regional.json")
    hist = load("lutas_ligas.json")
    rows = [e for div in reg["categorias"].values() for e in div]
    assert Counter(x["org"] for x in rows) == reg["ligas"], "contagem por casa"
    nations = load("nations.json")["nations"]
    explicit = {e["chave_ligas"] for e in rows if e.get("chave_ligas")}
    keys = [ligas.key_of(f, l) for f, l, *_ in ligas.athletes()]
    assert len(keys) == len(set(keys)), "homônimos precisam de chave_ligas"
    assert not explicit.intersection(keys)
    assert not (set(hist) - set(keys) - explicit), "fichas sem linha no elenco"
    for e in rows:
        assert e["pais"] in nations and ligas.wld(e["cartel"]), e
    sources = Counter()
    lengths = Counter()
    seen = set()
    links = 0
    for key, item in hist.items():
        source = "sherdog" if item.get("sherdog") else "espn"
        uid = item[source]
        assert uid and (source, uid) not in seen, key
        seen.add((source, uid))
        sources[source] += 1
        lengths[source] += len(item["lutas"])
        last = ""
        for row in item["lutas"]:
            assert len(row) == 10 and row[1] in ("V", "D", "E", "SR"), key
            assert last <= row[0] and date.fromisoformat(row[0]).year < 2027, key
            last = row[0]
            if not row[9]:
                continue
            other = hist[row[9]]
            opposite = {"V": "D", "D": "V"}.get(row[1], row[1])
            assert any(f[9] == key and f[0] == row[0] and f[1] == opposite for f in other["lutas"]), (key, row)
            links += 1
    print(f"{len(rows)} atletas regionais e de ligas. {len(hist)} históricos e {links} vínculos espelhados.")
    for s in sorted(sources):
        print(f"{s} · {sources[s]} atletas · {lengths[s]} registros")
    original = ligas.WORLD
    with tempfile.TemporaryDirectory() as folder:
        try:
            ligas.WORLD = Path(folder)
            for name in ["elenco_regional.json", "mundo_real.json", "lutas_ligas.json"]:
                (ligas.WORLD / name).write_bytes((original / name).read_bytes())
            ligas.montar(ligas.WORLD)
            assert hist == load("lutas_ligas.json"), "cache vazio apagou perfis"
        finally:
            ligas.WORLD = original


if __name__ == "__main__":
    main()
