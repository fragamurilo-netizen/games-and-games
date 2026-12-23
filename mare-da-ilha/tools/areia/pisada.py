#!/usr/bin/env python3
"""Areia fofa pisada por muita gente: altura e normal em ladrilho de 6 m (RG = normal, B = altura, A = 1)."""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
N = 1024; M = 6.0; r = np.random.default_rng(4)
h = np.zeros((N, N), np.float32)
y, x = np.mgrid[-48:48, -48:48].astype(np.float32)
for k in range(1500):
    a = r.uniform(0, 2 * np.pi); e = r.uniform(.85, 1.1); idade = r.uniform(.25, 1.0) if k > 700 else r.uniform(.1, .5)
    px = N / M
    u = (x * np.cos(a) + y * np.sin(a)) / (0.062 * px * e); v = (-x * np.sin(a) + y * np.cos(a)) / (0.150 * px * e)
    larg = 1 + .22 * v - .30 * np.exp(-((v + .15) / .3) ** 2)
    d = np.sqrt((u / larg) ** 2 + v ** 2)
    dentro = np.clip(1.15 - d, 0, 1) ** .6
    pe = -0.028 * dentro * (1 + .3 * v) + 0.010 * np.exp(-((d - 1.28) / .22) ** 2)
    i, j = r.integers(0, N, 2); ii = (np.arange(-48, 48) + i) % N; jj = (np.arange(-48, 48) + j) % N
    g = np.ix_(ii, jj); peso = np.exp(-np.maximum(d - 1.1, 0) * 2.2)
    h[g] = h[g] * (1 - .8 * peso * idade) + pe * idade
fino = gaussian_filter(r.normal(size=(N, N)), 1.2, mode='wrap'); medio = gaussian_filter(r.normal(size=(N, N)), 14, mode='wrap')
h = gaussian_filter(h, 1.6, mode='wrap') + fino / fino.std() * .0011 + medio / medio.std() * .006
p = M / N
gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * p); gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * p)
f = lambda q: np.clip(q * 255 + .5, 0, 255).astype(np.uint8)
im = np.dstack([f(.5 - gx * .5), f(.5 - gy * .5), f(.5 + h * 9)])
Image.fromarray(im).save(sys.argv[1])
