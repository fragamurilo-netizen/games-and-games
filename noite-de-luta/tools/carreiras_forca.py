#!/usr/bin/env python3
"""Força de cada atleta pela qualidade de quem ele enfrentou (todas as ligas na mesma régua).

    python3 tools/carreiras_forca.py CACHE PASTA_DOS_CSVS [--testar]

Junta todas as lutas das carreiras montadas (`carreiras_montar.py`) com todas as do UFC (UFCStats) e
ajusta um Bradley-Terry: cada resultado vale mais quanto mais recente, a interrupção vale um pouco
mais que a decisão e a decisão dividida quase metade. Quem aparece pouco fica perto da média do
circuito em que luta (UFC, liga grande, regional). `--testar` prevê as lutas do UFC de 2025 e 2026
só com o que veio antes de cada ano (perda abaixo de 0,693 é melhor que cara ou coroa).

O resultado (`forca`) é lido por `atletas_refino.py`; não vai para o jogo.
"""
import csv
import sys
from collections import defaultdict
from datetime import datetime
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from carreiras_baixar import norm  # noqa: E402
from carreiras_montar import carreiras, dia  # noqa: E402

GRANDES = ("PFL", "Bellator", "ONE ", "Rizin", "RIZIN", "KSW", "Oktagon", "OKTAGON", "ACA ", "ACB ", "Cage Warriors", "M-1", "LFA", "WEC", "Strikeforce",
           "Brave CF", "UAE Warriors", "Invicta", "Dana White", "DWCS", "Professional Fighters", "Absolute Championship", "Ares", "AMC Fight", "Fight Nights")


def circuito(ev):
    """0 regional, 1 liga grande, 2 UFC."""
    if ev.startswith(("UFC", "Noche UFC", "The Ultimate")):
        return 2
    return 1 if ev.startswith(GRANDES) or any(" " + g.strip() + " " in ev for g in GRANDES) else 0


def partidas(dados, pasta):
    """[(dia, a, b, resultado de a, método, circuito)] sem repetir a luta que está nas duas fichas."""
    por_sid = {v["sid"]: c for c, v in dados.items() if v["sid"]}
    vistos, out, apelido = set(), [], {}

    def quem(x):
        if x["sid"]:
            return por_sid.get(x["sid"], "s:" + x["sid"])
        return x["uid"] or "n:" + norm(x["o"])
    for c, v in dados.items():
        nome = norm(v["e"]["nome"] + " " + v["e"]["sobrenome"])
        apelido.setdefault(nome, c)
        for x in v["l"]:
            if x["r"] in "VDE" and x["o"] != "Adversário não identificado":
                o = quem(x)
                if circuito(x["ev"]) == 2:
                    apelido.setdefault(norm(x["o"]), o)
                chave = (dia(x["d"]) // 4, *sorted((c, o)))
                if chave in vistos or (chave[0] - 1, *chave[1:]) in vistos or (chave[0] + 1, *chave[1:]) in vistos:
                    continue
                vistos.add(chave)
                out.append((dia(x["d"]), c, o, {"V": 1.0, "D": 0.0, "E": 0.5}[x["r"]], x["m"], x["t"], circuito(x["ev"])))
    datas = {r["EVENT"].strip(): datetime.strptime(r["DATE"], "%B %d, %Y").date().toordinal()
             for r in csv.DictReader(open(Path(pasta) / "ufc_event_details.csv", encoding="utf8")) if r["DATE"]}
    for r in csv.DictReader(open(Path(pasta) / "ufc_fight_results.csv", encoding="utf8")):
        d = datas.get(r["EVENT"].strip())
        n = [norm(s) for s in r["BOUT"].split(" vs. ")]
        o = r["OUTCOME"].strip()
        if not d or len(n) != 2 or o not in ("W/L", "L/W", "D/D"):
            continue
        a, b = (apelido.get(s, "n:" + s) for s in n)
        chave = (d // 4, *sorted((a, b)))
        if any((chave[0] + k, *chave[1:]) in vistos for k in (-1, 0, 1)):
            continue
        vistos.add(chave)
        m = r["METHOD"]
        out.append((d, a, b, {"W/L": 1.0, "L/W": 0.0, "D/D": 0.5}[o], "DEC" if m.startswith("Dec") else "TKO", "dividida" if "Split" in m else "", 2))
    return out


def forca(lutas, hoje, tau=5.0, sigma=1.1, fim=1.12, div=0.55, base3=(-0.2, 0.0, 0.2), piso=0.08):
    """{atleta: (força, quanto se sabe dele)} na escala do Bradley-Terry (1 ponto ~ 73% de chance)."""
    nos = {}
    for _d, a, b, *_r in lutas:
        nos.setdefault(a, len(nos))
        nos.setdefault(b, len(nos))
    A = np.array([nos[x[1]] for x in lutas])
    B = np.array([nos[x[2]] for x in lutas])
    S = np.array([x[3] for x in lutas])
    anos = np.array([(hoje - x[0]) / 365.25 for x in lutas])
    W = np.exp(-anos / tau) * (1 - piso) + piso
    W *= np.array([div if "dividida" in x[5] else 1.0 if x[4] == "DEC" else fim for x in lutas])
    C = np.array([x[6] for x in lutas])
    n = len(nos)
    # O circuito de cada um: a média, pelo peso, de onde ele lutou.
    soma = np.bincount(A, W, n) + np.bincount(B, W, n)
    nivel = np.stack([(np.bincount(A, W * (C == k), n) + np.bincount(B, W * (C == k), n)) / np.maximum(soma, 1e-9) for k in range(3)], 1)
    base = nivel @ np.array(base3)
    x = base.copy()
    for _ in range(60):
        p = 1 / (1 + np.exp(-(x[A] - x[B])))
        g = np.bincount(A, W * (S - p), n) - np.bincount(B, W * (S - p), n) - (x - base) / sigma ** 2
        h = np.bincount(A, W * p * (1 - p), n) + np.bincount(B, W * p * (1 - p), n) + 1 / sigma ** 2
        passo = g / h * 0.7
        x += passo
        if np.abs(passo).max() < 1e-4:
            break
    sabe = 1 - (1 / sigma ** 2) / h
    return {k: (float(x[i]), float(sabe[i])) for k, i in nos.items()}


def testar(lutas):
    """Prevê as lutas do UFC de 2025 e de 2026, cada ano só com o que veio antes dele."""
    for tau in (3.0, 5.0, 8.0):
        for sigma in (0.8, 1.1, 1.5):
            par = []
            for ano in (2025, 2026):
                corte = datetime(ano, 1, 1).toordinal()
                f = forca([x for x in lutas if x[0] < corte], corte, tau, sigma)
                par += [(f[x[1]][0] - f[x[2]][0], x[3]) for x in lutas if corte <= x[0] < corte + 365 and x[6] == 2 and x[3] != 0.5 and x[1] in f and x[2] in f]
            acerto = sum((d > 0) == (r > 0.5) for d, r in par) / len(par)
            perda = -sum(np.log(1 / (1 + np.exp(-d if r > 0.5 else d))) for d, r in par) / len(par)
            print("tau %.1f sigma %.2f: %d lutas, acerto %.1f%%, perda %.4f" % (tau, sigma, len(par), 100 * acerto, perda))


if __name__ == "__main__":
    dados = carreiras(Path(sys.argv[1]))
    lutas = partidas(dados, sys.argv[2])
    print(len(lutas), "lutas distintas")
    if "--testar" in sys.argv:
        testar(lutas)
    f = forca(lutas, datetime(2026, 12, 21).toordinal())
    for div in ("M120", "M77", "M70", "M61", "F57", "F52"):
        r = sorted(((f[c][0], v["k"].replace("|", " "), v["e"].get("org", "")) for c, v in dados.items() if v["div"] == div and c in f), reverse=True)[:16]
        print(div, ", ".join("%s%s %.2f" % (n, "(%s)" % o if o else "", x) for x, n, o in r))
