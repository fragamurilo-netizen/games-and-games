#!/usr/bin/env python3
"""Relevo real de cada pico nos eixos do jogo (X ao longo da praia, Z para a terra).

Entrada: pasta com os blocos Terrarium (elevation-tiles-prod, domínio público/abertos) por pico,
nomeados zoom_x_y.png. Saída: assets/relevo/<pico>.bin = int16 em decímetros, comprimido (zlib):
grade perto 512x512 de 8 m (x -2048..2048, z -1024..3072) e longe 512x512 de 80 m (+-20 km).
Uso: gera.py PASTA_BLOCOS SAIDA pico lat lon rumo [pico lat lon rumo ...]
"""
import sys, os, math, zlib, glob
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter, grey_closing, label

def mosaico(pasta, z):
    f = [tuple(map(int, os.path.basename(p)[:-4].split('_'))) for p in glob.glob(f'{pasta}/{z}_*.png')]
    xs = sorted({a[1] for a in f}); ys = sorted({a[2] for a in f})
    H = np.zeros((len(ys) * 256, len(xs) * 256), np.float32)
    for (_, x, y) in f:
        im = np.asarray(Image.open(f'{pasta}/{z}_{x}_{y}.png').convert('RGB'), np.float32)
        h = im[..., 0] * 256 + im[..., 1] + im[..., 2] / 256 - 32768
        i, j = ys.index(y) * 256, xs.index(x) * 256
        H[i:i + 256, j:j + 256] = h
    return H, xs[0], ys[0]

def amostra(H, x0, y0, z, lat, lon, E, N):
    n = 2.0 ** z * 256
    latr = math.radians(lat)
    px0 = (lon + 180) / 360 * n
    py0 = (1 - math.asinh(math.tan(latr)) / math.pi) / 2 * n
    mpp = 40075016.686 * math.cos(latr) / n
    c = px0 + E / mpp - x0 * 256 - 0.5
    r = py0 - N / mpp - y0 * 256 - 0.5
    return map_coordinates(H, [r, c], order=1, mode='nearest')

def limpa(H):
    """Tira emendas (riscos de centenas de metros abaixo do mar) e ilhas falsas de um metro no mar."""
    H = np.where(H < 1.2, np.minimum(H, -2.0), H)
    F = grey_closing(H, size=(9, 9)); H = np.where(H < -30, np.maximum(F, -30), H)
    n, k = label(H > 0)
    if k > 1:
        t = np.bincount(n.ravel()); t[0] = 0; H = np.where((n > 0) & (n != t.argmax()), -2.0, H)
    return H

LIMPAR = {'trestles'}          # blocos com emenda ruim nesse trecho

def main():
    base, out = sys.argv[1:3]; os.makedirs(out, exist_ok=True); a = sys.argv[3:]
    for k in range(0, len(a), 4):
        pico, lat, lon, rumo = a[k], float(a[k + 1]), float(a[k + 2]), math.radians(float(a[k + 3]))
        M14 = mosaico(f'{base}/{pico}', 14); M11 = mosaico(f'{base}/{pico}', 11)
        if pico in LIMPAR: M14 = (limpa(M14[0]), *M14[1:])
        def grade(M, z, passo, zmin):
            i = np.arange(512)
            X, Z = np.meshgrid((i - 256) * passo, zmin + i * passo)
            E = -math.cos(rumo) * X + math.sin(rumo) * Z
            N = math.sin(rumo) * X + math.cos(rumo) * Z
            return amostra(*M, z, lat, lon, E, N)
        # onde a terra começa na frente do pico: a linha d'água do jogo fica em z=0
        P0 = grade(M14, 14, 8.0, -1024.0)
        col = P0[:, 246:267].mean(1)
        idx = np.where((col > 1.2) & (np.arange(512) * 8 - 1024 > -400))[0]
        desl = float(idx[0] * 8 - 1024) if len(idx) else 0.0
        lon2 = lon; lat2 = lat
        E0, N0 = math.sin(rumo) * desl, math.cos(rumo) * desl
        def grade2(M, z, passo, zmin):
            i = np.arange(512)
            X, Z = np.meshgrid((i - 256) * passo, zmin + i * passo)
            E = -math.cos(rumo) * X + math.sin(rumo) * Z + E0
            N = math.sin(rumo) * X + math.cos(rumo) * Z + N0
            return amostra(*M, z, lat, lon, E, N)
        perto = gaussian_filter(grade2(M14, 14, 8.0, -1024.0), 0.8)
        longe = grade2(M11, 11, 80.0, -20480.0)
        d = np.stack([perto, longe]); d = np.clip(np.rint(d * 10), -32000, 32000).astype('<i2')
        z = zlib.compress(d.tobytes(), 9)
        open(f'{out}/{pico}.bin', 'wb').write(z)
        print(pico, 'praia a', round(desl), 'm', 'max perto', int(perto.max()), 'm longe', int(longe.max()), 'm', len(z) // 1024, 'KB')
        g = np.clip(perto, -20, 200); g = ((g + 20) / 220 * 255).astype(np.uint8)
        Image.fromarray(np.where(perto > 0.8, np.maximum(g, 60), 10).astype(np.uint8)).save(f'/tmp/rel_{pico}.png')
main()
