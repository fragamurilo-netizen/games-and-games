#!/usr/bin/env python3
"""Aparência de gente real para o boneco ilustrado: junta a curadoria (data/fonte/rostos.txt) com o que medir.py tirou das fotos
livres (data/fonte/medidos.json) e grava data/mundo/rostos.json {"id sem o Q": ficha enxuta} e data/mundo/cabelos.json (contorno e mechas).

  python3 tools/pipeline/rostos.py          avisa quem não foi achado e qualquer código desconhecido

Quem tem foto medida usa a forma do rosto da foto; cor, penteado, barba, idade dos grisalhos e marcas vêm da curadoria quando ela existe.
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
         "sj": "sob_dist", "st": "subtom", "sd": "sardas", "mu": "musculo", "bt": "batom", "fu": "furo", "co": "covinha", "ol": "bolsa", "de": "dentes"}
OCULOS = {1: "redondo", 2: "quadrado", 3: "fino", 4: "escuro"}


def par(t, padrao):
    v = [float(x) for x in t.split(",")] if t else []
    return (v + padrao[len(v):])[:2] if v else None


def _forma(q):
    """Ajustes que a foto mede melhor do que a memória."""
    return q in FORMA.values() and q not in ("subtom", "sardas", "musculo", "batom", "furo", "covinha", "bolsa", "dentes", "orelha", "abano", "sob_esp", "palpebra")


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
                d[FORMA[q]] = round((-v if q == "sg" else v) / 9 * (1.35 if _forma(FORMA[q]) else 1.0), 2)      # exagera um pouco a forma, como todo bom desenho parecido
            elif q == "pi":
                d["pinta"] = v
            elif q == "oc":
                d["oculos"] = OCULOS[v]
            else:
                ruim.append(f"linha {n}: ajuste {q}")
        fora[str(por[c[0]][1])] = d
    mao = len(fora)
    arq = RAIZ / "data/fonte/medidos.json"
    med = json.loads(arq.read_text(encoding="utf-8")) if arq.exists() else {}
    cab = {}
    for q, m in med.items():
        d = {k: v for k, v in m.items() if k not in ("linhas", "mechas", "branco")}
        if m.get("linhas"):
            cab[q] = [m["linhas"], m["mechas"]]
        if q in fora:
            c = {k: v for k, v in fora[q].items() if not _forma(k)}
            if "barba" not in c: d.pop("barba", None)
            if "oculos" not in c: d.pop("oculos", None)
            d.update(c)
        else:
            d["auto"] = 1
            if "cor" not in d:
                d["cor"] = "grisalho" if m.get("branco", 0) < 0.75 else "branco"
        fora[q] = d
    grava = lambda n, d: (RAIZ / "data/mundo" / n).write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    grava("rostos.json", fora)
    grava("cabelos.json", cab)
    print(f"{len(fora)} rostos: {mao} escritos à mão, {len(med)} medidos em foto, {len(cab)} com o cabelo da foto; {len(ruim)} problemas")
    print("\n".join(ruim[:40]))
    return 1 if ruim else 0


if __name__ == "__main__":
    sys.exit(main())
