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


# ------------------------------------------------------------------ folhagem (RGB claro, A recorte)
def folhagem(nome, desenha, n=512, seed=1):
    from PIL import ImageDraw, ImageFilter
    import random
    r = random.Random(seed)
    cor = Image.new('RGB', (n * 2, n * 2), (120, 150, 80))
    alfa = Image.new('L', (n * 2, n * 2), 0)
    desenha(ImageDraw.Draw(cor), ImageDraw.Draw(alfa), n * 2, r)
    # espalha a cor para fora do recorte, para a borda não escurecer nos níveis menores
    fundo = cor.filter(ImageFilter.GaussianBlur(14))
    im = Image.composite(cor, fundo, alfa.point(lambda v: 255 if v > 20 else 0)).convert('RGBA')
    im.putalpha(alfa)
    im.resize((n, n), Image.LANCZOS).save(f'{out}/{nome}.png')


def _folha(dc, da, x, y, ang, c, w, tom):
    ca, sa = np.cos(ang), np.sin(ang)
    pts = []
    for lado in (1, -1):
        us = np.linspace(0, 1, 9) if lado == 1 else np.linspace(1, 0, 9)
        for u in us:
            px, py = u * c, lado * w * np.sin(np.pi * u ** 0.8)
            pts.append((x + px * ca - py * sa, y + px * sa + py * ca))
    dc.polygon(pts, fill=tom)
    da.polygon(pts, fill=255)
    dc.line([(x, y), (x + c * ca, y + c * sa)], fill=tuple(min(255, int(v * 1.18)) for v in tom), width=max(1, int(w * 0.16)))


def ramo(dc, da, n, r):
    for _ in range(9):
        a = r.uniform(0, 2 * np.pi)
        x, y = n / 2, n / 2
        L = r.uniform(0.26, 0.40) * n
        for k in range(9):
            u = (k + 1) / 9
            px, py = x + np.cos(a + 0.35 * u) * L * u, y + np.sin(a + 0.35 * u) * L * u
            for s in (-1, 1):
                g = r.uniform(0.62, 1.0)
                _folha(dc, da, px, py, a + s * r.uniform(0.5, 1.2), r.uniform(0.085, 0.125) * n, 0.026 * n, (int(190 * g), int(215 * g), int(150 * g)))


def agulhas(dc, da, n, r):
    # galho de pinheiro: raiz embaixo, ponta em cima
    def galho(x, y, a, L):
        x2, y2 = x + np.cos(a) * L, y + np.sin(a) * L
        dc.line([(x, y), (x2, y2)], fill=(110, 90, 60), width=max(2, n // 170))
        da.line([(x, y), (x2, y2)], fill=255, width=max(2, n // 170))
        m = int(L / n * 150)
        for k in range(m):
            u = k / m
            px, py = x + (x2 - x) * u, y + (y2 - y) * u
            for s in (-1, 1):
                b = a + s * r.uniform(0.6, 1.0)
                c = n * 0.05 * (1.1 - 0.5 * u)
                g = r.uniform(0.6, 1.0)
                q = (px + np.cos(b) * c, py + np.sin(b) * c)
                dc.line([(px, py), q], fill=(int(165 * g), int(205 * g), int(165 * g)), width=max(2, n // 220))
                da.line([(px, py), q], fill=255, width=max(2, n // 220))
    galho(n / 2, n * 0.98, -np.pi / 2, n * 0.92)
    for k in range(9):
        y = n * (0.9 - 0.085 * k)
        for s in (-1, 1):
            galho(n / 2, y, -np.pi / 2 + s * r.uniform(0.75, 0.95), n * (0.40 - 0.030 * k))


def palma(dc, da, n, r):
    # folha de palmeira: raiz embaixo, ponta em cima
    for k in range(70):
        u = k / 70
        y = n * (0.97 - 0.86 * u)
        for s in (-1, 1):
            a = -np.pi / 2 + s * (1.25 - 0.75 * u)
            g = r.uniform(0.68, 1.0)
            _folha(dc, da, n / 2, y, a, n * 0.46 * (np.sin(np.pi * (0.16 + 0.78 * u)) ** 0.6), n * 0.0105, (int(180 * g), int(215 * g), int(140 * g)))
    dc.line([(n / 2, n), (n / 2, n * 0.09)], fill=(190, 190, 120), width=n // 90)
    da.line([(n / 2, n), (n / 2, n * 0.09)], fill=255, width=n // 90)


folhagem('folhas', ramo, 512, 3)
folhagem('agulhas', agulhas, 512, 4)
folhagem('palma', palma, 512, 5)
