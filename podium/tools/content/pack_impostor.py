#!/usr/bin/env python3
"""Junta as fotos de tools/impostor_bake.gd em um atlas por árvore: assets/plantas/<nome>.webp e <nome>_n.webp.

    python3 -I tools/content/pack_impostor.py PREFIXO_DAS_FOTOS NOME [LADO_DO_QUADRO]

Atlas de 8 colunas (azimute de 45 em 45 graus) por 2 linhas (câmera a 6 e a 38 graus de altura).
<nome>.webp: cor (sRGB) e opacidade. <nome>_n.webp, com metade do tamanho: normal no espaço da câmera e, no alfa, a profundidade.
Imprime a linha de Arvores.PLANTAS.
"""
import os
import sys

import cv2
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "plantas")


def lin(x):
    x = x.astype(np.float32) / 255.0
    return np.where(x <= 0.04045, x / 12.92, ((x + 0.055) / 1.055) ** 2.4)


def srgb(x):
    x = np.clip(x, 0, 1)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - 0.055)


def espalha(c, a):
    """Leva a cor da folha para fora do recorte, para os níveis menores não puxarem preto."""
    out, peso = c * a[..., None], a.copy()
    for s in (1.5, 4, 12, 40):
        b = cv2.GaussianBlur(c * a[..., None], (0, 0), s)
        p = cv2.GaussianBlur(a, (0, 0), s)
        falta = np.clip(1.0 - peso, 0, 1)
        k = falta * np.clip(p * 40, 0, 1)
        out += b / np.maximum(p, 1e-5)[..., None] * k[..., None]
        peso += k
    return out / np.maximum(peso, 1e-4)[..., None]


def main():
    pre, nome = sys.argv[1], sys.argv[2]
    L = int(sys.argv[3]) if len(sys.argv) > 3 else 512
    cor = np.zeros((2 * L, 8 * L, 4), np.uint8)
    nor = np.zeros((L, 4 * L, 4), np.uint8)
    for e in range(2):
        for i in range(8):
            c, n, d = (cv2.imread("%s_%s_%d_%d.png" % (pre, q, i, e), cv2.IMREAD_UNCHANGED) for q in "cnd")
            a = c[..., 3].astype(np.float32) / 255.0
            r = lambda x, k: cv2.resize(x, (k, k), interpolation=cv2.INTER_AREA)
            m = r(a, L)
            q = r(lin(c[..., :3]) * a[..., None], L) / np.maximum(m, 1e-4)[..., None]
            q = espalha(q, m)
            cor[e * L:(e + 1) * L, i * L:(i + 1) * L] = np.dstack([srgb(q)[..., ::-1] * 255 + 0.5, m * 255 + 0.5]).astype(np.uint8)
            H = L // 2
            m2 = r(a, H)
            v = lin(n[..., :3])[..., ::-1] * 2 - 1
            v = r(v * a[..., None], H) / np.maximum(m2, 1e-4)[..., None]
            v = espalha(v, m2)
            v[m2 < 1e-3] *= 1.0
            v /= np.maximum(np.linalg.norm(v, axis=2), 1e-3)[..., None]
            z = r(lin(d[..., 0]) * a, H) / np.maximum(m2, 1e-4)
            z = espalha(np.dstack([z] * 3), m2)[..., 0]
            z = np.where(z < 0.02, 0.5, z)
            nor[e * H:(e + 1) * H, i * H:(i + 1) * H] = np.clip(np.dstack([v * 127.5 + 127.5, z * 255]) + 0.5, 0, 255).astype(np.uint8)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(cor, "RGBA").save(os.path.join(OUT, nome + ".webp"), quality=90, method=4, exact=True)
    Image.fromarray(nor, "RGBA").save(os.path.join(OUT, nome + "_n.webp"), quality=90, method=4, exact=True)
    alt, quadro = open(pre + ".txt").read().split()
    print('"%s": [%.2f, %.2f],   # %.1f MB' % (nome, float(alt), float(quadro), sum(os.path.getsize(os.path.join(OUT, nome + s)) for s in (".webp", "_n.webp")) / 1e6))


main()
