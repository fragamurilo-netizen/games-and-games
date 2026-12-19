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
SIZE = 1024


def first_png(d):
    for f in sorted(os.listdir(d)):
        if f.endswith(".png") and "normal" not in f:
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


def parse_proxy(d, name):
    base = os.path.basename(d)
    clo = open(os.path.join(d, base + ".mhclo")).read().splitlines()
    obj = os.path.join(d, base + ".obj")
    refs = []
    scales = {}
    in_verts = False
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
        if in_verts and not w[0].lstrip("-").isdigit():
            if w[0] in ("delete_verts", "weights", "offsets"):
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
    for line in open(obj):
        w = line.split()
        if not w:
            continue
        if w[0] == "v":
            vs.append(1)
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
    return {"refs": flat, "escala": scales, "pv": pv, "uv": sum(uv, []), "tri": tri}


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
    cards["_fonte"] = "MakeHuman system assets (hm08-mh_system_CC0, Makehuman-2/MH2_Asset_Repository_CCO), CC0 1.0"
    json.dump(cards, open(os.path.join(OUT, "cartoes.json"), "w"), separators=(",", ":"))


if __name__ == "__main__":
    main(sys.argv[1])
