#!/usr/bin/env python3
"""Cabelos dos surfistas, penteados fio a fio no Blender (módulo bpy, `pip install bpy scipy`).

Cada penteado nasce de guias que saem do couro cabeludo da malha base, seguem uma direção de
penteado, desviam da pele e viram fitas. O Blender desenha a textura das fitas (fios de verdade, em
curvas) e guarda a cena em .blend quando se pede `--blend=PASTA`. As fitas são presas à malha base no
mesmo formato dos cartões do MakeHuman, então acompanham o rosto e o corpo de cada atleta.

Uso: python tools/humanos/cabelo_blender.py [--so=surf_curto,surf_medio] [--sem-textura] [--blend=/tmp]
Depois: python3 tools/humanos/fisica_cabelo.py   (dados do vento)
"""
import json
import os
import sys

import bpy
import numpy as np
from scipy.spatial import cKDTree

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/humanos/makehuman/")
ARG = dict((a[2:].split("=", 1) + [""])[:2] for a in sys.argv[1:] if a.startswith("--"))
COL = 8                                   # colunas da textura: 0-3 cheias, 4-6 ralas, 7 fios soltos

malha = json.load(open(D + "malha.json"))
B = np.fromfile(D + "base.bin", np.float32).reshape(-1, 3).astype(float)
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


def linha(p, testa, nuca):
    """Altura da raiz do cabelo pelo ângulo: testa com entradas, costeleta, atrás da orelha e nuca."""
    a = np.abs(azim(p))
    y = OLHO[1] + testa + 0.006 * np.exp(-((a - 0.62) / 0.16) ** 2)
    y = y + (OLHO[1] + 0.012 - y) * passo(0.85, 1.2, a)
    y = y + (OLHO[1] + 0.020 - y) * passo(1.3, 1.55, a)
    return y + (OLHO[1] + nuca - y) * passo(1.75, 2.5, a)


def raizes(n, rng, testa=0.062, nuca=-0.070):
    m = B[TRI].mean(1)
    ok = (m[:, 1] > linha(m, testa, nuca)) & (orelha[TRI].max(1) < 0.05) & (m[:, 1] > OLHO[1] - 0.1)
    ok &= (fn * (m - C)).sum(1) > 0
    return amostra(TRI[ok], n, rng)


def penteia(p, n, comp, rumo, rng, seg, folga, sobe=0.3, peso=0.0, onda=0.0, freq=2.2, mecha=0.35):
    """Anda da raiz até a ponta. rumo(p, n, t) dá a direção; folga(t) a distância mínima da pele."""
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
        falta = np.where(dist < 0.05, falta, 0)
        q = q + SN[i] * falta[:, None]
        cam.append(q.copy())
    cam = np.stack(cam, 1)
    for _ in range(2):                     # alisa o caminho
        cam[:, 1:-1] = cam[:, 1:-1] * 0.5 + (cam[:, :-2] + cam[:, 2:]) * 0.25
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
    u0 = (col + 0.03) / COL
    u1 = (col + 0.97) / COL
    vira = rng.random(N) < 0.5
    ua, ub = np.where(vira, u1, u0), np.where(vira, u0, u1)
    U = np.zeros((N, S, 2, 2))
    U[:, :, 0, 0], U[:, :, 1, 0] = ua[:, None], ub[:, None]
    U[:, :, :, 1] = (0.01 + 0.98 * t)[None, :, None]
    T = []
    for k in range(N):
        o = k * S * 2
        for s in range(S - 1):
            q = o + s * 2
            T += [q, q + 1, q + 3, q, q + 3, q + 2]
    return P, U.reshape(-1, 2), np.array(T)


def junta(*pecas):
    P, U, T, o = [], [], [], 0
    for p, u, t in pecas:
        P.append(p), U.append(u), T.append(t + o)
        o += len(p)
    return np.concatenate(P), np.concatenate(U), np.concatenate(T)


# ------------------------------------------------------------------ penteados

def surf_curto(rng):
    """Curto de surfista: lados baixos, topo texturizado jogado para a frente e um pouco de lado."""
    def rumo(q, n, t):
        a = np.abs(azim(q))[:, None]
        alto = passo(OLHO[1] + 0.065, OLHO[1] + 0.115, q[:, 1])[:, None]
        cima = np.array([0.42, 0.05, 1.0]) * passo(2.6, 1.9, a) + np.array([0.1, -0.6, -0.9]) * passo(1.9, 2.6, a)
        baixo = np.array([0, -1.0, 0.0]) + np.array([0, 0, -0.45]) * passo(2.4, 1.2, a)
        return cima * alto + baixo * (1 - alto)
    out = []
    for n, folg, lw, cols in [(520, 0.0022, 0.013, 4), (430, 0.0065, 0.012, 7), (210, 0.0105, 0.009, 7)]:
        p, nn = raizes(n, rng)
        alto = passo(OLHO[1] + 0.045, OLHO[1] + 0.12, p[:, 1])
        if folg > 0.005:
            m = alto > (0.25 if folg < 0.01 else 0.6)
            p, nn, alto = p[m], nn[m], alto[m]
        else:
            m = p[:, 1] > OLHO[1] + 0.014 + 0.012 * rng.random(len(p))      # daí para baixo é máquina: só a raiz pintada
            p, nn, alto = p[m], nn[m], alto[m]
        comp = (0.017 + 0.034 * alto) * (0.75 + 0.5 * rng.random(len(p)))
        cam = penteia(p, nn, comp, rumo, rng, 5, lambda t, f=folg: f * min(1, 0.3 + t * 1.4), sobe=0.25 + 0.75 * alto, onda=0.25, freq=0.8, mecha=0.9)
        out.append(fitas(cam, lw * (0.7 + 0.5 * alto) * (0.8 + 0.4 * rng.random(len(p))), np.where(alto < 0.35, rng.integers(5, 7, len(p)), rng.integers(0 if folg < 0.005 else 1, cols, len(p))), rng, rola=0.45, ponta=0.35))
    return junta(*out)


SOLTA = np.zeros(0)                       # quanto cada fio foge da risca, para os lados se cruzarem


def _repartido(q, lado=0.012):
    """Lado da risca (-1 ou 1), em zigue-zague leve para o couro não aparecer como uma linha reta."""
    j = SOLTA if len(SOLTA) == len(q) else 0
    return np.where(q[:, 0] > lado + 0.002 * np.sin(q[:, 2] * 260) + j, 1.0, -1.0)


def abre_rosto(q, meia):
    """Empurra para o lado o fio que cairia na frente do rosto (meia = meia largura livre)."""
    k = passo(C[2] + 0.02, C[2] + 0.06, q[:, 2]) * passo(OLHO[1] + 0.075, OLHO[1] + 0.045, q[:, 1]) * passo(meia + 0.012, meia - 0.012, np.abs(q[:, 0]))
    return np.stack([_repartido(q) * k, 0 * k, -0.5 * k], 1)


def surf_medio(rng):
    """Médio e solto, queimado de sol: ondas largas até a orelha, franja aberta para os lados."""
    def rumo(q, n, t):
        a = np.abs(azim(q))
        s = _repartido(q)
        frente = passo(1.3, 0.5, a)
        d = np.stack([s * (0.95 + 0.25 * frente), np.full(len(q), -0.55), 0.55 * frente - 0.55 * passo(1.0, 2.2, a)], 1)
        cai = passo(OLHO[1] + 0.11, OLHO[1] + 0.03, q[:, 1])[:, None]
        return d * (1 - cai) + np.array([0, -1.0, -0.22]) * cai + abre_rosto(q, 0.060) * 2.2
    out = []
    for n, folg, lw, c0, c1 in [(360, 0.003, 0.019, 0, 4), (270, 0.007, 0.017, 1, 7), (120, 0.011, 0.012, 3, 8)]:
        p, nn = raizes(n, rng, testa=0.064)
        alto = passo(OLHO[1] - 0.03, OLHO[1] + 0.11, p[:, 1])
        comp = (0.050 + 0.075 * alto) * (0.75 + 0.45 * rng.random(len(p)))
        cam = penteia(p, nn, comp, rumo, rng, 7, lambda t, f=folg: f * min(1, 0.25 + t * 2), sobe=0.22 + 0.25 * alto, peso=0.55, onda=0.38, freq=1.5, mecha=0.8)
        out.append(fitas(cam, lw * (0.8 + 0.4 * rng.random(len(p))), rng.integers(c0, c1, len(p)), rng, rola=0.35, ponta=0.4))
    return junta(*out)


NO = np.array([0.0, OLHO[1] + 0.028, B[cab, 2].min() - 0.014])


def _tranca(rng):
    """Três mechas que se cruzam, afinando até a ponta solta."""
    S, por = 26, 13
    t = np.linspace(0, 1, S)
    cam = []
    for m in range(3):
        a = t * 6.28 * 3.6 + m * 2.094
        fino = 1 - 0.45 * t
        x = np.sin(a) * 0.0125 * fino
        z = np.sin(2 * a) * 0.0070 * fino
        for _ in range(por):
            g, r = rng.random() * 6.28, 0.0065 * np.sqrt(rng.random())
            aperta = fino * (1 + 0.5 * np.maximum(t - 0.93, 0) / 0.07)
            cam.append(np.stack([NO[0] + x + np.cos(g) * r * aperta, NO[1] - 0.26 * t + 0.008 * np.sin(np.pi * np.clip(t * 5, 0, 1)),
                                 NO[2] - 0.030 * passo(0, 0.2, t) + 0.022 * passo(0.4, 1, t) + z + np.sin(g) * r * aperta], 1))
    n = len(cam)
    return fitas(np.array(cam), 0.0095 * (0.8 + 0.4 * rng.random(n)), rng.integers(0, 4, n), rng, rola=1.5, ponta=0.6)


def surf_tranca(rng):
    """Trança de treino: puxada para trás e presa na nuca."""
    return surf_rabo(rng, True)


def surf_rabo(rng, tranca=False):
    """Preso num rabo de cavalo solto: penteado para trás, com volume, fios escapando na testa."""
    def rumo(q, n, t):
        return uni(NO - q) + np.array([0, 0.25, 0]) * passo(0.0, 0.6, np.array([1 - t]))[0]
    out = []
    for n, folg, lw, c0, c1 in [(400, 0.0035, 0.018, 0, 4), (240, 0.0075, 0.016, 1, 7)]:
        p, nn = raizes(n, rng, testa=0.060)
        # comprimento pela volta da cabeça até o nó
        arco = np.linalg.norm(NO - p, axis=1)
        comp = np.minimum(arco * (1.0 + 1.1 * (arco / 0.2) ** 2 * 0.35), 0.27) * (0.93 + 0.1 * rng.random(len(p)))
        cam = penteia(p, nn, comp, rumo, rng, 8, lambda t, f=folg: f * min(1, 0.2 + t * 3), sobe=0.12, onda=0.05, mecha=0.12)
        fim = passo(0.55, 1.0, np.linspace(0, 1, 9))[None, :, None]
        perto = passo(0.10, 0.03, np.linalg.norm(cam[:, -1] - NO, axis=1))[:, None, None]
        cam = cam + (NO + (cam - NO) * 0.25 - cam) * fim * perto
        out.append(fitas(cam, lw * (0.8 + 0.4 * rng.random(len(p))), rng.integers(c0, c1, len(p)), rng, rola=0.05, ponta=0.8))
    if tranca:
        out.append(_tranca(rng))
    else:
        # o rabo
        n = 110
        ang = rng.random(n) * 6.28
        r = np.sqrt(rng.random(n)) * 0.013
        p = NO + np.stack([np.cos(ang) * r, np.sin(ang) * r, rng.random(n) * 0.006], 1)
        comp = 0.27 * (0.7 + 0.4 * rng.random(n))
        S = 10
        t = np.linspace(0, 1, S)
        abre = 1 + 1.6 * np.sin(np.pi * np.clip(t * 0.85, 0, 1))
        eixo = np.stack([0 * t, 0.012 * np.sin(np.pi * np.clip(t * 4, 0, 1)) - passo(0.04, 1.0, t) * 0.0 - np.maximum(t - 0.06, 0) * 1.0, -0.042 * passo(0, 0.25, t) + 0.03 * passo(0.4, 1, t)], 1)
        cam = np.zeros((n, S, 3))
        fase = rng.random(n) * 6.28
        for k in range(S):
            c = eixo[k] * np.array([1, 1, 1])
            cam[:, k] = NO + np.array([c[0], 0, c[2]]) + (p - NO) * abre[k] * np.array([1, 0.6 * (1 - t[k]), 1])
            cam[:, k, 1] += eixo[k, 1] * comp / 1.0
            cam[:, k, 0] += np.sin(fase * 0.35 + t[k] * 9) * 0.007 * t[k]
            cam[:, k, 2] += np.cos(fase * 0.35 + t[k] * 8) * 0.005 * t[k] - np.sin(ang) * r * 0.8
        out.append(fitas(cam, 0.016 * (0.8 + 0.5 * rng.random(n)), rng.integers(0, 7, n), rng, rola=1.5, ponta=0.4))
    # fios que escapam na testa e nas têmporas
    p, nn = raizes(420, rng, testa=0.060)
    a = np.abs(azim(p))
    m = (p[:, 1] < linha(p, 0.060, -0.07) + 0.012) & (a < 1.25)
    p, nn = p[m], nn[m]
    s = np.sign(p[:, 0] + 1e-6)[:, None]
    cam = penteia(p, nn, 0.035 + 0.055 * rng.random(len(p)), lambda q, n, t: np.array([0, -0.7, -0.5]) + s * np.array([0.9, 0, 0]), rng, 7,
                  lambda t: 0.003 + 0.006 * t, sobe=0.7, peso=0.4, onda=0.3, freq=0.9, mecha=0.7)
    out.append(fitas(cam, 0.006 + 0.004 * rng.random(len(p)), np.full(len(p), 7), rng, rola=0.4, ponta=0.5))
    return junta(*out)


def surf_longo(rng):
    """Comprido e ondulado de praia, repartido quase no meio, caindo por trás dos ombros."""
    def rumo(q, n, t):
        s = _repartido(q, 0.010)
        a = np.abs(azim(q))
        d = np.stack([s * (0.35 + 0.65 * passo(0.0, 0.02, np.abs(q[:, 0] - 0.010))), np.full(len(q), -0.45), -0.55 * passo(0.2, 1.4, a) - 0.25], 1)
        cai = passo(OLHO[1] + 0.105, OLHO[1] + 0.02, q[:, 1])[:, None]
        tras = (0.55 * passo(OLHO[1] + 0.05, OLHO[1] - 0.10, q[:, 1]) * passo(C[2] - 0.075, C[2] + 0.03, q[:, 2]))[:, None]
        return d * (1 - cai) + (np.array([0, -1.0, 0]) + tras * np.array([0, 0, -1.0])) * cai + abre_rosto(q, 0.076) * 3.0
    out = []
    for n, folg, lw, c0, c1 in [(300, 0.003, 0.022, 0, 4), (210, 0.007, 0.020, 1, 7), (80, 0.011, 0.013, 4, 8)]:
        p, nn = raizes(n, rng, testa=0.062)
        alto = passo(OLHO[1] - 0.06, OLHO[1] + 0.11, p[:, 1])
        comp = (0.26 + 0.13 * alto) * (0.82 + 0.25 * rng.random(len(p)))
        cam = penteia(p, nn, comp, rumo, rng, 13, lambda t, f=folg: f * min(1, 0.25 + t * 5) + 0.004 * t, sobe=0.22, peso=1.6, onda=0.24, freq=2.6, mecha=0.16)
        out.append(fitas(cam, lw * (0.8 + 0.4 * rng.random(len(p))), rng.integers(c0, c1, len(p)), rng, rola=0.3, ponta=0.5))
    return junta(*out)


ESTILOS = {"surf_curto": surf_curto, "surf_medio": surf_medio, "surf_rabo": surf_rabo, "surf_tranca": surf_tranca, "surf_longo": surf_longo}


# ------------------------------------------------------------------ prende na malha base

def prende(P, U, T, escala):
    """Cada vértice vira três vértices da cabeça com pesos mais um deslocamento (formato .mhclo)."""
    # só a cabeça: o cabelo comprido não estica junto com o ombro
    tr = TRI[(B[TRI][:, :, 1].min(1) > OLHO[1] - 0.09) & (orelha[TRI].max(1) < 0.05)]
    tr = tr[((np.cross(B[tr[:, 1]] - B[tr[:, 0]], B[tr[:, 2]] - B[tr[:, 0]])) * (B[tr].mean(1) - C)).sum(1) > 0]
    _, i = cKDTree(B[tr].mean(1)).query(P)
    t = tr[i]
    a, b, c = B[t[:, 0]], B[t[:, 1]], B[t[:, 2]]
    v0, v1, v2 = b - a, c - a, P - a
    d00, d01, d11 = (v0 * v0).sum(1), (v0 * v1).sum(1), (v1 * v1).sum(1)
    d20, d21 = (v2 * v0).sum(1), (v2 * v1).sum(1)
    den = np.maximum(d00 * d11 - d01 * d01, 1e-14)
    v = np.clip((d11 * d20 - d01 * d21) / den, 0, 1)
    w = np.clip((d00 * d21 - d01 * d20) / den, 0, 1)
    s = np.maximum(v + w, 1)
    v, w = v / s, w / s
    u = 1 - v - w
    s = np.ones(3)
    for k, ax in enumerate("xyz"):
        if ax in escala:
            e = escala[ax]
            s[k] = abs(B[int(e[0]), k] - B[int(e[1]), k]) / max(float(e[2]), 1e-5)
    off = (P - (a * u[:, None] + b * v[:, None] + c * w[:, None])) / s
    refs = []
    for k in range(len(P)):
        refs += [int(x) for x in t[k]] + [round(float(x), 4) for x in (u[k], v[k], w[k])] + [round(float(x), 6) for x in off[k]]
    return {"refs": refs, "escala": escala, "pv": list(range(len(P))), "uv": [round(float(x), 5) for x in U.ravel()],
            "tri": [int(x) for x in T], "parte": [0] * len(P)}


# ------------------------------------------------------------------ Blender: textura e cena

def cena_limpa():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    return bpy.context.scene


def textura(saida):
    """Oito colunas de fios desenhados em curvas; raiz em cima. Cinza de média 160 com transparência."""
    sc = cena_limpa()
    rng = np.random.default_rng(7)
    mats = []
    for k in range(12):
        m = bpy.data.materials.new(f"fio{k}")
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        e = nt.nodes.new("ShaderNodeEmission")
        g = 0.17 + 0.36 * (k / 11)
        e.inputs[0].default_value = (g, g, g, 1)
        o = nt.nodes.new("ShaderNodeOutputMaterial")
        nt.links.new(e.outputs[0], o.inputs[0])
        mats.append(m)
    cd = bpy.data.curves.new("fios", "CURVE")
    cd.dimensions = "3D"
    cd.bevel_depth = 1.0
    cd.bevel_resolution = 0
    cd.resolution_u = 6
    for m in mats:
        cd.materials.append(m)
    lc = 1.0 / COL
    for c in range(COL):
        n = [170, 160, 150, 140, 85, 70, 55, 13][c]
        tufos = rng.random((max(3, 9 - c), 2))
        for f in range(n):
            x0 = rng.random()
            tf = tufos[int(rng.integers(len(tufos)))]
            alvo = 0.12 + 0.76 * tf[0]
            fecha = (0.15 + 0.55 * rng.random()) * (0.5 if c < 2 else 1.0)
            fim = min(1.0, (0.62 + 0.38 * tf[1]) * (0.75 + 0.35 * rng.random())) if c else 0.8 + 0.2 * rng.random()
            ini = rng.random() * (0.07 if rng.random() < 0.8 else 0.25)       # raiz desencontrada, sem corte reto
            am, fa = 0.018 * rng.random(), rng.random() * 6.28
            sp = cd.splines.new("NURBS")
            sp.points.add(7)
            sp.use_endpoint_u = True
            sp.order_u = 4
            z = -rng.random()
            for k in range(8):
                t = k / 7
                x = x0 + (alvo - x0) * fecha * t ** 1.7 + am * np.sin(fa + t * 5)
                x = np.clip(x, 0.02, 0.98)
                y = 1 - (ini + (fim - ini) * t)
                sp.points[k].co = ((c + x) * lc, y, z, 1)
                sp.points[k].radius = (0.00075 + 0.00050 * rng.random()) * (1.0 - 0.75 * t ** 2.2) * (0.75 if c == 7 else 1.0)
            # fio de trás mais escuro
            sp.material_index = int(np.clip((1 + z) * 7 + rng.random() * 5, 0, 11))
    ob = bpy.data.objects.new("fios", cd)
    sc.collection.objects.link(ob)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.0
    cam.location = (0.5, 0.5, 2)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = False
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = 1024
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.filepath = saida
    bpy.ops.render.render(write_still=True)
    # espalha o cinza por baixo do transparente, para a borda dos fios não escurecer
    im = bpy.data.images.load(saida)
    a = np.array(im.pixels[:], np.float32).reshape(1024, 1024, 4)
    g, al = a[..., 0], a[..., 3]
    num, den = g * al, al.copy()
    for _ in range(5):
        for ax in (0, 1):
            for d in (1, -1):
                num = num + np.roll(num, d, ax) * 0.4
                den = den + np.roll(den, d, ax) * 0.4
    cheio = num / np.maximum(den, 1e-5)
    g = np.where(al > 0.9, g, g * al + cheio * (1 - al))
    a[..., 0] = a[..., 1] = a[..., 2] = np.where(den > 1e-4, g, 0.63)
    im.pixels[:] = a.ravel()
    im.save()


def guarda_blend(nome, P, U, T, pasta):
    cena_limpa()
    me = bpy.data.meshes.new(nome)
    me.from_pydata([(x, -z, y) for x, y, z in P], [], T.reshape(-1, 3).tolist())
    uv = me.uv_layers.new(name="UVMap")
    for l in me.loops:
        uv.data[l.index].uv = (U[l.vertex_index][0], 1 - U[l.vertex_index][1])
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(nome, me))
    mc = bpy.data.meshes.new("corpo")
    mc.from_pydata([(x, -z, y) for x, y, z in B], [], TRI.tolist())
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("corpo", mc))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.abspath(pasta), nome + ".blend"))


if __name__ == "__main__":
    cart = json.load(open(D + "cartoes.json"))
    dest = cart.get("cartoes", cart)
    esc = dest["short04"]["escala"]
    quais = ARG["so"].split(",") if ARG.get("so") else list(ESTILOS)
    if "sem-textura" not in ARG:
        textura(D + "cartao_surf.png")
    for nome in quais:
        P, U, T = ESTILOS[nome](np.random.default_rng(11))
        dest[nome] = prende(P, U, T, esc)
        print(nome, len(P), "vertices", len(T) // 3, "triangulos")
        if ARG.get("blend"):
            guarda_blend(nome, P, U, T, ARG["blend"])
    json.dump(cart, open(D + "cartoes.json", "w"), separators=(",", ":"))
