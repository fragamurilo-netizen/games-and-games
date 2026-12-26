#!/usr/bin/env python3
"""Penteados em fitas de fios, gerados a partir do couro cabeludo da malha do jogo.

Cada penteado nasce de guias que saem da pele, seguem uma direção, desviam da cabeça e viram fitas. A base do método
(raízes, penteado e fitas) e a textura dos fios, assets/humanos/makehuman/cartao_fios.png, vieram do Swellborn
(tools/humanos/cabelo_blender.py na pasta mare-da-ilha); os penteados daqui são os do esporte olímpico.
Saída: assets/humanos/makehuman/cabelos.bin e cabelos.json, lidos por scripts/athlete/hair_cards.gd.

Uso: python3 tools/content/gerar_cabelo.py [penteado,penteado]    (sem nomes, faz todos). Precisa de numpy e scipy."""
import json
import os
import sys

import numpy as np
from scipy.spatial import cKDTree

SO = sys.argv[1].split(",") if len(sys.argv) > 1 else []
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gerar_anatomia as ga

D = ga.D
COL = 8                                   # colunas da textura: 0-3 cheias, 4-6 ralas, 7 fios soltos

malha = ga.malha
B = sum(ga.soma({**ga.referencia(x), "realista/" + x: 1}) for x in ("male", "female")) / 2
pele = np.array(malha["partes"]["pele"]["v"])
TRI = pele[np.array(malha["partes"]["pele"]["tri"]).reshape(-1, 3)]
J = {k: B[np.array(v)].mean(0) for k, v in malha["juntas"].items()}
OLHO = (J["l-eye"] + J["r-eye"]) / 2
fn = np.cross(B[TRI[:, 1]] - B[TRI[:, 0]], B[TRI[:, 2]] - B[TRI[:, 0]])
NOR = np.zeros_like(B)
for k in range(3):
    np.add.at(NOR, TRI[:, k], fn)
NOR /= np.maximum(np.linalg.norm(NOR, axis=1, keepdims=True), 1e-12)
usa = np.unique(pele)
topo = B[usa][:, 1].max()
orelha = np.zeros(len(B))
orelha[pele] = malha["mascaras"]["orelhas"]
cab = usa[(B[usa, 1] > OLHO[1] - 0.13)]
C = np.array([0.0, OLHO[1] + 0.035, (B[cab, 2].max() + B[cab, 2].min()) / 2 - 0.012])


def amostra(tris, n, rng):
    """n pontos espalhados por igual na superfície: [posição, normal, triângulo, baricêntricas]."""
    a, b, c = B[tris[:, 0]], B[tris[:, 1]], B[tris[:, 2]]
    ar = np.linalg.norm(np.cross(b - a, c - a), axis=1)
    m = n * 8
    t = rng.choice(len(tris), m, p=ar / ar.sum())
    u, v = rng.random(m), rng.random(m)
    f = u + v > 1
    u[f], v[f] = 1 - u[f], 1 - v[f]
    w = np.stack([1 - u - v, u, v], 1)
    p = (B[tris[t]] * w[:, :, None]).sum(1)
    q = (NOR[tris[t]] * w[:, :, None]).sum(1)
    # afasta: fica com o ponto mais longe dos já escolhidos
    fica = [0]
    d = np.linalg.norm(p - p[0], axis=1)
    for _ in range(n - 1):
        i = int(np.argmax(d))
        fica.append(i)
        d = np.minimum(d, np.linalg.norm(p - p[i], axis=1))
    return p[fica], q[fica] / np.linalg.norm(q[fica], axis=1, keepdims=True)


# superfície densa (sem orelha) para desviar da pele
_r = np.random.default_rng(1)
_fora = TRI[(orelha[TRI].max(1) < 0.3) & (B[TRI][:, :, 1].min(1) > OLHO[1] - 0.62) & (np.abs(B[TRI][:, :, 0]).max(1) < 0.27)]
_u = _r.random((7, len(_fora), 2))
_u = np.where(_u.sum(2, keepdims=True) > 1, 1 - _u, _u)
_w = np.concatenate([1 - _u.sum(2, keepdims=True), _u], 2)
SP = np.concatenate([(B[_fora] * w[:, :, None]).sum(1) for w in _w])
SN = np.concatenate([(NOR[_fora] * w[:, :, None]).sum(1) for w in _w])
SN /= np.linalg.norm(SN, axis=1, keepdims=True)
KD = cKDTree(SP)


def uni(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def passo(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def azim(p):
    return np.arctan2(p[:, 0] - C[0], p[:, 2] - C[2])        # 0 = testa, ±pi = nuca


ORELHA = [0.012, 0.020]                  # altura da raiz na costeleta e em cima da orelha


def linha(p, testa, nuca):
    """Altura da raiz do cabelo pelo ângulo: testa com entradas, costeleta, atrás da orelha e nuca."""
    a = np.abs(azim(p))
    y = OLHO[1] + testa + 0.006 * np.exp(-((a - 0.62) / 0.16) ** 2)
    y = y + (OLHO[1] + ORELHA[0] - y) * passo(0.85, 1.2, a)
    y = y + (OLHO[1] + ORELHA[1] - y) * passo(1.3, 1.55, a)
    return y + (OLHO[1] + nuca - y) * passo(1.75, 2.5, a)


def raizes(n, rng, testa=0.062, nuca=-0.070, borda=0):
    m = B[TRI].mean(1)
    ok = (m[:, 1] > linha(m, testa, nuca)) & (orelha[TRI].max(1) < 0.05) & (m[:, 1] > OLHO[1] - 0.1)
    ok &= (fn * (m - C)).sum(1) > 0
    p, q = amostra(TRI[ok], n, rng)
    if borda:
        # a linha da raiz recebe fios a mais, para não ficar rala
        pb, qb = amostra(TRI[ok & (m[:, 1] < linha(m, testa, nuca) + 0.012)], borda, rng)
        p, q = np.r_[p, pb], np.r_[q, qb]
    return p, q


def penteia(p, n, comp, rumo, rng, seg, folga, sobe=0.3, peso=0.0, onda=0.0, freq=2.2, mecha=0.35, cola=0.0):
    """Anda da raiz até a ponta. rumo(p, n, t) dá a direção; folga(t) a distância mínima da pele; cola puxa de volta o fio
    que escapou da curva da cabeça (cabelo esticado)."""
    global SOLTA
    N = len(p)
    SOLTA = rng.normal(0, 0.006, N)
    fase = rng.random(N) * 6.28
    lado0 = uni(rng.normal(size=(N, 3)))
    cam = [p + n * 0.0005]
    q = cam[0].copy()
    nn = n.copy()
    for s in range(seg):
        t = (s + 0.5) / seg
        d = rumo(q, nn, t)
        dentro = np.minimum((d * nn).sum(1, keepdims=True), 0)
        fora = np.maximum((d * nn).sum(1, keepdims=True), 0) * (KD.query(q)[0] < 0.03)[:, None]
        d = uni(d - nn * (dentro * 0.95 + fora * 0.85))   # segue a curva da cabeça e solta quando ela acaba
        lado = np.cross(d, nn)
        d = d + nn * (np.asarray(sobe) * (1 - t) ** 2)[..., None] if np.ndim(sobe) else d + nn * sobe * (1 - t) ** 2
        d = d + np.array([0, -1.0, 0]) * peso * t
        d = d + lado * (np.sin(fase + t * freq * 6.28) * onda)[:, None] + lado0 * mecha * 0.25
        q = q + uni(d) * (comp / seg)[:, None]
        dist, i = KD.query(q)
        nn = uni(nn * 0.35 + SN[i])
        fora = ((q - SP[i]) * SN[i]).sum(1)
        falta = np.maximum(folga(t) - fora, 0)
        falta = np.where(dist < 0.05, falta - cola * np.maximum(fora - folga(t) * 1.4, 0), 0)
        q = q + SN[i] * falta[:, None]
        cam.append(q.copy())
    cam = np.stack(cam, 1)
    for _ in range(2):                     # alisa o caminho
        cam[:, 1:-1] = cam[:, 1:-1] * 0.5 + (cam[:, :-2] + cam[:, 2:]) * 0.25
    if cola > 0:
        # alisar encolhe o arco: devolve a altura, com a flecha do trecho somada
        for s in range(1, seg):
            q = cam[:, s]
            dist, i = KD.query(q)
            fora = ((q - SP[i]) * SN[i]).sum(1)
            falta = np.maximum(folga((s + 0.5) / seg) + 0.0008 - fora, 0)
            cam[:, s] = q + SN[i] * np.where(dist < 0.05, falta, 0)[:, None]
    return cam


def fitas(cam, larg, col, rng, rola=0.35, ponta=0.45):
    """Caminhos (N, S, 3) viram fitas de dois vértices por passo, deitadas sobre a cabeça."""
    N, S, _ = cam.shape
    tg = uni(np.gradient(cam, axis=1))
    _, i = KD.query(cam.reshape(-1, 3))
    nn = SN[i].reshape(N, S, 3)
    ang = (rng.random((N, 1, 1)) - 0.5) * 2 * rola
    lado = uni(np.cross(tg, nn))
    lado = uni(lado * np.cos(ang) + np.cross(tg, lado) * np.sin(ang))
    for s in range(1, S):                  # sem torção brusca
        lado[:, s] = uni(lado[:, s] + lado[:, s - 1] * 1.2)
    t = np.linspace(0, 1, S)
    w = larg[:, None] * (0.70 + 0.45 * np.sin(np.pi * np.clip(t * 1.1, 0, 1))) * (1 - (1 - ponta) * t ** 3)
    a = cam - lado * w[..., None] / 2
    b = cam + lado * w[..., None] / 2
    P = np.stack([a, b], 2).reshape(-1, 3)
    # a fita estreita usa só uma parte da coluna: o fio tem a mesma grossura em todas
    parte = np.clip(larg / 0.0085, 0.30, 1.0) * 0.94
    ini = 0.03 + rng.random(N) * (0.94 - parte)
    u0 = (col + ini) / COL
    u1 = (col + ini + parte) / COL
    vira = rng.random(N) < 0.5
    ua, ub = np.where(vira, u1, u0), np.where(vira, u0, u1)
    U = np.zeros((N, S, 2, 2))
    U[:, :, 0, 0], U[:, :, 1, 0] = ua[:, None], ub[:, None]
    U[:, :, :, 1] = (0.05 + 0.94 * t)[None, :, None]
    T = []
    for k in range(N):
        o = k * S * 2
        for s in range(S - 1):
            q = o + s * 2
            T += [q, q + 1, q + 3, q, q + 3, q + 2]
    return P, U.reshape(-1, 2), np.array(T)


# ------------------------------------------------------------------ penteados

def V3(x, y, z):
    return np.array([x, y, z], float)


def volta(p):
    return np.abs(azim(p))


def altura(p, a, b):
    return passo(OLHO[1] + a, OLHO[1] + b, p[:, 1])


def camadas(rng, lista, rumo, comp, testa=0.062, nuca=-0.070, sobe=0.3, filtro=None, seg=6, folga=2.0, rola=0.35, ponta=0.4, **k):
    """Várias camadas de fitas: lista de (quantas, distância da pele, largura, coluna inicial, coluna final)."""
    out = []
    for c, (n, folg, lw, c0, c1) in enumerate(lista):
        p, nn = raizes(n, rng, testa=testa, nuca=nuca)
        if filtro is not None:
            m = filtro(p, c, rng)
            p, nn = p[m], nn[m]
        sb = sobe(p) if callable(sobe) else sobe
        cam = penteia(p, nn, comp(p, rng), rumo, rng, seg, lambda t, f=folg: f * min(1, 0.25 + t * folga), sobe=sb, **k)
        out.append((c, *fitas(cam, lw * (0.75 + 0.5 * rng.random(len(p))), rng.integers(c0, c1, len(p)), rng, rola=rola, ponta=ponta), seg + 1))
    return out


def penugem(rng, testa, comp, dire, n=520):
    """Fios finos e soltos na linha da testa e da têmpora: a raiz deixa de ser um corte reto."""
    p, nn = raizes(n * 3, rng, testa=testa - 0.004)
    m = (p[:, 1] < linha(p, testa, -0.07) + 0.010) & (volta(p) < 1.45)
    p, nn = p[m], nn[m]
    cam = penteia(p, nn, comp * (0.5 + 0.8 * rng.random(len(p))), dire, rng, 4, lambda t: 0.0012 + 0.002 * t, sobe=0.25, mecha=0.8)
    return [(1, *fitas(cam, 0.007 + 0.004 * rng.random(len(p)), np.full(len(p), 7), rng, rola=0.3, ponta=0.5), 5)]


def curto(rng):
    """Lados baixos, topo texturizado jogado para a frente e um pouco de lado."""
    def rumo(q, n, t):
        a = volta(q)[:, None]
        alto = altura(q, 0.065, 0.115)[:, None]
        cima = V3(0.42, 0.05, 1) * passo(2.6, 1.9, a) + V3(0.1, -0.6, -0.9) * passo(1.9, 2.6, a)
        baixo = V3(0, -1, 0) + V3(0, 0, -0.45) * passo(2.4, 1.2, a)
        return cima * alto + baixo * (1 - alto)
    return camadas(rng, [(1300, 0.0018, 0.0085, 0, 5), (1700, 0.0044, 0.0044, 0, 6), (1500, 0.0072, 0.0032, 0, 7)], rumo,
                   lambda p, r: (0.013 + 0.030 * altura(p, 0.045, 0.12)) * (0.75 + 0.5 * r.random(len(p))),
                   filtro=lambda p, c, r: altura(p, 0.045, 0.12) > [0.06 + 0.12 * r.random(len(p)), 0.25, 0.6][c], sobe=lambda p: 0.2 + 0.6 * altura(p, 0.045, 0.12),
                   seg=5, onda=0.25, freq=0.8, mecha=0.8, rola=0.4) + penugem(rng, 0.062, 0.016, lambda q, n, t: V3(0.3, 0.3, 0.4))


def social(rng):
    """Risca de lado, topo penteado para o lado oposto, lados curtos."""
    def rumo(q, n, t):
        a = volta(q)[:, None]
        s = np.where(q[:, 0] > 0.034 + 0.0015 * np.sin(q[:, 2] * 300), 1.0, -1.0)[:, None]
        alto = np.maximum(altura(q, 0.055, 0.095), passo(0.85, 0.45, volta(q)))[:, None]
        cima = s * V3(1, 0, 0) + V3(0, 0.05, 0.10) + V3(0, 0, -0.75) * passo(0.0, 1.9, a)
        cima = cima + V3(0, 0.75, -0.55) * passo(0.80, 0.35, a) * passo(0.05, 0.6, n[:, 2:])      # a frente sobe antes de deitar
        baixo = V3(0, -1, -0.5 * 1.0)
        return cima * alto + baixo * (1 - alto)
    return camadas(rng, [(1200, 0.0020, 0.010, 0, 5), (1500, 0.0048, 0.0050, 0, 6), (1150, 0.0078, 0.0036, 0, 7)], rumo,
                   lambda p, r: (0.014 + 0.052 * np.maximum(altura(p, 0.045, 0.10), 0.66 * passo(0.90, 0.45, volta(p)))) * (0.8 + 0.35 * r.random(len(p))),
                   filtro=lambda p, c, r: altura(p, 0.045, 0.10) > [0.04 + 0.12 * r.random(len(p)), 0.3, 0.6][c], sobe=lambda p: 0.15 + 0.35 * altura(p, 0.045, 0.12) * passo(0.02, -0.02, p[:, 0]),
                   seg=6, onda=0.06, freq=0.7, mecha=0.18, rola=0.2) + penugem(rng, 0.062, 0.018, lambda q, n, t: V3(-0.6, 0.5, 0.1))


def escovado(rng):
    """Topo comprido levantado na frente e jogado para trás, lados na máquina."""
    def rumo(q, n, t):
        alto = np.maximum(altura(q, 0.060, 0.100), passo(0.95, 0.5, volta(q)))[:, None]
        cima = V3(0.10, 0.10, -1) + V3(0, 1.1, 0) * passo(0.9, 0.4, volta(q))[:, None]
        return cima * alto + V3(0, -0.9, -0.55) * (1 - alto)
    def sb(p):
        return 0.15 + 1.5 * altura(p, 0.050, 0.075) * passo(1.0, 0.4, volta(p))
    return camadas(rng, [(1200, 0.0020, 0.010, 0, 5), (1500, 0.0058, 0.0052, 0, 6), (1250, 0.0102, 0.0038, 0, 7)], rumo,
                   lambda p, r: (0.012 + 0.062 * np.maximum(altura(p, 0.052, 0.10), 0.72 * passo(0.95, 0.45, volta(p)))) * (0.8 + 0.35 * r.random(len(p))),
                   filtro=lambda p, c, r: altura(p, 0.045, 0.10) > [0.04 + 0.12 * r.random(len(p)), 0.3, 0.55][c], sobe=sb,
                   seg=7, onda=0.12, freq=0.8, mecha=0.3, rola=0.25) + penugem(rng, 0.062, 0.020, lambda q, n, t: V3(0, 0.9, -0.3))


def franjinha(rng):
    """Curto e liso, penteado para a frente, com franja desfiada na testa."""
    def rumo(q, n, t):
        a = volta(q)[:, None]
        g = np.stack([0.5 * np.sin(q[:, 0] * 45 + 1.0), 0 * q[:, 0], 0 * q[:, 0]], 1)
        frente = V3(0.12, -0.15, 1) + g
        lado = V3(0, -1, 0.10)
        k = passo(1.9, 1.0, a) * np.maximum(altura(q, 0.045, 0.09)[:, None], passo(0.9, 0.5, a))
        tras = V3(0, -1, -0.35)
        return (frente * k + lado * (1 - k)) * passo(2.7, 2.0, a) + tras * passo(2.0, 2.7, a) + V3(0, -0.8, 0) * passo(0.09, 0.06, (q[:, 1] - OLHO[1]))[:, None] * k
    return camadas(rng, [(1150, 0.0024, 0.0105, 0, 5), (1450, 0.0052, 0.0052, 0, 6), (1100, 0.0082, 0.0036, 0, 7)], rumo,
                   lambda p, r: (0.022 + 0.034 * altura(p, 0.02, 0.10)) * (0.75 + 0.45 * r.random(len(p))),
                   testa=0.066, filtro=lambda p, c, r: altura(p, 0.0, 0.08) > [0.05 + 0.15 * r.random(len(p)), 0.25, 0.6][c], sobe=0.25, seg=6, onda=0.15, freq=0.7, mecha=0.4, peso=0.25)


def medio(rng):
    """Médio e ondulado até a orelha, aberto para os lados."""
    def rumo(q, n, t):
        a = volta(q)
        s = _repartido(q)
        frente = passo(1.3, 0.5, a)
        d = np.stack([s * (0.95 + 0.25 * frente), np.full(len(q), -0.55), 0.35 * frente - 0.75 * passo(0.8, 2.0, a)], 1)
        cai = 1 - altura(q, 0.03, 0.11)[:, None]
        return d * (1 - cai) + V3(0, -1, -0.35) * cai + abre_rosto(q, 0.066) * 2.6
    return camadas(rng, [(560, 0.003, 0.018, 0, 4), (420, 0.007, 0.016, 1, 7), (220, 0.011, 0.011, 3, 8)], rumo,
                   lambda p, r: (0.045 + 0.066 * altura(p, -0.03, 0.11)) * (0.75 + 0.45 * r.random(len(p))),
                   testa=0.064, sobe=lambda p: 0.2 + 0.25 * altura(p, -0.03, 0.11), seg=8, peso=0.5, onda=0.34, freq=1.5, mecha=0.6) \
        + penugem(rng, 0.064, 0.02, lambda q, n, t: np.stack([_repartido(q), 0.2 + 0 * q[:, 0], 0 * q[:, 0]], 1))


def cacheado(rng):
    """Cachos curtos e fechados, com volume no topo."""
    rumo = lambda q, n, t: n * 0.9 + V3(0, -0.35, 0.25) + 0.9 * np.stack([np.sin(t * 11 + q[:, 2] * 140), 0 * t + 0 * q[:, 0], np.cos(t * 11 + q[:, 0] * 140)], 1)
    return camadas(rng, [(900, 0.0030, 0.013, 0, 4), (900, 0.0085, 0.011, 1, 7), (700, 0.0150, 0.010, 1, 7)], rumo,
                   lambda p, r: (0.026 + 0.034 * altura(p, 0.03, 0.12)) * (0.7 + 0.6 * r.random(len(p))),
                   testa=0.063, filtro=lambda p, c, r: altura(p, 0.0, 0.08) > [-1, 0.12, 0.45][c], sobe=lambda p: 0.8 + 0.5 * altura(p, 0.0, 0.1),
                   seg=8, onda=1.5, freq=1.9, mecha=1.5, rola=1.2, ponta=0.5)


SOLTA = np.zeros(0)                       # quanto cada fio foge da risca, para os lados se cruzarem


def _repartido(q, lado=0.012):
    """Lado da risca (-1 ou 1), em zigue-zague leve para o couro não aparecer como uma linha reta."""
    j = SOLTA if len(SOLTA) == len(q) else 0
    return np.where(q[:, 0] > lado + 0.002 * np.sin(q[:, 2] * 260) + j, 1.0, -1.0)


def abre_rosto(q, meia):
    """Empurra para o lado o fio que cairia na frente do rosto (meia = meia largura livre)."""
    k = passo(C[2] + 0.02, C[2] + 0.06, q[:, 2]) * passo(OLHO[1] + 0.075, OLHO[1] + 0.045, q[:, 1]) * passo(meia + 0.012, meia - 0.012, np.abs(q[:, 0]))
    return np.stack([_repartido(q) * k, 0 * k, -0.5 * k], 1)


BAIXO = V3(0, OLHO[1] + 0.028, B[cab, 2].min() - 0.010)
ALTO = V3(0, OLHO[1] + 0.112, B[cab, 2].min() + 0.012)


# Fio esticado e colado na cabeça precisa de trechos curtos: com 3,5 cm cada, a reta entre dois pontos passa por dentro do crânio.
PASSOS = 13


def preso(rng, no, testa=0.051):
    """Cabelo puxado até o nó, esticado e rente à cabeça."""
    def rumo(q, n, t):
        # na testa a linha reta até o nó atravessa a cabeça: sem subir primeiro, os fios se abriam e deixavam uma falha no meio
        frente = passo(1.25, 0.35, volta(q)) * passo(0.38, 0.86, n[:, 2])
        d = uni(no - q) + V3(0, 0.05, 0) * (1 - t)
        return d + frente[:, None] * (V3(0, 1.5, 0) - d * V3(0.6, 0, 0))
    out = []
    ORELHA[:] = [-0.012, 0.004]
    for c, (n, folg, lw, c0, c1) in enumerate([(900, 0.0026, 0.012, 0, 4), (360, 0.0044, 0.009, 0, 5)]):
        p, nn = raizes(n, rng, testa=testa, borda=480 - 300 * c)
        arco = np.linalg.norm(no - p, axis=1)
        comp = np.minimum(arco * (1 + 0.385 * (arco / 0.2) ** 2), 0.28) * (0.97 + 0.05 * rng.random(len(p)))
        cam = penteia(p, nn, comp, rumo, rng, PASSOS, lambda t, f=folg: f * min(1, 0.45 + t * 6), sobe=0.05, onda=0.03, mecha=0.06, cola=0.92)
        fim = passo(0.55, 1.0, np.linspace(0, 1, PASSOS + 1))[None, :, None]
        perto = passo(0.10, 0.03, np.linalg.norm(cam[:, -1] - no, axis=1))[:, None, None]
        cam = cam + (no + (cam - no) * 0.25 - cam) * fim * perto
        # na testa a fita nasce estreita e rente: não aparece como tira
        out.append((c, *fitas(cam, lw * (0.8 + 0.4 * rng.random(len(p))) * (0.6 + 0.4 * passo(0.3, 1.2, volta(p))), rng.integers(c0, c1, len(p)), rng, rola=0.04, ponta=0.8), PASSOS + 1))
    return out + penugem(rng, testa + 0.005, 0.022, lambda q, n, t: rumo(q, n, t) + 0.35 * n, n=300)


def elastico(rng, no, r=0.0135):
    """Volta de cabelo que esconde o elástico."""
    N, S = 26, 12
    a = np.linspace(0, 6.6, S)[None] + rng.random((N, 1)) * 6.28
    z = (rng.random((N, 1)) - 0.5) * 0.013
    k = r * (0.9 + 0.3 * rng.random((N, 1)))
    cam = no + np.stack([np.cos(a) * k, np.sin(a) * k, z - 0.004 + 0 * a], 2)
    return [(0, *fitas(cam, np.full(N, 0.007), rng.integers(0, 3, N), rng, rola=0.2, ponta=0.9), S)]


def rabo_de(rng, no, comp0, n=190, sobe=0.0):
    ang, S = rng.random(n) * 6.28, 13
    r = np.sqrt(rng.random(n)) * 0.012
    comp = comp0 * (0.68 + 0.4 * rng.random(n))
    t = np.linspace(0, 1, S)
    abre = 1 + 1.9 * np.sin(np.pi * np.clip(t * 0.8, 0, 1))
    cam = np.zeros((n, S, 3))
    fase = rng.random(n) * 6.28
    for k in range(S):
        sai = 0.050 * passo(0, 0.22, t[k]) - 0.020 * passo(0.35, 1, t[k])
        cam[:, k] = no + V3(0, 0, -sai)
        cam[:, k, 0] += np.cos(ang) * r * abre[k] + np.sin(fase * 0.4 + t[k] * 8) * 0.006 * t[k]
        cam[:, k, 1] += np.sin(ang) * r * (1 - t[k]) + (0.012 + sobe) * np.sin(np.pi * min(t[k] * 4, 1)) - max(t[k] - 0.08, 0) * comp * 1.05
        cam[:, k, 2] += -np.sin(ang) * r * abre[k] * passo(0.0, 0.3, t[k]) + np.cos(fase * 0.4 + t[k] * 7) * 0.005 * t[k]
    c = rng.random(n) < 0.5
    out = []
    for q in (0, 1):
        m = c if q == 0 else ~c
        out.append((q, *fitas(cam[m], 0.014 * (0.7 + 0.5 * rng.random(m.sum())), rng.integers(0, 7, m.sum()), rng, rola=1.5, ponta=0.4), S))
    return out


def rabo(rng):
    """Rabo de cavalo na altura da nuca."""
    return preso(rng, BAIXO) + elastico(rng, BAIXO) + rabo_de(rng, BAIXO, 0.24)


def rabo_alto(rng):
    """Rabo de cavalo alto, o mais comum nas provas."""
    return preso(rng, ALTO) + elastico(rng, ALTO) + rabo_de(rng, ALTO, 0.28, sobe=0.016)


def trancado(rng, no, comp, giros):
    S, por, t = 34, 15, np.linspace(0, 1, 34)
    cam = []
    for m in range(3):
        a = t * 6.28 * giros + m * 2.094
        fino = 1 - 0.45 * t
        for _ in range(por):
            g, r = rng.random() * 6.28, 0.0060 * np.sqrt(rng.random())
            ap = fino * (1 + 0.8 * np.maximum(t - 0.93, 0) / 0.07)
            cam.append(np.stack([no[0] + np.sin(a) * 0.0115 * fino + np.cos(g) * r * ap,
                                 no[1] - comp * t + 0.012 * np.sin(np.pi * np.clip(t * 5, 0, 1)),
                                 no[2] - 0.034 * passo(0, 0.2, t) + 0.018 * passo(0.4, 1, t) + np.sin(2 * a) * 0.0068 * fino + np.sin(g) * r * ap], 1))
    n = len(cam)
    return [(0, *fitas(np.array(cam), 0.0085 * (0.8 + 0.4 * rng.random(n)), rng.integers(0, 3, n), rng, rola=1.5, ponta=0.6), S)]


def tranca(rng):
    """Puxado para trás numa trança só."""
    return preso(rng, BAIXO) + elastico(rng, BAIXO) + trancado(rng, BAIXO, 0.27, 4.2)


def coque(rng, no=None):
    """Coque firme, com as voltas do cabelo aparecendo."""
    no = ALTO if no is None else no
    N, S, R = 150, 16, 0.030
    o = no + V3(0, 0.004, -0.017)
    a = np.linspace(0, 5.2, S)[None] + rng.random((N, 1)) * 6.28
    la = (rng.random((N, 1)) * 2 - 1) * 1.15 + 0.25 * np.sin(a * 1.0 + 2)
    r = R * (0.93 + 0.12 * rng.random((N, 1)))
    x, y, z = np.cos(a) * np.cos(la) * r, np.sin(a) * np.cos(la) * r, np.sin(la) * r * 0.78
    # um terço das voltas atravessa o miolo: todas no mesmo eixo deixavam um furo visto de frente
    vira = np.where(rng.random((N, 1)) < 0.36, 1.25, 0.12) * np.where(rng.random((N, 1)) < 0.5, -1, 1)
    y, z = y * np.cos(vira) - z * np.sin(vira), (y * np.sin(vira) + z * np.cos(vira)) * 0.92
    cam = o + np.stack([x, y, z], 2)
    return preso(rng, no) + [(0, *fitas(cam, 0.012 * (0.8 + 0.4 * rng.random(N)), rng.integers(0, 4, N), rng, rola=0.15, ponta=0.8), S)]


def coque_baixo(rng):
    return coque(rng, BAIXO)


def chanel(rng):
    """Liso até o queixo, repartido de lado."""
    def rumo(q, n, t):
        a = volta(q)
        s = _repartido(q, 0.022)
        d = np.stack([s * (0.4 + 0.7 * passo(0, 0.02, np.abs(q[:, 0] - 0.022))), np.full(len(q), -0.5), -0.5 * passo(0.2, 1.6, a) - 0.12], 1)
        cai = 1 - altura(q, 0.02, 0.105)[:, None]
        return d * (1 - cai) + V3(0, -1, -0.05) * cai + abre_rosto(q, 0.072) * 3
    def comp(p, r):
        alvo = OLHO[1] - 0.112
        return (p[:, 1] - alvo + 0.075 * altura(p, 0.03, 0.12)) * (0.94 + 0.12 * r.random(len(p)))
    return camadas(rng, [(620, 0.0035, 0.017, 0, 3), (460, 0.0075, 0.015, 0, 5), (200, 0.0115, 0.011, 2, 7)], rumo, comp,
                   testa=0.063, sobe=0.2, seg=11, folga=4, peso=1.3, onda=0.05, freq=1.2, mecha=0.10, rola=0.2, ponta=0.75) \
        + penugem(rng, 0.063, 0.024, lambda q, n, t: np.stack([_repartido(q, 0.022), 0.1 + 0 * q[:, 0], -0.2 + 0 * q[:, 0]], 1))


def longo(rng):
    """Comprido e ondulado, caindo por trás dos ombros."""
    def rumo(q, n, t):
        s = _repartido(q, 0.010)
        a = volta(q)
        d = np.stack([s * (0.35 + 0.65 * passo(0, 0.02, np.abs(q[:, 0] - 0.010))), np.full(len(q), -0.45), -0.55 * passo(0.2, 1.4, a) - 0.25], 1)
        cai = 1 - altura(q, 0.02, 0.105)[:, None]
        tras = (0.55 * passo(OLHO[1] + 0.05, OLHO[1] - 0.10, q[:, 1]) * passo(C[2] - 0.075, C[2] + 0.03, q[:, 2]))[:, None]
        return d * (1 - cai) + (V3(0, -1, 0) + tras * V3(0, 0, -1)) * cai + abre_rosto(q, 0.076) * 3
    return camadas(rng, [(460, 0.003, 0.020, 0, 4), (330, 0.007, 0.018, 1, 7), (130, 0.011, 0.012, 4, 8)], rumo,
                   lambda p, r: (0.25 + 0.12 * altura(p, -0.06, 0.11)) * (0.82 + 0.25 * r.random(len(p))),
                   sobe=0.22, seg=13, folga=5, peso=1.6, onda=0.24, freq=2.6, mecha=0.16, rola=0.3, ponta=0.5) \
        + penugem(rng, 0.062, 0.024, lambda q, n, t: np.stack([_repartido(q), 0.1 + 0 * q[:, 0], -0.2 + 0 * q[:, 0]], 1))


def nago(rng):
    """Tranças nagô rentes ao couro, da testa até a nuca, com as pontas soltas."""
    out, S = [], 30
    for f in np.linspace(-1.42, 1.42, 17):
        # plano de cada carreira, girado em volta do eixo que vai da testa até a nuca
        dirs = np.linspace(0.30, 2.62, S)
        eixo = np.stack([np.sin(f) * np.sin(dirs), np.cos(f) * np.sin(dirs), np.cos(dirs)], 1)
        q = C + eixo * 0.11
        for _ in range(14):
            _, i = KD.query(q)
            fora = ((q - SP[i]) * SN[i]).sum(1)
            q = q - eixo * (fora / np.maximum((eixo * SN[i]).sum(1), 0.3))[:, None]
        m = (q[:, 1] > linha(q, 0.062, -0.060)) & (q[:, 1] > OLHO[1] - 0.06)
        q = q[m]
        if len(q) < 6:
            continue
        passo_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
        ts = np.linspace(0, passo_[-1], 34)
        q = np.stack([np.interp(ts, passo_, q[:, k]) for k in range(3)], 1)
        _, i = KD.query(q)
        n = SN[i]
        # ponta solta depois da nuca
        cauda = q[-1] + np.cumsum(np.tile(V3(0, -0.0085, -0.0012), (10, 1)), 0)
        n = np.r_[n, np.tile(n[-1], (10, 1))]
        q = np.r_[q, cauda]
        tg = uni(np.gradient(q, axis=0))
        lado = uni(np.cross(tg, n))
        L = np.linspace(0, 1, len(q))
        cam = []
        for g in range(3):
            a = L * len(q) * 0.62 * 1.5 + g * 2.094
            fino = np.minimum(1, 0.45 + L * 6) * (1 - 0.35 * passo(0.75, 1, L))
            base = q + n * 0.0034 + lado * (np.sin(a) * 0.0032 * fino)[:, None] + n * (np.sin(2 * a) * 0.0018 * fino)[:, None]
            for h in range(4):
                b = h / 4 * 6.28 + 0.4
                cam.append(base + (lado * np.cos(b) + n * np.sin(b)) * 0.0019 * fino[:, None])
        out.append((0, *fitas(np.array(cam), np.full(12, 0.0046), rng.integers(0, 3, 12), rng, rola=1.2, ponta=0.6), len(q)))
    return out


ESTILOS = {f.__name__: f for f in (curto, social, escovado, franjinha, medio, cacheado, rabo, rabo_alto, tranca, coque, coque_baixo, chanel, longo, nago)}


# ------------------------------------------------------------------ prende na malha e grava

def prende(P):
    """Cada ponto vira três vértices da cabeça com pesos mais um deslocamento, na escala da cabeça de referência."""
    tr = TRI[(B[TRI][:, :, 1].min(1) > OLHO[1] - 0.09) & (orelha[TRI].max(1) < 0.05)]
    tr = tr[((np.cross(B[tr[:, 1]] - B[tr[:, 0]], B[tr[:, 2]] - B[tr[:, 0]])) * (B[tr].mean(1) - C)).sum(1) > 0]
    _, i = cKDTree(B[tr].mean(1)).query(P)
    t = tr[i]
    a, b, c = B[t[:, 0]], B[t[:, 1]], B[t[:, 2]]
    v0, v1, v2 = b - a, c - a, P - a
    d00, d01, d11, d20, d21 = [(x * y).sum(1) for x, y in ((v0, v0), (v0, v1), (v1, v1), (v2, v0), (v2, v1))]
    den = np.maximum(d00 * d11 - d01 * d01, 1e-14)
    v, w = np.clip((d11 * d20 - d01 * d21) / den, 0, 1), np.clip((d00 * d21 - d01 * d20) / den, 0, 1)
    s = np.maximum(v + w, 1)
    v, w = v / s, w / s
    u = 1 - v - w
    return t, np.stack([u, v, w], 1), P - (a * u[:, None] + b * v[:, None] + c * w[:, None])


def grava():
    blob, ind = bytearray(), {}
    velho = json.load(open(D + "cabelos.json")) if SO and os.path.exists(D + "cabelos.json") else {"penteados": {}}
    antes = open(D + "cabelos.bin", "rb").read() if velho["penteados"] else b""

    def poe(x):
        o = len(blob)
        blob.extend(x)
        return [o, len(x)]

    for nome, f in ESTILOS.items():
        if SO and nome not in SO and nome in velho["penteados"]:
            v = velho["penteados"][nome]
            ind[nome] = {k: poe(antes[x[0]:x[0] + x[1]]) if isinstance(x, list) else x for k, x in v.items()}
            continue
        rng = np.random.default_rng(11)
        P, U, M, tudo, meio, longe, o = [], [], [], [], [], [], 0
        ORELHA[:] = [0.0, 0.012]
        for c, p, u, t, S in f(rng):
            n = len(p) // (S * 2)
            fio = np.repeat(rng.random(n), S * 2)
            ao = np.tile(np.repeat(np.linspace(0, 1, S), 2), n)
            fora = ((p - SP[KD.query(p)[1]]) * SN[KD.query(p)[1]]).sum(1)
            P.append(p), U.append(u), M.append(np.stack([fio, ao, np.clip(fora / 0.014, 0, 1)], 1))
            tudo.append(t + o)
            if c == 0:
                # de longe só a camada de baixo; mais longe ainda, com metade dos passos
                meio.append(t + o)
                s = np.r_[np.arange(0, S - 1, 2), S - 1]
                q = np.arange(n)[:, None] * S * 2 + s[None] * 2
                a, b = q[:, :-1].ravel(), q[:, 1:].ravel()
                longe.append(np.stack([a, a + 1, b + 1, a, b + 1, b], 1).ravel() + o)
            o += len(p)
        P, U, M = np.concatenate(P), np.concatenate(U), np.concatenate(M)
        t, w, off = prende(P)
        ind[nome] = {"n": len(P), "ref": poe(t.astype("<i4").tobytes()), "peso": poe(w.astype("<f4").tobytes()), "desl": poe(off.astype("<f4").tobytes()),
                     "uv": poe(U.astype("<f4").tobytes()), "fio": poe(M.astype("<f4").tobytes()),
                     **{k: poe(np.concatenate(x).astype("<i4").tobytes()) for k, x in (("tri", tudo), ("meio", meio), ("longe", longe))}}
        print(nome, len(P), "vértices", len(np.concatenate(tudo)) // 3, len(np.concatenate(meio)) // 3, len(np.concatenate(longe)) // 3, "triângulos")
    # tamanho da cabeça de referência: na de cada atleta o deslocamento cresce ou encolhe junto
    esc = {"altura": float(B[usa][:, 1].max() - B[usa][:, 1].min())}
    open(D + "cabelos.bin", "wb").write(blob)
    json.dump({"penteados": ind, **esc}, open(D + "cabelos.json", "w"), separators=(",", ":"))


if __name__ == "__main__":
    grava()
