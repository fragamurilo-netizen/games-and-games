#!/usr/bin/env python3
"""Compara as fichas do mundo real e do fictício, gravadas por tools/porte_ficticio_probe.gd.

Uso: python3 tools/porte_ficticio_compara.py real.json ficticio.json [loja.json]
Na cópia da loja a ordem do elenco é outra: com o terceiro arquivo, a ligação com o atleta real passa pelo nome fictício.
O porte, a carreira, o estilo e a aparência geral têm de bater; nome, rosto e foto têm de ser outros.
"""
import json
import statistics as st
import sys

a, b = (json.load(open(p)) for p in sys.argv[1:3])
if len(sys.argv) > 3:
    store = {v["nome"]: v for v in json.load(open(sys.argv[3])).values()}
    b = {i: store[v["nome"]] for i, v in b.items() if v["nome"] in store}
for book in (a, b):
    for v in book.values():
        v["passo"], v["jeito"] = v["jeito"][4:], v["jeito"][:4]
ids = [i for i in a if i in b]
print(f"{len(a)} reais, {len(b)} fictícios, {len(ids)} com o mesmo registro")
bad = 0
for k in ("fem", "div", "altura", "envergadura", "peso", "nascimento", "pais", "cartel", "lutas", "base", "atributos", "cabelo", "barba", "corte", "feitio", "calcao", "jeito", "passo", "entrada"):
    n = [i for i in ids if a[i][k] != b[i][k]]
    bad += len(n) > 0
    print(f"{k:12s} iguais {len(ids) - len(n):5d}  diferentes {len(n):5d}", [(a[i]["nome"], a[i][k], b[i][k]) for i in n[:2]] if n else "")
for m in a[ids[0]]["corpo"]:
    d = [abs(a[i]["corpo"][m] - b[i]["corpo"][m]) for i in ids]
    print(f"corpo {m:12s} diferença média {st.mean(d):.2f} cm, maior {max(d):.2f}")
rgb = lambda c: [int(c[j:j + 2], 16) for j in (0, 2, 4)]
for k in ("pele", "cor"):
    print(f"{k:12s} diferença média de {st.mean(st.mean(abs(x - y) for x, y in zip(rgb(a[i][k]), rgb(b[i][k]))) for i in ids):.1f} em 255")
same = [a[i]["nome"] for i in ids if a[i]["nome"] == b[i]["nome"]]
face = [a[i]["nome"] for i in ids if a[i]["rosto"] == b[i]["rosto"]]
nick = [a[i]["nome"] for i in ids if a[i]["apelido"] and a[i]["apelido"] == b[i]["apelido"]]
photo = [b[i]["nome"] for i in ids if b[i]["foto"]]
print(f"nome igual {len(same)} {same[:3]}, rosto igual {len(face)} {face[:3]}, apelido igual {len(nick)} {nick[:5]}, com leitura da foto {len(photo)}")
inked = [i for i in ids if a[i]["tinta_real"]]
print(f"tatuados {len(inked)}, com peças do catálogo no fictício {sum(b[i]['tinta'] > 0 for i in inked)}; sem tatuagem que ganharam {sum(b[i]['tinta'] > 0 for i in ids if not a[i]['tinta_real'])}")
sys.exit(1 if same or face or nick or photo else 0)
