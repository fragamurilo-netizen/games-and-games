#!/usr/bin/env python3
"""Aparência de gente real para o boneco ilustrado: junta a curadoria (data/fonte/rostos.txt) com o que medir.py tirou das fotos
livres (data/fonte/medidos.json) e grava data/mundo/rostos.json {"id sem o Q": ficha enxuta} e data/mundo/cabelos.json (contorno e mechas).

  python3 tools/pipeline/rostos.py          avisa quem não foi achado e qualquer código desconhecido

Quem tem foto medida usa a forma do rosto da foto; cor, penteado, barba, idade dos grisalhos e marcas vêm da curadoria quando ela existe.
"""
import json, math, random, re, sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
CORES = {"pr": "preto", "ce": "castanho_escuro", "ca": "castanho", "cc": "castanho_claro", "le": "loiro_escuro", "lo": "loiro", "lc": "loiro_claro", "pl": "platinado",
         "re": "ruivo_escuro", "ru": "ruivo", "rc": "ruivo_claro", "gr": "grisalho", "br": "branco"}
OLHOS = {"pr": "preto", "ce": "castanho_escuro", "ca": "castanho", "me": "mel", "ve": "verde", "az": "azul", "ac": "azul_claro", "ci": "cinza"}
FORMA = {"cl": "cab_larg", "tl": "testa_larg", "ta": "testa_alt", "zi": "zigoma", "bo": "bochecha", "ma": "mandibula", "ql": "queixo_larg", "qa": "queixo_alt", "or": "orelha", "ab": "abano",
         "ot": "olho_tam", "oa": "olho_abre", "og": "olho_giro", "od": "olho_dist", "of": "olho_fundo", "pa": "palpebra", "sa": "sob_alt", "se": "sob_esp", "sr": "sob_arco", "sg": "sob_giro",
         "nc": "nariz_comp", "nl": "nariz_larg", "np": "nariz_ponte", "nt": "nariz_ponta", "na": "nariz_arreb", "bl": "boca_larg", "ba": "boca_alt", "ls": "labio_sup", "li": "labio_inf", "lr": "labio_arco",
         "sj": "sob_dist", "st": "subtom", "sd": "sardas", "mu": "musculo", "bt": "batom", "fu": "furo", "co": "covinha", "ol": "bolsa", "de": "dentes",
         "qp": "queixo_ponta", "nu": "nariz_curva", "nf": "nariz_fenda", "nz": "nariz_asa", "oq": "olho_caido", "oe": "olheira", "su": "sulco", "bc": "boca_canto", "lo": "lobulo", "bi": "bico"}
DETALHE = ("queixo_ponta", "nariz_curva", "nariz_fenda", "nariz_asa", "olho_caido", "olheira", "sulco", "boca_canto", "lobulo", "bico")
VARIA = ["cab_larg", "testa_alt", "zigoma", "bochecha", "mandibula", "queixo_larg", "queixo_alt", "olho_tam", "olho_abre", "olho_giro", "olho_dist", "sob_alt", "sob_esp", "sob_arco", "nariz_comp", "nariz_larg", "nariz_ponta",
         "nariz_ponte", "nariz_arreb", "boca_larg", "boca_alt", "labio_sup", "labio_inf"]
VIZINHOS = {"longo_liso": ["longo_lado"], "longo_lado": ["longo_liso", "longo_ondas"], "longo_ondas": ["longo_lado"], "longo_cachos": ["longo_ondas"], "chanel": ["medio"], "social": ["lado"], "lado": ["social"], "topete": ["tras"], "espetado": ["topete"],
            "cesar": ["social"], "cacheado_curto": ["social"]}   # um molde serve também aos penteados próximos
FORA_DE_MOLDE = set("37459 42869 80405 37628 39476 193517 43044 189489 36301 101797 873 3840847 40504 455898 37079 81328 202589 882 188955 44437 193815 185140 178348 165219 160432 36767 44467 2023710 40096".split())   # cabelo preso, cortado pela foto ou torto: vale para a pessoa, não serve de molde
OCULOS = {1: "redondo", 2: "quadrado", 3: "fino", 4: "escuro"}


def par(t, padrao):
    v = [float(x) for x in t.split(",")] if t else []
    return (v + padrao[len(v):])[:2] if v else None


def _forma(q):
    """Ajustes que a foto mede melhor do que a memória."""
    return q in FORMA.values() and q not in ("subtom", "sardas", "musculo", "batom", "furo", "covinha", "bolsa", "dentes", "orelha", "abano", "sob_esp", "palpebra") and q not in DETALHE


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
                v = -v if q == "sg" else v
                # exagera a forma, e mais ainda os ajustes pequenos, como todo bom desenho parecido: 2 já se nota, 9 é o dobro do desvio comum
                d[FORMA[q]] = round(math.copysign(2.0 * (abs(v) / 9) ** 0.75, v), 2) if _forma(FORMA[q]) else round(v / 9, 2)
            elif q == "pi":
                d["pinta"] = v
            elif q == "oc":
                d["oculos"] = OCULOS[v]
            else:
                ruim.append(f"linha {n}: ajuste {q}")
        # o que a curadoria não diz varia de leve, sempre igual para a mesma pessoa: duas pessoas nunca saem com o mesmo molde
        r = random.Random(por[c[0]][1])
        for k in VARIA:
            d.setdefault(k, round(max(-0.8, min(0.8, r.gauss(0, 0.34))), 2))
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
    # penteados que servem de molde para quem não tem foto medida: {sexo: {penteado: [[id, giro, inclinação], ...]}}
    sexo = {v[1]: v[2] for v in por.values()}
    moldes = {"F": {}, "M": {}}
    for q in cab:
        e = fora[q].get("cabelo", "")
        if e and int(q) in sexo and q not in FORA_DE_MOLDE and abs(fora[q].get("vira", 0)) <= 20:
            for x in {e} | set(VIZINHOS.get(e, [])):
                moldes[sexo[int(q)]].setdefault(x, []).append([q, fora[q].get("vira", 0), fora[q].get("ergue", 0)])
    grava("penteados.json", moldes)
    print(f"{len(fora)} rostos: {mao} escritos à mão, {len(med)} medidos em foto, {len(cab)} com o cabelo da foto; {len(ruim)} problemas")
    print("\n".join(ruim[:40]))
    return 1 if ruim else 0


if __name__ == "__main__":
    sys.exit(main())
