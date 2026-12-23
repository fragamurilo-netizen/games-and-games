#!/usr/bin/env python3
"""Desenha os cartões de folha (palma, galho com folhas, capim, bananeira) com alfa. Saída: assets/flora/*.png"""
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import uniform_filter
out = sys.argv[1]; S = 3
def salva(im, nome, w, h):
    im = im.resize((w, h), Image.LANCZOS); a = np.asarray(im).astype(np.float32)
    al = a[..., 3:] / 255
    # cor sangra para fora do alfa: a borda não fica preta nos mipmaps
    cor = a[..., :3] * al; w0 = al.copy()
    for r in (2, 6, 16, 40, 90):
        c2 = np.stack([uniform_filter(cor[..., k], 2 * r + 1) for k in range(3)], -1)
        w2 = uniform_filter(w0[..., 0], 2 * r + 1)[..., None]
        m = w0 < 0.02; cor = np.where(m, c2 / np.maximum(w2, 1e-5) * np.minimum(w2 * 400, 1), cor); w0 = np.where(m, np.minimum(w2 * 400, 1), w0)
    rgb = np.where(al > 0.02, a[..., :3], cor / np.maximum(w0, 1e-3))
    Image.fromarray(np.concatenate([np.clip(rgb, 0, 255), a[..., 3:]], -1).astype(np.uint8)).save(f'{out}/{nome}.png'); print(nome)
def folha(d, p, ang, comp, larg, cor, curva=0.0, n=12):
    E, D = [], []; x, y = p; a = ang
    for i in range(n + 1):
        t = i / n; w = larg * (math.sin(math.pi * min(t * 0.92 + 0.06, 1)) ** 0.75)
        E.append((x - math.sin(a) * w, y + math.cos(a) * w)); D.append((x + math.sin(a) * w, y - math.cos(a) * w))
        a += curva / n; x += math.cos(a) * comp / n; y += math.sin(a) * comp / n
    d.polygon(E + D[::-1], fill=cor)
    m = [((e[0] + f[0]) / 2, (e[1] + f[1]) / 2) for e, f in zip(E, D)]
    d.line(m, fill=tuple(min(int(c * 1.25) + 8, 255) for c in cor[:3]) + (255,), width=max(int(larg * 0.18), 1))
random.seed(4)
def tom(base, v=0.22): k = 1 + random.uniform(-v, v); q = random.uniform(-0.08, 0.10); return (int(min(base[0] * (k + q), 255)), int(min(base[1] * k, 255)), int(min(base[2] * (k - q), 255)), 255)
# palma de coqueiro: raque com folíolos caídos
W, H = 256 * S, 1024 * S; im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
for i in range(74):
    t = i / 73; y = H * (0.985 - 0.95 * t); L = W * 0.47 * (math.sin(math.pi * min(0.16 + t * 0.80, 1)) ** 0.6)
    for s in (-1, 1):
        a = -math.pi / 2 + s * (1.25 - 0.75 * t + random.uniform(-0.05, 0.05)); folha(d, (W / 2, y), a, L * random.uniform(0.92, 1.05), W * 0.0135, tom((92, 122, 42) if random.random() > .08 else (150, 134, 62)), s * 0.35)
d.line([(W / 2, H), (W / 2, H * 0.04)], fill=(150, 146, 78, 255), width=int(W * 0.022)); salva(im, 'palma', 256, 1024)
# galho com muitas folhas
W = H = 512 * S; im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
def ramo(p, a, L, g):
    x, y = p; q = (x + math.cos(a) * L, y + math.sin(a) * L)
    d.line([p, q], fill=(78, 62, 42, 255), width=max(int(W * 0.004 * (3 - g)), 2))
    if g < 2:
        for k in range(5 - g): t = random.uniform(0.3, 1); ramo((x + (q[0] - x) * t, y + (q[1] - y) * t), a + random.choice((-1, 1)) * random.uniform(0.4, 1.1), L * random.uniform(0.45, 0.65), g + 1)
    for k in range(15 if g else 8):
        t = random.uniform(0.15, 1.05); folha(d, (x + (q[0] - x) * t, y + (q[1] - y) * t), a + random.uniform(-1.4, 1.4), W * random.uniform(0.055, 0.095), W * random.uniform(0.013, 0.021), tom((74, 104, 38), 0.32), random.uniform(-0.6, 0.6))
for a in (-2.6, -2.0, -1.57, -1.1, -0.5, 0.35, 2.8): ramo((W * 0.5, H * 0.56), a, W * 0.23, 0)
salva(im, 'galho', 512, 512)
# capim e arbusto rasteiro
W, H = 512 * S, 256 * S; im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
for i in range(230): folha(d, (random.uniform(0.06, 0.94) * W, H * 1.0), -math.pi / 2 + random.gauss(0, 0.28), H * random.uniform(0.35, 0.93), W * 0.0032, tom((128, 132, 62), 0.3), random.gauss(0, 0.7))
salva(im, 'capim', 512, 256)
