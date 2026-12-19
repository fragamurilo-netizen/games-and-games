#!/usr/bin/env python3
"""Texturas de pele e cartões de cabelo, sobrancelha e cílios dos ativos de sistema do MakeHuman
(pacote hm08-mh_system_CC0 do repositório Makehuman-2/MH2_Asset_Repository_CCO, tudo CC0).

Uso: python3 tools/content/gerar_makehuman_texturas.py <pasta assets do pacote>
Saída em assets/humanos/makehuman/:
  pele_<idade>_<sexo>.png  detalhe da pele (RGB = cor relativa à média da região, A = relevo fino);
                           o tom vem de cada personagem, a textura só traz poros, rugas, barba
                           rala, rubor e linhas
  cartao_<nome>.png        textura de cada cartão (cinza normalizado + alfa); a cor vem do personagem
  cartoes.json             malha de cada cartão presa à malha base (3 vértices, pesos e deslocamento)
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "humanos", "makehuman")
SKINS = {
    "jovem_f": "skins/young_caucasian_female", "jovem_m": "skins/young_caucasian_male",
    "meia_f": "skins/middleage_caucasian_female", "meia_m": "skins/middleage_caucasian_male",
    "velho_f": "skins/old_caucasian_female", "velho_m": "skins/old_caucasian_male",
}
CARDS = {
    "short01": "hair/short01", "short02": "hair/short02", "short03": "hair/short03",
    "short04": "hair/short04", "bob01": "hair/bob01", "bob02": "hair/bob02",
    "long01": "hair/long01", "ponytail01": "hair/ponytail01", "afro01": "hair/afro01",
    "braid01": "hair/braid01", "sobrancelha": "eyebrows/eyebrow001", "sobrancelha_fina": "eyebrows/eyebrow010",
    "cilios": "eyelashes/eyelashes01",
}
# cabelos do pacote da comunidade (legacy-community_hair_pack1_CC0), segunda pasta de origem
CARDS2 = {
    "blunt_bob": "blunt_bob", "blunt_bob_franja": "blunt_bob_with_bangs", "bob_curvo": "curled_under_bob",
    "bob_invertido": "inverted_bob", "coque_solto": "messy_bun", "tranca_francesa": "unkempt_french_braid_01_variation",
    "hair_05": "hair_05", "curto_baguncado": "short_messy_hair",
}
# roupas modeladas: peças separadas por parte da malha (cima, baixo, meia, sapato)
ROUPAS = ["female_casualsuit01", "female_casualsuit02", "female_elegantsuit01", "female_sportsuit01",
          "male_casualsuit02", "male_casualsuit03", "male_casualsuit04", "male_casualsuit05",
          "male_casualsuit06", "male_elegantsuit01", "shoes01", "shoes03", "shoes04", "shoes05", "shoes06"]
SIZE = 1024


def first_png(d):
    for f in sorted(os.listdir(d)):
        if f.lower().endswith(".png") and "normal" not in f.lower() and "_ao" not in f.lower():
            return os.path.join(d, f)
    raise SystemExit("sem png em " + d)


def blur(arr, r):
    """Desfoque de um array float (H, W[, C]) por canal."""
    if arr.ndim == 3:
        return np.stack([blur(arr[..., c], r) for c in range(arr.shape[2])], -1)
    out = arr.astype(np.float64)
    k = max(1, int(round(r * 0.9)))
    for _ in range(3):   # três caixas seguidas ~ gaussiana
        for ax in (0, 1):
            pad = np.pad(out, [(k + 1, k) if a == ax else (0, 0) for a in (0, 1)], mode="edge")
            c = np.cumsum(pad, axis=ax)
            hi = np.take(c, range(2 * k + 1, c.shape[ax]), axis=ax)
            lo = np.take(c, range(0, c.shape[ax] - 2 * k - 1), axis=ax)
            out = (hi - lo) / (2 * k + 1)
    return out.astype(np.float32)


def skin_mask():
    """Onde a pele tem textura: os triângulos da pele no mapa UV (o resto é fundo liso)."""
    mesh = json.load(open(os.path.join(OUT, "malha.json")))
    pd = mesh["partes"]["pele"]
    uv = np.array(pd["uv"]).reshape(-1, 2)
    m = Image.new("L", (SIZE, SIZE), 0)
    from PIL import ImageDraw
    d = ImageDraw.Draw(m)
    tri = pd["tri"]
    for t in range(0, len(tri), 3):
        pts = [(uv[tri[t + q]][0] * SIZE, (1.0 - uv[tri[t + q]][1]) * SIZE) for q in range(3)]
        d.polygon(pts, fill=255)
    return np.asarray(m).astype(np.float32) / 255.0


def skin(src, dst, mask):
    im = Image.open(src).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32) / 255.0 + 1e-3
    # média da região só com pixels de pele (o fundo liso entre as ilhas não entra na conta)
    mk = mask[..., None]
    wide = blur(a * mk, 20) / np.maximum(blur(mask, 20)[..., None], 1e-3)
    ratio = np.clip(a / np.maximum(wide, 1e-3), 0.72, 1.3)
    ratio = ratio * mk + (1.0 - mk)
    lum = a.mean(-1)
    fine = (lum - blur(lum, 2.5)) * 255.0 * mask
    rgba = np.zeros((SIZE, SIZE, 4), np.uint8)
    rgba[..., :3] = np.clip(ratio * 127.5, 0, 255).astype(np.uint8)
    rgba[..., 3] = np.clip(128 + fine * 4.0, 0, 255).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(dst, optimize=True)


def card_tex(src, dst):
    im = Image.open(src).convert("RGBA").resize((SIZE, SIZE), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32)
    alpha = a[..., 3]
    lum = a[..., 0] * 0.3 + a[..., 1] * 0.59 + a[..., 2] * 0.11
    m = float((lum * alpha).sum() / max(alpha.sum(), 1.0))
    norm = np.clip(lum / max(m, 1.0) * 160.0, 0, 255)
    out = np.zeros_like(a, dtype=np.uint8)
    out[..., 0] = out[..., 1] = out[..., 2] = norm.astype(np.uint8)
    out[..., 3] = alpha.astype(np.uint8)
    Image.fromarray(out, "RGBA").save(dst, optimize=True)


def cards_src_note():
    return "MakeHuman system assets (hm08-mh_system_CC0, Makehuman-2/MH2_Asset_Repository_CCO), CC0 1.0"


def cloth_tex(d, name):
    """R = detalhe da cor (razão sobre a média da região), G = oclusão, B = brilho absoluto,
    A = transparência. A cor de cada peça vem do personagem."""
    dif = Image.open(first_png(d)).convert("RGBA").resize((SIZE, SIZE), Image.LANCZOS)
    a = np.asarray(dif).astype(np.float32) / 255.0
    lum = a[..., 0] * 0.3 + a[..., 1] * 0.59 + a[..., 2] * 0.11 + 1e-3
    mask = (a[..., 3] > 0.05).astype(np.float32)
    wide = blur(lum * mask, 18) / np.maximum(blur(mask, 18), 1e-3)
    ratio = np.clip(lum / np.maximum(wide, 1e-3), 0.6, 1.45)
    ao_path = [f for f in os.listdir(d) if f.lower().endswith("_ao.png")]
    if ao_path:
        ao = np.asarray(Image.open(os.path.join(d, ao_path[0])).convert("L").resize((SIZE, SIZE), Image.LANCZOS)).astype(np.float32) / 255.0
    else:
        # sem mapa de oclusão: dobras pelo brilho em escala grande
        ao = np.clip(wide / max(float((wide * mask).sum() / max(mask.sum(), 1)), 1e-3), 0.4, 1.0)
    out = np.zeros((SIZE, SIZE, 4), np.uint8)
    out[..., 0] = np.clip(ratio * 127.5, 0, 255)
    out[..., 1] = np.clip(ao * 255, 0, 255)
    out[..., 2] = np.clip(lum * 255, 0, 255)
    out[..., 3] = np.clip(a[..., 3] * 255, 0, 255)
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, "roupa_%s.png" % name), optimize=True)
    nrm = [f for f in os.listdir(d) if "normal" in f.lower() and f.lower().endswith(".png")]
    if nrm:
        Image.open(os.path.join(d, nrm[0])).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS).save(
            os.path.join(OUT, "roupa_%s_n.png" % name), optimize=True)


def parse_proxy(d, name):
    clo_f = [f for f in os.listdir(d) if f.endswith(".mhclo")][0]
    clo = open(os.path.join(d, clo_f)).read().splitlines()
    obj = os.path.join(d, clo_f[:-6] + ".obj")
    for line in clo:
        if line.startswith("obj_file"):
            obj = os.path.join(d, line.split()[1])
    refs = []
    scales = {}
    in_verts = False
    in_del = False
    dels = []
    for line in clo:
        s = line.split("#")[0].strip()
        if not s:
            continue
        w = s.split()
        if w[0] in ("x_scale", "y_scale", "z_scale"):
            scales[w[0][0]] = [int(w[1]), int(w[2]), float(w[3])]
            continue
        if w[0] == "verts":
            in_verts = True
            continue
        if w[0] == "delete_verts":
            in_verts = False
            in_del = True
            continue
        if in_del:
            if not w[0].lstrip("-").isdigit():
                in_del = False
            else:
                i = 0
                while i < len(w):
                    if i + 2 < len(w) and w[i + 1] == "-":
                        dels.extend(range(int(w[i]), int(w[i + 2]) + 1))
                        i += 3
                    else:
                        dels.append(int(w[i]))
                        i += 1
                continue
        if in_verts and not w[0].lstrip("-").isdigit():
            if w[0] in ("weights", "offsets"):
                in_verts = False
            continue
        if in_verts:
            if len(w) == 1 and w[0].lstrip("-").isdigit():
                refs.append([int(w[0]), 0, 0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0])
            elif len(w) >= 9:
                try:
                    refs.append([int(w[0]), int(w[1]), int(w[2])] + [float(x) for x in w[3:9]])
                except ValueError:
                    in_verts = False
            else:
                in_verts = False
    vs, vts, faces = [], [], []
    vy = []
    for line in open(obj):
        w = line.split()
        if not w:
            continue
        if w[0] == "v":
            vs.append(1)
            vy.append(float(w[2]))
        elif w[0] == "vt":
            vts.append([float(w[1]), float(w[2])])
        elif w[0] == "f":
            faces.append([[int(x) - 1 for x in p.split("/")[:2]] for p in w[1:]])
    assert len(refs) == len(vs), (name, len(refs), len(vs))
    # um vértice por par (posição, uv); quads viram dois triângulos
    key = {}
    pv, uv, tri = [], [], []
    for f in faces:
        ids = []
        for vi, ti in f:
            k = (vi, ti)
            if k not in key:
                key[k] = len(pv)
                pv.append(vi)
                uv.append([round(vts[ti][0], 5), round(1.0 - vts[ti][1], 5)])
            ids.append(key[k])
        for i in range(1, len(ids) - 1):
            tri += [ids[0], ids[i], ids[i + 1]]
    flat = []
    for r in refs:
        flat += [r[0], r[1], r[2], round(r[3], 5), round(r[4], 5), round(r[5], 5), round(r[6], 5), round(r[7], 5), round(r[8], 5)]
    out = {"refs": flat, "escala": scales, "pv": pv, "uv": sum(uv, []), "tri": tri}
    if dels:
        out["apaga"] = sorted(set(dels))
    # partes da malha (componentes ligados): cima, baixo, meia ou sapato pela altura média
    par = list(range(len(vs)))

    def root(x):
        while par[x] != x:
            par[x] = par[par[x]]
            x = par[x]
        return x
    for f in faces:
        for vi, _ in f[1:]:
            par[root(vi)] = root(f[0][0])
    comp = {}
    for i in range(len(vs)):
        comp.setdefault(root(i), []).append(i)
    tag = [0] * len(vs)
    for c in comp.values():
        my = sum(vy[i] for i in c) / len(c)
        lo = min(vy[i] for i in c)
        t = "cima" if my > 0.5 else "baixo"
        if my < -6.0:
            t = "meia" if len(c) < 200 else "sapato"
        for i in c:
            tag[i] = {"cima": 0, "baixo": 1, "meia": 2, "sapato": 3}[t]
    out["parte"] = tag
    return out


def main(src):
    os.makedirs(OUT, exist_ok=True)
    mask = skin_mask()
    for k, d in SKINS.items():
        skin(first_png(os.path.join(src, d)), os.path.join(OUT, "pele_%s.png" % k), mask)
        print("pele", k)
    cards = {}
    for k, d in CARDS.items():
        full = os.path.join(src, d)
        card_tex(first_png(full), os.path.join(OUT, "cartao_%s.png" % k))
        cards[k] = parse_proxy(full, k)
        print("cartão", k, len(cards[k]["pv"]), "vértices")
    if len(sys.argv) > 2:
        for k, d in CARDS2.items():
            full = os.path.join(sys.argv[2], d)
            card_tex(first_png(full), os.path.join(OUT, "cartao_%s.png" % k))
            cards[k] = parse_proxy(full, k)
            print("cartão", k, len(cards[k]["pv"]), "vértices")
    roupas = {}
    for k in ROUPAS:
        full = os.path.join(src, "clothes", k)
        cloth_tex(full, k)
        roupas[k] = parse_proxy(full, k)
        print("roupa", k, len(roupas[k]["pv"]), "vértices", len(roupas[k].get("apaga", [])), "apagados")
    roupas["_fonte"] = cards_src_note()
    json.dump(roupas, open(os.path.join(OUT, "roupas.json"), "w"), separators=(",", ":"))
    cards["_fonte"] = "MakeHuman system assets (hm08-mh_system_CC0, Makehuman-2/MH2_Asset_Repository_CCO), CC0 1.0"
    json.dump(cards, open(os.path.join(OUT, "cartoes.json"), "w"), separators=(",", ":"))


if __name__ == "__main__":
    main(sys.argv[1])
