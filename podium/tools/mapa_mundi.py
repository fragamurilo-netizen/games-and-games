#!/usr/bin/env python3
"""Gera data/mapa.json: contorno de cada delegação para a tela de escolha do país.

Fontes: Natural Earth 1:50m (domínio público) no pacote npm world-atlas, códigos do i18n-iso-countries e continentes do countries-list.
python3 tools/mapa_mundi.py PASTA_WORLD_ATLAS PASTA_ISO PASTA_COUNTRIES_LIST
As linhas são simplificadas arco por arco: a fronteira comum a dois países continua comum aos dois.
"""
import json, math, sys

TOL = 0.13          # graus
REGIOES = ["Américas", "Europa", "África", "Ásia", "Oceania"]
DE = {"NA": 0, "SA": 0, "EU": 1, "AF": 2, "AS": 3, "OC": 4}
# quem compete pela Europa no esporte, embora a geografia diga Ásia
EUROPA = {"ISR", "TUR", "CYP", "GEO", "ARM", "AZE", "RUS"}
SEM_ID = {"KOS": "Kosovo"}
AVULSOS = {"TUV": [179.2, -8.5]}


def proj(x, y):
    """Miller: conhecido de todo mundo, sem esticar os polos como o Mercator."""
    y = math.radians(max(-60.0, min(84.0, y)))
    return x, math.degrees(1.25 * math.log(math.tan(math.pi / 4 + 0.4 * y)))


def simplifica(p, tol):
    if len(p) < 3:
        return p
    fica = [False] * len(p)
    fica[0] = fica[-1] = True
    pilha = [(0, len(p) - 1)]
    while pilha:
        a, b = pilha.pop()
        ax, ay = p[a]
        bx, by = p[b]
        dx, dy = bx - ax, by - ay
        L = math.hypot(dx, dy)
        pior, k = 0.0, -1
        for i in range(a + 1, b):
            if L < 1e-9:
                d = math.hypot(p[i][0] - ax, p[i][1] - ay)
            else:
                d = abs((p[i][0] - ax) * dy - (p[i][1] - ay) * dx) / L
            if d > pior:
                pior, k = d, i
        if pior > tol:
            fica[k] = True
            pilha += [(a, k), (k, b)]
    return [q for q, f in zip(p, fica) if f]


def area(p):
    return 0.5 * sum(p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1] for i in range(len(p)))


def centro(p):
    a = area(p)
    x = sum((p[i - 1][0] + p[i][0]) * (p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1]) for i in range(len(p)))
    y = sum((p[i - 1][1] + p[i][1]) * (p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1]) for i in range(len(p)))
    return x / (6 * a), y / (6 * a)


def main(atlas, iso, lista):
    w = json.load(open(atlas + "/countries-50m.json"))
    num = {v[0]: v[2] for v in json.load(open(iso + "/codes.json"))}
    cont = json.load(open(lista + "/countries.min.json"))
    paises = json.load(open("data/paises.json"))["paises"]
    s, t = w["transform"]["scale"], w["transform"]["translate"]
    crus = []
    for a in w["arcs"]:
        x = y = 0
        pts = []
        for d in a:
            x += d[0]
            y += d[1]
            pts.append((x * s[0] + t[0], y * s[1] + t[1]))
        crus.append(pts)

    def anel(ids, tol):
        out = []
        for i in ids:
            p = simplifica(crus[i if i >= 0 else ~i], tol)
            p = p if i >= 0 else p[::-1]
            out += p[1:] if out else p
        out = [proj(*q) for q in out]
        out = out[:-1] if len(out) > 1 and out[0] == out[-1] else out
        return out if len(out) >= 3 or tol == 0.0 else anel(ids, 0.0)

    formas = {}
    for g in w["objects"]["countries"]["geometries"]:
        ps = g.get("arcs", [])
        ps = [ps] if g["type"] == "Polygon" else ps
        formas[g.get("id") or g["properties"]["name"]] = [q[0] for q in ps]
    out = {"regioes": REGIOES, "paises": {}, "outros": []}
    usados = set()

    def empacota(aneis, minimo):
        fs = [(abs(area(p)), p) for p in (anel(a, TOL) for a in aneis) if len(p) >= 3]
        if not fs or max(f[0] for f in fs) < 0.4:
            fs = [(abs(area(p)), p) for p in (anel(a, 0.02) for a in aneis) if len(p) >= 3]
        fs.sort(key=lambda f: -f[0])
        fs = [f for i, f in enumerate(fs) if i == 0 or f[0] > minimo]
        return [[round(c * 100) for q in p for c in (q[0], -q[1])] for _, p in fs], fs

    for c in paises:
        cod = c["cod"]
        k = SEM_ID.get(cod, num.get(c["iso"].upper()))
        usados.add(k)
        e = {"r": 1 if cod in EUROPA else DE[cont[c["iso"].upper()]["continent"]]}
        if k in formas:
            e["f"], fs = empacota(formas[k], 0.06)
            x, y = centro(fs[0][1]) if fs[0][0] > 1e-6 else fs[0][1][0]
        else:
            e["f"] = []
            x, y = proj(*AVULSOS[cod])
        e["c"] = [round(x * 100), round(-y * 100)]
        out["paises"][cod] = e
    for k, aneis in formas.items():
        if k not in usados and k != "010":
            out["outros"] += empacota(aneis, 0.3)[0]
    with open("data/mapa.json", "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, separators=(",", ":"))
    print(sum(len(p) for e in out["paises"].values() for p in e["f"]) // 2, "pontos")


main(*sys.argv[1:4])
