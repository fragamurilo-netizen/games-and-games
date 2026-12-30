#!/usr/bin/env python3
"""Mapa do cabelo cacheado e crespo da luta 3D (assets/corpo3d/cachos.png), repetível nos dois sentidos.
Um lado do mapa vale 6 cm: cada rolinho tem de 3 a 8 mm.

    python3 tools/corpo3d/assar_cachos.py assets/corpo3d/cachos.png

R claridade do fio, G altura do cacho, B tufo largo, A vez de cada cacho aparecer quando o cabelo rareia.
Precisa de numpy, scipy e Pillow."""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

N, S = 256, 3
M = N * S
rng = np.random.default_rng(11)


def plano(x):
    o = np.argsort(np.argsort(x.ravel(), kind='stable'), kind='stable').reshape(x.shape)
    return o.astype(np.float32) / (x.size - 1)


def ruido(s, seed):
    r = np.random.default_rng(seed).standard_normal((N, N)).astype(np.float32)
    return plano(nd.gaussian_filter(r, s, mode='wrap'))


tufo = ruido(15, 3)
claro = np.full((M, M), .30, np.float32)
alto = np.zeros((M, M), np.float32)
vez = np.ones((M, M), np.float32)
topo = np.sort(rng.random(1500))
for k in range(1500):
    x, y = rng.random(2) * M
    raio = (5.5 + 9.5 * rng.random() ** 1.6) * S
    larg = (1.5 + 1.0 * rng.random()) * S
    achata = .55 + .45 * rng.random()
    giro = rng.random() * np.pi
    ini = rng.random() * 6.28
    voltas = 1.1 + 1.1 * rng.random()
    tom = .36 + .5 * rng.beta(2., 2.)
    ordem = rng.random()
    n = int(voltas * 6.28 * raio / (S * 1.2))
    t = np.linspace(0, 1, n)
    a = ini + t * voltas * 6.28
    r = raio * (1. - .42 * t)
    ux, uy = np.cos(a) * r, np.sin(a) * r * achata
    px = x + ux * np.cos(giro) - uy * np.sin(giro)
    py = y + ux * np.sin(giro) + uy * np.cos(giro)
    # a volta passa por cima e por baixo: metade do anel fica na sombra
    onda = .5 + .5 * np.sin(a + giro)
    base = topo[k] * .55 + .30 * tufo[int(y / S) % N, int(x / S) % N]
    R = int(np.ceil(larg)) + 1
    off = np.arange(-R, R + 1)
    oy, ox = np.meshgrid(off, off, indexing='ij')
    for i in range(n):
        d = np.hypot(oy + .5 - (py[i] % 1), ox + .5 - (px[i] % 1)) / larg
        m = d < 1
        yy = (int(np.floor(py[i])) + oy[m]) % M
        xx = (int(np.floor(px[i])) + ox[m]) % M
        perfil = 1 - d[m] ** 2
        hh = base + .15 * onda[i] + .05 * perfil
        g = hh > alto[yy, xx]
        alto[yy[g], xx[g]] = hh[g]
        claro[yy[g], xx[g]] = tom * (.46 + .54 * onda[i]) * (.55 + .45 * perfil[g])
        vez[yy[g], xx[g]] = ordem


def reduz(x):
    return x.reshape(N, S, N, S).mean((1, 3))


R, G = reduz(claro), reduz(alto)
A = vez.reshape(N, S, N, S)[:, S // 2, :, S // 2]
R = np.clip(.5 + (R - R.mean()) / R.std() * .19, 0, 1)
out = np.dstack([R, plano(G), tufo, A])
Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(sys.argv[1], optimize=True)
