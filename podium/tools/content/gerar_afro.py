#!/usr/bin/env python3
"""Cabelo afro: cachos em mola numa forma redonda e irregular, em fitas de fios como os outros penteados.

Usa as raízes e a malha de gerar_cabelo.py, mas grava à parte (assets/humanos/makehuman/cabelos_afro.bin e .json), para
mexer nele sem reescrever o arquivo grande. Lido por scripts/athlete/hair_cards.gd.

Uso: python3 tools/content/gerar_afro.py      Precisa só de numpy; sem scipy, a busca de vizinhos é feita aqui mesmo."""
import json
import os
import sys
import types

import numpy as np

try:
    import scipy.spatial  # noqa: F401
except ImportError:
    class Arvore:
        """O pedaço de cKDTree que estes geradores usam: o vizinho mais próximo, na força bruta."""

        def __init__(self, p):
            self.p = np.asarray(p, np.float32)
            self.q = (self.p ** 2).sum(1)

        def query(self, x):
            x = np.asarray(x, np.float32)
            y = x.reshape(-1, 3)
            i = np.concatenate([(self.q - 2 * b @ self.p.T).argmin(1) for b in np.array_split(y, len(y) // 1500 + 1)])
            return np.linalg.norm(y - self.p[i], axis=1).reshape(x.shape[:-1]), i.reshape(x.shape[:-1])

    for n in ("scipy", "scipy.sparse", "scipy.sparse.linalg", "scipy.spatial"):
        sys.modules[n] = types.ModuleType(n)
    sys.modules["scipy"].sparse = sys.modules["scipy.sparse"]
    sys.modules["scipy.sparse"].linalg = sys.modules["scipy.sparse.linalg"]
    sys.modules["scipy.spatial"].cKDTree = Arvore

sys.argv = sys.argv[:1]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gerar_cabelo as gc  # noqa: E402
from gerar_cabelo import B, C, COL, D, OLHO, linha, passo, prende, raizes, uni, usa  # noqa: E402

CACHOS, PASSOS = 960, 13


def faixa(cam, lado, larg, col, vira):
    """Caminhos (N, S, 3) com a direção da largura já escolhida viram fitas."""
    N, S, _ = cam.shape
    t = np.linspace(0, 1, S)
    w = larg[:, None] * np.minimum(1, 0.55 + 2.2 * t) * (1 - 0.35 * t ** 4)
    P = np.stack([cam - lado * w[..., None] / 2, cam + lado * w[..., None] / 2], 2).reshape(-1, 3)
    a, b = (col + 0.04) / COL, (col + 0.96) / COL
    U = np.zeros((N, S, 2, 2))
    U[:, :, 0, 0], U[:, :, 1, 0] = np.where(vira, b, a)[:, None], np.where(vira, a, b)[:, None]
    U[:, :, :, 1] = (0.06 + 0.62 * t)[None, :, None]
    return P, U.reshape(-1, 2)


def tiras(quais, S, cada=1):
    """Triângulos das fitas pedidas, pulando passos."""
    s = np.unique(np.r_[np.arange(0, S - 1, cada), S - 1])
    q = np.asarray(quais)[:, None] * S * 2 + s[None] * 2
    a, b = q[:, :-1].ravel(), q[:, 1:].ravel()
    return np.stack([a, a + 1, b + 1, a, b + 1, b], 1).ravel()


def altura_do_volume(p, rng):
    """Comprimento em cada ponto: cresce a partir da linha da raiz até uma forma redonda, com gomos."""
    acima = p[:, 1] - linha(p, 0.064, -0.070)
    borda = passo(-0.004, 0.050, acima)
    # quanto falta da cabeça até um ovo mais alto e mais redondo que ela
    centro = C + np.array([0, 0.012, -0.004])
    d = uni(p - centro)
    ovo = 1 / np.sqrt((d[:, 0] / 0.112) ** 2 + (d[:, 1] / 0.134) ** 2 + (d[:, 2] / 0.124) ** 2)
    falta = np.clip(ovo - np.linalg.norm(p - centro, axis=1), 0.014, 0.054)
    # gomos: grupos de cachos que saem mais ou menos que os vizinhos
    g = uni(rng.normal(size=(90, 3)))
    alto = rng.normal(0, 0.0042, 90)
    gomo = alto[(d @ g.T).argmax(1)]
    return (0.012 + (falta + gomo) * borda).clip(0.009, 0.066), d


def afro():
    rng = np.random.default_rng(5)
    partes = []
    # miolo: fitas largas a meia altura, deitadas, que tapam o couro
    p, n = raizes(560, rng, testa=0.064, borda=150)
    L, d = altura_do_volume(p, np.random.default_rng(9))
    rumo = uni(np.cross(n, rng.normal(size=p.shape)))
    s = np.linspace(-1, 1, 5)
    cam = p[:, None] + (n * 0.4 + d * 0.6)[:, None] * (L * 0.50)[:, None, None] + rumo[:, None] * (s[None, :, None] * 0.016) - n[:, None] * (s ** 2)[None, :, None] * 0.0035
    lado = np.repeat(uni(np.cross(n, rumo))[:, None], 5, 1)
    P, U = faixa(cam, lado, 0.026 + 0.008 * rng.random(len(p)), rng.integers(0, 3, len(p)), rng.random(len(p)) < 0.5)
    partes.append((P, U, np.full(cam.shape[:2], 0.10), 5))
    # cachos: molas que saem da raiz e tombam para um lado, com a ponta enrolada
    p, n = raizes(CACHOS, rng, testa=0.064, borda=290)
    N = len(p)
    L, d = altura_do_volume(p, np.random.default_rng(9))
    L = L * (0.90 + 0.20 * rng.random(N))
    longe_ = rng.random(N) < 0.035                     # alguns fogem do volume
    L = np.where(longe_, L + 0.005 + 0.006 * rng.random(N), L)
    eixo0 = uni(n * 0.35 + d * 0.65 + rng.normal(0, 0.16, (N, 3)))
    tomba = uni(np.cross(eixo0, rng.normal(size=(N, 3))))
    t = np.linspace(0, 1, PASSOS)
    raio = (0.0036 + 0.0030 * rng.random(N)) * np.clip(L / 0.030, 0.55, 1.0)
    voltas = 1.7 + 1.3 * rng.random(N)
    fase = rng.random(N) * 6.28
    gira = np.where(rng.random(N) < 0.5, 1.0, -1.0)
    ini = np.clip(1 - 0.026 / L, 0.10, 0.62)          # só a parte de fora aparece: o cacho começa a meia altura
    comp = L * (1 - ini)
    curva = 0.9 + 0.9 * rng.random(N)                 # quanto o eixo deita até a ponta (rad)
    ang = curva[:, None] * t[None] ** 1.4
    dire = eixo0[:, None] * np.cos(ang)[..., None] + tomba[:, None] * np.sin(ang)[..., None]
    centro = (p + eixo0 * (L * ini)[:, None])[:, None] + np.cumsum(dire, 1) * (comp / PASSOS * 1.25)[:, None, None]
    a = uni(np.cross(dire, tomba[:, None] + 0.01))
    b = np.cross(dire, a)
    teta = fase[:, None] + gira[:, None] * voltas[:, None] * 6.28 * t[None]
    r = raio[:, None] * np.minimum(1, 0.35 + 2.5 * t)[None] * (1 - 0.30 * t[None] ** 3)
    fora = a * np.cos(teta)[..., None] + b * np.sin(teta)[..., None]
    cam = centro + fora * r[..., None]
    larg = comp / voltas * (0.62 + 0.30 * rng.random(N))
    P, U = faixa(cam, dire, np.clip(larg, 0.0040, 0.0085), rng.integers(0, 6, N), rng.random(N) < 0.5)
    # sombra: o fundo entre os cachos e o lado de dentro de cada mola são mais escuros
    rad = uni(cam - C)
    luz = 0.10 + 0.34 * t[None] ** 0.8 + 0.20 * ((fora * rad).sum(2) * 0.5 + 0.5)
    partes.append((P, U, luz.clip(0, 1), PASSOS))
    return partes, rng


def grava():
    partes, rng = afro()
    blob, e = bytearray(), {}

    def poe(k, x):
        e[k] = [len(blob), len(x)]
        blob.extend(x)

    P, U, M, tudo, meio, longe, o = [], [], [], [], [], [], 0
    for k, (p, u, luz, S) in enumerate(partes):
        n = len(p) // (S * 2)
        fio = np.repeat(rng.random(n), S * 2)
        ao = np.tile(np.repeat(np.linspace(0.25, 1, S), 2), n)
        P.append(p), U.append(u), M.append(np.stack([fio, ao, np.repeat(luz.reshape(-1), 2)], 1))
        q = np.arange(n)
        tudo.append(tiras(q, S) + o)
        meio.append(tiras(q if k == 0 else q[::2], S, 1 if k == 0 else 2) + o)
        longe.append(tiras(q if k == 0 else q[::4], S, 2 if k == 0 else 3) + o)
        o += len(p)
    P, U, M = np.concatenate(P), np.concatenate(U), np.concatenate(M)
    t, w, off = prende(P)
    e["n"] = len(P)
    for k, x in (("ref", t.astype("<i4")), ("peso", w.astype("<f4")), ("desl", off.astype("<f4")), ("uv", U.astype("<f4")), ("fio", M.astype("<f4"))):
        poe(k, x.tobytes())
    for k, x in (("tri", tudo), ("meio", meio), ("longe", longe)):
        poe(k, np.concatenate(x).astype("<i4").tobytes())
        print(k, len(np.concatenate(x)) // 3, "triângulos")
    print(len(P), "vértices")
    open(D + "cabelos_afro.bin", "wb").write(blob)
    esc = float(B[usa][:, 1].max() - B[usa][:, 1].min())
    json.dump({"penteados": {"afro": e}, "altura": esc}, open(D + "cabelos_afro.json", "w"), separators=(",", ":"))


if __name__ == "__main__":
    grava()
