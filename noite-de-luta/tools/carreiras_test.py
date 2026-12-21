#!/usr/bin/env python3
"""Confere carreiras.json e atletas_refino.json. Rode `python3 tools/carreiras_test.py` na pasta do jogo."""
import json
from collections import Counter
from datetime import date
from pathlib import Path

WORLD = Path("data/world")
ATTRS = 18
TRACOS = {"falastrao", "humilde", "disciplinado", "preguicoso", "encrenqueiro", "frio", "nervoso", "mercenario", "guerreiro", "showman", "estrategista",
          "matador", "cauteloso", "obcecado", "festeiro", "leal", "lider"}


def le(nome):
    return json.loads((WORLD / (nome + ".json")).read_text(encoding="utf8"))


def main():
    doc, fino, artes = le("carreiras"), le("atletas_refino"), le("styles")["bases"]
    listas = {k: [r.split("~") for r in t.split(";")] for k, t in doc["a"].items()}
    arquivo = le("arquivo_mma")["athletes"]
    elos = 0
    for k, l in listas.items():
        antes = ""
        for r in l:
            d = r[0]
            assert len(d) == 8 and antes <= d <= doc["ate"].replace("-", ""), (k, r)
            date(int(d[:4]), int(d[4:6]), int(d[6:]))
            antes = d
            assert r[1] in "VDES" and r[3] in "KTFDESQ" and r[2], (k, r)
            assert 0 <= int(r[4]) < len(doc["de"]) and 0 <= int(r[7]) < len(doc["ev"]) and 1 <= int(r[5]) <= 9, (k, r)
            rival = r[10] if len(r) > 10 else ""
            if rival.startswith("s:"):
                assert rival in arquivo, (k, r)
            elif rival:
                # Os dois lados contam a mesma noite, com o resultado trocado.
                volta = {"V": "D", "D": "V"}.get(r[1], r[1])
                assert any(len(x) > 10 and x[10] == k and x[0] == d and x[1] == volta for x in listas[rival]), (k, r)
                elos += 1
        assert len({(r[0], r[2]) for r in l}) == len(l), ("noite repetida", k)
    for k, f in fino.items():
        assert k in listas, k
        assert 40 <= f["n"] <= 97 and f["n"] <= f["p"] <= 99, (k, f["n"], f["p"])
        assert len(f["a"]) == ATTRS and all(15 <= x <= 99 for x in f["a"]), k
        assert f["e"] in artes and (f["e2"] == "" or f["e2"] in artes) and f["e"] != f["e2"], k
        assert len(set(f["t"])) == 2 and set(f["t"]) <= TRACOS, k
    traco = Counter(t for f in fino.values() for t in f["t"])
    assert max(traco.values()) < 0.3 * len(fino), traco.most_common(3)
    par = Counter(tuple(sorted(f["t"])) for f in fino.values())
    assert par.most_common(1)[0][1] < 0.08 * len(fino), par.most_common(3)
    print("%d carreiras, %d lutas, %d elos nos dois lados, %d fichas refinadas" % (len(listas), sum(map(len, listas.values())), elos, len(fino)))


if __name__ == "__main__":
    main()
