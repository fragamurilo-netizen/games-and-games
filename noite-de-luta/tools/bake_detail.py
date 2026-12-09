"""Detalhe de anatomia para o corpo da pesagem (vista de frente).

Lê assets/anatomy/body.png (a luz do MakeHuman já assada por tools/bake_anatomy.py) e grava
assets/anatomy/detail.png: para cada físico (10 fileiras), o tronco de frente, o braço e a perna
só com o relevo fino (a luz larga sai: quem dá a luz é o BodyView), em torno de 128 = neutro, e um
grão de pele bem leve. No tronco delas a região do busto fica neutra (o top cobre).

Também grava assets/anatomy/detail_rig.png para o boneco da luta e dos menus (Rig2D, pelo
shader de StageFX.ACTORS): as seis colunas que o boneco usa (tronco de frente e virado, braço e
perna), com ganho menor, porque lá o quadro do body.png já entra inteiro e o relevo só reforça.

Rodar da pasta do jogo: python3 tools/bake_detail.py
"""
from pathlib import Path

import numpy as np
from PIL import Image


def gaussian_filter(a, sigma, mode="nearest"):
    """Desfoque gaussiano separável (sem scipy), com a borda repetida."""
    sy, sx = (sigma, sigma) if np.isscalar(sigma) else sigma
    out = a
    for axis, s in ((0, sy), (1, sx)):
        if s <= 0:
            continue
        r = int(np.ceil(3 * s))
        x = np.arange(-r, r + 1)
        k = np.exp(-0.5 * (x / s) ** 2)
        k /= k.sum()
        pad = [(0, 0), (0, 0)]
        pad[axis] = (r, r)
        padded = np.pad(out, pad, mode="edge")
        out = np.apply_along_axis(lambda m: np.convolve(m, k, mode="valid"), axis, padded)
    return out

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets/anatomy/body.png"
OUT = ROOT / "assets/anatomy/detail.png"
TILE_W, TILE_H = 128, 192
# Colunas do body.png: 0 tronco de frente, 4 braço, 5 perna.
COLS = (0, 4, 5)
GAIN = {0: 3.0, 4: 2.0, 5: 2.0}
RIG_OUT = ROOT / "assets/anatomy/detail_rig.png"
RIG_COLS = (0, 1, 2, 3, 4, 5)
RIG_GAIN = {0: 2.2, 1: 2.2, 2: 2.2, 3: 2.2, 4: 1.8, 5: 1.8}


def bake(cols, gains, out_path, grain_k, clip=None):
    src = np.asarray(Image.open(SRC).convert("L")).astype(np.float64) / 255.0
    rng = np.random.default_rng(29)
    out = np.full((TILE_H * 10, TILE_W * len(cols)), 128.0)
    for row in range(10):
        fem = row % 2 == 1
        for k, col in enumerate(cols):
            tile = src[row * TILE_H:(row + 1) * TILE_H, col * TILE_W:(col + 1) * TILE_W]
            broad = gaussian_filter(tile, (9.0, 7.0), mode="nearest")
            hp = tile / np.maximum(broad, 0.05) - 1.0
            # As bordas do quadro retificado são a silhueta: lá o relevo some.
            u = np.linspace(0.0, 1.0, TILE_W)[None, :]
            edge = np.clip(np.minimum(u, 1.0 - u) / 0.12, 0.0, 1.0)
            hp *= edge
            if col == 4:
                # O alto do quadro do braço é o ombro do modelo (axila e peitoral): some ali.
                v = np.linspace(0.0, 1.0, TILE_H)[:, None]
                hp *= np.clip((v - 0.06) / 0.1, 0.0, 1.0)
            if col <= 3 and fem:
                v = np.linspace(0.0, 1.0, TILE_H)[:, None]
                mask = np.clip((v - 0.1) / 0.05, 0, 1) * np.clip((0.56 - v) / 0.05, 0, 1)
                hp *= 1.0 - mask
            if clip is not None:
                # No boneco o quadro virado traz o recorte do ombro do modelo no alto (valores de
                # 0 a 255 ali, que viravam mancha branca nas costas): o alto some e o relevo fica
                # contido, mais sulco que brilho.
                if 1 <= col <= 3:
                    v = np.linspace(0.0, 1.0, TILE_H)[:, None]
                    hp *= np.clip((v - 0.04) / 0.12, 0.0, 1.0)
                hp = np.clip(hp, clip[0], clip[1])
            grain = gaussian_filter(rng.normal(0.0, 1.0, tile.shape), 0.6) * grain_k
            value = 128.0 + 128.0 * (gains[col] * hp + grain)
            out[row * TILE_H:(row + 1) * TILE_H, k * TILE_W:(k + 1) * TILE_W] = value
    Image.fromarray(np.uint8(np.clip(np.rint(out), 0, 255))).save(out_path)
    print("ok", out_path)


def main():
    bake(COLS, GAIN, OUT, 0.018)
    bake(RIG_COLS, RIG_GAIN, RIG_OUT, 0.012, (-0.16, 0.09))


if __name__ == "__main__":
    main()
