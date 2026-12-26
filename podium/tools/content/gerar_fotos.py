#!/usr/bin/env python3
"""Texturas de foto (CC0, Poly Haven) no formato dos mapas do jogo: R e G normal, B aspereza, A claro e escuro.

As fotos vêm do pacote npm aframe-enviropacks 0.10.0, que redistribui materiais CC0 do Poly Haven:
    npm pack aframe-enviropacks@0.10.0 && tar xzf aframe-enviropacks-0.10.0.tgz
    python3 tools/content/gerar_fotos.py package/asset
Saem em assets/texturas: foto_terra.png, foto_rocha.png e foto_casca.jpg (esta em cor, com foto_casca_n.png).
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/texturas")


def load(d, m, n=1024, mode="RGB"):
    p = os.path.join(SRC, d + "_2k_jpg", "%s_%s_2k.jpg" % (d, m))
    return np.asarray(Image.open(p).convert(mode).resize((n, n), Image.LANCZOS)).astype(np.float32) / 255.0


def packed(d, out):
    nor, rough, dif = load(d, "nor"), load(d, "rough", mode="L"), load(d, "diff", mode="L")
    # tira as manchas largas, que denunciariam a repetição, e deixa o grão
    a = dif - gaussian_filter(dif, 90, mode="wrap") + 0.5
    a = np.clip((a - 0.5) / (a.std() * 5.0) + 0.5, 0, 1)
    r = np.clip((rough - rough.mean()) / (rough.std() * 5.0) + 0.5, 0, 1)
    im = np.stack([nor[..., 0], nor[..., 1], r, a], -1)
    Image.fromarray((im * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, out))


packed("forrest_ground_03", "foto_terra.png")
packed("rock_05", "foto_rocha.png")
c = load("bark_brown_02", "diff", 1024) * load("bark_brown_02", "ao", 1024)
Image.fromarray((c * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "foto_casca.jpg"), quality=90)
Image.fromarray((load("bark_brown_02", "nor", 1024) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "foto_casca_n.png"))
