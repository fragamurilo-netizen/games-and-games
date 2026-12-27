#!/usr/bin/env python3
"""Desenha as sobrancelhas fio a fio nos cartões do MakeHuman, no mesmo lugar da textura original.

A original carrega quase toda a tinta junto ao nariz e some na cauda: de longe vira uma testa franzida. Aqui a cabeça é
rala e de fios em pé, o corpo é cheio, e a cauda afina devagar até a têmpora.

  python3 tools/content/gerar_sobrancelhas.py            grava assets/humanos/makehuman/cartao_sobrancelha*.png
"""
import os
import subprocess
import io

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DIR = os.path.join(RAIZ, "assets", "humanos", "makehuman")
N = 1024
K = 2                                   # desenha no dobro e reduz


def original(nome):
    """A linha do meio sai sempre da textura do MakeHuman, mesmo depois de este script já ter gravado a nova."""
    alvo = "podium/assets/humanos/makehuman/" + nome
    primeiro = subprocess.run(["git", "log", "--diff-filter=A", "--format=%H", "--", nome], cwd=DIR, capture_output=True, text=True).stdout.split()
    if primeiro:
        b = subprocess.run(["git", "show", primeiro[-1] + ":" + alvo], cwd=DIR, capture_output=True).stdout
        return Image.open(io.BytesIO(b)).convert("RGBA")
    return Image.open(os.path.join(DIR, nome)).convert("RGBA")


def linhas(a):
    """Cada sobrancelha da folha: para cada fração do comprimento, o meio e a meia altura em pontos da textura."""
    cheia = a > 24
    filas = np.where(cheia.any(1))[0]
    corte = np.where(np.diff(filas) > 6)[0]
    blocos = [(filas[0], filas[corte[0]]), (filas[corte[0] + 1], filas[-1])] if len(corte) else [(filas[0], (filas[0] + filas[-1]) // 2), ((filas[0] + filas[-1]) // 2, filas[-1])]
    r = []
    for y0, y1 in blocos:
        m = a[y0:y1 + 1].astype(np.float32)
        cols = np.where((m > 24).any(0))[0]
        xs = np.linspace(cols[0], cols[-1], 60)
        meio, meia = [], []
        for x in xs:
            f = m[:, max(0, int(x) - 6):int(x) + 7].max(1)
            ys = np.where(f > 24)[0]
            meio.append(y0 + (ys[0] + ys[-1]) * 0.5)
            meia.append((ys[-1] - ys[0]) * 0.5)
        c = np.polyfit(np.linspace(0, 1, 60), meio, 4)
        r.append((xs, np.polyval(c, np.linspace(0, 1, 60)), np.array(meia)))
    return r


def desenha(nome, fina, sd):
    rg = np.random.default_rng(sd)
    a = np.asarray(original(nome))[..., 3]
    tinta = Image.new("L", (N * K, N * K), 0)
    luz = Image.new("L", (N * K, N * K), 128)
    base = Image.new("L", (N * K, N * K), 0)
    d, l, b = ImageDraw.Draw(tinta), ImageDraw.Draw(luz), ImageDraw.Draw(base)
    for i, (xs, meio, meia) in enumerate(linhas(a)):
        # a de cima começa pela cabeça (esquerda); a de baixo é o espelho
        def em(s):
            f = (s if i == 0 else 1 - s) * 59
            j = min(58, int(f))
            t = f - j
            return np.array([xs[j] + (xs[j + 1] - xs[j]) * t, meio[j] + (meio[j + 1] - meio[j]) * t])
        lado = 1.0 if i == 0 else -1.0
        grosso = (30.0 if fina else 41.0)

        def altura(s):
            sobe = np.interp(s, [0, 0.10, 0.30, 0.62, 0.85, 1.0], [0.66, 0.92, 1.0, 0.80, 0.42, 0.10])
            return grosso * sobe
        for s in np.linspace(0.05, 0.96, 260):
            p = em(s) * K
            h = altura(s) * K * 0.62
            b.ellipse([p[0] - h, p[1] - h, p[0] + h, p[1] + h], fill=int(64 * np.interp(s, [0.05, 0.22, 0.9, 1], [0.15, 1, 1, 0.5])))
        for _ in range(760 if fina else 1050):
            s = rg.random() ** 0.92
            # a cabeça nasce rala: metade dos fios de lá não é desenhada
            if s < 0.16 and rg.random() > 0.30 + 4.0 * s:
                continue
            v = rg.uniform(-1, 1)
            v = np.sign(v) * abs(v) ** 0.85
            p = em(s) + np.array([rg.normal(0, 4), v * altura(s) * 0.80])
            tang = em(min(1, s + 0.02)) - em(max(0, s - 0.02))
            tang /= np.hypot(*tang)
            # em pé na cabeça, deitado na cauda; os de cima descem e os de baixo sobem para a crista
            giro = np.interp(s, [0, 0.12, 0.35, 0.7, 1.0], [72, 56, 30, 16, 6]) - 26 * max(0.0, -v) * np.interp(s, [0, 0.2, 0.5], [0, 0.6, 1]) + rg.normal(0, 7)
            g = np.deg2rad(giro)
            cima = np.array([0.0, -1.0])
            dirx = tang * np.cos(g) + cima * np.sin(g)
            comp = np.interp(s, [0, 0.3, 1], [40, 62, 40]) * rg.uniform(0.7, 1.15) * (0.86 if fina else 1.0)
            curva = tang * comp * 0.16 * rg.uniform(0.3, 1.4)
            pts = []
            for t in np.linspace(0, 1, 7):
                pts.append((p + dirx * comp * (t - 0.25) + curva * t * t) * K)
            forca = int(255 * rg.uniform(0.62, 0.95))
            tom = int(np.clip(rg.normal(118, 34), 40, 230))
            for q in range(6):
                w = max(1, int(round((3.0 if q < 3 else (2.2 if q < 5 else 1.2)) * K * (0.86 if fina else 1.0) * 0.62)))
                d.line([tuple(pts[q]), tuple(pts[q + 1])], fill=forca, width=w)
                l.line([tuple(pts[q]), tuple(pts[q + 1])], fill=tom, width=w + 1)
    base = base.filter(ImageFilter.GaussianBlur(9 * K))
    al = np.maximum(np.asarray(tinta, np.uint8), np.asarray(base, np.uint8))
    al = Image.fromarray(al).resize((N, N), Image.LANCZOS)
    tom = luz.resize((N, N), Image.LANCZOS)
    Image.merge("RGBA", (tom, tom, tom, al)).save(os.path.join(DIR, nome))


desenha("cartao_sobrancelha.png", False, 7)
desenha("cartao_sobrancelha_fina.png", True, 9)
