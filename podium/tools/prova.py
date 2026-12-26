#!/usr/bin/env python3
"""Acrescenta ou troca provas em data/esportes.json.

Uso: python3 tools/prova.py novas.json      (lista de objetos no mesmo formato de data/esportes.json)
"""
import json
import os
import sys

P = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "esportes.json")
provas = json.load(open(P, encoding="utf-8"))["esportes"]
for nova in json.load(open(sys.argv[1], encoding="utf-8")):
    i = next((k for k, e in enumerate(provas) if e["id"] == nova["id"]), None)
    if i is None:
        provas.append(nova)
    else:
        provas[i] = nova
with open(P, "w", encoding="utf-8") as f:
    f.write('{"esportes": [\n' + ",\n".join(json.dumps(e, ensure_ascii=False) for e in provas) + "\n]}\n")
print(len(provas), "provas")
