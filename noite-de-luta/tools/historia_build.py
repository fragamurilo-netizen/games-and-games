#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Monta data/world/historia.json a partir dos dados feitos à mão em tools/historia/.

Confere a linhagem (quem defende é o campeão, quem perde o cinturão é quem tinha), as datas
(dentro da carreira, idade plausível) e se o cartel de cada lenda cobre as lutas da história
(nocaute, finalização e decisão); quando não cobre, aumenta o cartel e avisa.

Uso: python3 tools/historia_build.py   (de dentro de noite-de-luta/)
     python3 tools/historia_build.py --real   (a história de verdade do UFC, do modo Mundo real:
     tools/historia_real/ → data/world/historia_real.json)
Edite os arquivos de tools/historia/ e rode de novo; não edite o JSON à mão.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REAL = "--real" in sys.argv
sys.path.insert(0, os.path.join(HERE, "historia_real" if REAL else "historia"))
from lendas import L  # noqa: E402
from linhagem import LIN, TORNEIOS  # noqa: E402
from extras import ORG, ERAS, LUTAS, PREMIOS, HALL  # noqa: E402
import extras  # noqa: E402

OUT = os.path.join(HERE, "..", "data", "world", "historia_real.json" if REAL else "historia.json")
DIVS = ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120", "F52", "F57", "F61", "F66"]
CRIADA = {"M120": "1997-02", "M93": "1997-12", "M77": "1998-10", "M84": "2001-02", "M70": "2001-09",
          "M66": "2010-11", "M61": "2010-12", "M57": "2012-09", "F61": "2013-02", "F66": "2017-02",
          "F52": "2014-12", "F57": "2017-12"}
if REAL:
    # O peso-pena feminino do UFC (2017-2023) não existe no jogo.
    DIVS = [d for d in DIVS if d in LIN]
    CRIADA.update({"M84": "2001-09", "M70": "2001-02"})
# Adversários das quartas e semifinais dos torneios de uma noite (só nome).
PIONEIROS = ["N:Ray Hollins|USA", "N:Dwight Mercer|USA", "N:Earl Tubbs|USA", "N:Vince Calderone|USA",
             "N:Lyle Danforth|USA", "N:Rocco Ianelli|USA", "N:Bud Fenwick|USA", "N:Gary Whitmore|USA",
             "N:Teddy Kapule|USA", "N:Jun Kurihara|JPN", "N:Hideo Matsuda|JPN", "N:Bas Kuiper|NED",
             "N:Joop van Dalen|NED", "N:Wanderson Pires|BRA", "N:Ivo Laranjeira|BRA", "N:Gerson Moita|BRA",
             "N:Ricky Sauceda|USA", "N:Tom Rasmussen|USA", "N:Sergei Vlasko|RUS", "N:André Fontaine|FRA",
             "N:Clint Bowers|USA", "N:Mack Delgado|USA", "N:Otis Greer|USA", "N:Kazuo Ebina|JPN",
             "N:Pieter Smit|NED", "N:Dale Corbin|USA", "N:Lucas Pimentel|BRA", "N:Walt Stroud|USA",
             "N:Benny Okoro|USA", "N:Hal Dempster|USA", "N:Sid Varela|USA", "N:Jake Moody|USA"]

warn = []


def ym(s):
    y, m = s.split("-")
    return [int(y), int(m)]


def secs(t):
    if not t:
        return 0
    m, s = t.split(":")
    return int(m) * 60 + int(s)


def is_ref(x):
    return isinstance(x, str) and x.startswith("N:")


def check_ref(x, where):
    if is_ref(x):
        assert "|" in x, where + " sem país: " + x
        return
    assert x in L, where + ": lenda desconhecida " + str(x)


lutas = []  # todas as lutas da história


def add_luta(d, div, a, b, k, r, x, cint=False, vago=False, tor=-1):
    check_ref(a, d)
    check_ref(b, d)
    it = {"d": ym(d), "div": div, "a": a, "b": b, "k": k, "r": r}
    if cint:
        it["c"] = 1
    if vago:
        it["v"] = 1
    if tor >= 0:
        it["tor"] = tor
    if x.get("t"):
        it["t"] = secs(x["t"])
    if x.get("det"):
        it["det"] = x["det"]
    if x.get("nota"):
        it["nota"] = x["nota"]
    lutas.append(it)
    return len(lutas) - 1


# --- Linhagem --------------------------------------------------------------------------------

linhagem = {}
for div in DIVS:
    evs = LIN[div]
    champ = None
    reigns = []
    last = "0000-00"
    assert evs[0][1] >= CRIADA[div], div + ": luta antes da criação da categoria"
    for ev in evs:
        t, d = ev[0], ev[1]
        if d != "dyn":
            assert d >= last, "%s: datas fora de ordem em %s" % (div, d)
            last = d
        if t == "cint":
            _, d, a, b, k, r, x = ev
            if x.get("vago"):
                assert champ is None, "%s %s: cinturão não está vago" % (div, d)
            else:
                assert champ == b, "%s %s: %s não era o campeão (era %s)" % (div, d, b, champ)
                reigns[-1]["fim"] = {"d": ym(d), "como": "perdeu"}
            i = add_luta(d, div, a, b, k, r, x, cint=True, vago=bool(x.get("vago")))
            reigns.append({"id": a, "luta": i, "def": []})
            champ = a
        elif t == "def":
            _, d, a, b, k, r, x = ev
            assert champ == a, "%s %s: %s defende sem ser campeão" % (div, d, a)
            i = add_luta(d, div, a, b, k, r, x, cint=True)
            reigns[-1]["def"].append(i)
        elif t == "promo":
            # O interino vira o campeão linear (o cinturão estava vago).
            _, d, a, dl, b, k, r, x = ev
            assert champ is None, "%s %s: cinturão não está vago para promover %s" % (div, d, a)
            x = dict(x)
            x.setdefault("det", "")
            i = add_luta(dl, div, a, b, k, r, x, cint=True)
            lutas[i]["int"] = 1
            reigns.append({"id": a, "luta": i, "def": [], "desde": ym(d)})
            champ = a
        elif t == "emp":
            _, d, a, b, x = ev
            assert champ is None
            add_luta(d, div, a, b, "e", 5, x, cint=True, vago=True)
        elif t == "vago":
            _, d, a, txt = ev
            assert champ == a, "%s %s: %s deixa um cinturão que não tem" % (div, d, a)
            reigns[-1]["fim"] = {"d": "dyn" if d == "dyn" else ym(d), "como": "vago", "txt": txt}
            champ = None
    linhagem[div] = reigns

# --- Torneios --------------------------------------------------------------------------------

torneios = []
pool = list(PIONEIROS)
for ti, (d, a, b, k, det, nota) in enumerate(TORNEIOS):
    # Quartas e semifinal de cada finalista, depois a final.
    for who in (a, b):
        st = L[who]["base"] if who in L else "boxe"
        for fase in range(0 if REAL else 2):
            opp = pool.pop(0)
            pool.append(opp)
            kk = "sub" if st in ("bjj", "catch", "luta_livre", "judo") else ("ko" if fase == 0 else "dec")
            add_luta(d, "", who, opp, kk, 1, {}, tor=ti)
    i = add_luta(d, "", a, b, k, 1 if k != "dec" else 3, {"det": det, "nota": nota}, tor=ti)
    torneios.append({"d": ym(d), "luta": i, "a": a, "b": b})

# --- Lutas marcantes fora de cinturão ---------------------------------------------------------

for d, a, b, k, r, x in LUTAS:
    add_luta(d, x.get("div", ""), a, b, k, r, x)

# --- Cartel e datas de cada lenda --------------------------------------------------------------

KEYS = {"ko": 0, "sub": 1, "dec": 2}
for key, lg in L.items():
    w = l = e = 0
    kw = [0, 0, 0]
    kl = [0, 0, 0]
    for it in lutas:
        if key not in (it["a"], it["b"]):
            continue
        y = it["d"][0]
        age = y - lg["nasc"][0]
        if not (19 <= age <= 43):
            warn.append("%s: idade %d numa luta de %d" % (key, age, y))
        if lg["estreia"] and y < lg["estreia"]:
            warn.append("%s: luta em %d antes da estreia (%d)" % (key, y, lg["estreia"]))
        if isinstance(lg["fim"], int) and y > lg["fim"]:
            warn.append("%s: luta em %d depois de se aposentar (%d)" % (key, y, lg["fim"]))
        if it["k"] == "e":
            e += 1
        elif it["a"] == key:
            w += 1
            kw[KEYS[it["k"]]] += 1
        else:
            l += 1
            kl[KEYS[it["k"]]] += 1
    rec = lg["rec"]
    assert sum(lg["kw"]) == rec[0], key + ": vitórias não batem com os métodos"
    assert sum(lg["kl"]) == rec[1], key + ": derrotas não batem com os métodos"
    for i in range(3):
        if kw[i] > lg["kw"][i]:
            warn.append("%s: %d vitórias por %s na história, cartel tem %d (aumentado)" % (key, kw[i], list(KEYS)[i], lg["kw"][i]))
            lg["kw"][i] = kw[i]
        if kl[i] > lg["kl"][i]:
            warn.append("%s: %d derrotas por %s na história, cartel tem %d (aumentado)" % (key, kl[i], list(KEYS)[i], lg["kl"][i]))
            lg["kl"][i] = kl[i]
    if e > rec[2]:
        warn.append("%s: %d empates na história, cartel tem %d (aumentado)" % (key, e, rec[2]))
        rec[2] = e
    rec[0] = sum(lg["kw"])
    rec[1] = sum(lg["kl"])
    # Quem não está na ativa precisa de fim; quem está, não.
    if lg["ativo"]:
        assert lg["fim"] is None, key + ": na ativa com aposentadoria"
    else:
        assert lg["fim"] is not None, key + ": aposentado sem ano"

for key in HALL:
    assert key in L, "hall: " + key
    fim = L[key]["fim"]
    if isinstance(fim, int) and HALL[key][0] <= fim:
        warn.append("hall: %s entra em %d e se aposentou em %d" % (key, HALL[key][0], fim))
for y, p in PREMIOS.items():
    for k in ("lutador", "lutadora"):
        if k in p:
            assert p[k] in L, "prêmio %d: %s" % (y, p[k])
    a, b = p["luta"]
    found = any(it["d"][0] == y and {it["a"], it["b"]} == {a, b} for it in lutas)
    assert found, "prêmio %d: luta %s × %s não existe" % (y, a, b)

out = {
    "_doc": ("Gerado por tools/historia_build.py --real a partir de tools/historia_real/ (não edite à mão). A história de verdade do UFC, do modo Mundo real. " if REAL else "") + "Gerado por tools/historia_build.py a partir de tools/historia/ (não edite à mão). A história da liga antes do jogo: eras, lendas, linhagem de cada cinturão, torneios de 1993 a 1996, lutas marcantes, prêmios e Hall da Fama. Ver History.",
    "v": 1,
    "org": ORG,
    "eras": ERAS,
    "lendas": L,
    "linhagem": linhagem,
    "torneios": torneios,
    "lutas": lutas,
    "premios": {str(k): v for k, v in PREMIOS.items()},
    "hall": {k: list(v) for k, v in HALL.items()},
}
if getattr(extras, "OUTRAS", None):
    out["outras"] = extras.OUTRAS
with open(OUT, "w", encoding="utf-8") as fh:
    json.dump(out, fh, ensure_ascii=False, indent="\t")
    fh.write("\n")
for x in warn:
    print("aviso:", x)
print("lendas: %d · lutas: %d · reinados: %d · avisos: %d" % (len(L), len(lutas), sum(len(v) for v in linhagem.values()), len(warn)))
