#!/usr/bin/env python3
"""Compara dois retratos do elenco gravados por `atletas_dump.gd` (antes e depois de um refino).

    python3 tools/atletas_auditoria.py ANTES.json DEPOIS.json

Por organização: atletas, nível (mediana, menor e maior), quantas lutas do cartel são de verdade, quem
está sem arte definida e quem tem segunda arte. No fim, a variedade de artes, jeitos de lutar e
personalidades, e os melhores de cada categoria.
"""
import json
import statistics as st
import sys
from collections import Counter, defaultdict
from pathlib import Path


def liga(a):
    return "UFC" if a["ufc"] else a["liga"] or "sem liga"


def resumo(arquivo):
    todos = json.loads(Path(arquivo).read_text(encoding="utf8"))
    por = defaultdict(list)
    for a in todos:
        por[liga(a)].append(a)
    por["TODOS"] = todos
    print("\n== %s · %d atletas" % (arquivo, len(todos)))
    print("%-13s %5s  %-10s %7s %9s %8s" % ("casa", "n", "nível", "reais", "sem arte", "2ª arte"))
    for casa, v in sorted(por.items(), key=lambda t: -len(t[1]))[:18]:
        n = [a["nivel"] for a in v]
        reais = sum(min(a["reais"], a["lutas"]) for a in v) / max(1, sum(a["lutas"] for a in v))
        print("%-13s %5d  %2d/%2d/%2d   %6.0f%% %8.0f%% %7.0f%%" % (casa, len(v), st.median(n), min(n), max(n), 100 * reais,
              100 * sum(a["base"] == "mma" for a in v) / len(v), 100 * sum(bool(a["base2"]) for a in v) / len(v)))
    print("artes:", dict(Counter(a["base"] for a in todos).most_common()))
    print("jeito de lutar:", dict(Counter(a["jogo"] for a in todos).most_common()))
    print("traços:", dict(Counter(t for a in todos for t in a["tracos"]).most_common()))
    print("pares mais comuns:", Counter(" + ".join(sorted(a["tracos"])) for a in todos).most_common(6))
    print("atributos em 97 ou mais, por atleta do UFC: %.2f" % (sum(x >= 97 for a in por["UFC"] for x in a["attrs"].values()) / max(1, len(por["UFC"]))))
    for div in sorted({a["div"] for a in todos}):
        v = sorted((a for a in todos if a["div"] == div and not a["aposentado"]), key=lambda a: -a["nivel"])[:12]
        print(div, ", ".join("%s (%s) %d" % (a["nome"], liga(a), a["nivel"]) for a in v))


if __name__ == "__main__":
    for arquivo in sys.argv[1:]:
        resumo(arquivo)
