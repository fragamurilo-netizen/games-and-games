#!/usr/bin/env python3
"""Corte de cabelo mais parecido com a foto, pela silhueta (3.82) -> cortes_fotos.json
{atleta: [[índices], [semelhança em %]]}.

  1. molde_retratos.gd -- --cortes --out=PASTA    (cada corte na mesma cabeça)
  2. molde.py medir --retratos PASTA
  3. cortes.py --fotos PASTA_P478 --retratos PASTA

Compara a máscara de cabelo da foto com a de cada corte, as duas na mesma largura e altura de rosto.
Sai a lista dos cortes do mais parecido ao menos; atletas_reais.py fica com o primeiro que é do tipo
anotado olhando a foto (curto, topete, cacheado...). A foto fica fora do repositório.
"""
import argparse
import glob
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medir  # noqa: E402
import molde  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
# Quadro comum: x em meias larguras de rosto, y em alturas olho-queixo (para baixo).
GX, GY = np.meshgrid(np.linspace(-1.9, 1.9, 96), np.linspace(-1.6, 1.5, 96))


def hair(d):
    """Máscara de cabelo no quadro do rosto. NaN onde a foto foi cortada."""
    q = molde.frontal(d["p"], d["m"])
    half = (q[454, 0] - q[234, 0]) / 2
    mid = (q[454, 0] + q[234, 0]) / 2
    chin = q[152, 1]
    st = molde.SEG_SPAN / molde.SEG_W
    x = ((GX * half + mid) / st + molde.SEG_W * 0.5).astype(int)
    y = (GY * chin / st + molde.SEG_H * molde.SEG_EYE).astype(int)
    ok = (x >= 0) & (y >= 0) & (x < molde.SEG_W) & (y < molde.SEG_H)
    out = np.full(GX.shape, np.nan)
    v = d["seg"][y[ok], x[ok]]
    out[ok] = np.where(v == 9, np.nan, (v == 1).astype(float))
    # Abaixo dos olhos, no meio do rosto, "cabelo" é barba.
    out[(GY > 0.05) & (np.abs(GX) < 1.0)] = np.nan
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--fotos", required=True)
    ap.add_argument("--retratos", required=True)
    ap.add_argument("--out", default=os.path.join(HERE, "cortes_fotos.json"))
    a = ap.parse_args()
    cuts = {"m": {}, "f": {}}
    for f in glob.glob(os.path.join(a.retratos, "medidas_*.npy")):
        for k, d in np.load(f, allow_pickle=True).item().items():
            if k.startswith("corte-"):
                _, sex, i = k[:-2].split("-")
                cuts[sex][int(i)] = hair(d)
    women = set(open(os.path.join(HERE, "mulheres.txt")).read().split())
    table = {sex: (sorted(c), np.nan_to_num(np.stack([c[i] for i in sorted(c)]))) for sex, c in cuts.items()}
    weight = 1.0 + 1.5 * (np.abs(GX) < 1.15) * (GY < 0.1)  # linha do cabelo e altura contam mais
    best = {}
    for f in glob.glob(os.path.join(a.fotos, "f*.npy")):
        for k, d in np.load(f, allow_pickle=True).item().items():
            slug, src = k.split("|")
            if slug in best and src != "espn":
                continue
            yaw, pitch, _ = medir.euler(d["m"])
            if abs(yaw) > 20 or abs(pitch) > 22:
                continue
            h = hair(d)
            ok = np.isfinite(h)
            h = np.nan_to_num(h)
            if (ok & (GY < -0.3)).sum() < 1500 or h.sum() < 60:
                continue
            index, stack = table["f" if slug in women else "m"]
            both = (np.minimum(stack, h) * weight * ok).sum((1, 2))
            any_ = (np.maximum(stack, h) * weight * ok).sum((1, 2))
            score = both / np.maximum(any_, 1)
            order = np.argsort(-score)
            best[slug] = [index[i] for i in order[:90]], [float(score[i]) for i in order[:90]]
    with open(a.out, "w") as fh:
        fh.write("{\n" + ",\n".join('"%s": %s' % (s, json.dumps([best[s][0], [round(100 * v) for v in best[s][1]]], separators=(",", ":"))) for s in sorted(best)) + "\n}\n")
    print(len(best), "atletas, semelhança mediana do melhor corte %.2f" % np.median([v[1][0] for v in best.values()]))


main()
