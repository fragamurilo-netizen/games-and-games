#!/usr/bin/env python3
"""Textura do espumeiro: tufos de espuma em muitas escalas (couve-flor), com creme macio nos vãos.
R altura, G altura miúda, B/A inclinação. Repete nas duas direções. Uso: rolo.py SAIDA.png"""
import sys, numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, map_coordinates
from PIL import Image
N = 1024; rng = np.random.default_rng(21)
def fbm(f0, oit, ex=1.6):
    fx = np.fft.fftfreq(N) * N; k = np.hypot(*np.meshgrid(fx, fx)); a = np.where((k >= f0) & (k < f0 * 2 ** oit), np.maximum(k, 1) ** -ex, 0)
    y = np.fft.ifft2(np.fft.fft2(rng.normal(size=(N, N))) * a).real; return y / y.std()
yy, xx = np.mgrid[0:N, 0:N] / N
def tufos(n, torce, dureza):
    """campo de bolinhas encostadas umas nas outras, de tamanhos sorteados"""
    p = rng.random((n, 2)); r = rng.uniform(.62, 1.25, n) / np.sqrt(n)
    pp = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)]); rr = np.tile(r, 9)
    wx, wy = fbm(3, 5) * torce / np.sqrt(n), fbm(3, 5) * torce / np.sqrt(n)
    d, i = cKDTree(pp).query(np.stack([(xx + wx).ravel(), (yy + wy).ravel()], 1), k=5, workers=-1)
    h = 1 - (d / rr[i]) ** 2; h = np.log(np.exp(h * dureza).sum(1)) / dureza      # máximo macio: vão arredondado
    h = h.reshape(N, N); return (h - h.mean()) / h.std()
alt = fbm(2, 4, 1.9) * .55
for n, a, t, k in [(60, .50, .55, 5), (330, .42, .5, 5), (1700, .30, .45, 6), (8500, .20, .4, 6), (42000, .13, .3, 7)]:
    # tufos menores nascem mais no alto dos maiores
    alt = alt + a * tufos(n, t, k) * np.clip(.75 + .30 * gaussian_filter(alt, 3, mode='wrap'), .3, 1.6)
alt = (alt - alt.mean()) / alt.std()
R = np.clip(.5 + alt * .20, 0, 1)
fino = alt - gaussian_filter(alt, 9, mode='wrap'); fino /= fino.std(); G_ = np.clip(.5 + fino * .2, 0, 1)
s = gaussian_filter(alt, .8, mode='wrap'); gx = (np.roll(s, -1, 1) - np.roll(s, 1, 1)) * .5; gy = (np.roll(s, -1, 0) - np.roll(s, 1, 0)) * .5
q = 1 / (np.percentile(np.hypot(gx, gy), 99) * 2); print('inclinacao', q)
o = np.stack([R, G_, np.clip(.5 + gx * q, 0, 1), np.clip(.5 + gy * q, 0, 1)], -1)
Image.fromarray((o * 255 + .5).astype('uint8'), 'RGBA').save(sys.argv[1])
Image.fromarray((R * 255).astype('uint8')).save('/tmp/rolo_r.png')
