#!/usr/bin/env python3
"""Detalhe da pele da luta 3D: a foto da pele dividida pela cor média (assets/corpo3d/pele.png).

O jogo multiplica o detalhe pela cor da ficha do atleta; 0,5 no arquivo vale 1,0.
    python3 tools/corpo3d/assar_pele.py ENTRADA.png SAIDA.png MASCARA.npy
A fonte é uma pele CC0 (toigo, pacote skins02 do MakeHuman). A máscara das ilhas sai de
assar_relevo.py.
"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

N = 2048
src, dst, islands = sys.argv[1:4]
im = np.asarray(Image.open(src).convert('RGB').resize((N, N), Image.LANCZOS)).astype(np.float32) / 255
lin = im ** 2.2
mask = ndimage.binary_erosion(np.load(islands), iterations=3)
# Preenche fora das ilhas com a cor mais próxima, para o mipmap não puxar o fundo.
ind = ndimage.distance_transform_edt(~mask, return_distances=False, return_indices=True)
lin = lin[ind[0], ind[1]]


def blur(x, s):
    q = np.stack([ndimage.gaussian_filter(x[::4, ::4, c], s / 4) for c in range(3)], 2)
    return np.stack([ndimage.zoom(q[..., c], 4, order=1) for c in range(3)], 2)


wide, mid = blur(lin, 60), blur(lin, 7)
fine = lin / np.maximum(mid, 1e-4)
patch = mid / np.maximum(wide, 1e-4)  # manchas médias: joelho, mamilo, lábio, olheira
gy, gx = np.mgrid[0:N, 0:N] / N
head = (gx > 0.636) & (gy > 0.19) & (gy < 0.86)


def blob(cx, cy, rx, ry, soft=0.35):
    d = np.sqrt(((gx - cx) / rx) ** 2 + ((gy - cy) / ry) ** 2)
    return np.clip((1 + soft - d) / soft, 0, 1)


face = np.maximum(blob(0.873, 0.517, 0.075, 0.095), np.maximum(blob(0.848, 0.375, 0.03, 0.035), blob(0.848, 0.657, 0.03, 0.035)))
# Fora do rosto, o couro cabeludo da foto sai; o jogo pinta o cabelo da ficha.
keep = np.where(head, face, 1.0)[..., None]
lum = patch.mean(2, keepdims=True)
body_patch = np.clip(1 + (lum - 1) * 0.55 + (patch - lum) * 0.55, 0.45, 1.35)
face_patch = np.clip(1 + (lum - 1) * 0.9 + (patch - lum) * 1.0, 0.2, 1.5)
patch = np.where(head[..., None], face_patch, body_patch) * keep + (1 - keep)
fl = fine.mean(2, keepdims=True)
fine = np.clip(1 + (fl - 1) * 0.85 + (fine - fl) * 0.45, 0.6, 1.45)
fine = 1 + (fine - 1) * np.where(head[..., None], 0.25 + 0.75 * keep, 1.0)
out = np.clip(fine * patch * 0.5, 0, 1)
Image.fromarray((out * 255 + 0.5).astype(np.uint8)).save(dst)
