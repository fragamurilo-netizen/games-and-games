"""Texturas de relevo que se repetem (RGB = normal, A = altura): dobras de tecido, malha do tecido,
poros da pele, grama, borracha da pista, areia e concreto. Uso: python3 gerar_texturas.py PASTA"""
import sys
import numpy as np
from PIL import Image

out = sys.argv[1]


def band(n, lo, hi, seed, ax=1.0, ay=1.0):
    """Ruído periódico com frequências entre lo e hi ciclos; ax, ay esticam."""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((n, n)))
    k = np.fft.fftfreq(n) * n
    kx, ky = np.meshgrid(k * ax, k * ay)
    d = np.sqrt(kx * kx + ky * ky) + 1e-9
    m = np.exp(-(np.log(d / np.sqrt(lo * hi)) / np.log(np.sqrt(hi / lo) + 0.05)) ** 2)
    x = np.real(np.fft.ifft2(f * m))
    return x / x.std()


def warp(h, dx, dy):
    n = h.shape[0]
    y, x = np.mgrid[0:n, 0:n]
    X, Y = x + dx, y + dy
    x0, y0 = np.floor(X).astype(int), np.floor(Y).astype(int)
    fx, fy = X - x0, Y - y0
    g = lambda a, b: h[b % n, a % n]
    return (g(x0, y0) * (1 - fx) + g(x0 + 1, y0) * fx) * (1 - fy) + (g(x0, y0 + 1) * (1 - fx) + g(x0 + 1, y0 + 1) * fx) * fy


def save(name, h, strength):
    h = (h - h.min()) / (h.max() - h.min())
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    l = np.sqrt(gx * gx + gy * gy + 1)
    a = np.stack([-gx / l * 0.5 + 0.5, gy / l * 0.5 + 0.5, 1 / l * 0.5 + 0.5, h], -1)
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(f'{out}/{name}.png')


N = 512
# dobras: vincos soltos, compridos, curvos, que somem nas pontas; um lado mais íngreme que o outro
f = 0.35 * band(N, 1.5, 4, 1, 1.0, 1.8)
r = np.random.default_rng(12)
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
for i in range(58):
    cx, cy = r.random(2) * N
    a = r.normal(0, 0.55) + (np.pi / 2 if r.random() < 0.12 else 0)
    L, w, k = r.uniform(45, 150), r.uniform(9, 24), r.normal(0, 0.0022)
    dx, dy = (xx - cx + N / 2) % N - N / 2, (yy - cy + N / 2) % N - N / 2
    u, v = dx * np.sin(a) + dy * np.cos(a), dx * np.cos(a) - dy * np.sin(a)
    v = v + k * u * u
    e = np.clip(1 - (u / L) ** 2, 0, 1) ** 1.5
    ww = w * (0.55 + 0.45 * e) * np.where(v > 0, 1.35, 0.75)
    f = f + r.uniform(0.6, 1.3) * (w / 16) * e * np.exp(-(v / ww) ** 2)
save('dobras', f, 26)
# malha esportiva
y, x = np.mgrid[0:256, 0:256] / 256.0
k = 32
save('malha', np.abs(np.sin(np.pi * k * (x + y))) * 0.5 + np.abs(np.sin(np.pi * k * (x - y))) * 0.5 + 0.06 * band(256, 20, 60, 3), 5)
# poros e linhas da pele
p = band(N, 60, 110, 4)
save('poros', -np.maximum(p, 0.4) * 0.5 + band(N, 25, 60, 5) * 0.35 + band(N, 5, 12, 6) * 0.35, 9)
# grama: folhas em todas as direções
g = np.full((N, N), 0.0)
r = np.random.default_rng(7)
for i in range(5200):
    cx, cy, a, L = r.random() * N, r.random() * N, r.random() * np.pi, r.uniform(14, 34)
    t = np.linspace(0, 1, int(L * 2))
    bx = cx + np.cos(a) * L * t + np.sin(a) * 4 * t * t
    by = cy + np.sin(a) * L * t
    top = r.uniform(0.35, 1.0)
    for o in (-0.7, 0, 0.7):
        ix, iy = (bx - np.sin(a) * o).astype(int) % N, (by + np.cos(a) * o).astype(int) % N
        g[iy, ix] = np.maximum(g[iy, ix], top * (1 - 0.75 * t) * (1 if o == 0 else 0.8))
save('grama', g + 0.05 * band(N, 4, 10, 8), 5)
# borracha granulada
t = np.zeros((N, N))
for s in range(3):
    b = band(N, 38, 60, 20 + s)
    t = np.maximum(t, np.clip(b - 0.2, 0, 1.4) ** 0.6)
save('borracha', t, 5)
# areia: pegadas suaves, ondas e grãos
save('areia', band(N, 3, 8, 30) * 1.0 + np.abs(band(N, 7, 16, 31)) * 0.5 + band(N, 90, 200, 32) * 0.05, 20)
# concreto
c = band(N, 2, 8, 40) * 0.25 + band(N, 30, 90, 41) * 0.22 - (band(N, 26, 44, 42) > 2.3) * 1.6
save('concreto', c, 5)
