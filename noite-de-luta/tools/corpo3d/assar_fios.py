#!/usr/bin/env python3
"""Mapa de fios do cabelo 3D (assets/corpo3d/fios.png), repetível nos dois sentidos. Um lado do mapa vale 3 cm de
couro cabeludo; os fios correm para baixo (v), da raiz para a ponta.

    python3 tools/corpo3d/assar_fios.py assets/corpo3d/fios.png

R claridade do fio (raiz mais escura, cada fio com a sua), G altura do fio (até que camada ele chega),
B mecha larga, A vez de cada fio aparecer quando o cabelo rareia (0 a 1, distribuição plana).
Precisa de numpy, scipy e Pillow."""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

N, S = 512, 3                       # lado final e sobreamostragem
M = N * S
rng = np.random.default_rng(7)


def plano(x):
    """Troca os valores pela posição deles na fila: a distribuição fica plana entre 0 e 1."""
    o = np.argsort(np.argsort(x.ravel(), kind='stable'), kind='stable').reshape(x.shape)
    return o.astype(np.float32) / (x.size - 1)


def ruido(sx, sy, seed):
    r = np.random.default_rng(seed).standard_normal((N, N)).astype(np.float32)
    return plano(nd.gaussian_filter(r, (sy, sx), mode='wrap'))


claro = np.full((M, M), .45, np.float32)
alto = np.zeros((M, M), np.float32)
vez = np.full((M, M), 1., np.float32)
# mechas: dão a direção e a altura comum de um grupo de fios
mecha = ruido(9, 46, 3)
desvio = nd.gaussian_filter(np.random.default_rng(5).standard_normal((N, N)).astype(np.float32), (60, 26), mode='wrap')
desvio /= np.abs(desvio).max()

fios = 3000
topo = np.sort(rng.random(fios) ** .8)          # os de cima por último
for k in range(fios):
    x, y = rng.random(2) * M
    comp = (.24 + .34 * rng.random()) * M
    larg = (1.05 + .75 * rng.random()) * S
    tom = .30 + .62 * rng.beta(2.2, 2.2)
    ordem = rng.random()
    torto = rng.normal(0, .045)
    n = int(comp / (S * 1.5))
    t = np.linspace(0, 1, n)
    ang = np.empty(n)
    px, py = np.empty(n), np.empty(n)
    cx, cy = x, y
    passo = comp / n
    for i in range(n):
        a = torto + .34 * desvio[int(cy / S) % N, int(cx / S) % N]
        cx += np.sin(a) * passo
        cy += np.cos(a) * passo
        px[i], py[i] = cx, cy
    h0 = topo[k] * .62 + .38 * mecha[int(y / S) % N, int(x / S) % N]
    r = int(np.ceil(larg)) + 1
    off = np.arange(-r, r + 1)
    for i in range(n):
        afina = np.sin(np.pi * min(1., .10 + .95 * t[i])) ** .35 if t[i] > .5 else 1.
        w = max(.7 * S, larg * afina)
        cxi, cyi = px[i], py[i]
        xs = (np.floor(cxi) + off).astype(int)
        for dy in range(int(np.ceil(passo)) + 1):
            yy = int(cyi + dy) % M
            d = np.abs(xs + .5 - cxi) / w
            m = d < 1
            if not m.any():
                continue
            perfil = 1 - d[m] ** 2
            hh = h0 * (.55 + .45 * np.sqrt(perfil))
            xx = xs[m] % M
            g = hh > alto[yy, xx]
            if not g.any():
                continue
            xg = xx[g]
            alto[yy, xg] = hh[g]
            # raiz escura, meio claro; a borda do fio escurece e separa um do outro
            claro[yy, xg] = (tom * (.62 + .38 * min(1., t[i] * 2.4)) * (.70 + .30 * perfil[g]))
            vez[yy, xg] = ordem


def reduz(x):
    return x.reshape(N, S, N, S).mean((1, 3))


R, G = reduz(claro), reduz(alto)
A = vez.reshape(N, S, N, S)[:, S // 2, :, S // 2]
R = np.clip(.5 + (R - R.mean()) / R.std() * .19, 0, 1)
G = plano(G)
print('claridade média %.3f desvio %.3f' % (R.mean(), R.std()))
out = np.dstack([R, G, mecha, A])
Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(sys.argv[1], optimize=True)
