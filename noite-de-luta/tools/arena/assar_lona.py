#!/usr/bin/env python3
"""Assa a lona inteira em três imagens: a conta que o shader fazia por ponto na placa (quatorze sorteios de ruído) vira leitura.

  lona.png        cor: quanto do pano chega claro em cada ponto (sujeira, arrasto, mancha, gota seca e prega), em RGB
  lona_dobra.png  vermelho e verde: inclinação das pregas largas; azul: onde o pano está mais esticado (muda o brilho)
  lona_trama.png  um pano de 2 unidades que se repete: vermelho, claridade do fio; verde e azul, inclinação do fio

33 unidades de luta de lado nas duas primeiras. Lê as marcas que marcas_lona.py desenhou.
    python3 tools/arena/marcas_lona.py /tmp/marcas.png && python3 tools/arena/assar_lona.py /tmp/marcas.png
"""
import os
import sys

import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__)); RAIZ = os.path.join(AQUI, "../..")
LADO = 33.0
USO = .5          # o `wear` de sempre
CHEIO = 1.06      # a cor 1,0 da imagem vale isto
INCLINA = .125    # a inclinação 1,0 da imagem vale isto (unidade por unidade)
FIO = 1.10        # a claridade 1,0 do fio vale isto
INCLINA_FIO = .46


def fract(x): return x - np.floor(x)


def ch(x, y):
    a, b, c = fract(x * .1031), fract(y * .1031), fract(x * .1031)
    d = a * (b + 33.33) + b * (c + 33.33) + c * (a + 33.33)
    return fract((a + d + b + d) * (c + d))


def cn(x, y):
    ix, iy = np.floor(x), np.floor(y); fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = ch(ix, iy); b = ch(ix + 1, iy); c = ch(ix, iy + 1); d = ch(ix + 1, iy + 1)
    return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy


def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def mix(a, b, k): return a + (b - a) * k


def gotas(x, y, tam, px, parte):
    cx, cy = np.floor(x), np.floor(y); n = ch(cx + 3.7, cy + 3.7)
    dx = fract(x) - .5 - .6 * (ch(cx + 11.1, cy + 11.1) - .5); dy = (fract(y) - .5 - .6 * (ch(cx + 27.3, cy + 27.3) - .5)) * (.72 + .5 * n)
    r = tam * (.35 + .9 * ch(cx + 5.9, cy + 5.9))
    return (n <= parte) * (1 - ss(r - px * .5, r + px * .9, np.hypot(dx, dy)))


def faixa(n, y0, y1, marcas):
    """Linhas y0..y1 da imagem de lado n."""
    eixo = ((np.arange(n) + .5) / n - .5) * LADO
    x, y = np.meshgrid(eixo.astype(np.float64), eixo[y0:y1].astype(np.float64)); r = np.hypot(x, y); px = LADO / n
    largo = cn(x * .21, y * .21) * .6 + cn(x * .55 + 9, y * .55 + 9) * .4
    meio = cn(x * 1.7, y * 1.7) * .6 + cn(x * 4.1 + 3, y * 4.1 + 3) * .4
    gasto = USO * (1 - ss(2, 11, r))
    cor = np.repeat((.972 + .056 * largo)[..., None], 3, 2)
    cor *= 1 - np.array([.050, .056, .066]) * (gasto * ss(.42, .75, meio))[..., None]
    wx, wy = x + .5 * cn(x * .9, y * .9), y + .5 * cn(x * .9 + 5, y * .9 + 5)
    risco = np.maximum(cn(wx * 1.1 + wy * .5, wy * 9 - wx * 3), cn(wx * 8 + wy * 5, wy * 1.2 - wx * .8))
    cor *= (1 - .075 * gasto * ss(.74, .95, risco) * ss(.35, .6, cn(x * .9 + 4, y * .9 + 4)))[..., None]
    m = marcas[y0:y1].astype(np.float64) / 255.
    uso = USO * (1 - .45 * ss(4, 13, r))
    cor *= (1 - uso[..., None] * np.array([.17, .17, .19]) * m[..., 1:2]) * (1 - uso * .50 * m[..., 0])[..., None] * (1 + USO * .09 * (m[..., 2] - .5))[..., None]
    gente = ss(.50, .74, cn(x * .33 + 17, y * .33 + 17)) + .22 * ss(1, .2, r / 17.6)
    g = gotas(x * 1.35, y * 1.35, .052, px * 1.35, .46 * gente) + .8 * gotas(x * 2.6 + 9.3, y * 2.6 + 9.3, .060, px * 2.6, .30 * gente)
    cor *= 1 - (1 - np.array([.80, .52, .46])) * (np.minimum(1, g) * .72 * USO)[..., None]
    # Pregas finas perto das amarras e vincos largos do pano esticado.
    beira = ss(7.4, 14.9, r) * (1 - ss(16.5, 19.8, r)); dx, dy = x / np.maximum(1, r), y / np.maximum(1, r)
    puxa = ss(.62, .90, cn(dx * 41 + .13 * meio, dy * 41 + .13 * meio)) * beira * ss(.29, .79, largo)
    cor *= (1 - .034 * puxa)[..., None]
    prega = cn(x * .35 + y * .12, y * 1.6) + .6 * cn(y * .3 - 7, x * 1.3)
    cor *= (1 + (.8 - prega) * .014)[..., None]
    return cor, .021 * puxa + .021 * prega, largo, prega


def assa(n, marcas, amostras=2):
    grande = n * amostras; marcas = np.asarray(Image.fromarray(marcas).resize((grande, grande), Image.BICUBIC)); cor = np.zeros((n, n, 3), np.float32); alt = np.zeros((n, n), np.float32)
    lar = np.zeros((n, n), np.float32); passo = 256 * amostras
    for y in range(0, grande, passo):
        c, h, l, p = faixa(grande, y, min(grande, y + passo), marcas); k = c.shape[0] // amostras
        junta = lambda a: a.reshape(k, amostras, n, amostras, -1).mean((1, 3))
        cor[y // amostras:y // amostras + k] = junta(c); alt[y // amostras:y // amostras + k] = junta(h)[..., 0]; lar[y // amostras:y // amostras + k] = junta(l)[..., 0]
    return cor, alt, lar


def byte(a): return np.clip(np.round(a * 255), 0, 255).astype(np.uint8)


def trama(n, lado=2.0, amostras=4):
    """Urdidura e trama com a grossura e o aperto de cada fio, mais a penugem do algodão. Fecha nas bordas."""
    g = n * amostras; rng = np.random.default_rng(463); u = (np.arange(g) + .5) / g
    x, y = np.meshgrid(u, u); fx, fy = 30, 34
    def onda(t, k, semente):
        r = np.random.default_rng(semente); return sum(r.normal(0, 1 / q) * np.sin(2 * np.pi * q * t + r.uniform(0, 6.3)) for q in range(1, k))
    # Nenhum fio é reto: cada um anda uma fração da largura, e uns são mais grossos que outros.
    ax = x * fx + .10 * onda(y, 7, 1) + .05 * onda(x, 9, 2); ay = y * fy + .10 * onda(x, 7, 3) + .05 * onda(y, 9, 4)
    s = np.sin(2 * np.pi * ax), np.sin(2 * np.pi * ay)
    liso = s[0] * s[1] * .38 + s[0] * .24 + s[1] * .16
    def ruido(k):
        f = np.hypot(*np.meshgrid(np.fft.fftfreq(g) * g, np.fft.rfftfreq(g) * g, indexing="ij")); e = np.exp(-((f - k) / (k * .45)) ** 2)
        z = np.fft.irfft2((rng.normal(size=f.shape) + 1j * rng.normal(size=f.shape)) * e, s=(g, g)); return z / z.std()
    h = liso + .16 * ruido(58) + .09 * ruido(150)
    # Aqui e ali o fio engrossa num nó, como em todo algodão cru.
    h += .22 * np.clip(ruido(22) - 1.9, 0, 1.4)
    px = lado / g; gy, gx = [(np.roll(h, -1, a) - np.roll(h, 1, a)) / (2 * px) * .0022 for a in (0, 1)]
    enc = lambda a: a.reshape(n, amostras, n, amostras).mean((1, 3))
    return enc(1 + .060 * h), enc(gx), enc(gy)


if __name__ == "__main__":
    fonte = np.asarray(Image.open(sys.argv[1]).convert("RGB"))
    so = sys.argv[2] if len(sys.argv) > 2 else ""
    for pasta, n, d in (("assets/arena", 2048, 512), ("pc/imagem", 4096, 1024)):
        if so and so not in pasta: continue
        cor, alt, lar = assa(n, fonte, 2 if n <= 2048 else 1)
        Image.fromarray(byte(cor / CHEIO)).save(os.path.join(RAIZ, pasta, "lona.png"), optimize=True)
        q = n // d; baixa = alt.reshape(d, q, d, q).mean((1, 3)); px = LADO / d
        ix, iy = [(np.roll(baixa, -1, a) - np.roll(baixa, 1, a)) / (2 * px) for a in (1, 0)]
        ix[:, [0, -1]] = 0; iy[[0, -1]] = 0
        print(pasta, "inclinação", float(np.abs(ix).max()), "cor", float(cor.min()), float(cor.max()))
        Image.fromarray(np.dstack([byte(.5 + .5 * ix / INCLINA), byte(.5 + .5 * iy / INCLINA), byte(lar.reshape(d, q, d, q).mean((1, 3)))])).save(os.path.join(RAIZ, pasta, "lona_dobra.png"), optimize=True)
        for a in ("lona.png", "lona_dobra.png"): print(" ", a, os.path.getsize(os.path.join(RAIZ, pasta, a)) // 1024, "KB")
    l, gx, gy = trama(512); print("trama", float(np.abs(gx).max()), float(np.abs(gy).max()), float(l.min()), float(l.max()))
    Image.fromarray(np.dstack([byte(l / FIO), byte(.5 + .5 * gx / INCLINA_FIO), byte(.5 + .5 * gy / INCLINA_FIO)])).save(os.path.join(RAIZ, "assets/arena/lona_trama.png"), optimize=True)
    print("lona_trama.png", os.path.getsize(os.path.join(RAIZ, "assets/arena/lona_trama.png")) // 1024, "KB")
