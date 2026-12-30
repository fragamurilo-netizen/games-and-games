#!/usr/bin/env python3
"""Troca o nome das pessoas reais por nomes parecidos numa CÓPIA do projeto (edição da loja). Títulos de filmes ficam.
Uso: python3 -I tools/loja/aplica_nomes.py PASTA_DA_COPIA      Marca a cópia com data/edicao_loja.json e recusa rodar duas vezes.
"""
import json
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import nomes_parecidos as np

pasta = pathlib.Path(sys.argv[1])
marca = pasta / "data/edicao_loja.json"
if marca.exists():
    sys.exit("Esta cópia já está com os nomes trocados.")
if (pasta / "docs/HANDOFF.md").exists():
    sys.exit("Isto parece o projeto, não uma cópia da edição da loja (tools/loja/edicao_loja.sh monta a cópia).")


def le(p): return json.loads((pasta / p).read_text(encoding="utf-8"))
def grava(p, d): (pasta / p).write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


gente = le("data/mundo/gente.json")
t = np.Troca(gente)
# Quem só aparece por escrito também conta como nome real: ninguém pode receber o nome dele.
t.lisos |= {np.liso(x) for m in le("data/movimentos.json")["movimentos"] for x in m["gente"]}
t.lisos |= {np.liso(x[4]) for v in le("data/mundo/galeria.json").values() for x in v if x[4]}
usados, novo = set(), {}
for g in gente:
    n = t.nome(g, usados)
    usados.add(n)
    novo.setdefault(g[1], n)
    g.append(n)


def avulso(nome, sexo="M", pais=""):
    """Quem aparece por escrito mas não está na base também muda."""
    if nome not in novo:
        novo[nome] = t.nome([0, nome, 0, sexo, 0, 0, 0, pais], usados)
        usados.add(novo[nome])
    return novo[nome]


# Texto corrido: só nomes de duas palavras ou mais, os que têm mesmo cara de nome, fora prêmio, estúdio e título.
FORA = {"The Game", "The Edge", "Último Dragón", "Grande Otelo", "Walt Disney"}
SOZINHO = {"Eisenstein": t.pedaco("Eisenstein", "s", "M", "RU")}
prim = {}
for k in novo:
    if " " in k and k not in FORA:
        prim.setdefault(k.split()[0], []).append(k)
for v in prim.values():
    v.sort(key=len, reverse=True)
PAL = re.compile(r"[^\W\d_][\w'’.\-]*")


def texto(s):
    sai, i = [], 0
    for m in PAL.finditer(s):
        if m.start() < i:
            continue
        for k in prim.get(m[0], ()):
            f = m.start() + len(k)
            if s.startswith(k, m.start()) and not s[f:f + 1].isalnum():
                sai += [s[i:m.start()], novo[k]]
                i = f
                break
        else:
            if m[0].rstrip(".") in SOZINHO:
                p = m[0].rstrip(".")
                sai += [s[i:m.start()], SOZINHO[p]]
                i = m.start() + len(p)
    return "".join(sai) + s[i:]


def anda(d):
    if isinstance(d, str):
        return texto(d)
    if isinstance(d, list):
        return [anda(x) for x in d]
    if isinstance(d, dict):
        return {k: anda(v) for k, v in d.items()}
    return d


pub = le("data/publico.json")
mov = le("data/movimentos.json")
antes = json.dumps([pub["marcos"], mov], ensure_ascii=False)
pub["marcos"] = anda(pub["marcos"])
for m in mov["movimentos"]:
    m["gente"] = [avulso(x, "M", m["iso"][0]) for x in m["gente"]]
mov = {k: v if k == "movimentos" else anda(v) for k, v in mov.items()}
for m in mov["movimentos"]:
    m["txt"] = texto(m["txt"])
gal = le("data/mundo/galeria.json")
for v in gal.values():
    for x in v:
        if isinstance(x[4], str) and x[4]:
            x[4] = avulso(x[4])
for g in gente:
    g[1] = g.pop()
    g[-1] = texto(g[-1]) if isinstance(g[-1], str) else g[-1]
# Nos idiomas, a frase em português é a chave: ela muda junto com a tradução.
for l in ("en", "es"):
    d = le(f"data/idiomas/{l}.json")
    grava(f"data/idiomas/{l}.json", {texto(k): anda(v) for k, v in d.items()} if all(isinstance(v, str) for v in d.values()) else
          {k: ({texto(a): anda(b) for a, b in v.items()} if isinstance(v, dict) else anda(v)) for k, v in d.items()})
grava("data/mundo/gente.json", gente)
grava("data/mundo/galeria.json", gal)
grava("data/movimentos.json", mov)
grava("data/publico.json", pub)
grava("data/edicao_loja.json", {"nomes": "parecidos"})
velhos = {k for k in novo}
sobra = [g[1] for g in gente if g[1] in velhos]
# A classificação etária declarada na Play não cobre palavrão sexual: nos títulos reais ele sai com asteriscos.
for p in ("data/mundo/filmes.json", "data/mundo/fontes_titulos.json"):
    q = pasta / p
    q.write_text(re.sub(r"(?i)\b(f)uck", r"\1**k", q.read_text(encoding="utf-8")), encoding="utf-8")
print(f"{len(gente)} pessoas com nome novo; {len(sobra)} coincidem com o nome de outra pessoa real")
if sobra:
    sys.exit("Nome real na base: " + ", ".join(sobra[:10]))
