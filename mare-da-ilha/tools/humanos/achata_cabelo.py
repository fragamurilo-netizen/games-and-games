#!/usr/bin/env python3
"""Tira a luz pintada dos cartões de cabelo do MakeHuman (CC0) e deixa só o desenho dos fios, com o
mesmo contraste em todos. Sem isso, a trança e o rabo ficam com manchas claras e escuras fixas que
brigam com o sol do jogo. Uso: achata_cabelo.py PASTA_ORIGINAIS PASTA_SAIDA"""
import glob
import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import uniform_filter


def borra(x, r):
    for _ in range(3):
        x = uniform_filter(x, 2 * r + 1, mode="nearest")
    return x


def main(de, para):
    for f in sorted(glob.glob(os.path.join(de, "*.png"))):
        nome = os.path.basename(f)
        im = Image.open(f).convert("RGBA")
        a = np.asarray(im).astype(np.float32)
        lum, alfa = a[..., :3].mean(-1), a[..., 3] / 255.0
        r = max(int(12 * max(im.size) / 1024), 4)
        peso = np.maximum(alfa, 0.02)
        fundo = borra(lum * peso, r) / np.maximum(borra(peso, r), 1e-3)
        fio = lum / np.maximum(fundo, 6.0) - 1.0
        dp = float(np.sqrt((fio**2 * peso).sum() / peso.sum()))
        cinza = np.clip(160.0 * (1.0 + fio * min(0.17 / max(dp, 1e-3), 3.0)), 60, 250)
        out = np.dstack([cinza, cinza, cinza, a[..., 3]]).astype(np.uint8)
        Image.fromarray(out, "RGBA").save(os.path.join(para, "cartao_" + nome.replace("cartao_", "")))
        print(nome, im.size, round(dp, 3))


main(sys.argv[1], sys.argv[2])
