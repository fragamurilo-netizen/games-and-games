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


# ------------------------------------------------------------------ materiais do cenário (prop.gdshader e floor.gdshader)
# Formato: R, G = normal; B = variação de aspereza (0,5 neutro; mais = mais fosco); A = variação de cor e
# cavidade (0,5 neutro; menos = mais escuro). Todos repetem sem emenda e têm o mesmo tamanho (viram camadas de
# uma Texture2DArray em Build.mats()).
M = 512


def nz(x):
    return (x - x.min()) / (x.max() - x.min() + 1e-9)


def save_mat(name, h, strength, rough=None, alb=None):
    h = nz(h)
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    l = np.sqrt(gx * gx + gy * gy + 1)
    r = np.full_like(h, 0.5) if rough is None else np.clip(rough, 0, 1)
    a = h if alb is None else np.clip(alb, 0, 1)
    px = np.stack([-gx / l * 0.5 + 0.5, gy / l * 0.5 + 0.5, r, a], -1)
    Image.fromarray((np.clip(px, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(f'{out}/mat_{name}.png', optimize=True)


def soft(x, k=0.18):
    """0,5 no meio, com desvio k."""
    return 0.5 + k * x / (np.abs(x).max() + 1e-9) * 1.6


def riscos(n, qtd, seed, larg=(1, 2), comp=(20, 160)):
    """Riscos finos em qualquer direção, que repetem nas bordas."""
    from PIL import ImageDraw, ImageFilter
    import random
    r = random.Random(seed)
    im = Image.new('L', (n * 3, n * 3), 0)
    d = ImageDraw.Draw(im)
    for _ in range(qtd):
        x, y, a, L = r.uniform(n, 2 * n), r.uniform(n, 2 * n), r.uniform(0, np.pi), r.uniform(*comp)
        k = r.uniform(-0.3, 0.3)
        pts = [(x + np.cos(a + k * t) * L * t, y + np.sin(a + k * t) * L * t) for t in np.linspace(0, 1, 8)]
        v = r.randint(90, 255)
        w = r.randint(*larg)
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                d.line([(px + ox, py + oy) for px, py in pts], fill=v, width=w)
    im = im.filter(ImageFilter.GaussianBlur(0.6)).crop((n, n, 2 * n, 2 * n))
    return np.asarray(im).astype(np.float32) / 255.0


yy, xx = np.mgrid[0:M, 0:M] / float(M)
# 0 pintura: casca de laranja suave da tinta a pistola, com poeira fina
h = band(M, 14, 40, 101) * 0.8 + band(M, 60, 140, 102) * 0.25
save_mat('pintura', h, 2.2, soft(band(M, 3, 10, 103), 0.10), soft(band(M, 2, 7, 104), 0.06))
# 1 metal escovado: riscos compridos numa direção
h = band(M, 70, 250, 110, 60, 1) + 0.5 * band(M, 20, 70, 111, 40, 1)
save_mat('escovado', h, 3.0, soft(band(M, 30, 120, 112, 50, 1), 0.16), soft(band(M, 10, 60, 113, 40, 1), 0.07))
# 2 plástico: textura fina de injeção
h = band(M, 90, 220, 120) + 0.3 * band(M, 30, 60, 121)
save_mat('plastico', h, 2.6, soft(band(M, 4, 14, 122), 0.10), soft(band(M, 3, 9, 123), 0.05))
# 3 borracha: grânulos colados
t = np.zeros((M, M))
for s in range(3):
    t = np.maximum(t, np.clip(band(M, 40, 64, 130 + s) - 0.2, 0, 1.4) ** 0.6)
save_mat('borracha', t, 5.0, soft(-t + t.mean(), 0.2), 0.5 + (nz(t) - 0.5) * 0.5)
# 4 madeira: veio comprido em x, anéis e poros
lo = band(M, 6, 14, 140, 26, 1)
aneis = np.sin(lo * 3.0 + band(M, 2, 5, 141, 12, 1) * 0.8)
poro = band(M, 110, 240, 142, 7, 1)
h = 0.55 * aneis + 0.3 * band(M, 30, 90, 143, 14, 1) - 0.35 * np.clip(poro - 1.2, 0, 3)
save_mat('madeira', h, 3.2, soft(-aneis, 0.14), 0.5 + 0.30 * aneis / 1.0 * 0.6 + 0.10 * band(M, 40, 120, 144, 16, 1) * 0.5 - 0.2 * np.clip(poro - 1.4, 0, 2))
# 5 vinil e couro: células separadas por vincos
v1, v2, v3 = np.abs(band(M, 22, 40, 150)), np.abs(band(M, 22, 40, 151)), np.abs(band(M, 34, 60, 152))
h = np.clip(np.minimum(np.minimum(v1, v2), v3 * 1.3) * 2.2, 0, 1) ** 0.55 + 0.08 * band(M, 90, 200, 153)
save_mat('vinil', h, 3.4, soft(-h + h.mean(), 0.14), 0.5 + (nz(h) - 0.72) * 0.34)
# 6 tecido e lona: trama de fios
k = 72
cx, cy = np.abs(np.sin(np.pi * k * xx)), np.abs(np.sin(np.pi * k * yy))
chk = ((np.floor(k * xx) + np.floor(k * yy)) % 2)
h = chk * cx * (0.55 + 0.45 * cy) + (1 - chk) * cy * (0.55 + 0.45 * cx) + 0.10 * band(M, 60, 160, 160)
save_mat('tecido', h, 3.6, soft(band(M, 6, 20, 161), 0.08) + 0.12, 0.5 + (nz(h) - 0.6) * 0.42 + 0.04 * band(M, 3, 10, 162))
# 7 concreto: poros, bolhas da forma e manchas
h = band(M, 2, 8, 170) * 0.25 + band(M, 30, 90, 171) * 0.22 - (band(M, 26, 44, 172) > 2.3) * 1.6 - (band(M, 50, 80, 173) > 2.5) * 0.9
man = band(M, 1.5, 5, 174)
save_mat('concreto', h, 4.5, soft(man, 0.16), 0.5 + 0.13 * man / 2.0 + 0.10 * band(M, 20, 70, 175) / 2.0 - 0.3 * (band(M, 26, 44, 172) > 2.3))
# 8 desgaste: A = riscos (0 sem, 1 risco), B = sujeira em manchas (0 limpo, 1 sujo); normal dos riscos
rs = np.maximum(riscos(M, 70, 180, (1, 1), (30, 150)) * 0.8, 0.5 * riscos(M, 260, 181, (1, 1), (6, 40))) ** 1.3
suj = nz(band(M, 3, 9, 182) + 0.5 * band(M, 12, 40, 183))
save_mat('desgaste', -rs, 2.0, suj, rs)
# 9 carpete e feltro: fibras curtas em todas as direções
h = band(M, 100, 250, 190) + 0.6 * band(M, 40, 90, 191) + 0.5 * np.abs(band(M, 60, 120, 192))
save_mat('carpete', h, 4.2, soft(band(M, 5, 15, 193), 0.06) + 0.2, 0.5 + (nz(h) - 0.5) * 0.5)
# 10 espuma e EVA: poros miúdos fechados
p1 = np.clip(band(M, 70, 110, 200) - 0.9, 0, 2)
h = -p1 + 0.2 * band(M, 20, 50, 201)
save_mat('espuma', h, 3.4, soft(band(M, 4, 12, 202), 0.08) + 0.1, 0.5 - 0.22 * np.clip(p1, 0, 1) + 0.05 * band(M, 4, 12, 203) / 2)
# 11 metal fundido/galvanizado: flocos largos e pintas
fl = band(M, 8, 20, 210)
h = 0.3 * band(M, 40, 120, 211) + 0.15 * fl
save_mat('galvanizado', h, 1.6, soft(np.sign(band(M, 7, 16, 212)) * np.abs(band(M, 9, 22, 213)) ** 0.5, 0.2), soft(np.round(fl * 1.4) / 1.4, 0.10))

# ---- pisos (mesmo formato; usados por floor.gdshader em "relevo")
# asfalto: brita aparente no betume
st_ = np.zeros((M, M))
for s, (a, b2) in enumerate([(26, 40), (44, 70), (80, 130)]):
    st_ = np.maximum(st_, np.clip(band(M, a, b2, 220 + s) - 0.5, 0, 1.2) ** 0.5 * (1.0 - 0.2 * s))
h = st_ + 0.1 * band(M, 100, 220, 224)
save_mat('asfalto', h, 4.5, soft(-st_ + st_.mean(), 0.2), 0.5 + (nz(st_) - 0.4) * 0.45)
# tatame: vinil com relevo de palha de arroz (nervuras curtas alinhadas, em tijolinho)
k = 96
ry = np.floor(yy * k)
ph = (xx * k * 0.25 + 0.5 * (ry % 2))
h = np.abs(np.sin(np.pi * ph)) ** 0.35 * np.abs(np.sin(np.pi * yy * k)) ** 0.7 + 0.05 * band(M, 80, 200, 230)
save_mat('tatame', h, 3.0, soft(-h + h.mean(), 0.12), 0.5 + (nz(h) - 0.65) * 0.3)
# piso sintético de quadra (acrílico com areia fina) e marcas do rolo
h = band(M, 90, 240, 240) + 0.35 * band(M, 20, 50, 241, 6, 1)
save_mat('sintetico', h, 3.4, soft(band(M, 3, 10, 242), 0.14), 0.5 + 0.10 * band(M, 40, 120, 243) / 2 + 0.05 * band(M, 2, 6, 244))
# saibro e terra batida: pó solto, pedrinhas e riscos da vassoura
h = band(M, 60, 200, 250) * 0.6 + 0.5 * band(M, 14, 50, 251, 10, 1) + 0.6 * np.clip(band(M, 50, 90, 252) - 1.6, 0, 2)
save_mat('saibro', h, 3.2, soft(band(M, 3, 9, 253), 0.1) + 0.15, 0.5 + 0.12 * band(M, 12, 44, 251, 10, 1) / 2 + 0.07 * band(M, 2, 6, 254))
# tábua de ginásio: veio mais fechado e claro que o da madeira de móvel, para repetir por tábua
lo = band(M, 5, 12, 260, 30, 1)
aneis = np.sin(lo * 2.6 + band(M, 2, 4, 261, 14, 1) * 0.6)
h = 0.5 * aneis + 0.3 * band(M, 40, 120, 262, 18, 1) - 0.25 * np.clip(band(M, 120, 250, 263, 8, 1) - 1.4, 0, 3)
save_mat('taco', h, 2.6, soft(-aneis, 0.10), 0.5 + 0.22 * aneis * 0.6 + 0.08 * band(M, 50, 140, 264, 18, 1) / 2)
