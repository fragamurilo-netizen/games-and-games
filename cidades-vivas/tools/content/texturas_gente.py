#!/usr/bin/env python3
"""Texturas de detalhe da gente (pele, tecidos, couro e cabelo), geradas do zero por conta.

Cada textura é um ladrilho de 1024x1024 que repete sem emenda. Canais:
  R, G = inclinação do relevo (normal em espaço da superfície: x ao longo de u, y ao longo de v)
  B    = cavidade (1 aberto, menos = fundo: poro, vão entre fios)
  A    = variação de cor (0,5 = cor do vértice; acima clareia, abaixo escurece)

u e v são as coordenadas de padrão do corpo (UV2 em metros: volta x comprimento); o tamanho de
cada ladrilho em metros fica no shader (character.gdshaderinc, TILE_*).

Uso: python3 tools/content/texturas_gente.py  (grava em assets/textures/gente/)
Só numpy e Pillow. Mesma semente = mesmos arquivos.
"""
import os
import sys

import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures", "gente")


def rng(seed):
    return np.random.default_rng(seed)


def band(seed, f0, f1, aniso=(1.0, 1.0)):
    """Ruído periódico com frequências entre f0 e f1 ciclos por ladrilho (normalizado 0..1)."""
    r = rng(seed)
    w = r.normal(size=(N, N)).astype(np.float32)
    F = np.fft.fft2(w)
    k = np.fft.fftfreq(N) * N
    kx, ky = np.meshgrid(k * aniso[0], k * aniso[1])
    kk = np.sqrt(kx * kx + ky * ky)
    m = np.exp(-((np.log(np.maximum(kk, 1e-3)) - np.log(np.sqrt(f0 * f1))) ** 2) / (2 * (np.log(f1 / f0) / 2.0 + 0.3) ** 2))
    m[0, 0] = 0
    out = np.real(np.fft.ifft2(F * m)).astype(np.float32)
    out -= out.min()
    out /= max(out.max(), 1e-6)
    return out


def worley(seed, cells):
    """Distâncias F1 e F2 (em px) a pontos espalhados, periódico."""
    r = rng(seed)
    cs = N / cells
    pts = (np.arange(cells)[:, None, None] * 0 + 0.0)
    jit = r.random((cells, cells, 2)).astype(np.float32)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    cx = (xx // cs).astype(np.int32)
    cy = (yy // cs).astype(np.int32)
    f1 = np.full((N, N), 1e9, np.float32)
    f2 = np.full((N, N), 1e9, np.float32)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            nx = cx + ox
            ny = cy + oy
            j = jit[ny % cells, nx % cells]
            px = (nx + j[..., 0]) * cs
            py = (ny + j[..., 1]) * cs
            d = np.hypot(xx - px, yy - py)
            f2 = np.where(d < f1, f1, np.minimum(f2, d))
            f1 = np.minimum(f1, d)
    del pts
    return f1, f2


def pack(h, strength, cav, alb, name):
    """Relevo h (0..1 em px de altura relativa) -> normal; grava RGBA."""
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5
    nx = -dx * strength
    ny = -dy * strength
    nz = np.ones_like(nx)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx /= ln
    ny /= ln
    img = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, np.clip(cav, 0, 1), np.clip(alb, 0, 1)], axis=-1)
    img = (img * 255.0 + 0.5).astype(np.uint8)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, name + ".png"))
    print("gravado", name)


def smooth(a, r=1):
    o = a.copy()
    for _ in range(r):
        o = (o + np.roll(o, 1, 0) + np.roll(o, -1, 0) + np.roll(o, 1, 1) + np.roll(o, -1, 1)) / 5.0
    return o


# ------------------------------------------------------------------ pele (ladrilho de 4 cm)
def pele():
    f1, f2 = worley(11, 56)              # poros a cada ~0,7 mm
    pore = np.exp(-(f1 / 2.3) ** 2)       # covinha no centro de cada célula
    f1b, f2b = worley(12, 48)             # sulcos finos da pele (losangos)
    furrow = np.exp(-((f2b - f1b) / 1.4) ** 2)
    fine = band(13, 60, 200)
    h = 0.6 * fine - 0.9 * pore - 0.3 * furrow + 0.25 * band(14, 6, 20)
    cav = 1.0 - 0.45 * pore - 0.15 * furrow
    mott = band(15, 3, 12)
    alb = 0.5 + 0.09 * (mott - 0.5) + 0.04 * (band(16, 30, 90) - 0.5) - 0.05 * pore
    pack(h, 1.6, cav, alb, "pele")


# ------------------------------------------------------------------ malha (jérsei, ladrilho de 3 cm)
def malha():
    wales, courses = 36, 48
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    u = xx / N * wales
    v = yy / N * courses
    fu = u - np.floor(u) - 0.5         # -0,5..0,5 dentro da coluna
    fv = v - np.floor(v)                # 0..1 dentro da carreira
    h = np.zeros((N, N), np.float32)
    for dv in (-1.0, 0.0, 1.0):
        t = fv - dv
        for side in (-1.0, 1.0):
            # perna do "V": sai do alto, de lado, e desce para o meio
            cxl = side * (0.06 + 0.26 * np.clip(1.0 - t, 0, 1.3))
            d = (fu - cxl) / 0.17
            along = np.clip(t + 0.15, 0, 1.3) / 1.3
            leg = np.sqrt(np.clip(1.0 - d * d, 0, 1)) * (np.clip(np.sin(np.pi * along), 0, 1) ** 0.6)
            h = np.maximum(h, leg * (0.9 + 0.1 * side * 0))
    slub = band(21, 2, 8, (0.15, 1.0))
    h = h * (0.85 + 0.3 * slub)
    cav = 0.55 + 0.45 * h
    alb = 0.5 + 0.06 * (h - 0.5) + 0.05 * (band(22, 1, 5) - 0.5)
    pack(smooth(h), 2.6, cav, alb, "malha")


# ------------------------------------------------------------------ jeans (sarja 3/1, ladrilho de 2 cm)
def jeans():
    n = 48
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    u = xx / N * n
    v = yy / N * n
    iu = np.floor(u).astype(np.int32)
    iv = np.floor(v).astype(np.int32)
    fu = u - iu - 0.5
    fv = v - iv - 0.5
    warp_top = ((iu - iv) % 4) != 3               # urdidura (azul) por cima em 3 de 4
    # perfil do fio: urdidura corre em v (vertical), trama corre em u
    pw = np.sqrt(np.clip(1.0 - (fu / 0.5) ** 2, 0, 1))
    pt = np.sqrt(np.clip(1.0 - (fv / 0.5) ** 2, 0, 1))
    # onde a urdidura mergulha (fim do flutuante) ela afunda
    nxt = ((iu - (iv + 1)) % 4) != 3
    prv = ((iu - (iv - 1)) % 4) != 3
    dip = np.where(~nxt, np.clip(fv + 0.1, 0, 1), 0) + np.where(~prv, np.clip(-fv + 0.1, 0, 1), 0)
    hw = pw * (1.0 - 0.6 * dip)
    h = np.where(warp_top, 0.25 + 0.75 * hw, 0.15 + 0.6 * pt)
    slub = band(31, 3, 30, (1.0, 0.08))           # fio irregular ao longo da urdidura
    h += 0.12 * (slub - 0.5)
    cav = 0.6 + 0.4 * np.clip(h, 0, 1)
    alb = np.where(warp_top, 0.4 + 0.22 * slub + 0.05 * hw, 0.78 + 0.08 * pt)
    alb = alb + 0.06 * (band(32, 1, 4) - 0.5)
    pack(smooth(h), 3.0, cav, alb, "jeans")


# ------------------------------------------------------------------ tecido plano (algodão, 1,5 cm)
def tecido():
    n = 56
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    u = xx / N * n
    v = yy / N * n
    iu = np.floor(u).astype(np.int32)
    iv = np.floor(v).astype(np.int32)
    fu = u - iu - 0.5
    fv = v - iv - 0.5
    over = ((iu + iv) % 2) == 0
    pw = np.sqrt(np.clip(1.0 - (fu / 0.5) ** 2, 0, 1)) * np.cos(np.pi * fv) ** 0.5
    pt = np.sqrt(np.clip(1.0 - (fv / 0.5) ** 2, 0, 1)) * np.cos(np.pi * fu) ** 0.5
    h = np.where(over, pw, pt)
    h += 0.1 * (band(41, 2, 20, (1.0, 0.2)) - 0.5) + 0.1 * (band(42, 2, 20, (0.2, 1.0)) - 0.5)
    cav = 0.7 + 0.3 * np.clip(h, 0, 1)
    alb = 0.5 + 0.04 * (h - 0.5) + 0.04 * (band(43, 1, 5) - 0.5)
    pack(smooth(h), 1.4, cav, alb, "tecido")


# ------------------------------------------------------------------ moletom (felpa, 3 cm)
def moletom():
    fz = band(51, 80, 300)
    loops = band(52, 30, 70)
    h = 0.6 * fz + 0.5 * loops
    cav = 0.65 + 0.35 * h
    alb = 0.5 + 0.06 * (fz - 0.5) + 0.04 * (band(53, 2, 6) - 0.5)
    pack(h, 1.8, cav, alb, "moletom")


# ------------------------------------------------------------------ couro (grão, 4 cm)
def couro():
    f1, f2 = worley(61, 40)
    crease = np.exp(-((f2 - f1) / 1.8) ** 2)
    f1b, f2b = worley(62, 12)
    big = np.exp(-((f2b - f1b) / 3.0) ** 2)
    h = -0.45 * crease - 0.25 * big + 0.3 * band(63, 20, 80)
    cav = 1.0 - 0.25 * crease - 0.2 * big
    alb = 0.5 + 0.05 * (band(64, 2, 8) - 0.5) - 0.04 * big
    pack(h, 1.5, cav, alb, "couro")


# ------------------------------------------------------------------ cabelo liso/ondulado (fios ao longo de v)
def cabelo():
    r = rng(71)
    H = np.full((N, N), -1.0, np.float32)
    A = np.full((N, N), 0.5, np.float32)
    rows = np.arange(N, dtype=np.float32)
    n_clump = 110
    for c in range(n_clump):
        cx = r.random() * N
        camp = r.random() * 14.0
        cf = r.integers(1, 3)
        cph = r.random() * 6.283
        cz = r.random() * 0.6
        ctint = 0.85 + 0.3 * r.random()
        for s in range(int(r.integers(14, 24))):
            x0 = cx + r.normal() * 7.0
            w = 2.2 + r.random() * 2.6
            amp = camp + r.random() * 3.0
            f = cf + int(r.integers(0, 2))
            ph = cph + r.normal() * 0.4
            z = cz + r.random() * 0.5
            tint = ctint * (0.9 + 0.2 * r.random())
            xc = x0 + amp * np.sin(2 * np.pi * f * rows / N + ph)
            for dxi in range(-int(w) - 1, int(w) + 2):
                xi = np.floor(xc).astype(np.int32) + dxi
                d = (xi + 0.5 - xc) / w
                prof = np.sqrt(np.clip(1.0 - d * d, 0, 1))
                cand = np.where(prof > 0, z + prof * 0.35, -1.0)
                xm = xi % N
                cur = H[np.arange(N), xm]
                upd = cand > cur
                H[np.arange(N)[upd], xm[upd]] = cand[upd]
                A[np.arange(N)[upd], xm[upd]] = 0.5 * tint + 0.05 * prof[upd]
    gap = H < 0
    H[gap] = -0.2
    A[gap] = 0.3
    h = smooth(H, 1)
    cav = np.clip(0.4 + 0.8 * (h + 0.2), 0, 1)
    alb = A + 0.06 * (band(72, 1, 6, (1.0, 0.3)) - 0.5)
    pack(h * 3.0, 1.2, cav, alb, "cabelo")


# ------------------------------------------------------------------ cabelo cacheado/crespo (arcos)
def cachos():
    r = rng(81)
    H = np.full((N, N), -1.0, np.float32)
    A = np.full((N, N), 0.5, np.float32)
    for k in range(14000):
        cx, cy = r.random() * N, r.random() * N
        R = 6.0 + r.random() * 16.0
        a0 = r.random() * 6.283
        sw = 1.4 + r.random() * 2.4
        w = 2.2 + r.random() * 1.8
        z = r.random()
        tint = 0.8 + 0.4 * r.random()
        b = int(R + w + 2)
        x0, y0 = int(cx) - b, int(cy) - b
        yy, xx = np.mgrid[y0:y0 + 2 * b + 1, x0:x0 + 2 * b + 1].astype(np.float32)
        dxp = xx + 0.5 - cx
        dyp = yy + 0.5 - cy
        dist = np.hypot(dxp, dyp)
        ang = np.mod(np.arctan2(dyp, dxp) - a0, 6.283)
        inarc = ang < sw
        d = np.abs(dist - R) / w
        prof = np.sqrt(np.clip(1.0 - d * d, 0, 1)) * inarc
        cand = np.where(prof > 0, z + 0.4 * prof, -1.0)
        ys = (yy.astype(np.int32)) % N
        xs = (xx.astype(np.int32)) % N
        cur = H[ys, xs]
        upd = cand > cur
        H[ys[upd], xs[upd]] = cand[upd]
        A[ys[upd], xs[upd]] = 0.5 * tint + 0.08 * prof[upd]
    gap = H < 0
    H[gap] = -0.3
    A[gap] = 0.28
    h = smooth(H, 1)
    cav = np.clip(0.35 + 0.7 * (h + 0.3), 0, 1)
    pack(h * 3.0, 1.3, cav, A, "cachos")


if __name__ == "__main__":
    which = sys.argv[1:] or ["pele", "malha", "jeans", "tecido", "moletom", "couro", "cabelo", "cachos"]
    for name in which:
        globals()[name]()
