#!/usr/bin/env python3
"""Folhagem dos cenários: folha de coqueiro, ramo de árvore adulta, ramo de pinheiro e moita de capim de duna.

Tudo é desenhado aqui, sem foto de ninguém. Cor em RGB, recorte em A.
    python3 tools/content/gerar_folhas.py            # grava em assets/texturas/
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

LADO = 1024
SS = 2                      # desenha no dobro e reduz
OUT = Path(__file__).resolve().parents[2] / "assets/texturas"


def tela(w=LADO, h=LADO):
    im = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def cor(base, k, r):
    """Tom da folha: k clareia ou escurece, com um pouco de amarelo ou azul por folha."""
    q = r.uniform(-1, 1)
    c = [base[0] * k * (1 + 0.10 * q), base[1] * k, base[2] * k * (1 - 0.12 * q)]
    return tuple(int(max(0, min(255, v))) for v in c) + (255,)


def fecha(im, nome, w=LADO, h=LADO):
    """Reduz, espalha a cor da folha para fora do recorte (sem franja escura nos níveis de longe) e grava."""
    a = np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32)
    alfa = a[..., 3:4] / 255.0
    rgb = a[..., :3]
    dentro = alfa[..., 0] > 0.5
    media = rgb[dentro].mean(0) if dentro.any() else np.array([120, 140, 80])
    cheio = np.where(alfa > 0.5, rgb, 0.0)
    peso = (alfa > 0.5).astype(np.float32)
    borr = Image.fromarray(np.clip(cheio, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(9))
    pb = np.asarray(Image.fromarray((peso[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(9))).astype(np.float32)[..., None] / 255.0
    fora = np.where(pb > 0.02, np.asarray(borr).astype(np.float32) / np.maximum(pb, 0.02), media)
    rgb = np.where(alfa > 0.5, rgb, np.clip(fora, 0, 255))
    out = np.concatenate([rgb, alfa * 255.0], -1)
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA").save(OUT / nome)
    print(nome, "cobertura %.2f" % float(alfa.mean()))


def lamina(d, p0, ang, comp, larg, c0, c1, curva=0.0, n=9):
    """Folha fina que afina na ponta e cai (curva em radianos por comprimento), com a dobra do meio mais escura de um lado."""
    esq, dir_, eixo = [], [], []
    x, y = p0
    for i in range(n + 1):
        u = i / n
        a = ang + curva * u
        w = larg * (min(1.0, u * 7.0 + 0.35)) * (1.0 - u ** 2.6) ** 0.8
        nx, ny = -math.sin(a), math.cos(a)
        esq.append((x + nx * w, y + ny * w))
        dir_.append((x - nx * w, y - ny * w))
        eixo.append((x, y))
        x += math.cos(a) * comp / n
        y += math.sin(a) * comp / n
    d.polygon(esq + eixo[::-1], fill=c0)
    d.polygon(dir_ + eixo[::-1], fill=c1)


def palma():
    """Folha inteira de coqueiro: ráquis no meio (x = 0,5), base embaixo, cem folíolos de cada lado que caem para a ponta."""
    r = random.Random(3)
    im, d = tela()
    S = LADO * SS
    base = (142, 168, 92)
    pares = 74
    ordem = [(i, s) for i in range(pares) for s in (-1, 1)]
    for i, s in ordem:
        u = i / (pares - 1)                       # 0 na base, 1 na ponta
        y = S * (0.955 - 0.90 * u)
        abre = math.sin(math.pi * (0.13 + 0.80 * u)) ** 0.62
        comp = S * 0.47 * abre * r.uniform(0.86, 1.03)
        sobe = 0.42 + 0.78 * u ** 1.4 + r.uniform(-0.07, 0.07)       # inclinação para a ponta
        ang = -sobe if s > 0 else -(math.pi - sobe)
        curva = (0.30 + r.uniform(-0.12, 0.16)) * s
        k = r.uniform(0.66, 1.12)
        seca = r.random() < 0.05
        b = (178, 158, 98) if seca else base
        larg = S * r.uniform(0.0046, 0.0062) * (0.6 + 0.5 * abre)
        lamina(d, (S * 0.5, y), ang, comp, larg, cor(b, k * 1.10, r), cor(b, k * 0.80, r), curva)
    d.polygon([(S * 0.489, S), (S * 0.511, S), (S * 0.5015, S * 0.05), (S * 0.4985, S * 0.05)], fill=(176, 170, 104, 255))
    d.polygon([(S * 0.500, S), (S * 0.511, S), (S * 0.5015, S * 0.05), (S * 0.500, S * 0.05)], fill=(138, 130, 76, 255))
    fecha(im, "palma.png")


def folha_larga(d, c, ang, comp, larg, k, base, r):
    """Folha oval com nervura e metade na sombra."""
    n = 12
    ca, sa = math.cos(ang), math.sin(ang)
    lados = [[], []]
    meio = []
    dobra = r.uniform(-0.12, 0.12)
    for i in range(n + 1):
        u = i / n
        w = larg * math.sin(math.pi * u ** 0.82) ** 0.86 * (1.0 + 0.05 * math.sin(u * 26.0 + ang))
        off = dobra * comp * math.sin(math.pi * u)
        x, y = c[0] + ca * comp * u - sa * off, c[1] + sa * comp * u + ca * off
        meio.append((x, y))
        lados[0].append((x - sa * w, y + ca * w))
        lados[1].append((x + sa * w, y - ca * w))
    d.polygon(lados[0] + meio[::-1], fill=cor(base, k * 1.10, r))
    d.polygon(lados[1] + meio[::-1], fill=cor(base, k * 0.84, r))
    d.line(meio[:-1], fill=cor((186, 196, 122), k, r), width=max(1, int(larg * 0.09)))
    for j in range(2, n - 1, 2):
        for s, l in enumerate(lados):
            q = l[min(j + 2, n)]
            p = meio[j]
            d.line([p, (p[0] + (q[0] - p[0]) * 0.8, p[1] + (q[1] - p[1]) * 0.8)], fill=cor(base, k * (0.78 if s == 0 else 0.98), r), width=max(1, int(larg * 0.05)))


def folhas():
    """Tufo redondo de copa: raminhos que saem do centro com folhas em camadas, as de baixo na sombra."""
    r = random.Random(11)
    im, d = tela()
    S = LADO * SS
    base = (134, 160, 82)
    for camada in range(4):
        k0 = [0.46, 0.64, 0.86, 1.10][camada]
        raio = [0.43, 0.42, 0.37, 0.30][camada]
        ramos = [13, 13, 11, 8][camada]
        for i in range(ramos):
            a = math.tau * (i + r.random() * 0.8) / ramos + camada
            x, y = S * 0.5 + r.uniform(-0.04, 0.04) * S, S * 0.5 + r.uniform(-0.04, 0.04) * S
            alcance = S * raio * r.uniform(0.62, 1.04)
            passos = 7
            torce = r.uniform(-0.5, 0.5)
            pts = [(x, y)]
            for j in range(passos):
                a2 = a + torce * j / passos
                x += math.cos(a2) * alcance / passos
                y += math.sin(a2) * alcance / passos
                pts.append((x, y))
            d.line(pts, fill=(int(98 * k0), int(84 * k0), int(58 * k0), 255), width=int(S * 0.0032))
            for j in range(1, passos + 1):
                a2 = a + torce * j / passos
                for s in (-1, 1):
                    if r.random() < 0.10:
                        continue
                    tam = S * r.uniform(0.050, 0.074) * (1.05 - 0.35 * j / passos)
                    folha_larga(d, pts[j], a2 + s * r.uniform(0.55, 1.15), tam, tam * r.uniform(0.21, 0.29), k0 * r.uniform(0.84, 1.14), base, r)
            folha_larga(d, pts[-1], a + torce, S * 0.058, S * 0.0145, k0, base, r)
    fecha(im, "folhas.png")


def agulhas():
    """Ramo de pinheiro: haste com raminhos dos dois lados, cada um coberto de agulhas em pé."""
    r = random.Random(7)
    im, d = tela()
    S = LADO * SS
    base = (112, 146, 106)
    ramos = []
    n = 17
    for i in range(n):
        u = i / (n - 1)
        for s in (-1, 1):
            y = S * (0.93 - 0.80 * u)
            comp = S * 0.43 * (1.0 - 0.80 * u) * r.uniform(0.84, 1.04)
            ramos.append((S * 0.5, y, (-math.pi / 2) + s * r.uniform(0.86, 1.06), comp, s))
    ramos.append((S * 0.5, S * 0.97, -math.pi / 2, S * 0.92, 0))
    for camada, k0 in ((0, 0.60), (1, 0.98)):
        for x0, y0, a, comp, s in ramos:
            passos = int(comp / (S * 0.0072))
            x, y = x0, y0
            for j in range(passos):
                u = j / max(1, passos)
                a2 = a - s * 0.38 * u
                x += math.cos(a2) * comp / passos
                y += math.sin(a2) * comp / passos
                for lado in (-1, 1):
                    k = k0 * r.uniform(0.72, 1.20)
                    ag = a2 + lado * r.uniform(0.45, 0.95 if camada else 1.35)
                    c = S * r.uniform(0.024, 0.036) * (1.0 - 0.35 * u)
                    lamina(d, (x, y), ag, c, S * 0.00125, cor(base, k * 1.08, r), cor(base, k * 0.86, r), 0.0, 3)
            if camada == 0:
                d.line([(x0, y0), (x, y)], fill=(92, 78, 58, 255), width=int(S * 0.004))
    fecha(im, "agulhas.png")


def capim():
    """Moita de capim de duna, raiz embaixo no meio."""
    r = random.Random(5)
    im, d = tela(LADO, LADO // 2)
    S = LADO * SS
    H = S // 2
    for i in range(210):
        fundo = i < 90
        x = S * (0.5 + r.gauss(0, 0.085))
        lado = (x / S - 0.5) * 6.0 + r.gauss(0, 0.42)
        ang = -math.pi / 2 + max(-1.1, min(1.1, lado * 0.62))
        k = r.uniform(0.45, 0.70) if fundo else r.uniform(0.72, 1.16)
        b = (170, 164, 104) if r.random() < 0.34 else (132, 150, 84)
        lamina(d, (x, H * 0.995), ang, H * r.uniform(0.45, 0.93), S * r.uniform(0.0016, 0.0030), cor(b, k * 1.08, r), cor(b, k * 0.84, r), max(-1.0, min(1.0, lado * 0.55)))
    fecha(im, "capim.png", LADO, LADO // 2)


if __name__ == "__main__":
    quais = sys.argv[1:] or ["palma", "folhas", "agulhas", "capim"]
    for q in quais:
        globals()[q]()
