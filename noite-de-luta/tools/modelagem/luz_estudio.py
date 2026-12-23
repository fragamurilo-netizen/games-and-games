#!/usr/bin/env python3
"""Luz das fotos oficiais no retrato desenhado (3.82) -> assets/anatomy/studio_light.json.

  luz_estudio.py --fotos PASTA_P478 --imagens /opt/ref --posicoes RETRATOS_SEM_MOLDE --retratos RETRATOS [--soma]

Mede a claridade nos 478 pontos do rosto em todas as fotos de estúdio e nos retratos do jogo e guarda a
diferença MÉDIA do elenco (homens e mulheres), numa grade baixa: é a iluminação do estúdio, igual para
todos. Nada de um atleta sozinho entra aqui. Região de barba só conta em quem não tem barba.
"""
import argparse
import glob
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medir  # noqa: E402
import rosto_medidas as rm  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../assets/anatomy/studio_light.json")
NU, NV = 17, 23
# Olhos, sobrancelhas e lábios têm cor própria: ficam fora da conta da pele.
SKIP = set(range(468, 478)) | {33, 7, 163, 144, 145, 153, 154, 155, 133, 173, 157, 158, 159, 160, 161, 246, 263, 249, 390, 373, 374, 380, 381,
        382, 362, 398, 384, 385, 386, 387, 388, 466, 70, 63, 105, 66, 107, 46, 53, 52, 65, 55, 300, 293, 334, 296, 336, 276, 283, 282, 295, 285,
        61, 146, 91, 181, 84, 17, 314, 405, 321, 375, 291, 185, 40, 39, 37, 0, 267, 269, 270, 409, 78, 95, 88, 178, 87, 14, 317, 402, 318, 324,
        308, 191, 80, 81, 82, 13, 312, 311, 310, 415}


def light(img, p, rad):
    lab = np.full(478, np.nan)
    for i in range(468):
        x, y = p[i][:2].astype(int)
        q = img[max(0, y - rad):y + rad + 1, max(0, x - rad):x + rad + 1].reshape(-1, 3)
        if len(q):
            lab[i] = rm.lab(q.mean(0)[None])[0, 0]
    return lab


def tidy(field):
    """Tira do campo o que não é luz: cabelo e barba da foto deixavam manchas na têmpora e na bochecha."""
    gu, gv = np.meshgrid(np.linspace(-1, 1, NU), np.linspace(-1, 1.1, NV))
    hair = np.clip((np.abs(gu) - 0.4) / 0.25, 0, 1) * np.clip((-0.05 - gv) / 0.15, 0, 1)
    field = np.where(field < 0, field * (1 - 0.8 * hair), field)
    k = np.exp(-0.5 * (np.arange(-3, 4) / 1.1) ** 2)
    k /= k.sum()
    for ax in (0, 1):
        field = np.apply_along_axis(lambda r: np.convolve(np.pad(r, 3, "edge"), k, "valid"), ax, field)
    return 16 * np.tanh(field / 16)


def main():
    ap = argparse.ArgumentParser()
    for k in ("fotos", "imagens", "posicoes", "retratos"):
        ap.add_argument("--" + k, required=True)
    ap.add_argument("--soma", action="store_true", help="soma à luz já gravada (passadas seguintes)")
    ap.add_argument("--conferir", action="store_true")
    a = ap.parse_args()
    game, pos, meta = {}, {}, {}
    for f in glob.glob(os.path.join(a.retratos, "medidas_*.npy")):
        game.update(np.load(f, allow_pickle=True).item())
    for f in glob.glob(os.path.join(a.posicoes, "medidas_*.npy")):
        pos.update(np.load(f, allow_pickle=True).item())
    for f in glob.glob(os.path.join(a.posicoes, "retratos_*.json")):
        meta.update(json.load(open(f)))
    women = set(open(os.path.join(HERE, "mulheres.txt")).read().split())
    beard = {r.split(";")[0]: r.split(";")[3] for r in open(os.path.join(HERE, "notas_atletas.txt"))}
    rows = {0: [], 1: []}
    place = {0: [], 1: []}
    for slug, by in rm.shots(a.fotos).items():
        k = slug + "_l"
        if "espn" not in by or k not in game or k not in pos or meta.get(k, [0] * 4)[2] <= 0:
            continue
        d = by["espn"]
        if abs(medir.euler(d["m"])[0]) > 12:
            continue
        val = []
        for img, q in ((rm.official(a, slug), d["p"]), (medir.read_rgb(os.path.join(a.retratos, k + ".png")), game[k]["p"])):
            val.append(light(img, q, max(1, int(np.linalg.norm(q[473, :2] - q[468, :2]) * 0.035))))
        x0, y0, fw, fh = meta[k][:4]
        uv = (pos[k]["p"][:, :2] - [x0, y0]) / [fw, fh]
        gap = val[0] - val[1]
        sex = int(slug in women)
        if not sex and beard.get(slug, "c") not in ("n",):
            gap[(uv[:, 1] > 0.25) & ((np.abs(uv[:, 0]) > 0.42) | (uv[:, 1] > 0.4))] = np.nan
        rows[sex].append(gap)
        place[sex].append(uv)
    out = {"nu": NU, "nv": NV, "luz": []}
    old = json.load(open(OUT)) if a.soma else None
    gu, gv = np.meshgrid(np.linspace(-1, 1, NU), np.linspace(-1, 1.1, NV))
    for sex in (0, 1):
        g = np.nanmedian(np.array(rows[sex]), 0)
        uv = np.median(np.array(place[sex]), 0)
        ok = np.isfinite(g) & ~np.isin(np.arange(478), list(SKIP))
        print("mulheres" if sex else "homens", len(rows[sex]), "diferença média |L| %.1f" % np.abs(g[ok]).mean(), "min %.1f max %.1f" % (g[ok].min(), g[ok].max()))
        w = np.exp(-(((gu[..., None] - uv[ok, 0]) / 0.1) ** 2 + ((gv[..., None] - uv[ok, 1]) / 0.08) ** 2)) + 1e-9
        field = (w * g[ok]).sum(-1) / w.sum(-1)
        reach = np.clip(w.sum(-1) / 0.35, 0, 1)
        field *= reach
        if old:
            field = field * 0.8 + np.array(old["luz"][sex]).reshape(NV, NU) / 10
        out["luz"].append([int(n) for n in np.round(tidy(field) * 10).ravel()])
    if not a.conferir:
        json.dump(out, open(OUT, "w"), separators=(",", ":"))


main()
