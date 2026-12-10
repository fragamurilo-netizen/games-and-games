#!/usr/bin/env python3
"""Texturas de detalhe dos retratos (assets/portrait): fios de cabelo, pelos da barba e poros.

Uso (na pasta noite-de-luta/):  python3 tools/portrait_textures/gen.py [--only=hair_str,beard_short_a] [--preview=/tmp/tex.png]

Formato que o PortraitView espera (ver `_detail`): imagem LA, cinza = tom (média 0,5; o vértice
vai em dobro, então na média a peça fica com a cor de antes) e alfa = cobertura. Todas repetem
sem costura (os fios dão a volta na borda) e são desenhadas fio a fio: cada fio afina na ponta,
os fios se juntam em mechas que seguem a mesma curva e o espaço entre eles é mais escuro (a
sombra do cabelo por baixo). Orientação: o fio corre no eixo y da imagem (na calota, da linha do
cabelo para fora; na barba, de cima para baixo).

Só precisa de numpy e Pillow. O sorteio é fixo: rodar de novo dá as mesmas imagens.
"""
import os
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "portrait")


# ---------------------------------------------------------------------------
# Ferramentas
# ---------------------------------------------------------------------------

def blur_wrap(a, sigma):
    """Desfoque gaussiano que dá a volta nas bordas (a textura continua repetindo sem costura)."""
    if sigma <= 0:
        return a
    h, w = a.shape
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.fftfreq(w)[None, :]
    g = np.exp(-2.0 * (np.pi * sigma) ** 2 * (fx * fx + fy * fy))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def noise(h, w, sigma, rng):
    """Ruído suave que repete, normalizado para desvio 1."""
    n = blur_wrap(rng.standard_normal((h, w)), sigma)
    return (n - n.mean()) / (n.std() + 1e-9)


class Canvas:
    """Acumula fios: peso (cobertura) e tom ponderado, com amostragem bilinear e volta nas bordas."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.xs, self.ys, self.ws, self.ts = [], [], [], []

    def add(self, x, y, wt, tone):
        self.xs.append(np.asarray(x, float))
        self.ys.append(np.asarray(y, float))
        self.ws.append(np.broadcast_to(np.asarray(wt, float), np.shape(x)).ravel())
        self.ts.append(np.broadcast_to(np.asarray(tone, float), np.shape(x)).ravel())

    def strand(self, pts, width, wt, tone):
        """Um fio: `pts` (n, 2) já amostrado a ~0,5 px; `wt` e `tone` por amostra (ou escalares)."""
        pts = np.asarray(pts, float)
        n = len(pts)
        wt = np.broadcast_to(np.asarray(wt, float), (n,))
        tone = np.broadcast_to(np.asarray(tone, float), (n,))
        if width <= 1.05:
            self.add(pts[:, 0], pts[:, 1], wt * 0.5, tone)
            return
        # Fio grosso: cópias lado a lado na normal
        d = np.gradient(pts, axis=0)
        nrm = np.stack([-d[:, 1], d[:, 0]], 1)
        nrm /= np.linalg.norm(nrm, axis=1, keepdims=True) + 1e-9
        k = int(np.ceil(width / 0.7))
        for o in np.linspace(-0.5, 0.5, k) * (width - 1.0):
            q = pts + nrm * o
            self.add(q[:, 0], q[:, 1], wt * 0.5 / k * width, tone)

    def render(self):
        w, h = self.w, self.h
        x = np.concatenate(self.xs)
        y = np.concatenate(self.ys)
        wt = np.concatenate(self.ws)
        tn = np.concatenate(self.ts)
        x0 = np.floor(x).astype(np.int64)
        y0 = np.floor(y).astype(np.int64)
        fx = x - x0
        fy = y - y0
        acc_w = np.zeros(w * h)
        acc_t = np.zeros(w * h)
        for dx, dy, k in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
            idx = ((y0 + dy) % h) * w + ((x0 + dx) % w)
            acc_w += np.bincount(idx, weights=wt * k, minlength=w * h)
            acc_t += np.bincount(idx, weights=wt * k * tn, minlength=w * h)
        acc_w = acc_w.reshape(h, w)
        acc_t = acc_t.reshape(h, w)
        tone = np.where(acc_w > 1e-6, acc_t / np.maximum(acc_w, 1e-6), 0.0)
        return acc_w, tone


def path(x0, y0, ang, length, curv=0.0, wave_a=0.0, wave_l=40.0, wave_p=0.0, helix_a=0.0, helix_l=20.0, helix_p=0.0, step=0.5):
    """Pontos de um fio: começa em (x0, y0), segue o ângulo `ang` (0 = para baixo, +y), curva,
    ondula (onda lateral) ou faz hélice (cacho visto de lado). Devolve (pts, s) com s de 0 a 1."""
    n = max(3, int(length / step))
    s = np.linspace(0.0, 1.0, n)
    along = s * length
    a = ang + curv * along
    dx = np.sin(a) * step
    dy = np.cos(a) * step
    x = x0 + np.concatenate([[0.0], np.cumsum(dx[:-1])])
    y = y0 + np.concatenate([[0.0], np.cumsum(dy[:-1])])
    lat = np.zeros(n)
    if wave_a:
        lat += wave_a * np.sin(2 * np.pi * along / wave_l + wave_p)
    face = np.ones(n)
    if helix_a:
        ph = 2 * np.pi * along / helix_l + helix_p
        lat += helix_a * np.sin(ph)
        face = np.cos(ph) # frente (claro) e trás (escuro) da volta do cacho
    nx = np.cos(a)
    ny = -np.sin(a)
    pts = np.stack([x + nx * lat, y + ny * lat], 1)
    return pts, s, face


def finish_full(acc, tone, gap=0.18, k=1.6, sd=0.15, low=None):
    """Textura cheia (calota): o vão entre os fios é sombra; média 0,5, alfa quase 1."""
    cov = 1.0 - np.exp(-k * acc)
    L = cov * tone + (1.0 - cov) * gap
    if low is not None:
        L = L + low
    L = 0.5 + (L - L.mean()) / (L.std() + 1e-9) * sd
    A = 0.95 + 0.05 * cov
    return np.clip(L, 0, 1), np.clip(A, 0, 1)


def finish_alpha(acc, tone, a_mean, k=1.4, sd=0.15, a_max=1.0):
    """Textura rala (pelos soltos): alfa é a cobertura, com a média pedida; tom médio 0,5 onde há pelo."""
    cov = 1.0 - np.exp(-k * acc)
    lo, hi = 0.0, 50.0
    for _ in range(40):
        mid = (lo + hi) * 0.5
        if np.clip(cov * mid, 0, a_max).mean() < a_mean:
            lo = mid
        else:
            hi = mid
    A = np.clip(cov * lo, 0, a_max)
    wsum = A.sum() + 1e-9
    m = (tone * A).sum() / wsum
    s = np.sqrt((((tone - m) ** 2) * A).sum() / wsum) + 1e-9
    L = 0.5 + (tone - m) / s * sd
    # Onde não há pelo o tom não aparece; fica no meio para o filtro das mipmaps não escurecer a borda
    L = np.where(A > 0.01, L, 0.5)
    return np.clip(L, 0, 1), A


def save_la(name, L, A):
    img = np.stack([np.round(L * 255), np.round(A * 255)], -1).astype(np.uint8)
    Image.fromarray(img, "LA").save(os.path.join(OUT, name + ".png"), optimize=True)
    print("%-16s %dx%d  L %.3f±%.3f  A %.3f" % (name, L.shape[1], L.shape[0], L.mean(), L.std(), A.mean()))


# ---------------------------------------------------------------------------
# Cabelo da calota (1024x256: u segue a calota, v vai da linha do cabelo para fora)
# ---------------------------------------------------------------------------

def scalp_hair(name, kind, seed):
    rng = np.random.default_rng(seed)
    W, H = 1024, 256
    cv = Canvas(W, H)
    if kind == "str":
        clumps, per, Lr, wave, hel = 520, (14, 30), (70, 190), 0.0, 0.0
    elif kind == "wavy":
        clumps, per, Lr, wave, hel = 480, (14, 28), (80, 200), 1.0, 0.0
    else: # curl
        clumps, per, Lr, wave, hel = 620, (10, 20), (40, 90), 0.0, 1.0
    for _ in range(clumps):
        cx, cy = rng.uniform(0, W), rng.uniform(0, H)
        ang = rng.normal(0.0, 0.07 if kind == "str" else 0.12)
        Lc = rng.uniform(*Lr)
        curv = rng.normal(0.0, 0.0018)
        spread = rng.uniform(2.5, 7.0)
        bright = rng.normal(0.0, 0.09)
        wl = rng.uniform(55, 95)
        wp = rng.uniform(0, 2 * np.pi)
        hl = rng.uniform(14, 24)
        hp = rng.uniform(0, 2 * np.pi)
        ha = rng.uniform(4.0, 7.5)
        for _ in range(rng.integers(*per)):
            off = rng.normal(0, spread)
            L = Lc * rng.uniform(0.55, 1.05)
            y0 = cy - L * 0.5 + rng.normal(0, Lc * 0.12)
            x0 = cx + off
            pts, s, face = path(x0, y0, ang + rng.normal(0, 0.02), L, curv + rng.normal(0, 0.0008),
                wave_a=wave * rng.uniform(4.0, 6.5), wave_l=wl, wave_p=wp + rng.normal(0, 0.25),
                helix_a=hel * ha * rng.uniform(0.85, 1.1), helix_l=hl, helix_p=hp + rng.normal(0, 0.35))
            # Mecha: os fios de uma mecha se juntam no meio (clumping) e se abrem nas pontas
            pull = np.sin(np.pi * s) * 0.55
            pts[:, 0] -= off * pull
            env = np.clip(np.sin(np.pi * s), 0, 1) ** 0.35
            tone = 0.56 + bright + rng.normal(0, 0.09) + 0.12 * np.exp(-((s - rng.uniform(0.3, 0.6)) / 0.16) ** 2)
            if hel:
                tone = tone + 0.16 * face
                env = env * (0.6 + 0.4 * (face * 0.5 + 0.5))
            cv.strand(pts, rng.uniform(0.8, 1.3), env * rng.uniform(0.6, 1.0), tone)
    acc, tone = cv.render()
    low = noise(H, W, 18, rng) * 0.02
    L, A = finish_full(acc, tone, gap=0.16, k=1.3, sd=0.15, low=low)
    save_la(name, L, A)


def coil_hair(name, seed, size=(1024, 256), full=True, a_mean=0.2, tight=1.0):
    """Crespo (4a-4c): voltinhas minúsculas em todas as direções, bem fechadas."""
    rng = np.random.default_rng(seed)
    W, H = size
    cv = Canvas(W, H)
    n = int(W * H / (26 if full else 80))
    for _ in range(n):
        x0, y0 = rng.uniform(0, W), rng.uniform(0, H)
        ang = rng.normal(np.pi * rng.choice([0, 1]), 0.9)
        L = rng.uniform(8, 22)
        pts, s, face = path(x0, y0, ang, L, rng.normal(0, 0.03), helix_a=rng.uniform(1.6, 3.0) * tight,
            helix_l=rng.uniform(4.5, 7.5) / max(tight, 0.4), helix_p=rng.uniform(0, 6.3))
        env = np.clip(np.sin(np.pi * s), 0, 1) ** 0.4
        tone = 0.5 + rng.normal(0, 0.1) + 0.2 * face
        cv.strand(pts, rng.uniform(0.8, 1.2), env * rng.uniform(0.5, 1.0), tone)
    acc, tone = cv.render()
    if full:
        low = noise(H, W, 6, rng) * 0.05 + noise(H, W, 2, rng) * 0.03
        L, A = finish_full(acc, tone, gap=0.12, k=1.1, sd=0.135, low=low)
    else:
        L, A = finish_alpha(acc, tone, a_mean, k=1.2, sd=0.18)
    save_la(name, L, A)


def buzz_hair(name, seed):
    """Máquina e degradê: pelos curtinhos saindo do couro, quase todos na mesma direção."""
    rng = np.random.default_rng(seed)
    W, H = 1024, 256
    cv = Canvas(W, H)
    # Folículos em quase-grade (pele com pelo curto tem espaçamento regular, não aglomerados)
    n = int(W * H / 15)
    xs = rng.uniform(0, W, n)
    ys = rng.uniform(0, H, n)
    for x0, y0 in zip(xs, ys):
        L = rng.uniform(2.0, 6.0)
        pts, s, _ = path(x0, y0, rng.normal(0, 0.45), L, step=0.4)
        env = 1.0 - 0.6 * s
        tone = 0.45 + rng.normal(0, 0.08) + 0.1 * s
        cv.strand(pts, rng.uniform(0.9, 1.25), env * rng.uniform(0.5, 1.0), tone)
    acc, tone = cv.render()
    L, A = finish_alpha(acc, tone, 0.27, k=1.4, sd=0.08)
    save_la(name, L, A)


def fuzz_hair(name, seed):
    """Fios soltos e frisados na borda dos cachos e crespos."""
    rng = np.random.default_rng(seed)
    W, H = 1024, 256
    cv = Canvas(W, H)
    for _ in range(int(W * H / 160)):
        x0, y0 = rng.uniform(0, W), rng.uniform(0, H)
        L = rng.uniform(8, 34)
        pts, s, face = path(x0, y0, rng.normal(0, 0.6), L, rng.normal(0, 0.02),
            helix_a=rng.uniform(0.8, 2.6), helix_l=rng.uniform(6, 12), helix_p=rng.uniform(0, 6.3))
        env = np.clip(np.sin(np.pi * s), 0, 1) ** 0.5
        cv.strand(pts, 1.0, env * rng.uniform(0.4, 1.0), 0.5 + rng.normal(0, 0.12) + 0.12 * face)
    acc, tone = cv.render()
    L, A = finish_alpha(acc, tone, 0.2, k=1.2, sd=0.18)
    save_la(name, L, A)


def sheen(name, seed, coil=False):
    """Brilho: só os pedaços de fio que pegam a luz (no cabelo preto é o que mostra a textura)."""
    rng = np.random.default_rng(seed)
    W, H = 1024, 256
    cv = Canvas(W, H)
    if coil:
        for _ in range(int(W * H / 70)):
            x0, y0 = rng.uniform(0, W), rng.uniform(0, H)
            pts, s, face = path(x0, y0, rng.uniform(0, 6.3), rng.uniform(3, 7), rng.normal(0, 0.25), step=0.4)
            cv.strand(pts, 1.0, np.sin(np.pi * s) * rng.uniform(0.5, 1.0), 0.5 + rng.normal(0, 0.1))
    else:
        for _ in range(int(W * H / 120)):
            x0, y0 = rng.uniform(0, W), rng.uniform(0, H)
            pts, s, _ = path(x0, y0, rng.normal(0, 0.06), rng.uniform(10, 34), rng.normal(0, 0.002))
            cv.strand(pts, 1.0, np.sin(np.pi * s) ** 1.5 * rng.uniform(0.4, 1.0), 0.5 + rng.normal(0, 0.1))
    acc, tone = cv.render()
    L, A = finish_alpha(acc, tone, 0.12 if coil else 0.1, k=1.3, sd=0.1)
    save_la(name, L, A)


# ---------------------------------------------------------------------------
# Cabelo planar (512x512): comprido, black power e cachos de mola
# ---------------------------------------------------------------------------

def long_hair(name, seed, ringlets=False):
    rng = np.random.default_rng(seed)
    W = H = 512
    cv = Canvas(W, H)
    clumps = 260 if not ringlets else 240
    for _ in range(clumps):
        cx, cy = rng.uniform(0, W), rng.uniform(0, H)
        Lc = rng.uniform(160, 340) if not ringlets else rng.uniform(90, 180)
        ang = rng.normal(0, 0.05)
        spread = rng.uniform(3, 9) if not ringlets else rng.uniform(2.5, 5)
        bright = rng.normal(0, 0.09)
        wl = rng.uniform(90, 160)
        wp = rng.uniform(0, 6.3)
        hl = rng.uniform(22, 34)
        hp = rng.uniform(0, 6.3)
        for _ in range(rng.integers(16, 34)):
            off = rng.normal(0, spread)
            L = Lc * rng.uniform(0.6, 1.05)
            pts, s, face = path(cx + off, cy - L * 0.5, ang + rng.normal(0, 0.015), L, rng.normal(0, 0.0007),
                wave_a=0.0 if ringlets else rng.uniform(2, 5), wave_l=wl, wave_p=wp,
                helix_a=rng.uniform(7, 10) if ringlets else 0.0, helix_l=hl, helix_p=hp + rng.normal(0, 0.3))
            pts[:, 0] -= off * np.sin(np.pi * s) * 0.5
            env = np.clip(np.sin(np.pi * s), 0, 1) ** 0.3
            tone = 0.56 + bright + rng.normal(0, 0.08) + 0.1 * np.exp(-((s - rng.uniform(0.25, 0.7)) / 0.18) ** 2)
            if ringlets:
                tone = tone + 0.18 * face
            cv.strand(pts, rng.uniform(0.8, 1.3), env * rng.uniform(0.6, 1.0), tone)
    acc, tone = cv.render()
    L, A = finish_full(acc, tone, gap=0.15, k=1.3, sd=0.14, low=noise(H, W, 20, rng) * 0.02)
    save_la(name, L, A)


# ---------------------------------------------------------------------------
# Barba (512x512, planar; o pelo desce)
# ---------------------------------------------------------------------------

def beard(name, seed, length, a_mean, curly=False, spread_ang=0.35, dens=1.0, width=(0.8, 1.2)):
    rng = np.random.default_rng(seed)
    W = H = 512
    cv = Canvas(W, H)
    n = int(W * H / 30 * dens / max(length[0] / 10.0, 1.0))
    # Os pelos crescem em grupinhos de 1 a 3 (unidades foliculares), cada grupo com a mesma direção
    groups = int(n / 2)
    for _ in range(groups):
        x0, y0 = rng.uniform(0, W), rng.uniform(0, H)
        gang = rng.normal(0, spread_ang)
        for _ in range(rng.integers(1, 4)):
            L = rng.uniform(*length)
            if curly:
                pts, s, face = path(x0 + rng.normal(0, 1.2), y0 + rng.normal(0, 1.2), gang + rng.normal(0, 0.8), L,
                    rng.normal(0, 0.05), helix_a=rng.uniform(2.0, 4.0), helix_l=rng.uniform(7, 12), helix_p=rng.uniform(0, 6.3))
            else:
                pts, s, face = path(x0 + rng.normal(0, 1.2), y0 + rng.normal(0, 1.2), gang + rng.normal(0, 0.12), L,
                    rng.normal(0, 0.012 if L < 40 else 0.004), wave_a=rng.uniform(0, 2.5) if L > 40 else 0.0,
                    wave_l=rng.uniform(30, 60), wave_p=rng.uniform(0, 6.3))
            # O pelo é mais grosso e escuro na raiz e afina claro na ponta
            env = (1.0 - s) ** 0.6 * np.clip(s * 6.0, 0, 1)
            tone = 0.42 + rng.normal(0, 0.1) + 0.22 * s
            if curly:
                tone = tone + 0.1 * face
            cv.strand(pts, rng.uniform(*width), env * rng.uniform(0.5, 1.0), tone)
    acc, tone = cv.render()
    L, A = finish_alpha(acc, tone, a_mean, k=1.3, sd=0.155)
    save_la(name, L, A)


def stubble(name, seed):
    """Barba por fazer: a ponta dos pelos cortados (pontinhos e tracinhos) em grupos foliculares."""
    rng = np.random.default_rng(seed)
    W = H = 512
    cv = Canvas(W, H)
    for _ in range(int(W * H / 22)):
        x0, y0 = rng.uniform(0, W), rng.uniform(0, H)
        for _ in range(rng.integers(1, 3)):
            L = rng.uniform(0.8, 3.2)
            pts, s, _ = path(x0 + rng.normal(0, 0.8), y0 + rng.normal(0, 0.8), rng.normal(0, 0.5), L, step=0.35)
            cv.strand(pts, rng.uniform(1.0, 1.5), (1.0 - 0.5 * s) * rng.uniform(0.5, 1.0), 0.5 + rng.normal(0, 0.05))
    acc, tone = cv.render()
    L, A = finish_alpha(acc, tone, 0.154, k=1.5, sd=0.06)
    save_la(name, L, A)


# ---------------------------------------------------------------------------
# Pele (512x512, alfa cheio)
# ---------------------------------------------------------------------------

def skin(name, seed):
    rng = np.random.default_rng(seed)
    W = H = 512
    # Manchas grandes bem leves, textura média (relevo da pele) e grão fino
    L = noise(H, W, 26, rng) * 0.018 + noise(H, W, 7, rng) * 0.022 + noise(H, W, 1.6, rng) * 0.02 + noise(H, W, 0.7, rng) * 0.012
    # Poros: pontinhos escuros um pouco alongados, em quase-grade
    pores = np.zeros((H, W))
    n = int(W * H / 14)
    px = rng.uniform(0, W, n).astype(int) % W
    py = rng.uniform(0, H, n).astype(int) % H
    np.add.at(pores, (py, px), rng.uniform(0.4, 1.0, n))
    pores = blur_wrap(pores, 0.75)
    pores /= pores.max() + 1e-9
    L -= pores * 0.16
    # Microrrugas: linhas finas cruzadas (o "losango" da pele vista de perto), muito fracas
    lines = np.zeros((H, W))
    cv = Canvas(W, H)
    for _ in range(2600):
        x0, y0 = rng.uniform(0, W), rng.uniform(0, H)
        ang = rng.choice([0.9, -0.9, 2.3]) + rng.normal(0, 0.25)
        pts, s, _ = path(x0, y0, ang, rng.uniform(6, 22), rng.normal(0, 0.02))
        cv.strand(pts, 1.0, np.sin(np.pi * s), 1.0)
    acc, _ = cv.render()
    lines = blur_wrap(acc, 0.5)
    L -= (lines / (lines.max() + 1e-9)) * 0.06
    # Brilhinhos nas cristas (pele com oleosidade leve)
    L += np.clip(noise(H, W, 1.0, rng), 1.6, 9) * 0.01
    L = 0.5 + (L - L.mean()) / (L.std() + 1e-9) * 0.075
    save_la(name, np.clip(L, 0, 1), np.ones((H, W)))


# ---------------------------------------------------------------------------

JOBS = {
    "hair_str": lambda: scalp_hair("hair_str", "str", 11),
    "hair_wavy": lambda: scalp_hair("hair_wavy", "wavy", 12),
    "hair_curl": lambda: scalp_hair("hair_curl", "curl", 13),
    "hair_coil": lambda: coil_hair("hair_coil", 14),
    "hair_buzz": lambda: buzz_hair("hair_buzz", 15),
    "hair_fuzz": lambda: fuzz_hair("hair_fuzz", 16),
    "hair_sheen": lambda: sheen("hair_sheen", 31),
    "hair_sheen_coil": lambda: sheen("hair_sheen_coil", 32, coil=True),
    "hair_afro": lambda: coil_hair("hair_afro", 17, size=(512, 512), tight=1.15),
    "hair_long": lambda: long_hair("hair_long", 18),
    "hair_ringlets": lambda: long_hair("hair_ringlets", 19, ringlets=True),
    "beard_short_a": lambda: beard("beard_short_a", 21, (8, 20), 0.15, dens=0.8),
    "beard_short_b": lambda: beard("beard_short_b", 22, (10, 26), 0.41, dens=1.5),
    "beard_long_a": lambda: beard("beard_long_a", 23, (30, 80), 0.28, spread_ang=0.22, dens=0.9),
    "beard_long_b": lambda: beard("beard_long_b", 24, (40, 110), 0.59, spread_ang=0.18, dens=1.4),
    "beard_curly_a": lambda: beard("beard_curly_a", 25, (10, 24), 0.17, curly=True, dens=0.8),
    "beard_curly_b": lambda: beard("beard_curly_b", 26, (12, 28), 0.48, curly=True, dens=1.5),
    "beard_stubble": lambda: stubble("beard_stubble", 27),
    "skin_pores": lambda: skin("skin_pores", 28),
}


def preview(path_out, names):
    tiles = []
    for n in names:
        im = Image.open(os.path.join(OUT, n + ".png")).convert("LA")
        a = np.asarray(im).astype(float) / 255.0
        bg = 0.35
        rgb = a[..., 0] * a[..., 1] + bg * (1 - a[..., 1])
        crop = rgb[:256, :256]
        tiles.append(crop)
    cols = 4
    rows = (len(tiles) + cols - 1) // cols
    sheet = np.full((rows * 260, cols * 260), 0.2)
    for i, t in enumerate(tiles):
        r, c = divmod(i, cols)
        sheet[r * 260:r * 260 + t.shape[0], c * 260:c * 260 + t.shape[1]] = t
    Image.fromarray(np.uint8(np.clip(sheet, 0, 1) * 255)).save(path_out)


if __name__ == "__main__":
    only = None
    prev = None
    for a in sys.argv[1:]:
        if a.startswith("--only="):
            only = a[7:].split(",")
        elif a.startswith("--preview="):
            prev = a[10:]
    names = [n for n in JOBS if only is None or n in only]
    for n in names:
        JOBS[n]()
    if prev:
        preview(prev, names)
