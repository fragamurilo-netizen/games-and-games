#!/usr/bin/env python3
"""Desenha as marcas de uso da lona: arrastos de pé e joelho, manchas lavadas e poeira.

Assado em imagem porque a mesma conta, feita por ponto na placa de vídeo, custava mais que o resto da lona no celular.
40 unidades de luta de lado (10 m). Vermelho: arrasto; verde: mancha lavada com a borda da secagem; azul: pano mais e menos encardido.
    python3 tools/arena/marcas_lona.py            # assets/arena/lona.png (1024, celular) e pc/imagem/lona.png (2048)
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

AQUI = os.path.dirname(os.path.abspath(__file__)); RAIZ = os.path.join(AQUI, "../..")
LADO, MEIO = 4096, 20.0
sorte = np.random.default_rng(463)


def px(p): return (np.asarray(p) / (2 * MEIO) + .5) * LADO


def onde():
    """Lugar e rumo de um arrasto: o miolo é o mais pisado, e junto da grade o pé empurra para fora."""
    a = sorte.uniform(0, 2 * np.pi)
    if sorte.random() < .78: return sorte.normal(0, 5.4, 2), sorte.uniform(0, np.pi)
    return np.array([np.cos(a), np.sin(a)]) * sorte.uniform(11, 17.2), a + sorte.normal(0, .5)


def arrastos(quantos):
    soma = np.zeros((LADO, LADO), np.float32); camadas = 10
    for _ in range(camadas):
        tela = Image.new("L", (LADO, LADO), 0); lapis = ImageDraw.Draw(tela)
        for _ in range(quantos // camadas):
            p, rumo = onde(); pivo = sorte.random() < .22
            comp = sorte.uniform(.5, 1.1) if pivo else sorte.gamma(2.2, .48) + .25
            larg = sorte.uniform(.10, .34); forca = sorte.beta(1.7, 2.9); t = np.linspace(0, 1, 22)
            if pivo:
                r, ini, volta = sorte.uniform(.16, .42), sorte.uniform(0, 6.3), sorte.uniform(1.2, 3.4) * sorte.choice([-1, 1])
                eixo = p + r * np.c_[np.cos(ini + volta * t), np.sin(ini + volta * t)]
            else:
                d = np.array([np.cos(rumo), np.sin(rumo)]); n = np.array([-d[1], d[0]])
                eixo = p + np.outer(t - .5, d) * comp + np.outer((t - .5) ** 2, n) * sorte.normal(0, .5) * comp
            g = np.gradient(eixo, axis=0); lado = np.c_[-g[:, 1], g[:, 0]] / (np.linalg.norm(g, axis=1)[:, None] + 1e-9)
            for _ in range(sorte.integers(3, 11)):
                fora = sorte.normal(0, .33) * larg; a, b = np.sort(sorte.uniform(0, 1, 2)); b = max(b, a + .25)
                q = px(eixo + lado * fora); peso = np.clip((t - a) / .12, 0, 1) * np.clip((b - t) / .22, 0, 1) * forca * sorte.uniform(.35, 1.)
                w = int(max(2, sorte.gamma(2., .010) / (2 * MEIO) * LADO))
                for k in range(len(t) - 1):
                    if peso[k] > .02: lapis.line([tuple(q[k]), tuple(q[k + 1])], fill=int(255 * min(1., peso[k])), width=w)
        soma += np.asarray(tela.filter(ImageFilter.GaussianBlur(1.6)), np.float32) / 255
    return 1 - np.exp(-1.25 * soma)


def campo(n, expoente, corte):
    """Ruído natural: as manchas grandes mandam, as pequenas só quebram a borda."""
    f = np.hypot(*np.meshgrid(np.fft.fftfreq(n) * n, np.fft.rfftfreq(n) * n, indexing="ij")); f[0, 0] = 1
    e = np.fft.irfft2((sorte.normal(size=f.shape) + 1j * sorte.normal(size=f.shape)) * f ** -expoente * (f >= corte), s=(n, n))
    return ((e - e.mean()) / e.std()).astype(np.float32)


def suave(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)


def manchas(n):
    a, b, falha = campo(n, 2.25, 5), campo(n, 2.9, 5), campo(n, 1.7, 7)
    # Por dentro a mancha é rala; onde a água parou de andar ficou a borda, um fio mais escuro e interrompido.
    dentro = suave(.85, 1.15, b) * .30 + .55 * suave(.6, 2.3, a) * (.55 + .45 * suave(-1, 1, falha))
    dentro = dentro * (.55 + .45 * suave(-1.2, 1.2, falha))
    return np.clip(dentro + .42 * np.exp(-((b - 1.02) / .045) ** 2) * suave(-.3, .9, falha), 0, 1)


def poeira(n): return np.clip(.5 + .24 * campo(n, 1.9, 6), 0, 1)


risco = Image.fromarray((arrastos(3400) * 255).astype(np.uint8))
m, d = [Image.fromarray((f(2048) * 255).astype(np.uint8)) for f in (manchas, poeira)]
for caminho, lado in (("assets/arena/lona.png", 1024), ("pc/imagem/lona.png", 2048)):
    alvo = os.path.join(RAIZ, caminho); os.makedirs(os.path.dirname(alvo), exist_ok=True)
    Image.merge("RGB", [c.resize((lado, lado), Image.LANCZOS) for c in (risco, m, d)]).save(alvo, optimize=True)
    print(caminho, lado, os.path.getsize(alvo) // 1024, "KB")
