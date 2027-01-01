#!/usr/bin/env python3
"""Compara o motor com lutas de verdade, por peso e por tipo de lutador.

    python3 tools/comportamento.py [--n=150] [--seed=11] [--check]
    python3 tools/comportamento.py --ler=PASTA        (só lê medidas já feitas)

Roda tools/comportamento_probe.gd em quatro processos (um quarto das categorias em cada), soma as
fatias e mostra jogo e UFC lado a lado. Os números reais estão em tools/comportamento_real.json
(UFCStats, 2014 a 2026). Como ler e o que fazer com eles: docs/COMPORTAMENTO_REAL.md.
"""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
DIVS = ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120", "F52", "F57", "F61"]
TIPOS = ["pressao", "contragolpe", "nocauteador", "distancia", "sprawl", "wrestleboxe", "grade",
         "pressao_chao", "controle", "finalizador", "brigador", "completo"]
# Colunas: chave, título curto, folga aceita por peso e por tipo no --check (None = só informa).
COLS = [("tent_min", "tent/min", 1.6), ("certo_min", "certo/min", 0.8), ("precisao", "prec%", 6),
        ("perna", "perna%", 7), ("corpo", "corpo%", 7), ("clinch", "clinch%", 6), ("chao", "chão%", 6),
        ("queda_tent_15", "qtent/15", 1.4), ("queda_15", "queda/15", 0.6), ("controle", "ctrl%", 6),
        ("fin_15", "fin/15", 0.3), ("kd_15", "kd/15", 0.16), ("ko", "KO", 8), ("fin", "FIN", 7), ("dec", "DEC", 9)]


def rodar(n, seed):
    pasta = Path(tempfile.mkdtemp(prefix="comportamento_"))
    ps = []
    for p in range(4):
        env = dict(os.environ, XDG_DATA_HOME=tempfile.mkdtemp())
        ps.append(subprocess.Popen(["godot", "--headless", "--path", str(HERE.parent), "--script",
                                    "res://tools/comportamento_probe.gd", "--", f"--n={n}", f"--seed={seed}",
                                    f"--parte={p}/4", f"--saida={pasta}/p{p}.json"],
                                   env=env, stdout=open(pasta / f"p{p}.log", "w"), stderr=subprocess.STDOUT))
    for p in ps:
        p.wait()
    for log in pasta.glob("*.log"):
        if "ERROR" in log.read_text(errors="replace"):
            print(log.read_text(errors="replace")[-1500:])
            sys.exit(1)
    return pasta


def somar(pasta):
    acc = {}
    for f in sorted(Path(pasta).glob("*.json")):
        for g, ks in json.loads(f.read_text()).items():
            d = acc.setdefault(g, {})
            for k, v in ks.items():
                d[k] = d.get(k, 0.0) + v
    for g in list(acc):
        if g.startswith("peso:"):
            sx = acc.setdefault("peso:" + g[5], {})
            for k, v in acc[g].items():
                sx[k] = sx.get(k, 0.0) + v
    return acc


def linha(d):
    g = lambda k: d.get(k, 0.0)
    mins = max(1e-6, g("secs") / 60.0)
    cert = max(1.0, g("sig_land"))
    tent = max(1.0, g("sig_att"))
    n = max(1.0, g("n"))
    return {
        "n": n, "tent_min": g("sig_att") / mins, "certo_min": g("sig_land") / mins, "precisao": 100 * g("sig_land") / tent,
        "cabeca": 100 * g("head") / cert, "corpo": 100 * g("body") / cert, "perna": 100 * g("legs") / cert,
        "distancia": 100 * g("a_solto") / tent, "clinch": 100 * g("a_clinch") / tent, "chao": 100 * g("a_chao") / tent,
        "queda_tent_15": 15 * g("td_att") / mins, "queda_15": 15 * g("td") / mins, "queda_precisao": 100 * g("td") / max(1.0, g("td_att")),
        "controle": 100 * g("ctrl") / max(1.0, g("secs")), "fin_15": 15 * g("sub_att") / mins, "kd_15": 15 * g("kd") / mins,
        "kd_100": 100 * g("kd") / max(1.0, g("head")), "min_luta": g("secs") / 60.0 / n,
        "ko": 100 * g("m_KO") / n, "fin": 100 * g("m_FIN") / n, "dec": 100 * (g("m_DEC") + g("m_EMP")) / n,
        "vence": 100 * g("win") / n, "vence_ko": 100 * g("w_KO") / n, "vence_fin": 100 * g("w_FIN") / n, "perde_ko": 100 * g("l_KO") / n,
        "t_solto": 100 * g("s_solto") / max(1.0, g("secs")), "t_clinch": 100 * g("s_clinch") / max(1.0, g("secs")), "t_chao": 100 * g("s_chao") / max(1.0, g("secs")),
    }


def tabela(titulo, jogo, real, nomes):
    print(f"\n{titulo}  (jogo / UFC)")
    print("%-14s %5s " % ("", "n") + " ".join("%11s" % c[1] for c in COLS))
    fora = []
    for k in nomes:
        if k not in jogo or k not in real:
            continue
        a, b = jogo[k], real[k]
        cel = []
        for key, nome, folga in COLS:
            marca = "*" if folga is not None and abs(a[key] - b[key]) > folga else " "
            if marca == "*":
                fora.append((k, nome, round(a[key], 2), round(b[key], 2)))
            dec = 2 if b[key] < 2 else 1
            cel.append("%11s" % (f"{a[key]:.{dec}f}/{b[key]:.{dec}f}{marca}"))
        print("%-14s %5d " % (k, a["n"]) + " ".join(cel))
    return fora


def main():
    args = {a.split("=")[0]: (a.split("=", 1) + [""])[1] for a in sys.argv[1:]}
    pasta = args.get("--ler") or rodar(int(args.get("--n", 150)), int(args.get("--seed", 11)))
    acc = somar(pasta)
    real = json.loads((HERE / "comportamento_real.json").read_text())
    jogo = {g: linha(d) for g, d in acc.items() if g.split(":")[0] in ("peso", "tipo", "par")}
    fora = tabela("POR PESO", {k[5:]: v for k, v in jogo.items() if k.startswith("peso:")}, real["peso"], ["M", "F"] + DIVS)
    tabela("POR TIPO", {k[5:]: v for k, v in jogo.items() if k.startswith("tipo:")}, real["tipo"], TIPOS)
    tabela("POR CONFRONTO", {k[4:]: v for k, v in jogo.items() if k.startswith("par:")}, real["par"], sorted(real["par"]))
    print("\nRITMO POR ROUND nas decisões (tentativas por lado, jogo / UFC)")
    for R in (3, 5):
        for k in DIVS:
            d = acc.get(f"dec{R}:{k}")
            ref = real["rounds"].get(f"{k}:{R}")
            if not d or not ref or d.get("n1", 0) < 20:
                continue
            p = []
            for r in range(1, R + 1):
                n = max(1.0, d.get(f"n{r}", 0.0))
                p.append("%.0f/%.0f perna %.0f/%.0f%%" % (d.get(f"sig_att{r}", 0) / n, ref[str(r)]["tent"],
                         100 * d.get(f"legs{r}", 0) / max(1.0, d.get(f"sig_land{r}", 1.0)), ref[str(r)]["perna"]))
            print("  %-5s %dR  " % (k, R) + "   ".join(p))
    print("\nFIM POR ROUND entre as lutas vivas (% KO + % finalização, jogo / UFC)")
    for k in DIVS:
        d = acc.get(f"vivas:{k}")
        ref = real["vivas"].get(k)
        if not d or not ref:
            continue
        p = []
        for r in (1, 2, 3):
            n = max(1.0, d.get(f"r{r}", 0.0))
            p.append("%.0f+%.0f / %.0f+%.0f" % (100 * d.get(f"KO{r}", 0) / n, 100 * d.get(f"FIN{r}", 0) / n, ref[str(r)]["ko"], ref[str(r)]["fin"]))
        print("  %-5s " % k + "    ".join(p))
    if "--check" in args:
        print("\nFora da folga por peso: %d" % len(fora))
        for f in fora:
            print("  ", *f)
        sys.exit(1 if len(fora) > 0 else 0)


if __name__ == "__main__":
    main()
