#!/usr/bin/env python3
"""Cortes de cabelo e barbas de 2026/27: do catálogo em medida de barbeiro para as tabelas do jogo.

    python3 tools/cortes/gera.py            grava as linhas novas no fim das tabelas
    python3 tools/cortes/gera.py --lista    só mostra o que sairia

O catálogo está em catalogo.py, em centímetros e milímetros. Daqui saem, sempre com o mesmo tamanho:
FaceGen.HAIR_STYLES, FaceGen.STYLE_TEX_W, PortraitView.STYLE_P (a receita do desenho, com a medida real no campo
"real") e, das barbas, FaceGen.BEARDS, BEARD_PARTS, BEARD_MIN_CAP e BEARD_POP. As linhas ficam entre marcas; rodar de
novo troca só o que está entre elas, e a ordem do catálogo é a do save: linha nova entra sempre no fim.
"""
import json
import os
import re
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from catalogo import BARBAS, CABELOS  # noqa: E402

JOGO = os.path.dirname(os.path.dirname(AQUI))
FACE = os.path.join(JOGO, "scripts/generation/face_gen.gd")
RETRATO = os.path.join(JOGO, "scripts/ui/components/portrait_view.gd")
ABRE = "\t# cortes 2026/27: inicio (tools/cortes/gera.py)"
FECHA = "\t# cortes 2026/27: fim"
# Índice do primeiro corte desta leva (FaceGen.HS_V27).
PRIMEIRO = 448


def perto(v, a, b):
    return max(a, min(b, v))


def fio(c):
    """Nome do fio no desenho, pelo diâmetro do cacho em milímetros."""
    d = c.get("cacho", 0)
    if c.get("locs"):
        return "locs"
    return "str" if d <= 0 else ("wavy" if d >= 22 else ("curl" if d >= 8 else "coil"))


def receita_cabelo(c):
    tx = fio(c)
    alto, lado, nuca = c["alto"], c["lado"], c["nuca"]
    d = c.get("degrade") or {}
    f = c.get("franja") or {}
    r = c.get("risca") or {}
    t = c.get("tranca") or {}
    preso = c.get("preso", "")
    sai = c.get("sentido", "natural")
    p = {}
    # Altura do volume sobre o couro, em centímetros: o cabelo liso deita, o crespo fica de pé.
    sobe = {"str": .22, "wavy": .30, "curl": .42, "coil": .80, "locs": .30}[tx]
    sobe = max(sobe, {"cima": .80, "topete": .55}.get(sai, 0.0))
    vol = c.get("volume", min(max(alto), 14.0) * sobe)
    vol_lado = c.get("volume_lado", min(lado, 14.0) * {"str": .20, "wavy": .28, "curl": .42, "coil": .80, "locs": .30}[tx])
    if max(alto) <= 1.3 and not t and not c.get("locs"):
        p["tx"] = "waves" if c.get("ondas360") else ("dots" if max(alto) <= .9 and tx != "coil" else tx)
        p["tp"] = round(perto(max(alto) / 11.5 * .9, .004, .1), 3)
        p["sd"] = round(perto(lado / 11.5 * .6, 0., .06), 3)
        p["op"] = round(perto(.42 + .62 * max(alto), .28, .97), 2)
    else:
        p["tx"] = tx
        p["tp"] = round(perto((vol / 11.5 - .03) / .85, .03, .62), 3)
        p["sd"] = round(perto((vol_lado / 11.5 - .025) / .8, 0., .5), 3)
    fd = {"": 0, "taper": 1, "baixo": 1, "medio": 2, "alto": 5, "undercut": 3, "burst": 4, "drop": 2, "temporal": 1}[d.get("tipo", "")]
    if fd == 2 and d.get("pente", 1) <= .1:
        fd = 5
    if fd:
        p["fd"] = fd
        if fd >= 2:
            p["sd"] = min(p["sd"], .03)
        if fd == 3:
            p["sa"] = round(perto(d.get("pente", 1) * .05, .05, .3), 2)
    if c.get("contorno"):
        p["lu"] = 1
    forma = f.get("tipo", "")
    if forma:
        cm = f.get("cm", 4)
        p["fr"] = {"reta": "fringe", "edgar": "edgar", "lateral": "side_fringe" if cm < 9 else "side_fringe_long", "cortina": "curtain",
                   "V": "crop", "texturizada": "crop"}[forma]
        if tx in ("curl", "coil"):
            p["fr"] = "curl_fringe"
        p["hl"] = round(perto(cm * .022, .05, .30), 3)
        p["fl"] = 1 if forma == "lateral" else (3 if forma == "cortina" else 2)
        if forma in ("V", "texturizada"):
            p["shards"] = round(.6 + .8 * c.get("desalinho", .3), 2)
    elif sai == "topete":
        p["fr"] = "quiff" if vol < 5 else "pomp"
        p["ph"] = round(perto(vol / 3.4, .7, 1.6), 2)
    if r:
        lado_r = {"meio": .01, "esquerda": .12, "direita": .12, "baixa": .17}[r.get("lado", "esquerda")]
        p["part_at"] = lado_r
        chave = "fr2" if "fr" in p else "fr"
        p[chave] = "shaved_part" if r.get("navalha") else "part"
        p.setdefault("fl", 3 if r.get("lado") == "meio" else 1)
    if "fl" not in p:
        p["fl"] = {"tras": 0, "topete": 0, "lado": 1, "frente": 2, "cai": 3}.get(sai, 1)
    if c.get("crista"):
        p["sp"] = 4
        p["fd"] = p.get("fd", 3)
    elif tx in ("curl", "coil") and not t:
        p["sp"] = 3
    elif c.get("desalinho", 0) >= .6 and "sp" not in p:
        p["sp"] = 5
    if c.get("gel"):
        p["gl"] = round(.5 * c["gel"], 2)
    # Nuca e comprimento solto.
    solto = max(nuca, alto[2])
    if t:
        tipo = t["tipo"]
        cm = t.get("cm", 0)
        if tipo in ("nago", "costura", "embutida"):
            p.update({"tx": "str", "fr": "dutch", "bn": t["fileiras"], "fan": .1, "gap": round(perto(t.get("vao", 3) * .008, 0., .05), 3)})
            p["tp"] = round(perto(t["mm"] * .0045, .03, .11), 3)
            p["sd"] = round(p["tp"] * .7, 3) if not fd else min(.04, round(p["tp"] * .6, 3))
            des = t.get("desenho", "reto")
            p.update({"curva": {"loop": .12}, "s": {"sweep": .09, "wave": 2}, "leque": {"fan": .36, "loop": .08}, "zigue-zague": {"tx": "braid_zig", "fr": "dutch"},
                      "lateral": {"hook": .16}, "coracao": {"loop": .18, "hook": .05}, "reto": {}, "fulani": {"fan": .22, "gap": .03}, "losango": {"sweep": .06, "wave": 2, "loop": .07}, "coroa": {"loop": .18}}[des])
            onde = t.get("presa", "")
            if onde in ("nuca", "solta"):
                p["tl"] = round(perto(cm / 20., 0., 1.5), 2)
        elif tipo == "twist":
            p.update({"tx": "coil", "fr": "twists"})
            if cm >= 11:
                p.update({"bk": "braids", "lk": round(perto(cm / 17., .4, 1.6), 2)})
        elif tipo == "box":
            p.update({"tx": "braid", "bk": "braids", "fr": "braid_locks", "lk": round(perto(cm / 17., .4, 1.7), 2), "tp": .06, "sd": .04})
            if fd:
                p["sd"] = 0.0
    elif c.get("locs"):
        p["fr"] = "locs_top" if solto < 11 else p.get("fr", "locs_top")
        if solto >= 11:
            p.update({"bk": "dreads", "lk": round(perto(solto / 17., .4, 1.6), 2), "sb": .1})
    if preso:
        p["bk"] = {"coque alto": "bun", "samurai": "knot", "coque baixo": "bun_low", "rabo": "pony", "puff": "puff", "puffs": "puffs2", "dois coques": "puffs2"}[preso]
        if preso == "rabo":
            p["height"] = {"alto": .88, "medio": .5, "baixo": .2}[c.get("altura", "alto")]
            p["tail"] = {"str": "str", "wavy": "wavy", "curl": "curl", "coil": "curl", "locs": "str"}[tx]
        if c.get("no"):
            p["knot"] = {"trancado": "woven", "solto": "loose", "liso": "polished"}[c["no"]]
        if not t:
            p["tp"], p["sd"] = min(p["tp"], .11), min(p["sd"], .09)
    elif not t and not c.get("locs"):
        if c.get("mullet"):
            p["bk"] = "mullet"
        elif solto >= 20 or nuca >= 20:
            p["bk"] = "curly_long" if tx in ("curl", "coil") else "long"
            p["lk"] = round(perto(solto / 27., .8, 1.7), 2)
            p["fr"] = p.get("fr", "locks")
        elif nuca >= 10:
            p["bk"] = "long_short"
            p["lk"] = round(perto(nuca / 18., .45, 1.1), 2)
            p["fr"] = p.get("fr", "locks")
        elif nuca >= 3.5 and not fd:
            p["sb"] = round(perto(nuca * .03, .05, .3), 2)
    if c.get("mechas_soltas"):
        p["frame"] = round(c["mechas_soltas"], 2)
        p["wisp"] = round(.5 + .5 * c["mechas_soltas"], 2)
    cor = c.get("cor") or {}
    if cor.get("ponta") or cor.get("mechas"):
        p["tone"] = cor.get("mechas") or cor["ponta"]
        p["streak"] = round(cor.get("quanto", .8), 2)
        p["ribbon"] = .3
    if c.get("desenho"):
        p["razor"] = c["desenho"]
    p.update(c.get("desenha", {}))
    p["real"] = medida_cabelo(c)
    return p


def medida_cabelo(c):
    """A medida de barbeiro, que é de onde o 3D tira o fio."""
    m = {"alto": [float(v) for v in c["alto"]], "lado": float(c["lado"]), "nuca": float(c["nuca"])}
    for k in ("degrade", "franja", "risca", "tranca", "cor"):
        if c.get(k):
            m[k] = c[k]
    m["sentido"] = c.get("sentido", "natural")
    m["cacho"] = float(c.get("cacho", 0))
    m["mecha"] = float(c.get("mecha", 5))
    m["desalinho"] = float(c.get("desalinho", .2))
    for k in ("volume", "volume_lado", "camadas", "gel", "preso", "altura", "no", "mechas_soltas", "mullet", "crista", "contorno", "desenho", "ponta", "orelha", "locs", "ondas360"):
        if c.get(k) not in (None, "", 0, False):
            m[k] = c[k]
    return m


BIGODE = {"": 0, "natural": 1, "lapis": 2, "ferradura": 3, "cheio": 4, "aparado": 1, "ingles": 5, "guidao": 6, "fu manchu": 7, "morsa": 8, "chevron": 4, "caido": 3, "dividido": 1}


def receita_barba(b):
    boch, cost, mand, queixo, big, mosca = (float(b[k]) for k in ("bochecha", "costeleta", "mandibula", "queixo", "bigode", "mosca"))
    longo = max(mand, queixo, boch)
    p = {
        "ch": {"": 0.0, "baixa": .12, "media": .2, "alta": .3, "natural": .26, "arco": .16}[b.get("linha_bochecha", "") if boch > 0 else ""],
        "sd": 1.0 if cost > 0 else 0.0,
        "jw": 1.0 if mand > 0 else 0.0,
        "cn": round(perto(.35 + queixo * .08, 0., 1.), 2) if queixo > 0 else 0.0,
        "mu": BIGODE[b.get("bigode_forma", "natural")] if big > 0 else 0,
        "so": 1.0 if mosca > 0 else 0.0,
        "nk": {"": 0.0, "alta": 0.0, "media": .12, "baixa": .25, "natural": .5}[b.get("linha_pescoco", "")],
        "ln": round(perto(longo / 105., 0., .72), 3),
        "op": round(perto(.44 + longo * .085, .3, .97), 2),
        "sh": round(float(b.get("nitidez", .3)), 2),
        "pt": round(float(b.get("falhas", 0.)), 2),
        "tx": 0 if longo <= 1.6 else 1,
    }
    # Bigode ou costeleta sozinhos, ou bem mais compridos que o resto: o fio é cheio ali e ralo no resto do rosto.
    so_ele = max(big, cost if boch == 0 and mand == 0 else 0.)
    if so_ele >= 3 and so_ele >= longo * 3:
        p["op"], p["tx"] = .92, 1
        ralo = round(perto(.16 + .12 * longo, 0., .5), 2)
        for k, mm in (("sd", cost), ("jw", mand), ("cn", queixo)):
            if 0 < mm < so_ele:
                p[k] = ralo
        if 0 < mosca < 3:
            p["so"] = ralo
    if boch > 0:
        p["cl"] = 1.0
    if longo >= 14:
        p["hw"], p["cnw"] = .9, (2.3 if longo >= 35 else 1.5)
    p.update({"": {}, "redonda": {"rd": 1.1}, "quadrada": {"sq": .9, "rd": .6}, "ponta": {"pp": 1.0}, "bifurcada": {"cleft": .8}, "triangulo": {"tri": 1.0, "cnw": .9}, "natural": {}}[b.get("forma", "")])
    if b.get("degrade"):
        p["fd"] = round(float(b["degrade"]), 2)
    if b.get("cacho", 0) and b["cacho"] < 9:
        p["cr"] = 1.0
    if b.get("linha_bochecha") == "arco":
        p["bend"] = .7
    p.update(b.get("desenha", {}))
    p["real"] = {k: b[k] for k in ("bochecha", "costeleta", "mandibula", "queixo", "bigode", "mosca")}
    p["real"] = {k: float(v) for k, v in p["real"].items()}
    for k in ("linha_bochecha", "linha_pescoco", "forma", "bigode_forma", "falhas", "nitidez", "degrade", "cacho", "cor"):
        if b.get(k) not in (None, "", 0):
            p["real"][k] = b[k]
    return p


def gd(v):
    """Valor em GDScript."""
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, str):
        return json.dumps(v, ensure_ascii=False)
    if isinstance(v, float):
        s = ("%.4f" % v).rstrip("0").rstrip(".")
        return s + ".0" if "." not in s else s
    if isinstance(v, dict):
        return "{" + ", ".join("%s: %s" % (json.dumps(k, ensure_ascii=False), gd(x)) for k, x in v.items()) + "}"
    if isinstance(v, (list, tuple)):
        return "[" + ", ".join(gd(x) for x in v) + "]"
    return str(v)


def fim_da_tabela(t, nome):
    """Posição do colchete que fecha a constante."""
    i = t.index("const %s" % nome)
    j = t.index("= [", i) + 2
    d, aspas = 0, False
    k = j
    while True:
        ch = t[k]
        if ch == '"' and t[k - 1] != "\\":
            aspas = not aspas
        elif ch == "#" and not aspas:
            k = t.index("\n", k)
            continue
        elif not aspas:
            if ch == "[":
                d += 1
            elif ch == "]":
                d -= 1
                if d == 0:
                    return j, k
        k += 1


def grava(t, nome, linhas):
    j, k = fim_da_tabela(t, nome)
    corpo = t[j:k]
    if ABRE in corpo:
        corpo = corpo[:corpo.index(ABRE)] + corpo[corpo.index(FECHA) + len(FECHA):].lstrip("\n")
    corpo = corpo.rstrip()
    if not corpo.endswith(",") and "#" not in corpo.split("\n")[-1]:
        corpo += ","
    return t[:j] + corpo + "\n" + ABRE + "\n" + "\n".join(linhas) + "\n" + FECHA + "\n" + t[k:]


# Peso do corte no sorteio das lutadoras: preso e trançado é como se luta; solto e comprido é da foto, mais raro.
MULHER = {"tranca": 2.1, "preso": 1.7, "twist": 1.3, "locs": 1.1, "bob": .75, "curto": .75, "mullet": .8, "afro": .7, "medio": .55, "cacho": .55,
          "longo": .45}
# (× 1,8 em todos: perto de três em cada dez lutadoras geradas saem com um corte de 2026/27.)


def pesos_mulher(t, primeiro):
    """Acrescenta os cortes novos no fim de cada um dos quatro dicionários de FEM_STYLE_W (liso, ondulado, cacheado, crespo)."""
    j, k = fim_da_tabela(t, "FEM_STYLE_W")
    corpo = t[j:k]
    marca = "\t\t# cortes 2026/27 (tools/cortes/gera.py)\n"
    partes, i = [], 0
    for fio_i in range(4):
        fim = corpo.index("}", i)
        bloco = corpo[i:fim]
        if marca in bloco:
            bloco = bloco[:bloco.index(marca)]
        bloco = bloco.rstrip().rstrip(",")
        pares = []
        for n, c in enumerate(CABELOS):
            w = 0.0 if c["sexo"] == "m" else c["pesos"][fio_i] * MULHER[c["familia"]] * 1.8
            if w >= .005:
                pares.append("%d: %s" % (primeiro + n, gd(round(w, 2) or .01)))
        linhas = ["\t\t" + ", ".join(pares[q:q + 11]) for q in range(0, len(pares), 11)]
        partes.append(bloco + ",\n" + marca + ",\n".join(linhas))
        i = fim + 1
    return t[:j] + "}".join(partes) + "}" + corpo[i:] + t[k:]


def main():
    nomes = [c["nome"] for c in CABELOS] + [b["nome"] for b in BARBAS]
    assert len(set(nomes)) == len(nomes), "nome repetido: %s" % [n for n in nomes if nomes.count(n) > 1]
    cab = [(c, receita_cabelo(c)) for c in CABELOS]
    bar = [(b, receita_barba(b)) for b in BARBAS]
    if "--lista" in sys.argv:
        for c, p in cab + bar:
            print(c["nome"], gd(p))
        return
    t = open(FACE, encoding="utf-8").read()
    t = grava(t, "HAIR_STYLES", ["\t%s," % gd(c["nome"]) for c, _ in cab])
    # Corte de mulher não entra no sorteio dos homens.
    t = grava(t, "STYLE_TEX_W", ["\t%s, # %s" % (gd([float(x) * (c["sexo"] != "f") for x in c["pesos"]]), c["nome"]) for c, _ in cab])
    t = pesos_mulher(t, PRIMEIRO)
    t = grava(t, "BEARDS", ["\t%s," % gd(b["nome"]) for b, _ in bar])
    t = grava(t, "BEARD_PARTS", ["\t%s, # %s" % (gd(p), b["nome"]) for b, p in bar])
    t = grava(t, "BEARD_MIN_CAP", ["\t%s, # %s" % (gd(float(b["genetica"])), b["nome"]) for b, _ in bar])
    t = grava(t, "BEARD_POP", ["\t%s, # %s" % (gd(float(b["peso"])), b["nome"]) for b, _ in bar])
    open(FACE, "w", encoding="utf-8").write(t)
    t = open(RETRATO, encoding="utf-8").read()
    t = grava(t, "STYLE_P", ["\t%s, # %s" % (gd(p), c["nome"]) for c, p in cab])
    open(RETRATO, "w", encoding="utf-8").write(t)
    print("%d cabelos e %d barbas" % (len(cab), len(bar)))


if __name__ == "__main__":
    main()
