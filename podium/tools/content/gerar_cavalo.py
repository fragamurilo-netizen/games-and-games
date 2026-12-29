#!/usr/bin/env python3
"""Esculpe o cavalo do hipismo (forma própria, sem material de terceiros) e grava assets/animais/cavalo.bin.

Corpo: cones e esferas somados com transição suave (campo de distância), virados em malha por surface nets.
Mede 1,66 m na cernelha, olha para +Z e descansa em pé. Os ossos ficam em BONES; scripts/athlete/horse.gd usa os mesmos.
Uso: python3 tools/content/gerar_cavalo.py
"""
import json
import os
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "animais")
H = 0.0125

# nome, pai, posição, ponta (para os pesos), raio de influência
BONES = [
    ("garupa", -1, (0, 1.36, -0.50), (0, 1.32, -0.84), 0.30),
    ("lombo", 0, (0, 1.36, -0.12), (0, 1.36, -0.46), 0.33),
    ("peito", 1, (0, 1.34, 0.34), (0, 1.32, -0.06), 0.34),
    ("pescoco1", 2, (0, 1.40, 0.60), (0, 1.66, 0.93), 0.21),
    ("pescoco2", 3, (0, 1.66, 0.93), (0, 1.92, 1.16), 0.15),
    ("cabeca", 4, (0, 1.94, 1.20), (0, 1.48, 1.56), 0.11),
]
for s, x in (("e", 1), ("d", -1)):
    BONES += [
        ("braco_" + s, 2, (0.15 * x, 1.32, 0.52), (0.17 * x, 1.00, 0.50), 0.13),
        ("antebraco_" + s, None, (0.165 * x, 0.96, 0.50), (0.155 * x, 0.54, 0.54), 0.075),
        ("canela_f_" + s, None, (0.155 * x, 0.52, 0.54), (0.155 * x, 0.24, 0.54), 0.045),
        ("casco_f_" + s, None, (0.155 * x, 0.22, 0.54), (0.155 * x, 0.02, 0.62), 0.05)]
for s, x in (("e", 1), ("d", -1)):
    BONES += [
        ("coxa_" + s, 0, (0.13 * x, 1.24, -0.58), (0.19 * x, 1.00, -0.43), 0.19),
        ("perna_" + s, None, (0.19 * x, 0.98, -0.42), (0.155 * x, 0.60, -0.77), 0.09),
        ("canela_t_" + s, None, (0.155 * x, 0.57, -0.79), (0.155 * x, 0.24, -0.77), 0.05),
        ("casco_t_" + s, None, (0.155 * x, 0.22, -0.77), (0.155 * x, 0.02, -0.69), 0.05)]
BONES += [("cauda1", 0, (0, 1.44, -0.90), (0, 1.22, -1.03), 0.06), ("cauda2", None, (0, 1.20, -1.04), (0, 0.86, -1.07), 0.08), ("cauda3", None, (0, 0.84, -1.07), (0, 0.42, -1.04), 0.09)]
BONES = [(n, i - 1 if p is None else p, a, b, r) for i, (n, p, a, b, r) in enumerate(BONES)]


def cone(P, a, b, ra, rb, sx=1.0):
    q = P.copy()
    q[..., 0] = (q[..., 0] - a[0]) / sx + a[0]
    a, b = np.array(a, np.float32), np.array(b, np.float32)
    ba = b - a
    h = np.clip(((q - a) @ ba) / max(float(ba @ ba), 1e-9), 0, 1)
    d = np.linalg.norm(q - a - h[..., None] * ba, axis=-1) - (ra + (rb - ra) * h)
    return d * min(1.0, sx + 0.15)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def field(P):
    c = lambda *a, **k: cone(P, *a, **k)
    d = c((0, 1.265, 0.40), (0, 1.240, 0.00), 0.365, 0.330, sx=0.80)
    d = smin(d, c((0, 1.240, 0.00), (0, 1.300, -0.42), 0.330, 0.290, sx=0.88), 0.06)
    d = smin(d, c((0, 1.365, -0.46), (0, 1.325, -0.76), 0.265, 0.215, sx=0.98), 0.12)
    d = smin(d, c((0, 1.575, 0.44), (0, 1.530, 0.14), 0.085, 0.075, sx=0.75), 0.13)         # cernelha
    d = smin(d, c((0, 1.24, 0.60), (0, 1.12, 0.64), 0.215, 0.165, sx=0.95), 0.12)           # peitoral
    # pescoço de cavalo de esporte: crista arqueada, garganta fina
    n = c((0, 1.375, 0.62), (0, 1.62, 0.87), 0.262, 0.190, sx=0.58)
    n = smin(n, c((0, 1.62, 0.87), (0, 1.885, 1.115), 0.190, 0.128, sx=0.56), 0.05)
    n = smin(n, c((0, 1.64, 0.62), (0, 1.86, 0.92), 0.075, 0.072, sx=0.55), 0.13)
    n = smin(n, c((0, 1.86, 0.92), (0, 2.005, 1.150), 0.072, 0.055, sx=0.60), 0.10)
    d = smin(d, n, 0.11)
    # cabeça
    k = c((0, 1.920, 1.225), (0, 1.665, 1.440), 0.108, 0.082, sx=0.84)
    k = smin(k, c((0, 1.665, 1.440), (0, 1.520, 1.545), 0.080, 0.062, sx=0.80), 0.05)
    k = smin(k, c((0, 1.500, 1.548), (0, 1.472, 1.545), 0.064, 0.050, sx=0.95), 0.04)
    for x in (1, -1):
        k = smin(k, c((0.036 * x, 1.800, 1.245), (0.030 * x, 1.690, 1.335), 0.092, 0.056, sx=0.62), 0.045)   # ganacha
        k = smin(k, c((0.066 * x, 1.862, 1.352), (0.060 * x, 1.835, 1.372), 0.030, 0.026), 0.035)            # arcada do olho
        k = smin(k, c((0.030 * x, 1.522, 1.592), (0.034 * x, 1.500, 1.590), 0.026, 0.022), 0.02)             # narina
    d = smin(d, k, 0.055)
    # Interior da narina com rebordo e vinco dos lábios. As peças
    # seguem a mesma pele da cabeça, inclusive ao recolher o pescoço.
    for side in (-1, 1):
        nostril = c((side * 0.055, 1.521, 1.625), (side * 0.036, 1.507, 1.592), 0.016, 0.012)
        d = -smin(-d, nostril, 0.005)
        lip = c((side * 0.073, 1.492, 1.555), (side * 0.054, 1.518, 1.490), 0.014, 0.009)
        d = -smin(-d, lip, 0.006)
        # O globo fica abrigado pelos arcos das pálpebras.
        d = smin(d, c((side * 0.084, 1.848, 1.355), (side * 0.085, 1.844, 1.373), 0.018, 0.015), 0.007)
        d = smin(d, c((side * 0.085, 1.868, 1.350), (side * 0.080, 1.856, 1.384), 0.009, 0.006), 0.006)
    for x in (1, -1):
        e = c((0.050 * x, 1.995, 1.185), (0.062 * x, 2.070, 1.190), 0.030, 0.029, sx=0.8)
        e = smin(e, c((0.062 * x, 2.070, 1.190), (0.058 * x, 2.150, 1.205), 0.027, 0.010, sx=0.8), 0.02)
        bowl = c((0.059 * x, 2.041, 1.212), (0.061 * x, 2.132, 1.219), 0.018, 0.011, sx=0.78)
        d = smin(d, -smin(-e, bowl, 0.006), 0.022)
    for x in (1, -1):
        X = lambda v: v * x
        # espádua e braço
        d = smin(d, c((X(0.216), 1.372, 0.424), (X(0.231), 1.088, 0.540), 0.075, 0.052), 0.040)
        # Vasto lateral, glúteo e semitendinoso convergem na perna traseira.
        d = smin(d, c((X(0.191), 1.404, -0.589), (X(0.197), 1.173, -0.573), 0.097, 0.087), 0.044)
        d = smin(d, c((X(0.188), 1.262, -0.763), (X(0.165), 0.932, -0.695), 0.091, 0.047), 0.044)
        d = smin(d, c((X(0.125), 1.46, 0.43), (X(0.185), 1.14, 0.62), 0.115, 0.115), 0.12)
        d = smin(d, c((X(0.180), 1.13, 0.60), (X(0.175), 0.99, 0.49), 0.110, 0.092), 0.09)
        f = c((X(0.172), 1.00, 0.505), (X(0.160), 0.74, 0.525), 0.094, 0.066, sx=0.9)
        f = smin(f, c((X(0.160), 0.74, 0.525), (X(0.155), 0.56, 0.540), 0.066, 0.045), 0.04)
        f = smin(f, c((X(0.155), 0.545, 0.546), (X(0.155), 0.495, 0.545), 0.049, 0.045), 0.025)             # joelho
        f = smin(f, c((X(0.155), 0.49, 0.540), (X(0.155), 0.25, 0.538), 0.033, 0.031, sx=0.85), 0.03)
        f = smin(f, c((X(0.155), 0.47, 0.512), (X(0.155), 0.25, 0.512), 0.018, 0.019), 0.02)                 # tendão
        f = smin(f, c((X(0.155), 0.225, 0.534), (X(0.155), 0.205, 0.530), 0.041, 0.038), 0.025)             # boleto
        f = smin(f, c((X(0.155), 0.20, 0.545), (X(0.155), 0.105, 0.595), 0.034, 0.040), 0.02)
        d = smin(d, f, 0.07)
        # coxa, perna e jarrete
        d = smin(d, c((X(0.120), 1.36, -0.56), (X(0.165), 1.08, -0.48), 0.190, 0.150), 0.12)
        d = smin(d, c((X(0.100), 1.30, -0.76), (X(0.135), 0.98, -0.72), 0.150, 0.095), 0.10)                 # nádega
        g = c((X(0.180), 1.04, -0.46), (X(0.165), 0.80, -0.62), 0.128, 0.076, sx=0.85)
        g = smin(g, c((X(0.165), 0.80, -0.62), (X(0.155), 0.62, -0.765), 0.076, 0.043), 0.05)
        g = smin(g, c((X(0.155), 0.60, -0.780), (X(0.155), 0.535, -0.785), 0.052, 0.046), 0.03)
        g = smin(g, c((X(0.155), 0.78, -0.735), (X(0.155), 0.655, -0.838), 0.022, 0.026), 0.03)             # tendão e ponta do jarrete
        g = smin(g, c((X(0.155), 0.655, -0.838), (X(0.155), 0.52, -0.815), 0.027, 0.026), 0.03)
        g = smin(g, c((X(0.155), 0.53, -0.780), (X(0.155), 0.25, -0.768), 0.037, 0.034, sx=0.85), 0.03)
        g = smin(g, c((X(0.155), 0.50, -0.808), (X(0.155), 0.25, -0.796), 0.019, 0.020), 0.02)
        g = smin(g, c((X(0.155), 0.225, -0.774), (X(0.155), 0.205, -0.778), 0.043, 0.040), 0.025)
        g = smin(g, c((X(0.155), 0.20, -0.764), (X(0.155), 0.105, -0.715), 0.035, 0.040), 0.02)
        d = smin(d, g, 0.08)
        # cascos
        for z in (0.615, -0.695):
            q = np.maximum(c((X(0.155), 0.10, z - 0.012), (X(0.155), -0.02, z + 0.012), 0.049, 0.070, sx=0.94), np.maximum(P[..., 1] - 0.092, -P[..., 1]))
            d = smin(d, q, 0.008)
    # sabugo da cauda
    d = smin(d, c((0, 1.47, -0.86), (0, 1.36, -0.985), 0.045, 0.034), 0.05)
    return d


def nets(F, o):
    """Surface nets: um vértice por célula cortada, um quadrado por aresta cortada."""
    s = F < 0
    n = np.array(F.shape)
    cnt = np.zeros(n - 1, np.float32)
    acc = np.zeros((*(n - 1), 3), np.float32)
    cor = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    sl = lambda c: tuple(slice(c[a], n[a] - 1 + c[a]) for a in range(3))
    for a in cor:
        for ax in range(3):
            if a[ax]:
                continue
            b = tuple(a[i] + (i == ax) for i in range(3))
            fa, fb = F[sl(a)], F[sl(b)]
            m = (fa < 0) != (fb < 0)
            t = np.where(m, fa / np.where(m, fa - fb, 1), 0)
            cnt += m
            for i in range(3):
                acc[..., i] += m * (a[i] + (t if i == ax else 0))
    act = cnt > 0
    idx = -np.ones(cnt.shape, np.int64)
    idx[act] = np.arange(act.sum())
    V = (np.argwhere(act) + acc[act] / cnt[act][:, None]) * H + o
    T = []
    for ax in range(3):
        u, v = (ax + 1) % 3, (ax + 2) % 3
        lo = [slice(1, n[i] - 1) for i in range(3)]
        lo[ax] = slice(0, n[ax] - 1)
        hi = list(lo)
        hi[ax] = slice(1, n[ax])
        A, B = s[tuple(lo)], s[tuple(hi)]
        for m, fl in ((A & ~B, False), (~A & B, True)):
            e = np.argwhere(m)
            e += [sl_.start for sl_ in lo]
            du, dv = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[v]
            q = [idx[tuple((e - i * du - j * dv).T)] for i, j in ((1, 1), (0, 1), (0, 0), (1, 0))]
            if fl:
                q = q[::-1]
            T += [np.stack([q[0], q[2], q[1]], 1), np.stack([q[0], q[3], q[2]], 1)]
    return V.astype(np.float32), np.concatenate(T)


def weights(V, only=None):
    W = np.zeros((len(V), len(BONES)), np.float32)
    for i, (nm, p, a, b, r) in enumerate(BONES):
        a, b = np.array(a), np.array(b)
        ba = b - a
        h = np.clip(((V - a) @ ba) / (ba @ ba), 0, 1)
        d = np.linalg.norm(V - a - h[:, None] * ba, axis=1) / r
        w = 1.0 / np.maximum(d, 0.25) ** (7 if r < 0.12 else 5)
        if nm[-2:] in ("_e", "_d"):
            sd = 1 if nm.endswith("_e") else -1
            w *= np.clip(V[:, 0] * sd / 0.05, 0, 1)
            if nm.startswith("braco"):
                w *= np.clip((1.50 - V[:, 1]) / 0.35, 0, 1) * np.clip((V[:, 0] * sd - 0.03) / 0.10, 0, 1)
            if nm.startswith("coxa"):
                w *= np.clip((1.52 - V[:, 1]) / 0.40, 0, 1) * np.clip((V[:, 0] * sd - 0.01) / 0.10, 0, 1)
        if nm.startswith("cauda"):
            w *= np.clip((-0.86 - V[:, 2]) / 0.06, 0, 1) * (V[:, 1] > 0.3)
        if nm.startswith(("pescoco", "cabeca")):
            w *= np.clip((V[:, 2] - 0.42) / 0.25, 0, 1)
        W[:, i] = w
    o = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, o, 1)
    return o.astype(np.int32), (w / w.sum(1, keepdims=True)).astype(np.float32)


def grad(V):
    e = 0.006
    g = np.stack([field(V + np.eye(3, dtype=np.float32)[i] * e) - field(V - np.eye(3, dtype=np.float32)[i] * e) for i in range(3)], 1)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6)


def hair():
    """Crina trançada em nós, topete e cauda em fios largos. Devolve V, N, T, dica (0 raiz, 1 ponta), osso(s)."""
    rg = np.random.default_rng(4)
    V, N, T, U = [], [], [], []

    def ribbon(pts, w, side, ph):
        base = len(V)
        for i, p in enumerate(pts):
            u = i / (len(pts) - 1)
            ww = w * (0.55 + 0.9 * np.sin(np.pi * min(u * 1.15 + 0.08, 1.0)) ** 0.8) * (1 - 0.75 * max(0, u - 0.8) / 0.2)
            nn = np.cross(side, [0, -1, 0.05])
            for s in (-1, 0, 1):
                V.append(p + side * ww * s + nn * (0.25 * ww if s == 0 else 0))
                N.append(nn + side * s * 0.7)
                U.append((ph + s * 0.5 * 0.06, u))
            if i:
                a = base + (i - 1) * 3
                for q in (0, 1):
                    T.extend([(a + q, a + q + 3, a + q + 4), (a + q, a + q + 4, a + q + 1)])

    for i in range(122):
        an = rg.uniform(0, 2 * np.pi)
        rr = np.sqrt(rg.uniform(0.05, 1))
        L = rg.uniform(0.80, 1.0)
        pts = []
        for u in np.linspace(0, 1, 13):
            y = 1.44 - u * L
            z = -0.93 - 0.115 * np.sin(np.clip(u * 2.4, 0, np.pi / 2)) + 0.02 * u
            sp = (0.022 + 0.075 * np.sin(np.pi * min(u * 0.9 + 0.05, 1)) ** 1.2) * rr
            wave = 0.010 * u * np.sin(11.0 * u + an)
            pts.append(np.array([np.cos(an) * sp * 0.8 + wave, y, z + np.sin(an) * sp - 0.55 * wave]))
        ribbon(pts, rg.uniform(0.005, 0.012), np.array([np.cos(an + np.pi / 2), 0, np.sin(an + np.pi / 2)]), i / 122.0)

    def blob(c, r, ph):
        base = len(V)
        n, m = 8, 6
        for i in range(m + 1):
            t = -np.pi / 2 + np.pi * i / m
            for k in range(n):
                q = np.array([np.cos(t) * np.cos(2 * np.pi * k / n), np.sin(t), np.cos(t) * np.sin(2 * np.pi * k / n)])
                V.append(c + q * r)
                N.append(q)
                U.append((ph + k * 0.01, 0.2 + 0.1 * i / m))
        for i in range(m):
            for k in range(n):
                a, b = base + i * n + k, base + i * n + (k + 1) % n
                T.extend([(a, a + n, b + n), (a, b + n, b)])
    A, B, C = np.array([0, 1.675, 0.545]), np.array([0, 1.945, 0.905]), np.array([0, 2.060, 1.130])
    for i in range(13):
        u = i / 12
        p = (1 - u) ** 2 * A + 2 * u * (1 - u) * B + u * u * C
        # sobe até encostar na crista
        for _ in range(30):
            if field(p[None].astype(np.float32))[0] > -0.004:
                break
            p = p + np.array([0, 0.006, -0.003])
        for _ in range(30):
            if field(p[None].astype(np.float32))[0] < 0.004:
                break
            p = p - np.array([0, 0.006, -0.003])
        blob(p + np.array([0.006, 0.006, 0]), np.array([0.020, 0.026, 0.019]), i * 0.07)
    for i in range(5):
        x = (i - 2) * 0.010
        ribbon([np.array([x * (1 + u), 2.035 - 0.20 * u, 1.262 + 0.115 * u + 0.012 * np.sin(np.pi * u)]) for u in np.linspace(0, 1, 5)], 0.010, np.array([1.0, 0, 0]), 0.3 + i * 0.1)
    V, N = np.array(V, np.float32), np.array(N, np.float32)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
    T = np.array(T)
    return V, N, T, np.array(U, np.float32)


def onto(P, D, off, far=0.6):
    """Marcha de fora para dentro ao longo de D até ficar a `off` da pele."""
    P = P - D * far
    for _ in range(60):
        P = P + D * (field(P.astype(np.float32)) - off)[:, None] * 0.7
    return P


def tack():
    """Manta, cilha, abas, assento e cabeçada, colados na pele. UV.x: 0 manta, 1 couro, 2 metal, 3 vivo da manta."""
    V, T, U = [], [], []

    def sheet(G, kind, border=None):
        n, m = G.shape[:2]
        b = len(V)
        for i in range(n):
            for j in range(m):
                V.append(G[i, j])
                e = border and (i in (0, n - 1) or j in (0, m - 1))
                U.append((border if e else kind, 0.5))
        for i in range(n - 1):
            for j in range(m - 1):
                a = b + i * m + j
                T.extend([(a, a + 1, a + m + 1), (a, a + m + 1, a + m)])

    def wrap(z0, z1, a0, a1, off, n=10, m=33, skew=0.0, cy=1.27, cut=None):
        an, zz = np.meshgrid(np.linspace(a0, a1, m), np.linspace(z0, z1, n))
        zz = zz + skew * np.abs(np.sin(an))
        D = np.stack([-np.sin(an), -np.cos(an), 0 * an], -1).reshape(-1, 3)
        C = np.stack([0 * an, 0 * an + cy, zz], -1).reshape(-1, 3)
        return onto(C, D, off).reshape(n, m, 3)

    R = np.radians
    sheet(wrap(-0.27, 0.33, R(-96), R(96), 0.010, n=22, m=45), 0, border=3)
    sheet(wrap(0.27, 0.36, R(82), R(278), 0.012, n=5, m=45), 1)                     # cilha
    for s in (1, -1):                                                             # abas da sela
        sheet(wrap(-0.03, 0.29, R(20) * s, R(84) * s, 0.026, n=12, m=16, skew=0.05), 1)
        sheet(wrap(-0.10, 0.26, R(8) * s, R(42) * s, 0.040, n=12, m=10), 1)
    # assento: cepilho na frente, patilha atrás
    n, m = 22, 15
    G = np.zeros((n, m, 3))
    for i, z in enumerate(np.linspace(-0.23, 0.30, n)):
        u = (z + 0.23) / 0.53
        y = 1.668 + 0.080 * max(0, (0.32 - u) / 0.32) ** 1.7 + 0.045 * max(0, (u - 0.62) / 0.38) ** 1.6
        w = 0.155 * (1 - 0.52 * u) * (0.55 + 0.45 * np.sin(np.pi * min(0.5, 0.12 + u * 1.6)))
        for j, x in enumerate(np.linspace(-1, 1, m)):
            G[i, j] = (x * w, y - 0.075 * abs(x) ** 2.4, z)
    sheet(G, 1)

    def strap(pts, w, kind=1, off=0.006, closed=False):
        """Correia: pontos aproximados fora da pele, puxados para o eixo da cabeça."""
        P = np.array(pts, float)
        P = np.concatenate([P[i] + (P[i + 1] - P[i]) * np.linspace(0, 1, 7)[:-1, None] for i in range(len(P) - 1)] + [P[-1:]])
        ax = np.array([0, 1.92, 1.225]), np.array([0, 1.48, 1.545])
        d = ax[1] - ax[0]
        h = np.clip((P - ax[0]) @ d / (d @ d), 0, 1)
        C = ax[0] + h[:, None] * d
        D = C - P
        D /= np.maximum(np.linalg.norm(D, axis=1, keepdims=True), 1e-6)
        Q = onto(P, D, off, far=0.05)
        t = np.gradient(Q, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-6)
        sd = np.cross(t, D)
        sheet(np.stack([Q - sd * w, Q - D * 0.003, Q + sd * w], 1), kind)

    ring = lambda c, up, rx, ry, n=13: [np.array(c) + np.array([np.cos(a) * rx, 0, 0]) + np.array(up) * np.sin(a) * ry for a in np.linspace(0, 2 * np.pi, n)]
    f = np.array([0, -0.73, 0.68])                                                # eixo da cabeça
    up = np.array([0, 0.68, 0.73])
    strap(ring((0, 1.665, 1.425), up, 0.12, 0.13), 0.011)                         # focinheira
    strap([(0.02, 2.02, 1.27), (0.10, 1.97, 1.26), (0.12, 1.86, 1.30), (0.12, 1.72, 1.38), (0.10, 1.575, 1.475)], 0.008)
    strap([(-0.02, 2.02, 1.27), (-0.10, 1.97, 1.26), (-0.12, 1.86, 1.30), (-0.12, 1.72, 1.38), (-0.10, 1.575, 1.475)], 0.008)
    strap([(0.11, 1.955, 1.27), (0.07, 1.965, 1.36), (0, 1.965, 1.38), (-0.07, 1.965, 1.36), (-0.11, 1.955, 1.27)], 0.008)
    for s in (1, -1):                                                             # argola do bridão
        b = len(V)
        c = np.array([0.062 * s, 1.560, 1.490])
        for i in range(16):
            a = 2 * np.pi * i / 16
            for k in range(4):
                t = 2 * np.pi * k / 4
                r = 0.030 + 0.004 * np.cos(t)
                V.append(c + np.array([0.004 * np.sin(t) * s + 0.004 * s, np.cos(a) * r, np.sin(a) * r]))
                U.append((2, 0.5))
        for i in range(16):
            for k in range(4):
                q = [b + i * 4 + k, b + ((i + 1) % 16) * 4 + k, b + ((i + 1) % 16) * 4 + (k + 1) % 4, b + i * 4 + (k + 1) % 4]
                T.extend([(q[0], q[1], q[2]), (q[0], q[2], q[3])])
    V, T, U = np.array(V, np.float32), np.array(T), np.array(U, np.float32)
    N = np.zeros_like(V)
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    g = grad(V)
    fl = (fn * g[T[:, 0]]).sum(1) > 0                                             # horário para fora
    T[fl] = T[fl][:, ::-1]
    fn[~fl] *= -1
    for k in range(3):
        np.add.at(N, T[:, k], fn)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    return V, N.astype(np.float32), T, U


def main():
    lo, hi = np.array([-0.46, -0.05, -1.12]), np.array([0.46, 2.22, 1.72])
    ax = [np.arange(lo[i], hi[i], H, dtype=np.float32) for i in range(3)]
    F = np.stack([field(np.stack(np.meshgrid(ax[0][i:i + 1], ax[1], ax[2], indexing="ij"), -1))[0] for i in range(len(ax[0]))])
    V, T = nets(F, lo)
    for _ in range(2):           # assenta os vértices na superfície
        V -= grad(V) * field(V)[:, None] * 0.8
    V = V.astype(np.float32)
    N = grad(V).astype(np.float32)
    # sentido dos triângulos para fora no Godot (horário)
    f = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    if (f * N[T[:, 0]]).sum() > 0:
        T = T[:, ::-1]
    # oclusão: quanto do entorno próximo está cheio
    ao = np.zeros(len(V), np.float32)
    for r in (0.03, 0.07, 0.14):
        ao += np.clip(1 - field((V + N * r).astype(np.float32)) / r, 0, 1) / 3
    B, W = weights(V)
    hv, hn, ht, hu = hair()
    hb, hw = weights(hv)
    tv, tn, tt, tu = tack()
    tb, tw = weights(tv)
    # sela e manta não acompanham o balanço das pernas: só tronco
    for i in range(len(tv)):
        if tv[i, 2] < 0.7:
            u = np.clip((tv[i, 2] + 0.30) / 0.35, 0, 1)
            tb[i], tw[i] = [2, 1, 0, 0], [u, 1 - u, 0, 0]
    # crina e topete seguem pescoço e cabeça; cauda só os ossos dela
    os.makedirs(OUT, exist_ok=True)
    parts = {"corpo": (V, N, T, np.stack([V[:, 2], V[:, 1]], 1), np.stack([V[:, 0], 1 - np.clip(ao, 0, 1) * 0.75], 1), B, W),
             "pelo": (hv, hn, ht, hu, np.stack([hv[:, 0], np.ones(len(hv))], 1), hb, hw),
             "arreio": (tv, tn, tt, tu, np.stack([tv[:, 0], np.ones(len(tv))], 1), tb, tw)}
    head = {"ossos": [{"n": b[0], "pai": b[1], "p": list(b[2]), "q": list(b[3])} for b in BONES], "partes": {}}
    blob = b""
    for k, (v, n, t, uv, uv2, bo, we) in parts.items():
        head["partes"][k] = {"v": len(v), "t": len(t), "ini": len(blob)}
        blob += b"".join(a.astype(d).tobytes() for a, d in ((v, "<f4"), (n, "<f4"), (uv, "<f4"), (uv2, "<f4"), (we, "<f4"), (bo, "<i4"), (t, "<i4")))
    open(os.path.join(OUT, "cavalo.bin"), "wb").write(blob)
    json.dump(head, open(os.path.join(OUT, "cavalo.json"), "w"))
    print({k: (p["v"], p["t"]) for k, p in head["partes"].items()}, len(blob) // 1024, "KB", V.min(0), V.max(0))


if __name__ == "__main__":
    main()
