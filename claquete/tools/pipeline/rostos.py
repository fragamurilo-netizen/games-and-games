#!/usr/bin/env python3
"""Junta os traços escritos à mão (data/fonte/rostos.txt) com a base e grava data/mundo/rostos.json: {"id sem o Q": ficha enxuta}.

  python3 tools/pipeline/rostos.py          avisa quem não foi achado e qualquer código desconhecido
"""
import json, re, sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
CORES = {"pr": "preto", "ce": "castanho_escuro", "ca": "castanho", "cc": "castanho_claro", "le": "loiro_escuro", "lo": "loiro", "lc": "loiro_claro", "pl": "platinado",
         "re": "ruivo_escuro", "ru": "ruivo", "rc": "ruivo_claro", "gr": "grisalho", "br": "branco"}
OLHOS = {"pr": "preto", "ce": "castanho_escuro", "ca": "castanho", "me": "mel", "ve": "verde", "az": "azul", "ac": "azul_claro", "ci": "cinza"}
FORMA = {"cl": "cab_larg", "tl": "testa_larg", "ta": "testa_alt", "zi": "zigoma", "bo": "bochecha", "ma": "mandibula", "ql": "queixo_larg", "qa": "queixo_alt", "or": "orelha", "ab": "abano",
         "ot": "olho_tam", "oa": "olho_abre", "og": "olho_giro", "od": "olho_dist", "of": "olho_fundo", "pa": "palpebra", "sa": "sob_alt", "se": "sob_esp", "sr": "sob_arco", "sg": "sob_giro",
         "nc": "nariz_comp", "nl": "nariz_larg", "np": "nariz_ponte", "nt": "nariz_ponta", "na": "nariz_arreb", "bl": "boca_larg", "ba": "boca_alt", "ls": "labio_sup", "li": "labio_inf", "lr": "labio_arco",
         "st": "subtom", "sd": "sardas", "mu": "musculo", "bt": "batom"}
OCULOS = {1: "redondo", 2: "quadrado", 3: "fino", 4: "escuro"}


def par(t, padrao):
    v = [float(x) for x in t.split(",")] if t else []
    return (v + padrao[len(v):])[:2] if v else None


def main():
    gd = (RAIZ / "scripts/arte/cabelo.gd").read_text(encoding="utf-8")
    estilos = set(re.findall(r'^\t"(\w+)": \{"t"', gd, re.M))
    barbas = set(re.findall(r'"(\w+)": \[', (RAIZ / "scripts/arte/pelos.gd").read_text(encoding="utf-8")))
    por = {}
    for g in json.loads((RAIZ / "data/mundo/gente.json").read_text(encoding="utf-8")):
        s = g[16]
        fama = max([int(s[i:i + 2]) for i in range(0, len(s), 2)] or [0])
        if g[1] not in por or fama > por[g[1]][0]:
            por[g[1]] = (fama, g[0], g[3])
    fora, ruim = {}, []
    for n, l in enumerate((RAIZ / "data/fonte/rostos.txt").read_text(encoding="utf-8").splitlines(), 1):
        if not l.strip() or l.startswith("#"):
            continue
        c = (l.split("|") + [""] * 9)[:9]
        if c[0] not in por:
            ruim.append(f"linha {n}: {c[0]} não está na base")
            continue
        d = {"pele": round(int(c[1]) / 99, 2), "cabelo": c[2], "cor": CORES.get(c[3], ""), "olhos": OLHOS.get(c[4], "")}
        if c[2] not in estilos or not d["cor"] or not d["olhos"] or (c[5] and c[5] not in barbas):
            ruim.append(f"linha {n}: {c[0]}: {c[2]} {c[3]} {c[4]} {c[5]}")
            continue
        if c[5]:
            d["barba"] = c[5]
        if par(c[6], [0, 1.0]):
            d["gris_ini"], d["gris_vel"] = par(c[6], [0, 1.0])
        if par(c[7], [0, 1.0]):
            d["calv_ini"], d["calv_vel"] = par(c[7], [0, 1.0])
        for q, v in re.findall(r"([a-z]{2})(-?\d)", c[8]):
            v = int(v)
            if q in FORMA:
                d[FORMA[q]] = round(v / 9, 2)
            elif q == "pi":
                d["pinta"] = v
            elif q == "oc":
                d["oculos"] = OCULOS[v]
            else:
                ruim.append(f"linha {n}: ajuste {q}")
        fora[str(por[c[0]][1])] = d
    (RAIZ / "data/mundo/rostos.json").write_text(json.dumps(fora, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(len(fora), "rostos;", len(ruim), "problemas")
    print("\n".join(ruim[:40]))
    return 1 if ruim else 0


if __name__ == "__main__":
    sys.exit(main())
