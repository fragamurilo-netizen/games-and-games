#!/usr/bin/env python3
"""Converte o corpo base do MakeHuman (via MPFB2, ativos CC0) para os dados do Work Day.

Uso: python3 tools/content/gerar_makehuman.py CAMINHO/mpfb2/src/mpfb/data

Lê a malha base (base.obj, 19158 vértices, em decímetros, Y para cima, frente +Z, esquerda +X),
os alvos de forma (targets/*.target.gz), o esqueleto padrão (rigs/standard/rig.default.json) e os
pesos (weights.default.json), e grava em assets/humanos/makehuman/:

  base.bin      posições (float32 x3 por vértice, metros)
  pesos.bin     4 ossos do Work Day (int32) e 4 pesos (float32) por vértice
  malha.json    partes (pele, olhos, dentes, língua, roupa justa, saia, cabelo): vértice MakeHuman de
                cada vértice de desenho, UV e triângulos; juntas (vértices de cada cubo de junta);
                máscaras de região (lábios, unhas, pálpebras) por vértice da pele
  alvos.bin     alvos esparsos: índice (uint16) e delta (int16 x3, passos de 0,05 mm) por entrada
  alvos.json    nome do alvo -> [início, quantidade] em alvos.bin

Os ossos do MakeHuman (163) são somados nos 60 ossos do Work Day (scripts/actors/body/bones.gd).
Licença: malha, alvos, pesos e esqueleto do MakeHuman/MPFB são CC0 (LICENSE.ASSETS.md do MPFB2).
"""
import gzip
import json
import os
import struct
import sys

DATA = sys.argv[1]
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "humanos", "makehuman")
SCALE = 0.1
QUANT = 0.00005      # 0,05 mm por passo nos alvos (int16)

# ossos do Work Day (bones.gd)
B = {n: i for i, n in enumerate([
    "raiz", "coluna", "peito", "pescoco", "cabeca", "ombro_e", "braco_e", "antebraco_e", "mao_e", "ombro_d",
    "braco_d", "antebraco_d", "mao_d", "coxa_e", "canela_e", "pe_e", "coxa_d", "canela_d", "pe_d", "mandibula",
    "olho_e", "olho_d", "palpebra_e", "palpebra_d", "sobrancelha_e", "sobrancelha_d", "boca_e", "boca_d",
    "dedos_pe_e", "dedos_pe_d"])}
DEDOS_E, DEDOS_D = 30, 45


def our_bone(mh: str) -> int:
    side = None
    base = mh
    if mh.endswith(".L"):
        side, base = "e", mh[:-2]
    elif mh.endswith(".R"):
        side, base = "d", mh[:-2]
    if base in ("root", "spine05", "pelvis"):
        return B["raiz"]
    if base in ("spine04", "spine03"):
        return B["coluna"]
    if base in ("spine02", "spine01", "breast"):
        return B["peito"]
    if base.startswith("neck"):
        return B["pescoco"]
    if base in ("clavicle", "shoulder01"):
        return B["ombro_" + side]
    if base.startswith("upperarm"):
        return B["braco_" + side]
    if base.startswith("lowerarm"):
        return B["antebraco_" + side]
    if base == "wrist" or base.startswith("metacarpal"):
        return B["mao_" + side]
    if base.startswith("finger"):
        f, s = base[6:].split("-")
        return (DEDOS_E if side == "e" else DEDOS_D) + (int(f) - 1) * 3 + (int(s) - 1)
    if base.startswith("upperleg"):
        return B["coxa_" + side]
    if base.startswith("lowerleg"):
        return B["canela_" + side]
    if base == "foot":
        return B["pe_" + side]
    if base.startswith("toe"):
        return B["dedos_pe_" + side]
    if base == "jaw" or base.startswith("tongue"):
        return B["mandibula"]
    if base == "eye":
        return B["olho_" + side]
    if base == "orbicularis03":       # pálpebra de cima
        return B["palpebra_" + side]
    if base in ("oculi01", "oculi02"):  # sobrancelha
        return B["sobrancelha_" + side]
    if base in ("risorius02", "risorius03"):  # canto da boca
        return B["boca_" + side]
    return B["cabeca"]


def read_obj():
    V, VT = [], []
    faces = {}
    cur = None
    for line in open(os.path.join(DATA, "3dobjs", "base.obj")):
        if line.startswith("v "):
            x, y, z = map(float, line.split()[1:4])
            V.append((x * SCALE, y * SCALE, z * SCALE))
        elif line.startswith("vt "):
            u, v = map(float, line.split()[1:3])
            VT.append((u, v))
        elif line.startswith("g "):
            cur = line.split()[1]
        elif line.startswith("f "):
            corners = []
            for t in line.split()[1:]:
                p = t.split("/")
                corners.append((int(p[0]) - 1, int(p[1]) - 1 if len(p) > 1 and p[1] else -1))
            faces.setdefault(cur, []).append(corners)
    return V, VT, faces


def read_target(path):
    out = []
    with gzip.open(path, "rt") as f:
        for line in f:
            p = line.split()
            if len(p) == 4 and not line.startswith("#"):
                out.append((int(p[0]), float(p[1]) * SCALE, float(p[2]) * SCALE, float(p[3]) * SCALE))
    return out


PARTS = {
    "pele": ["body"],
    "olho_e": ["helper-l-eye"],
    "olho_d": ["helper-r-eye"],
    "dentes": ["helper-upper-teeth", "helper-lower-teeth"],
    "lingua": ["helper-tongue"],
    "justa": ["helper-tights"],
    "saia": ["helper-skirt"],
    "cabelo": ["helper-hair"],
    "cilios": ["helper-l-eyelashes-1", "helper-l-eyelashes-2", "helper-r-eyelashes-1", "helper-r-eyelashes-2"],
}


def part(VT, faces, groups):
    key = {}
    vmh, uv, tri = [], [], []
    for g in groups:
        for f in faces.get(g, []):
            ids = []
            for (vi, ti) in f:
                k = (vi, ti)
                if k not in key:
                    key[k] = len(vmh)
                    vmh.append(vi)
                    uv.extend(VT[ti] if ti >= 0 else (0.0, 0.0))
                ids.append(key[k])
            for a in range(1, len(ids) - 1):
                tri.extend([ids[0], ids[a], ids[a + 1]])
    return {"v": vmh, "uv": [round(x, 5) for x in uv], "tri": tri}


def masks(VT, faces, vt_of_skin):
    try:
        from PIL import Image
    except ImportError:
        return {}
    out = {}
    for name, fn in [("labios", "mpfb_lips.jpg"), ("unhas", "mpfb_fingernails.jpg"), ("palpebras", "mpfb_eyelids.jpg"),
                     ("orelhas", "mpfb_ears.jpg"), ("rosto", "mpfb_face.jpg")]:
        p = os.path.join(DATA, "textures", fn)
        if not os.path.exists(p):
            continue
        im = Image.open(p).convert("L")
        w, h = im.size
        px = im.load()
        vals = []
        for (u, v) in vt_of_skin:
            x = min(max(int(u * (w - 1)), 0), w - 1)
            y = min(max(int((1.0 - v) * (h - 1)), 0), h - 1)
            vals.append(round(px[x, y] / 255.0, 3))
        out[name] = vals
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    V, VT, faces = read_obj()
    n = len(V)
    with open(os.path.join(OUT, "base.bin"), "wb") as f:
        for p in V:
            f.write(struct.pack("<3f", *p))
    # juntas: vértices dos cubos joint-*
    joints = {}
    for g, fl in faces.items():
        if g.startswith("joint-"):
            s = sorted({vi for f in fl for (vi, _) in f})
            joints[g[6:]] = s
    # pesos somados nos ossos do Work Day, 4 maiores
    wj = json.load(open(os.path.join(DATA, "rigs", "standard", "weights.default.json")))["weights"]
    acc = [dict() for _ in range(n)]
    for bone, lst in wj.items():
        ob = our_bone(bone)
        for vi, w in lst:
            acc[vi][ob] = acc[vi].get(ob, 0.0) + w
    with open(os.path.join(OUT, "pesos.bin"), "wb") as f:
        for vi in range(n):
            top = sorted(acc[vi].items(), key=lambda x: -x[1])[:4]
            tot = sum(w for _, w in top) or 1.0
            if not top:
                top = [(B["raiz"], 1.0)]
                tot = 1.0
            bs = [b for b, _ in top] + [0] * (4 - len(top))
            ws = [w / tot for _, w in top] + [0.0] * (4 - len(top))
            f.write(struct.pack("<4i", *bs))
            f.write(struct.pack("<4f", *ws))
    parts = {k: part(VT, faces, g) for k, g in PARTS.items()}
    skin_vt = []
    pv = parts["pele"]
    for i in range(len(pv["v"])):
        skin_vt.append((pv["uv"][i * 2], pv["uv"][i * 2 + 1]))
    rig = json.load(open(os.path.join(DATA, "rigs", "standard", "rig.default.json")))
    vref = {}
    for b in ["oculi01.L", "oculi01.R", "oculi02.L", "oculi02.R", "risorius03.L", "risorius03.R", "jaw"]:
        for end in ("head", "tail"):
            d = rig[b][end]
            if d.get("strategy") == "VERTEX":
                vref["%s.%s" % (b, end)] = d["vertex_index"]
    mesh = {"vertices": n, "partes": parts, "juntas": joints, "vertices_ref": vref, "mascaras": masks(VT, faces, skin_vt),
            "licenca": "MakeHuman/MPFB2: malha, alvos, pesos e esqueleto CC0 1.0"}
    with open(os.path.join(OUT, "malha.json"), "w") as f:
        json.dump(mesh, f, separators=(",", ":"))
    # alvos: só adultos (young e old), e os detalhes que o Work Day usa
    T = os.path.join(DATA, "targets")
    names = []
    md = os.path.join(T, "macrodetails")
    adult = lambda fn: bool({"young", "old"} & set(fn[:-10].split("-")))
    for fn in sorted(os.listdir(md)):
        if fn.endswith(".target.gz") and adult(fn):
            names.append(("macrodetails/" + fn[:-10], os.path.join(md, fn)))
    # altura: só o corpo médio (o resto da altura vem de escala); proporções ficam no neutro do MakeHuman
    d = os.path.join(md, "height")
    for fn in sorted(os.listdir(d)):
        if adult(fn) and "averagemuscle-averageweight" in fn:
            names.append(("macrodetails/height/" + fn[:-10], os.path.join(d, fn)))
    for fn in sorted(os.listdir(os.path.join(T, "breast"))):
        if fn.startswith(("female-young-averagemuscle-averageweight", "female-old-averagemuscle-averageweight")) and \
                "averagefirmness" in fn:
            names.append(("breast/" + fn[:-10], os.path.join(T, "breast", fn)))
    detail = json.load(open(os.path.join(os.path.dirname(__file__), "..", "..", "data", "makehuman.json")))
    wanted = set()
    for gene, spec in detail.get("genes", {}).items():
        for t in spec.get("alvos", []):
            wanted.add(t)
    for t in sorted(wanted):
        p = os.path.join(T, t + ".target.gz")
        if os.path.exists(p):
            names.append((t, p))
        else:
            print("faltando alvo", t)
    index = {}
    pos = 0
    with open(os.path.join(OUT, "alvos.bin"), "wb") as f:
        for name, path in names:
            # índice uint16 e delta int16 em passos de QUANT metros; some o que mexe menos de 0,1 mm
            entries = [e for e in read_target(path) if max(abs(e[1]), abs(e[2]), abs(e[3])) >= 1e-4]
            index[name] = [pos, len(entries)]
            for (i, x, y, z) in entries:
                f.write(struct.pack("<H3h", i, *(max(-32767, min(32767, round(c / QUANT))) for c in (x, y, z))))
            pos += len(entries)
    with open(os.path.join(OUT, "alvos.json"), "w") as f:
        json.dump(index, f, indent=0)
    print("vértices", n, "alvos", len(index), "entradas", pos)
    for k, p in parts.items():
        print(k, len(p["v"]), "vértices", len(p["tri"]) // 3, "triângulos")


main()
