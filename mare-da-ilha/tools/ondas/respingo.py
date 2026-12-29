#!/usr/bin/env python3
"""Atlas 4x4 de farrapos de água no ar: névoa rasgada, fiapos e gotas soltas. Uso: respingo.py SAIDA.png [previa.png]"""
import sys, numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from PIL import Image
N = 256
def ruido(r, f0, al, n=N):
    f = np.fft.fftfreq(n) * n; k = np.hypot(*np.meshgrid(f, f)); a = np.where(k >= f0, np.maximum(k, 1) ** -al, 0) * np.exp(-(k / (n * .42)) ** 2)
    z = np.fft.ifft2(np.fft.fft2(r.normal(size=(n, n))) * a).real; return z / z.std()
A = np.zeros((4 * N, 4 * N)); yy, xx = np.mgrid[0:N, 0:N] / N - .5
for q in range(16):
    r = np.random.default_rng(300 + q); tipo = q % 4
    # contorno: três a seis lóbulos jogados para os lados, nunca um círculo
    env = np.zeros((N, N))
    for _ in range(r.integers(3, 7)):
        cx, cy = r.normal(0, .13), r.normal(.02, .11); a = r.uniform(0, np.pi) if tipo != 3 else r.normal(np.pi / 2, .3); sx, sy = r.uniform(.05, .15), r.uniform(.03, .08)
        u = (xx - cx) * np.cos(a) + (yy - cy) * np.sin(a); v = -(xx - cx) * np.sin(a) + (yy - cy) * np.cos(a); env = np.maximum(env, np.exp(-.5 * ((u / sx) ** 2 + (v / sy) ** 2)) * r.uniform(.6, 1))
    # turbulência que rasga: ruído torcido por ruído, com cristas finas (fiapos)
    wx, wy = ruido(r, 2, 2.0), ruido(r, 2, 2.0); c = [np.arange(N)[:, None] + wy * 13, np.arange(N)[None] + wx * 13]
    n1 = map_coordinates(ruido(r, 3, 1.55), c, order=1, mode='wrap'); fio = 1 - np.abs(map_coordinates(ruido(r, 5, 1.5), c, order=1, mode='wrap')); fino = map_coordinates(ruido(r, 14, .9), c, order=1, mode='wrap')
    env = map_coordinates(env, [np.clip(np.arange(N)[:, None] + wy * 9, 0, N - 1), np.clip(np.arange(N)[None] + wx * 9, 0, N - 1)], order=1)
    d = env * 1.25 + n1 * .20 + fio * .16 + fino * .07 - .40; corpo = np.clip(d * [1.3, 1.0, 1.5, 1.1][tipo], 0, 1) ** .9
    corpo = corpo * (.72 + .22 * fino.clip(-1.2, 1.2)).clip(.2, 1)
    # gotas: muitas miúdas, poucas grandes, saindo da borda do farrapo
    g = np.zeros((N, N)); m = [2600, 3400, 2200, 1500][tipo]; p = (gaussian_filter(env, 7) ** 1.1).ravel(); i = r.choice(N * N, m, p=p / p.sum()); j, l = np.divmod(i, N); lj = np.hypot(j / N - .5, l / N - .5) + .02
    e = r.exponential(.10, m); j = (j + (j / N - .5) / lj * e * N * .5 + r.normal(0, 2, m)).astype(int); l = (l + (l / N - .5) / lj * e * N * .5 + r.normal(0, 2, m)).astype(int); ok = (j > 5) & (j < N - 6) & (l > 5) & (l < N - 6); t = r.pareto(2.2, m).clip(0, 5) + .5
    for z in range(3): np.add.at(g, (j[ok] + z, l[ok]), t[ok] * .17)
    g = gaussian_filter(g, .55) * 1.5 + gaussian_filter(g, 1.6) * .9
    im = 1 - (1 - corpo * .80) * np.exp(-g * 1.1); im *= np.clip(1.22 - 2.44 * np.maximum(abs(xx), abs(yy)), 0, 1) ** .5
    A[(q // 4) * N:(q // 4 + 1) * N, (q % 4) * N:(q % 4 + 1) * N] = im
Image.fromarray((np.clip(A, 0, 1) * 255).astype('uint8'), 'L').save(sys.argv[1])
