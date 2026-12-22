#!/usr/bin/env python3
"""Texturas do chão, da casca e da folhagem de Cidades Vivas, desenhadas do zero por conta.

O chão não é ruído: cada folha de grama, folha seca, graveto e pedrinha é desenhado numa malha de
2048 x 2048 com altura própria, e o que está por cima cobre o que está embaixo. O ladrilho repete
sem emenda. Para cada chão saem dois arquivos em assets/textures/natureza/:
  NOME_cor.jpg     cor (sRGB), com a média linear fixa de MEDIAS (o shader divide por ela e
                   pinta com a cor do bioma)
  NOME_relevo.jpg  R, G = inclinação (x, z) e B = altura

A folhagem sai num atlas de ramos com recorte, em dois arquivos:
  folhas.png        R tom (cor a -> cor b), G luz, B folha (1) ou galho (0), A recorte
  folhas_relevo.png R, G inclinação da folha, B quanto a luz atravessa

O tamanho em metros de cada ladrilho e a posição dos ramos no atlas estão em
assets/shaders/ground.gdshaderinc, casca.gdshader, rocha.gdshader e scripts/world/tree_mesh.gd.

Uso: python3 tools/content/texturas_natureza.py [grama folhico terra rocha casca palmeira folhas]
Precisa de numpy, numba e Pillow. A mesma semente gera os mesmos arquivos.
"""
import math
import os
import sys

import numpy as np
from numba import njit
from PIL import Image

N = 2048
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures", "natureza")

# média linear (RGB) de cada textura de cor; repetida nos shaders
MEDIAS = {
    "grama": (0.115, 0.165, 0.050), "folhico": (0.150, 0.098, 0.056), "terra": (0.250, 0.170, 0.110),
    "rocha": (0.260, 0.245, 0.220), "casca": (0.170, 0.130, 0.100), "palmeira": (0.230, 0.200, 0.165),
}


# ------------------------------------------------------------------ ruído periódico

def band(seed, f0, f1, ax=1.0, ay=1.0, n=N):
    """Ruído que repete, com frequências entre f0 e f1 ciclos por ladrilho (0..1, média 0,5)."""
    w = np.random.default_rng(seed).normal(size=(n, n)).astype(np.float32)
    f = np.fft.rfft2(w)
    kx = np.fft.rfftfreq(n) * n * ax
    ky = (np.fft.fftfreq(n) * n * ay)[:, None]
    k = np.sqrt(kx * kx + ky * ky)
    s = math.log(f1 / f0) / 2.0 + 0.25
    m = np.exp(-((np.log(np.maximum(k, 1e-3)) - math.log(math.sqrt(f0 * f1))) ** 2) / (2 * s * s)) / np.maximum(k, 1.0)
    m[0, 0] = 0
    o = np.fft.irfft2(f * m, s=(n, n)).astype(np.float32)
    return np.clip(0.5 + o / (o.std() * 5.0), 0, 1)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cells(seed, nx, ny, warp, n=N):
    """Distância até a borda da célula e identidade (Voronoi periódico), com domínio torto."""
    r = np.random.default_rng(seed)
    return _cells(r.random((ny, nx, 2)).astype(np.float32), r.random((ny, nx)).astype(np.float32), warp.astype(np.float32), n)


@njit(cache=True)
def _cells(pts, ids, warp, n):
    ny, nx = ids.shape
    edge = np.empty((n, n), np.float32)
    idn = np.empty((n, n), np.float32)
    for y in range(n):
        for x in range(n):
            u = (x / n) * nx + warp[y, x, 0]
            v = (y / n) * ny + warp[y, x, 1]
            iu, iv = math.floor(u), math.floor(v)
            d1 = d2 = 1e9
            for j in range(-1, 2):
                for i in range(-1, 2):
                    a, b = int((iu + i) % nx), int((iv + j) % ny)
                    dx = iu + i + 0.1 + 0.8 * pts[b, a, 0] - u
                    dy = iv + j + 0.1 + 0.8 * pts[b, a, 1] - v
                    d = dx * dx + dy * dy
                    if d < d1:
                        d2 = d1
                        d1 = d
                        idn[y, x] = ids[b, a]
                    elif d < d2:
                        d2 = d
            edge[y, x] = math.sqrt(d2) - math.sqrt(d1)
    return edge, idn


# ------------------------------------------------------------------ desenho de folhas e pedras
# Camadas: 0 altura, 1 tom, 2 luz, 3 inclinação x, 4 inclinação y, 5 tipo (folha 1, galho 0), 6 cobertura

@njit(cache=True)
def _half(shape, s):
    """Meia largura (0..1) ao longo da folha: 0 lâmina, 1 ovalada, 2 lanceolada, 3 mais larga na ponta, 4 galho."""
    if shape == 0:
        return (0.55 + 0.45 * min(1.0, s * 5.0)) * max(0.0, 1.0 - s ** 2.4)
    if shape == 1:
        return max(0.0, math.sin(math.pi * s ** 0.72)) ** 0.8
    if shape == 2:
        return max(0.0, math.sin(math.pi * s ** 0.8))
    if shape == 3:
        return max(0.0, math.sin(math.pi * s ** 1.45)) ** 0.7
    return 1.0 - 0.6 * s


@njit(cache=True)
def leaf(buf, cx, cy, ang, L, W, bend, shape, z0, z1, tone, fold, tilt, veins, kind, wrap):
    """Uma folha da base (cx, cy) até a ponta, em pixels. bend entorta, fold dobra na nervura."""
    h, w = buf.shape[1], buf.shape[2]
    dx, dy = math.cos(ang), math.sin(ang)
    ns = int(L * 1.7) + 2
    for i in range(ns):
        s = i / (ns - 1)
        hw = W * _half(shape, s)
        if hw < 0.25:
            continue
        a = ang + 2 * bend * s
        tx, ty = -math.sin(a), math.cos(a)
        px = cx + (dx * s - dy * bend * s * s) * L
        py = cy + (dy * s + dx * bend * s * s) * L
        nt = int(hw * 3.4) + 2
        for j in range(nt):
            t = 2.0 * j / (nt - 1) - 1.0
            x = int(math.floor(px + tx * t * hw))
            y = int(math.floor(py + ty * t * hw))
            if wrap:
                x %= w
                y %= h
            elif x < 0 or y < 0 or x >= w or y >= h:
                continue
            at = abs(t)
            z = z0 + (z1 - z0) * s + fold * at * hw * 0.5
            if z <= buf[0, y, x]:
                continue
            rib = 0.0
            side = 0.0
            if veins > 0:
                rib = max(0.0, 1.0 - at * hw / max(1.0, W * 0.09))
                q = s * veins - at * 1.1
                q = abs(q - math.floor(q) - 0.5) * 2.0
                side = max(0.0, 1.0 - (1.0 - q) * 5.0) * (1.0 - at) * min(1.0, W / 7.0)
            buf[0, y, x] = z
            buf[1, y, x] = tone + 0.10 * rib + 0.05 * side + (0.10 * s if shape == 0 else 0.0)
            buf[2, y, x] = 0.90 + 0.13 * rib + 0.05 * side - 0.10 * at * at
            sg = 1.0 if t > 0 else -1.0
            if kind == 0:
                sg = -t * 2.2
                g = 0.55
            else:
                g = fold
            buf[3, y, x] = -tx * sg * g + dx * tilt
            buf[4, y, x] = -ty * sg * g + dy * tilt
            buf[5, y, x] = kind
            buf[6, y, x] = 1.0


@njit(cache=True)
def blades(buf, P, wrap):
    for k in range(P.shape[0]):
        p = P[k]
        leaf(buf, p[0], p[1], p[2], p[3], p[4], p[5], int(p[6]), p[7], p[8], p[9], p[10], p[11], p[12], p[13], wrap)


@njit(cache=True)
def pebbles(z, tone, cov, P):
    """Pedrinhas: elipses facetadas, assentadas na terra. P: x, y, raio, achatamento, giro, tom, facetas."""
    n = z.shape[0]
    for k in range(P.shape[0]):
        cx, cy, r, fl, rot, tn, ph = P[k]
        c, s = math.cos(rot), math.sin(rot)
        R = int(r * 1.5) + 2
        base = z[int(cy) % n, int(cx) % n]
        for j in range(-R, R + 1):
            for i in range(-R, R + 1):
                u = (c * i + s * j) / r
                v = (-s * i + c * j) / (r * fl)
                a = math.atan2(v, u)
                lim = 1.0 + 0.10 * math.sin(3 * a + ph) + 0.07 * math.sin(5 * a + 2.3 * ph)
                d = math.sqrt(u * u + v * v) / lim
                if d >= 1.0:
                    continue
                top = min(1.0, 1.25 * math.sqrt(1.0 - d * d)) + 0.12 * (u * math.cos(ph) + v * math.sin(ph))
                h = base + r * 0.62 * top
                y, x = (int(cy) + j) % n, (int(cx) + i) % n
                if h > z[y, x]:
                    z[y, x] = h
                    tone[y, x] = tn
                    cov[y, x] = min(1.0, (1.0 - d) * r * 0.6)


# ------------------------------------------------------------------ saída

def blur(a, r):
    f = np.fft.rfft2(a)
    k = (np.fft.rfftfreq(a.shape[1]) ** 2) + (np.fft.fftfreq(a.shape[0]) ** 2)[:, None]
    return np.fft.irfft2(f * np.exp(-2 * (math.pi * r) ** 2 * k), s=a.shape).astype(np.float32)


def cavity(z, r, k):
    """Sombra de contato: escurece o que está abaixo da vizinhança."""
    return np.clip(1.0 - k * np.maximum(0, blur(z, r) - z) / r, 0.25, 1.0)


def slope(z, k=1.0):
    gx = (np.roll(z, -1, 1) - np.roll(z, 1, 1)) * 0.5 * k
    gy = (np.roll(z, -1, 0) - np.roll(z, 1, 0)) * 0.5 * k
    return -gx, -gy


def save(name, col, nx, ny, h):
    col = np.clip(col, 0, None)
    for _ in range(3):
        col = np.clip(col * (np.array(MEDIAS[name], np.float32) / col.reshape(-1, 3).mean(0)), 0, 0.95)
    srgb = np.where(col < 0.0031308, col * 12.92, 1.055 * np.maximum(col, 1e-6) ** (1 / 2.4) - 0.055)
    Image.fromarray((np.clip(srgb, 0, 1) * 255 + 0.5).astype(np.uint8)).save(
        os.path.join(OUT, name + "_cor.jpg"), quality=92, subsampling=0)
    ln = np.sqrt(1 + nx * nx + ny * ny)
    lo, hi = np.percentile(h, 0.5), np.percentile(h, 99.5)
    rel = np.stack([nx / ln * 0.5 + 0.5, ny / ln * 0.5 + 0.5, np.clip((h - lo) / (hi - lo), 0, 1)], -1)
    Image.fromarray((np.clip(rel, 0, 1) * 255 + 0.5).astype(np.uint8)).save(
        os.path.join(OUT, name + "_relevo.jpg"), quality=93, subsampling=0)
    print(name, "ok", flush=True)


def ramp(t, stops):
    """Cor por faixas (posição, r, g, b), em linear."""
    s = np.array(stops, np.float32)
    return np.stack([np.interp(t, s[:, 0], s[:, k]) for k in (1, 2, 3)], -1).astype(np.float32)


# ------------------------------------------------------------------ chãos

def grama():
    """Ladrilho de 2 m: terra com palha embaixo, folhas curtas em tufos, folhas secas e trevo."""
    r = np.random.default_rng(11)
    buf = np.zeros((7, N, N), np.float32)
    soil = band(1, 6, 200)
    buf[0] = soil * 8 - 8
    n = 150000
    patch = band(2, 3, 14)
    flow = band(3, 2, 9) * 4 * math.pi
    # tufos: cada um com pé, direção e tamanho próprios
    nt = 5200
    tx, ty = r.random(nt) * N, r.random(nt) * N
    tz = r.random(nt)
    tt = r.normal(0, 0.12, nt)
    k = r.integers(0, nt, n)
    a = r.random(n) * 2 * math.pi
    d = np.abs(r.normal(0, 17, n))
    x = tx[k] + np.cos(a) * d
    y = ty[k] + np.sin(a) * d
    loose = r.random(n) < 0.28
    x[loose], y[loose] = r.random(loose.sum()) * N, r.random(loose.sum()) * N
    ix, iy = x.astype(int) % N, y.astype(int) % N
    ang = np.where(r.random(n) < 0.55, a, flow[iy, ix]) + r.normal(0, 0.55, n)
    lush = patch[iy, ix]
    L = (28 + 62 * r.random(n) ** 1.4) * (0.62 + 0.75 * lush)
    W = 1.5 + 1.5 * r.random(n)
    z = r.random(n) * 34 * (0.5 + lush) + tz[k] * 20
    tone = 0.46 + tt[k] + r.normal(0, 0.13, n) + 0.22 * (z / 60 - 0.4)
    dry = r.random(n) < 0.075 + 0.16 * smooth(0.55, 0.8, 1 - lush)
    tone[dry] = 1.25 + 0.25 * r.random(dry.sum())
    z[dry] *= 0.75
    P = np.stack([x, y, ang, L, W, r.normal(0, 0.22, n), np.zeros(n), z * 0.55, z + 7, tone, r.uniform(0.15, 0.55, n), r.normal(0.1, 0.18, n), np.ones(n) * 0.5, np.ones(n)], 1)
    blades(buf, P[np.argsort(z)], True)
    # trevo em manchas: três folíolos redondos
    m = 2600
    x, y = r.random(m) * N, r.random(m) * N
    keep = band(5, 3, 8)[y.astype(int), x.astype(int)] > 0.66
    x, y = x[keep], y[keep]
    q = []
    for i in range(len(x)):
        a0, s, zz, tn = r.random() * 6.28, r.uniform(9, 15), r.uniform(38, 62), r.uniform(0.18, 0.42)
        for j in range(3):
            q.append([x[i], y[i], a0 + j * 2.094, s, s * 0.52, 0, 3, zz, zz + 2, tn, 0.3, 0.12, 4, 1])
    blades(buf, np.array(q), True)
    z = buf[0]
    c = ramp(buf[1], [(0.0, 0.030, 0.062, 0.014), (0.35, 0.068, 0.128, 0.026), (0.65, 0.125, 0.205, 0.040), (1.0, 0.215, 0.290, 0.070),
                      (1.2, 0.330, 0.270, 0.105), (1.5, 0.430, 0.345, 0.170)])
    earth = ramp(soil, [(0.2, 0.050, 0.034, 0.020), (0.8, 0.135, 0.092, 0.055)])
    c = np.where(buf[6][..., None] > 0, c * buf[2][..., None], earth)
    c *= (cavity(z, 5, 0.85) * cavity(z, 22, 0.55))[..., None]
    sx, sy = slope(blur(z, 1.2), 0.28)
    save("grama", c, buf[3] * 0.75 + np.clip(sx, -0.8, 0.8), buf[4] * 0.75 + np.clip(sy, -0.8, 0.8), blur(z, 1.5))


def folhico():
    """Ladrilho de 2 m: folhas secas de vários tipos em camadas sobre terra escura, com gravetos."""
    r = np.random.default_rng(21)
    buf = np.zeros((7, N, N), np.float32)
    soil = band(22, 8, 260)
    buf[0] = soil * 12 - 14
    layers = []
    n = 5200
    depth = np.sort(r.random(n))
    for i in range(n):
        kind = r.random()
        old = 1 - depth[i]
        L = r.uniform(42, 120) * (0.6 + 0.4 * depth[i])
        if kind < 0.45:
            shape, W, v = 1, L * r.uniform(0.20, 0.30), 9
        elif kind < 0.8:
            shape, W, v = 2, L * r.uniform(0.10, 0.17), 12
        else:
            shape, W, v = 3, L * r.uniform(0.17, 0.26), 8
        tone = r.random() * 0.75 + 0.18 * depth[i] - 0.25 * old * r.random()
        if r.random() < 0.05:
            tone = 1.1 + 0.3 * r.random()
        z = depth[i] * 46
        layers.append([r.random() * N, r.random() * N, r.random() * 6.283, L, W, r.normal(0, 0.22), shape, z, z + r.uniform(-3, 9), tone,
                       r.uniform(-0.25, 0.55), r.normal(0, 0.22), v, 1])
    for i in range(330):
        L = 40 + 260 * r.random() ** 2.2
        z = r.uniform(18, 52)
        layers.append([r.random() * N, r.random() * N, r.random() * 6.283, L, 1.6 + L * 0.013, r.normal(0, 0.10), 4, z, z + 4, 3.0 + r.random(), 0, 0, 0, 0])
    P = np.array(layers)
    blades(buf, P[np.argsort(P[:, 7])], True)
    z = buf[0]
    speck = band(24, 60, 500)
    t = buf[1] + (speck - 0.5) * 0.35
    c = ramp(t, [(-0.2, 0.030, 0.018, 0.010), (0.1, 0.075, 0.040, 0.019), (0.4, 0.170, 0.092, 0.040), (0.7, 0.290, 0.175, 0.082),
                 (0.95, 0.400, 0.275, 0.150), (1.1, 0.130, 0.165, 0.045), (1.5, 0.190, 0.230, 0.062)])
    twig = ramp(buf[1] - 3.0, [(0, 0.075, 0.052, 0.036), (1, 0.230, 0.190, 0.150)])
    c = np.where(buf[5][..., None] > 0.5, c, twig) * buf[2][..., None]
    earth = ramp(soil, [(0.2, 0.022, 0.014, 0.008), (0.8, 0.075, 0.048, 0.028)])
    c = np.where(buf[6][..., None] > 0, c, earth)
    c *= (cavity(z, 4, 0.7) * cavity(z, 18, 0.7))[..., None]
    sx, sy = slope(blur(z, 1.0), 0.35)
    crinkle = slope(band(25, 40, 160), 9.0)
    save("folhico", c, buf[3] * 0.8 + np.clip(sx, -0.8, 0.8) + crinkle[0], buf[4] * 0.8 + np.clip(sy, -0.8, 0.8) + crinkle[1], blur(z, 1.2))


def terra():
    """Ladrilho de 2 m: terra batida com torrões, trincas finas e pedrinhas de todo tamanho."""
    r = np.random.default_rng(31)
    clod, grit, low = band(32, 14, 90), band(33, 120, 900), band(34, 2, 8)
    warp = np.stack([band(35, 3, 9), band(36, 3, 9)], -1) * 1.0
    edge, idn = cells(37, 11, 11, warp)
    dryp = smooth(0.46, 0.64, low)
    crack = (1 - smooth(0.0, 0.045, edge)) * dryp
    z = low * 16 + clod * 15 + grit * 3.4 - crack * 9 + (idn - 0.5) * 2 * dryp
    z = z.astype(np.float32)
    tone = np.zeros((N, N), np.float32)
    cov = np.zeros((N, N), np.float32)
    n = 26000
    x, y = r.random(n) * N, r.random(n) * N
    keep = r.random(n) < 0.25 + 1.1 * smooth(0.35, 0.7, band(38, 3, 12)[y.astype(int), x.astype(int)])
    x, y = x[keep], y[keep]
    n = len(x)
    R = np.minimum(1.6 * (1 - r.random(n)) ** -0.62, 30)
    P = np.stack([x, y, R, r.uniform(0.6, 1, n), r.random(n) * 6.28, r.random(n), r.random(n) * 6.28], 1)
    pebbles(z, tone, cov, P[np.argsort(-R)])
    base = ramp(clod * 0.45 + grit * 0.3 + low * 0.25, [(0.2, 0.120, 0.070, 0.042), (0.5, 0.235, 0.150, 0.094), (0.8, 0.365, 0.255, 0.170)])
    base *= (1 - 0.55 * crack)[..., None]
    st = ramp(tone, [(0, 0.110, 0.092, 0.078), (0.35, 0.240, 0.185, 0.140), (0.7, 0.330, 0.290, 0.245), (0.92, 0.420, 0.385, 0.335), (1, 0.62, 0.59, 0.54)])
    st *= (0.82 + 0.36 * grit)[..., None]
    c = base * (1 - cov[..., None]) + st * cov[..., None]
    c *= (cavity(z, 3, 0.8) * cavity(z, 14, 0.7))[..., None]
    sx, sy = slope(blur(z, 0.8), 0.55)
    save("terra", c, np.clip(sx, -1.1, 1.1), np.clip(sy, -1.1, 1.1), blur(z, 1.0))


def rocha():
    """Ladrilho de 4 m: granito rachado em blocos, com veios, poros, água escorrida e líquen."""
    warp = np.stack([band(41, 2, 5) + 0.12 * band(56, 20, 80), band(42, 2, 5) + 0.12 * band(57, 20, 80)], -1) * 0.8
    e1, id1 = cells(43, 4, 5, warp)
    e2, id2 = cells(44, 11, 14, warp * 2.2)
    lump, mid, grit = band(45, 2, 10), band(46, 10, 70), band(47, 150, 900)
    pit = smooth(0.68, 0.8, band(48, 60, 220))
    crack = (1 - smooth(0.0, 0.05, e1)) + 0.55 * (1 - smooth(0.0, 0.07, e2)) * smooth(0.45, 0.62, band(49, 2, 7))
    ridge = 1 - np.abs(band(50, 4, 30, 1.0, 0.4) - 0.5) * 4
    z = lump * 95 + (id1 - 0.5) * 34 * smooth(0, 0.2, e1) + (id2 - 0.5) * 9 + mid * 26 + ridge * 6 + grit * 3 - np.clip(crack, 0, 1) * 26 - pit * 4
    c = ramp(mid * 0.4 + lump * 0.25 + id1 * 0.2 + grit * 0.15, [(0.2, 0.120, 0.108, 0.092), (0.5, 0.250, 0.230, 0.200), (0.8, 0.420, 0.395, 0.355)])
    speck = band(51, 300, 1000)
    c *= (0.72 + 0.56 * speck)[..., None]
    c = np.where((speck > 0.80)[..., None], c * 1.5, c)
    stain = smooth(0.52, 0.72, band(52, 6, 40, 1.0, 5.0))
    c *= (1 - 0.38 * stain)[..., None]
    li = smooth(0.60, 0.68, band(53, 9, 80)) * smooth(0.42, 0.62, band(54, 2, 6))
    lic = ramp(band(55, 30, 200), [(0.3, 0.250, 0.265, 0.180), (0.7, 0.480, 0.490, 0.390)])
    c = c * (1 - 0.75 * li[..., None]) + lic * 0.75 * li[..., None]
    c *= (1 - 0.6 * np.clip(crack, 0, 1) - 0.25 * pit)[..., None] * (cavity(z, 5, 0.6) * cavity(z, 26, 0.5))[..., None]
    sx, sy = slope(blur(z, 0.9), 0.42)
    save("rocha", c, np.clip(sx, -1.1, 1.1), np.clip(sy, -1.1, 1.1), blur(z, 1.2))


def casca():
    """Casca grossa: placas compridas em pé, sulcos fundos, líquen e musgo. Ladrilho 1 m x 1,5 m."""
    warp = np.stack([band(61, 2, 6) * 1.7 + band(68, 14, 60) * 0.35, band(62, 2, 8) * 0.9], -1)
    e1, id1 = cells(63, 21, 5, warp)
    e2, id2 = cells(64, 46, 22, warp * 2.0)
    fib, grit = band(65, 40, 300, 1.0, 9.0), band(66, 100, 900)
    groove = 1 - smooth(0.02, 0.26, e1)
    small = 1 - smooth(0.0, 0.2, e2)
    z = smooth(0.0, 0.5, e1) * 44 + id1 * 9 + (id2 - 0.5) * 8 - small * 8 + fib * 13 + grit * 3
    c = ramp(0.25 * id1 + 0.2 * id2 + 0.35 * fib + 0.2 * grit, [(0.2, 0.075, 0.052, 0.036), (0.5, 0.185, 0.138, 0.102), (0.8, 0.330, 0.270, 0.215)])
    c *= (1 - 0.72 * groove)[..., None] * (1 - 0.25 * small)[..., None]
    li = smooth(0.62, 0.70, band(67, 8, 60)) * (1 - groove)
    c = c * (1 - 0.6 * li[..., None]) + np.array([0.33, 0.35, 0.28], np.float32) * 0.6 * li[..., None]
    c *= (cavity(z, 4, 0.6) * cavity(z, 16, 0.6))[..., None]
    sx, sy = slope(blur(z, 0.9), 0.36)
    save("casca", c, np.clip(sx, -1.2, 1.2), np.clip(sy, -1.2, 1.2), blur(z, 1.2))


def palmeira():
    """Estipe de palmeira e casca lisa: anéis das folhas caídas, fibras e rachas finas. 1 m x 1,5 m."""
    yy = np.arange(N, dtype=np.float32)[:, None] / N
    wob = band(71, 2, 14, 1, 1) * 0.55 + band(72, 20, 90) * 0.10
    q = yy * 13 + wob
    f = q - np.floor(q)
    ring = np.exp(-((f - 0.5) / 0.075) ** 2)
    fib, grit = band(73, 50, 400, 1.0, 10.0), band(74, 90, 900)
    split = smooth(0.70, 0.78, band(75, 14, 60, 1.0, 7.0))
    z = f * 14 + ring * 15 + fib * 9 + grit * 3 - split * 14
    c = ramp(0.5 * fib + 0.2 * grit + 0.3 * band(76, 2, 10), [(0.2, 0.120, 0.098, 0.076), (0.5, 0.235, 0.203, 0.168), (0.8, 0.370, 0.335, 0.290)])
    c *= (1 - 0.42 * ring - 0.45 * split)[..., None] * cavity(z, 5, 0.6)[..., None]
    sx, sy = slope(blur(z, 0.9), 0.36)
    save("palmeira", c, np.clip(sx, -1.1, 1.1), np.clip(sy, -1.1, 1.1), blur(z, 1.2))


# ------------------------------------------------------------------ atlas de ramos
# Quatro colunas de 512. As duas primeiras fileiras têm 512 de altura; a última tem 1024.
# O pé do ramo fica embaixo, no meio. Desenhado no dobro do tamanho e reduzido.

S = 2


def spray(r, out, stem, leaves, w, h):
    """Desenha um ramo num quadro próprio (pé embaixo) e devolve as camadas."""
    buf = np.zeros((7, h * S, w * S), np.float32)
    buf[0] = -1e3
    P = np.array(stem + leaves, np.float64)
    P[:, [0, 1, 3, 4]] *= S
    P[:, 1] = h * S - P[:, 1]
    P[:, 2] *= -1
    P[:, 5] *= -1
    blades(buf, P[np.argsort(P[:, 7])], False)
    return buf


def twig(x, y, a, L, W, bend, z=0.0):
    return [x, y, a, L, W, bend, 4, z, z, 0.5, 0, 0, 0, 0]


def along(x, y, a, L, bend, s):
    """Ponto e direção no caminho de um galho torto (a mesma conta de leaf())."""
    return (x + (math.cos(a) * s - math.sin(a) * bend * s * s) * L,
            y + (math.sin(a) * s + math.cos(a) * bend * s * s) * L, a + 2 * bend * s)


def branchy(r, w, h, nsub, per, L0, ratio, shape, veins, hang=0.0, droop=0.0):
    """Ramo com galhinhos dos dois lados e folhas até a borda do quadro."""
    stem, lv = [], []
    main = (w / 2, 6, math.pi / 2 + r.normal(0, 0.05), h * 0.74, r.normal(0, 0.05))
    stem.append(twig(*main[:4], 5.0, main[4], 5))
    subs = [(main, 0.35)]
    for i in range(nsub):
        s = 0.10 + 0.80 * i / max(1, nsub - 1)
        x, y, a = along(*main, s)
        sd = 1 if i % 2 else -1
        sub = (x, y, a + sd * r.uniform(0.65, 1.15), w * (0.36 - 0.10 * s) * r.uniform(0.88, 1.08), -sd * r.uniform(0.05, 0.22))
        stem.append(twig(*sub[:4], 2.6, sub[4], 4))
        subs.append((sub, 0.12))
    for sub, s0 in subs:
        for k in range(per):
            s = s0 + (1 - s0) * (k + r.random() * 0.5) / per
            x, y, a = along(*sub, min(s, 1.0))
            sd = 1 if k % 2 else -1
            ang = a + sd * r.uniform(0.45, 1.05) * (1.0 - 0.55 * s)
            if hang:
                ang = math.atan2(math.sin(ang) * (1 - hang) - hang, math.cos(ang) * (1 - hang)) + r.normal(0, 0.2)
            L = L0 * r.uniform(0.72, 1.18)
            z = r.uniform(6, 60)
            lv.append([x, y, ang, L, L * ratio * r.uniform(0.85, 1.12), r.normal(0, 0.14) - droop * sd, shape, z, z + 5,
                       np.clip(0.42 + 0.35 * (z / 60 - 0.5) + r.normal(0, 0.13), 0, 1), r.uniform(0.15, 0.55), r.normal(0, 0.28), veins, 1])
    return stem, lv


def folhas():
    r = np.random.default_rng(81)
    W = 2048
    full = np.zeros((7, W, W), np.float32)

    def put(col, y, buf):
        h, w = buf.shape[1] // S, buf.shape[2] // S
        cov = buf[6]
        c = cov.reshape(h, S, w, S).mean((1, 3))
        for k in range(1, 6):
            m = (buf[k] * cov).reshape(h, S, w, S).mean((1, 3)) / np.maximum(c, 1e-4)
            full[k, y:y + h, col * 512:col * 512 + w] = m
        full[6, y:y + h, col * 512:col * 512 + w] = c
        zz = np.where(cov > 0, buf[0], 0)
        ao = np.where(cov > 0, np.clip(1 - 0.016 * np.maximum(0, blur(zz, 16) - zz), 0.5, 1), 1)
        full[2, y:y + h, col * 512:col * 512 + w] *= ao.reshape(h, S, w, S).mean((1, 3))

    # 0 e 1: folha larga (mata, arborização); 2: folha comprida (mangueira); 3: folhinhas miúdas
    put(0, 0, spray(r, None, *branchy(r, 512, 512, 13, 11, 58, 0.24, 1, 7), 512, 512))
    put(1, 0, spray(r, None, *branchy(r, 512, 512, 14, 11, 47, 0.29, 3, 6), 512, 512))
    put(2, 0, spray(r, None, *branchy(r, 512, 512, 12, 11, 78, 0.12, 2, 12, 0.25), 512, 512))
    stem, lv = [], []
    main = (256, 6, math.pi / 2, 380, 0.03)
    stem.append(twig(*main[:4], 4.5, main[4], 5))
    for i in range(17):
        s = 0.10 + 0.88 * i / 16
        x, y, a = along(*main, s)
        sd = 1 if i % 2 else -1
        sub = (x, y, a + sd * r.uniform(0.55, 1.1) * (1 - 0.5 * s), 205 * r.uniform(0.8, 1.08) * (1 - 0.35 * s), -sd * 0.16)
        stem.append(twig(*sub[:4], 1.8, sub[4], 4))
        tn, z = r.uniform(0.25, 0.7), r.uniform(6, 50)
        for k in range(26):
            u = 0.08 + 0.92 * k / 25
            px, py, pa = along(*sub, u)
            q = 1 if k % 2 else -1
            L = 27 * math.sin(math.pi * (0.18 + 0.72 * u))
            lv.append([px, py, pa + q * 1.15, L, L * 0.24, 0, 1, z, z + 2, tn + r.normal(0, 0.06), 0.25, r.normal(0, 0.2), 0, 1])
    put(3, 0, spray(r, None, stem, lv, 512, 512))

    # 4: cacho de flores do ipê (a cor vem da espécie)
    stem, _ = branchy(r, 512, 512, 9, 2, 60, 0.2, 1, 6)
    lv = []
    for i in range(190):
        q = r.random() ** 0.6 * 212
        a = r.random() * 6.283
        cx, cy, zz = 256 + math.cos(a) * q, 268 + math.sin(a) * q * 0.98, r.uniform(8, 60)
        tn = np.clip(0.35 + zz / 110 + r.normal(0, 0.1), 0, 1)
        a0 = r.random() * 6.28
        sz = r.uniform(17, 27)
        for j in range(5):
            lv.append([cx, cy, a0 + j * 1.2566 + r.normal(0, 0.1), sz, sz * 0.40, r.normal(0, 0.1), 3, zz, zz + 6, tn, 0.35, 0.35, 5, 1])
        for j in range(4):
            lv.append([cx, cy, a0 + j * 1.57, 8, 2.6, 0, 1, zz + 9, zz + 10, 0.02, 0.2, 0, 0, 1])
    put(0, 512, spray(r, None, stem[:1], lv, 512, 512))
    # 5: eucalipto, folha em foice pendurada
    put(1, 512, spray(r, None, *branchy(r, 512, 512, 12, 10, 88, 0.085, 2, 0, 0.62, 0.12), 512, 512))
    # 6: agulhas de pinheiro em tufos
    stem, lv = [], []
    main = (256, 6, math.pi / 2, 410, 0.02)
    stem.append(twig(*main[:4], 5.0, main[4], 5))
    for i in range(13):
        s = 0.06 + 0.94 * i / 12
        x, y, a = along(*main, s)
        sd = 1 if i % 2 else -1
        L = 185 * (1.05 - 0.65 * s)
        sub = (x, y, a + sd * r.uniform(0.7, 1.0), L, -sd * 0.12)
        stem.append(twig(*sub[:4], 2.4, sub[4], 4))
        for k in range(95):
            px, py, pa = along(*sub, 0.06 + 0.94 * r.random())
            z = r.uniform(5, 50)
            lv.append([px, py, pa + r.choice([-1, 1]) * r.uniform(0.25, 1.1), r.uniform(34, 62), 1.7, r.normal(0, 0.12), 0, z, z + 3, np.clip(0.25 + z / 90 + r.normal(0, 0.1), 0, 1), 0.4, 0, 0, 1])
    put(2, 512, spray(r, None, stem, lv, 512, 512))
    # 7: folha de embaúba, em leque, vista de cima (pé no meio)
    stem, lv = [], []
    for i in range(10):
        a = math.pi / 2 + (i - 4.5) * 0.60
        L = 236 * (1.0 - 0.055 * abs(i - 4.5))
        lv.append([256, 250, a, L, L * 0.165, r.normal(0, 0.03), 3, 10 + i % 2 * 5, 14, r.uniform(0.35, 0.65), 0.45, 0.12, 13, 1])
    stem.append(twig(256, 6, math.pi / 2, 246, 5, 0, 2))
    put(3, 512, spray(r, None, stem, lv, 512, 512))

    # folhas compridas, 512 x 1024: 8 palmeira, 9 samambaia, 10 bananeira, 11 grimpa de araucária
    stem, lv = [twig(256, 4, math.pi / 2, 900, 7.5, 0, 90)], []
    for i in range(150):
        s = 0.07 + 0.92 * (i // 2) / 75
        sd = 1 if i % 2 else -1
        L = 255 * math.sin(math.pi * (0.20 + 0.72 * s)) ** 0.75 * r.uniform(0.92, 1.05)
        lv.append([256, 4 + 900 * s, math.pi / 2 - sd * (1.12 - 0.72 * s) + r.normal(0, 0.05), L, 7.2 * r.uniform(0.85, 1.1), sd * 0.10, 0, r.uniform(5, 40), 20,
                   np.clip(0.45 + r.normal(0, 0.13), 0, 1), 0.6, 0, 1, 1])
    put(0, 1024, spray(r, None, stem, lv, 512, 1024))
    stem, lv = [twig(256, 4, math.pi / 2, 1000, 4.5, 0, 90)], []
    for i in range(92):
        s = 0.05 + 0.94 * (i // 2) / 45
        sd = 1 if i % 2 else -1
        L = 235 * math.sin(math.pi * (0.24 + 0.74 * s)) ** 0.8 * r.uniform(0.93, 1.04)
        sub = (256, 4 + 1000 * s, math.pi / 2 - sd * (1.36 - 0.35 * s), L, sd * 0.07)
        stem.append(twig(*sub[:4], 1.6, sub[4], 40))
        tn, z = 0.45 + r.normal(0, 0.12), r.uniform(5, 30)
        m = max(4, int(L / 7.5))
        for k in range(m * 2):
            u = (k // 2 + 0.5) / m
            px, py, pa = along(*sub, u)
            q = 1 if k % 2 else -1
            l2 = 17 * (1.0 - 0.72 * u) + 3
            lv.append([px, py, pa + q * 1.2, l2, 3.9, 0, 1, z, z + 1, tn, 0.35, 0, 0, 1])
    put(1, 1024, spray(r, None, stem, lv, 512, 1024))
    # bananeira: lâmina inteira com nervuras e rasgos do vento
    b = spray(r, None, [twig(256, 4, math.pi / 2, 1010, 9, 0, 90)], [[256, 40, math.pi / 2, 975, 236, 0, 1, 5, 6, 0.46, 0.35, 0, 0, 1]], 512, 1024)
    hh, ww = b.shape[1:]
    yy, xx = np.mgrid[0:hh, 0:ww].astype(np.float32) / S
    ax = np.abs(xx - 256)
    q = (1024 - yy) - ax * 0.42
    lf = b[5] > 0.5
    b[1] += lf * (0.10 * np.sin(q * 0.62) + 0.05 * np.sin(q * 0.17 + 1))
    b[4] += lf * 0.22 * np.cos(q * 0.62)
    for i in range(26):
        at, sd = r.uniform(120, 960), r.choice([-1, 1])
        start, wd = r.uniform(30, 170), r.uniform(1.5, 9)
        cut = (np.sign(xx - 256) == sd) & (ax > start) & (np.abs(q - at) < wd * (ax - start) / 120)
        b[6][cut] = 0
        edge = (np.sign(xx - 256) == sd) & (ax > start) & (np.abs(q - at) < wd * (ax - start) / 120 + 2.5)
        b[1][edge & lf] = 1.0
    put(2, 1024, b)
    # araucária: galho roliço coberto de folhas duras em espiral
    stem, lv = [], []
    ends = [(256, 4, math.pi / 2, 900, 0.0)]
    for i in range(8):
        sd = 1 if i % 2 else -1
        x, y, a = along(*ends[0], 0.25 + 0.085 * i)
        ends.append((x, y, a - sd * r.uniform(0.6, 0.85), 200 * r.uniform(0.8, 1.1), sd * 0.16))
    for sub in ends:
        stem.append(twig(*sub[:4], 5, sub[4], 4))
        m = int(sub[3] * 0.85)
        for k in range(m):
            px, py, pa = along(*sub, 0.12 + 0.88 * k / m)
            z = r.uniform(6, 60)
            lv.append([px, py, pa + r.choice([-1, 1]) * r.uniform(0.25, 1.0), r.uniform(30, 50), 5.2, 0, 2, z, z + 4, np.clip(0.2 + z / 100 + r.normal(0, 0.1), 0, 1), 0.5, 0.2, 0, 1])
    put(3, 1024, spray(r, None, stem, lv, 512, 1024))

    # O vazio recebe a cor da folha vizinha para o mipmap não puxar borda escura.
    cov = np.clip(full[6], 0, 1)
    for k in range(1, 6):
        num, den = full[k] * cov, cov.copy()
        acc_n, acc_d = num.copy(), den.copy()
        for rad in (3, 12, 48):
            g = 10.0 ** -(1 + rad / 12)
            acc_n += blur(num, rad) * g
            acc_d += np.maximum(blur(den, rad), 0) * g
        full[k] = np.where(cov > 0.5, full[k], acc_n / np.maximum(acc_d, 1e-9))
    nx, ny = full[3], full[4]
    ln = np.sqrt(1 + nx * nx + ny * ny)
    rgba = np.stack([full[1], full[2] * 0.85, full[5], cov], -1)
    Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "folhas.png"))
    thin = np.clip(1.15 - 0.4 * np.abs(full[1] - 0.45), 0, 1) * full[5]
    rel = np.stack([nx / ln * 0.5 + 0.5, ny / ln * 0.5 + 0.5, thin], -1)
    Image.fromarray((np.clip(rel, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "folhas_relevo.png"))
    print("folhas ok", flush=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    todo = sys.argv[1:] or ["grama", "folhico", "terra", "rocha", "casca", "palmeira", "folhas"]
    for name in todo:
        {"grama": grama, "folhico": folhico, "terra": terra, "rocha": rocha, "casca": casca, "palmeira": palmeira, "folhas": folhas}[name]()
