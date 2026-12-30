#!/usr/bin/env python3
"""Tira das costas a emenda da textura nos mapas de volume e de cor da pele.

    python3 tools/corpo3d/costurar_perfis.py ORIGEM.png DESTINO.png
Perto da costura cada ponto recebe a média do que está em volta dele no corpo, dos dois lados do corte.
Rode sobre o mapa original. Precisa de numpy, scipy e pillow.
"""
import gzip, json, os, struct, sys
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
raw = gzip.decompress(open(HERE + '/../../data/corpo3d/humano.bin', 'rb').read())
size = struct.unpack('<I', raw[4:8])[0]
info = json.loads(raw[8:8 + size])
blob = raw[(8 + size + 3) & ~3:]


def load(key, kind, w):
    at, n = info['toc'][key]
    return np.frombuffer(blob[int(at):int(at) + int(n)], kind).reshape(-1, w)


pos, uv, rpos, tri = load('pos', '<f4', 3), load('uv', '<f4', 2), load('rpos', '<i4', 1)[:, 0], load('tri_body', '<i4', 3)
img = np.asarray(Image.open(sys.argv[1]).convert('RGB'))
full = img.shape[0]
N = 512
small = np.asarray(Image.fromarray(img).resize((N, N), Image.BOX)).astype(np.float32)
P = np.zeros((N, N, 3), np.float32)
M = np.zeros((N, N), bool)
Q, T = pos[rpos[tri]], uv[tri] * N
for i in range(len(tri)):
    a, b, c = T[i]
    x0, y0 = np.maximum(np.floor(T[i].min(0) - .5).astype(int), 0)
    x1, y1 = np.minimum(np.ceil(T[i].max(0) + .5).astype(int), N - 1)
    den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if x1 < x0 or y1 < y0 or abs(den) < 1e-9:
        continue
    X, Y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5)
    w0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den
    w1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den
    w2 = 1 - w0 - w1
    ok = (w0 > -.1) & (w1 > -.1) & (w2 > -.1)
    yy, xx = Y[ok].astype(int), X[ok].astype(int)
    P[yy, xx] = w0[ok][:, None] * Q[i, 0] + w1[ok][:, None] * Q[i, 1] + w2[ok][:, None] * Q[i, 2]
    M[yy, xx] = True
dist = ndimage.distance_transform_edt(M)
ys, xs = np.nonzero(M & (P[..., 1] < 5.9) & (P[..., 1] > -7.0) & (np.abs(P[..., 2]) < 3.9))
p, v = P[ys, xs], small[ys, xs]
inner = dist[ys, xs] > 2.5
tree = cKDTree(p[inner])
edge = dist[ys, xs] < 15
d, i = tree.query(p[edge], k=48, workers=-1)
w = np.exp(-(d / .16) ** 2) + 1e-7
mean = (w[..., None] * v[inner][i]).sum(1) / w.sum(1)[:, None]
fade = np.clip((15 - dist[ys, xs][edge]) / 11, 0, 1)[:, None]
delta = np.zeros_like(small)
delta[ys[edge], xs[edge]] = (mean - v[edge]) * fade
# Espalha para fora da ilha, para o filtro da textura não trazer o fundo de volta.
far, ind = ndimage.distance_transform_edt(~M, return_indices=True)
spread = (far > 0) & (far < 8)
delta[spread] = delta[ind[0][spread], ind[1][spread]]
if full != N:
    delta = np.stack([ndimage.zoom(delta[..., c], full / N, order=1) for c in range(3)], 2)
Image.fromarray(np.clip(img + delta + .5, 0, 255).astype(np.uint8)).save(sys.argv[2])
print('maior correcao', float(np.abs(delta).max()))
