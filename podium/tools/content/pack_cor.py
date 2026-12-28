#!/usr/bin/env python3
"""Variação de cor dos pisos, tirada de fotos do Poly Haven (CC0): assets/texturas/cor_<piso>.webp.

    python3 -I tools/content/pack_cor.py PASTA_COM_OS_<nome>.jpg

Cada mapa guarda a cor da foto dividida pela média dela, ((cor / média) / 2,5) ^ (1 / 2,2). O piso da prova continua mandando no tom:
a foto só traz as manchas, os grãos, as folhas e as pedras.
"""
import os
import sys

import cv2
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "texturas")
# piso: [foto, quanto da mancha larga fica (o resto some para a repetição não aparecer)]
P = {"areia": ["coast_sand_02", 0.5], "terra": ["dirt", 0.6], "mato": ["forrest_ground_01", 0.4], "asfalto": ["asphalt_04", 0.5], "concreto": ["brushed_concrete", 0.5]}
for nome, (foto, larga) in P.items():
    i = cv2.imread(os.path.join(sys.argv[1], foto + ".jpg")).astype(np.float32) / 255.0
    i = np.where(i <= 0.04045, i / 12.92, ((i + 0.055) / 1.055) ** 2.4)
    h, w = i.shape[:2]
    t = np.tile(i, (3, 3, 1))[h // 2:h // 2 + 2 * h, w // 2:w // 2 + 2 * w]
    b = cv2.GaussianBlur(cv2.resize(t, (512, 512), interpolation=cv2.INTER_AREA), (0, 0), 26)
    b = cv2.resize(b, (2 * w, 2 * h), interpolation=cv2.INTER_LINEAR)[h // 2:h // 2 + h, w // 2:w // 2 + w]
    m = i.reshape(-1, 3).mean(0)
    r = (i / m) / (b / m) ** (1.0 - larga)
    r /= r.reshape(-1, 3).mean(0)
    # a cor varia até onde o olho aceita em qualquer tom de piso
    g = r.mean(2, keepdims=True)
    r = g + (r - g) * 0.8
    o = (np.clip(r / 2.5, 0, 1) ** (1 / 2.2) * 255 + 0.5).astype(np.uint8)
    d = os.path.join(OUT, "cor_%s.webp" % nome)
    cv2.imwrite(d, o, [cv2.IMWRITE_WEBP_QUALITY, 88])
    print(nome, foto, "%.1f MB" % (os.path.getsize(d) / 1e6))
