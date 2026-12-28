#!/usr/bin/env python3
"""Confere a junção e as regras de atributos com uma coleta de mentira, sem rede e sem tocar nos dados."""
import copy, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import coletar, montar

BASE = {"id": "Q1", "papel": "ator", "nome": "Pessoa Inventada", "nasc": 1980, "sexo": "F", "pais": "Estados Unidos", "wikis": 60, "premios": 5,
        "indicacoes": 9, "oscars": 0, "filmes": [["Filme A", 2001]], "n_filmes": 9, "generos": {"filme de terror": 6, "drama": 2, "filme de ação": 1},
        "bio": "", "bio_url": "", "credito": None}
OUTRA = {**copy.deepcopy(BASE), "id": "Q2", "nome": "Leonardo DiCaprio", "nasc": 1974, "sexo": "M", "bio": "Texto da enciclopédia com tamanho suficiente para passar."}
falhas = []


def ok(c, nome):
    if not c:
        falhas.append(nome)
        print("FALHOU:", nome)


g = {p["nome"]: p for p in montar.montar([copy.deepcopy(BASE), copy.deepcopy(OUTRA)])}
n = g["Pessoa Inventada"]
ok(n["fortes"][0] == "terror" and n["pais"] == "EUA", "gêneros e país saem da coleta")
ok(n["foto"] == "" and n["credito"] is None, "sem foto baixada não há crédito solto")
d = g["Leonardo DiCaprio"]
ok(d["fama"] == 97 and d["id"] == "c_leonardodicaprio", "a curadoria manda na nota e o id não muda")
ok(d["bio"].startswith("Texto da enciclopédia"), "a biografia coletada substitui a curta")
ok(sum(p["nome"] == "Leonardo DiCaprio" for p in montar.montar([copy.deepcopy(OUTRA)])) == 1, "ninguém entra duas vezes")
ok(montar.montar([copy.deepcopy(BASE)]) == montar.montar([copy.deepcopy(BASE)]), "a montagem é repetível")
menor = {**copy.deepcopy(BASE), "nasc": 2020}
ok(any("idade" in e for e in montar.validar(montar.montar([menor]))), "menor de idade é barrado")
for lic, livre in [("CC BY-SA 4.0", True), ("CC0", True), ("Public domain", True), ("CC BY 2.0", True), ("Fair use", False), ("CC BY-NC 2.0", False), ("CC BY-ND 4.0", False), ("", False)]:
    ok(bool(coletar.LICENCAS.match(lic)) == livre, "licença " + (lic or "vazia"))
ok(coletar.resumir("Fulana (Rio, 1 de maio de 1980) é uma atriz brasileira.") == "Fulana é uma atriz brasileira.", "resumo tira o parêntese inicial")
print("pipeline:", "0 falhas" if not falhas else f"{len(falhas)} falhas")
sys.exit(bool(falhas))
