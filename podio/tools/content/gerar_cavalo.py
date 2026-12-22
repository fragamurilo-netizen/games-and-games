#!/usr/bin/env python3
"""Gera o cavalo de esporte (assets/cavalo/cavalo.bin): corpo por campo de distância, pesos de ossos,
arreio, trança e cauda. Precisa de numpy, scipy e scikit-image. Uso: python3 tools/content/gerar_cavalo.py
Medidas em metros: frente +Z, esquerda +X, cernelha a 1,66 m."""
import os, struct, zlib
import numpy as np
from scipy import ndimage
from skimage import measure

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "cavalo", "cavalo.bin")

# ------------------------------------------------------------------ ossos: nome, pai, posição de repouso
B = []
def bone(n, pai, p):
    B.append((n, pai, np.array(p, float)))
bone("raiz", "", (0, 1.30, -0.10))
bone("frente", "raiz", (0, 1.38, 0.25))
bone("garupa", "raiz", (0, 1.42, -0.40))
bone("pescoco1", "frente", (0, 1.38, 0.55))
bone("pescoco2", "pescoco1", (0, 1.64, 0.86))
bone("cabeca", "pescoco2", (0, 1.93, 1.12))
for s, x in (("e", 1), ("d", -1)):
    bone("orelha_" + s, "cabeca", (x * 0.045, 2.02, 1.12))
bone("cauda1", "garupa", (0, 1.54, -0.80))
bone("cauda2", "cauda1", (0, 1.40, -0.93))
bone("cauda3", "cauda2", (0, 1.12, -0.98))
bone("cauda4", "cauda3", (0, 0.84, -0.99))
for s, x in (("e", 1), ("d", -1)):
    bone("escapula_" + s, "frente", (x * 0.12, 1.50, 0.38))
    bone("umero_" + s, "escapula_" + s, (x * 0.155, 1.17, 0.62))
    bone("antebraco_" + s, "umero_" + s, (x * 0.165, 1.02, 0.46))
    bone("canela_" + s, "antebraco_" + s, (x * 0.16, 0.55, 0.535))
    bone("quartela_" + s, "canela_" + s, (x * 0.16, 0.225, 0.52))
    bone("casco_" + s, "quartela_" + s, (x * 0.16, 0.09, 0.585))
for s, x in (("e", 1), ("d", -1)):
    bone("femur_" + s, "garupa", (x * 0.13, 1.30, -0.54))
    bone("tibia_" + s, "femur_" + s, (x * 0.18, 1.00, -0.38))
    bone("jarrete_" + s, "tibia_" + s, (x * 0.16, 0.63, -0.735))
    bone("quartelat_" + s, "jarrete_" + s, (x * 0.16, 0.235, -0.695))
    bone("cascot_" + s, "quartelat_" + s, (x * 0.16, 0.09, -0.63))
ID = {b[0]: i for i, b in enumerate(B)}

# ------------------------------------------------------------------ peças: seções ao longo de um eixo
def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)

class Loft:
    """keys: [x, y, z, meia largura, meia altura para cima/frente, idem para baixo/trás, {osso: peso}]"""
    def __init__(s, keys, k=0.04, crest=0.0, sub=12, cap=1.0):
        s.k, s.crest, s.cap = k, crest, cap
        K = np.array([q[:6] for q in keys], float)
        n = len(K)
        W = np.zeros((n, len(B)))
        for i, q in enumerate(keys):
            for b, w in q[6].items():
                W[i, ID[b]] = w
        t = np.linspace(0, n - 1, (n - 1) * sub + 1)
        i = np.minimum(t.astype(int), n - 2)
        u = (t - i)[:, None]
        P = np.vstack([2 * K[0] - K[1], K, 2 * K[-1] - K[-2]])
        a, b, c, d = P[i], P[i + 1], P[i + 2], P[i + 3]
        C = 0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3)
        C[:, 3:] = np.maximum(C[:, 3:], 0.004)
        s.C = C
        s.W = W[i] * (1 - u) + W[i + 1] * u
        T = np.gradient(C[:, :3], axis=0)
        s.T = T / np.linalg.norm(T, axis=1)[:, None]
        r = C[:, 3:].max()
        s.lo = C[:, :3].min(0) - r
        s.hi = C[:, :3].max(0) + r

    def eval(s, p, weights=False):
        best = np.full(len(p), 1e9)
        q = np.zeros(len(p))
        A = s.C[:, :3]
        over = np.zeros(len(p))
        for i in range(len(A) - 1):
            ab = A[i + 1] - A[i]
            u = (p - A[i]) @ ab / (ab @ ab)
            uc = np.clip(u, 0, 1)
            e = p - A[i] - uc[:, None] * ab
            d = (e * e).sum(1)
            m = d < best
            best[m] = d[m]
            q[m] = i + uc[m]
        i = np.minimum(q.astype(int), len(A) - 2)
        u = (q - i)[:, None]
        C = s.C[i] * (1 - u) + s.C[i + 1] * u
        T = s.T[i] * (1 - u) + s.T[i + 1] * u
        T /= np.linalg.norm(T, axis=1)[:, None]
        e = p - C[:, :3]
        ax = (e * T).sum(1)
        X = np.array([1.0, 0, 0]) - T * T[:, :1]
        X /= np.linalg.norm(X, axis=1)[:, None]
        N = np.cross(T, X)
        x = (e * X).sum(1)
        y = (e * N).sum(1)
        h = np.where(y > 0, C[:, 4], C[:, 5])
        w = C[:, 3] * (1 - s.crest * np.clip(y / h, 0, 1))
        c = np.minimum(w, h) * s.cap
        r = np.stack([w, h, c], 1)
        v = np.stack([x, y, ax], 1)
        k0 = np.linalg.norm(v / r, axis=1)
        k1 = np.linalg.norm(v / (r * r), axis=1)
        d = np.where(k1 > 1e-6, k0 * (k0 - 1) / np.maximum(k1, 1e-6), -np.minimum(w, h))
        if weights:
            return d, s.W[i] * (1 - u) + s.W[i + 1] * u
        return d

def ell(c, r, bw, k=0.04, dirn=(0, 0, 1)):
    d = np.array(dirn, float); d /= np.linalg.norm(d)
    c = np.array(c, float)
    L = max(r[2] - min(r[0], r[1]), 0.004)
    a, b = c - d * L, c + d * L
    m = c
    f = 0.62
    return Loft([[*a, r[0] * f, r[1] * f, r[1] * f, bw], [*m, r[0], r[1], r[1], bw], [*b, r[0] * f, r[1] * f, r[1] * f, bw]], k)

def cap(a, b, ra, rb, bw, bw2=None, k=0.02):
    return Loft([[*a, ra, ra, ra, bw], [*b, rb, rb, rb, bw2 or bw]], k, sub=2)

R, F, G = {"raiz": 1}, {"frente": 1}, {"garupa": 1}
RF, RG = {"raiz": .5, "frente": .5}, {"raiz": .5, "garupa": .5}
parts = []
# tronco (de trás para a frente)
parts.append(Loft([
    [0, 1.31, -0.82, .125, .17, .20, G], [0, 1.33, -0.68, .225, .255, .28, G], [0, 1.34, -0.50, .27, .295, .30, G],
    [0, 1.30, -0.27, .280, .295, .345, RG], [0, 1.27, -0.02, .292, .305, .39, R], [0, 1.28, 0.22, .255, .335, .375, RF],
    [0, 1.30, 0.43, .215, .33, .34, F], [0, 1.27, 0.60, .175, .25, .25, F], [0, 1.24, 0.71, .115, .17, .17, F]], 0.03))
parts.append(Loft([[0, 1.52, -.02, .05, .06, .1, R], [0, 1.56, .18, .055, .085, .1, RF], [0, 1.575, .36, .055, .09, .1, F], [0, 1.56, .52, .05, .07, .1, F]], 0.07))
# peito
for x in (1, -1):
    parts.append(ell((x * .080, 1.19, .675), (.080, .10, .13), F, .075, (0, 1, .25)))
N1, N2, H = {"pescoco1": 1}, {"pescoco2": 1}, {"cabeca": 1}
parts.append(Loft([
    [0, 1.36, .46, .155, .27, .25, F], [0, 1.47, .67, .125, .235, .235, {"frente": .4, "pescoco1": .6}], [0, 1.62, .84, .098, .185, .185, {"pescoco1": .7, "pescoco2": .3}],
    [0, 1.77, .97, .082, .15, .145, N2], [0, 1.88, 1.06, .073, .125, .115, {"pescoco2": .75, "cabeca": .25}], [0, 1.945, 1.125, .068, .10, .09, {"pescoco2": .3, "cabeca": .7}]], 0.06, crest=.45))
# cabeça
hd = np.array([0, -.795, .606]); hf = np.array([0, .606, .795]); h0 = np.array([0, 1.955, 1.15])
def hp(t, f=0.0, x=0.0):
    p = h0 + hd * t + hf * f
    return [x, p[1], p[2]]
HL = .60
def hk(t, f, w, u, d):
    return [*hp(t * HL, f), w, u, d, H]
parts.append(Loft([hk(-.02, -.005, .060, .062, .07), hk(.10, 0, .080, .075, .09), hk(.24, 0, .090, .073, .105), hk(.40, -.004, .068, .062, .092), hk(.58, -.006, .050, .055, .066),
                   hk(.76, -.004, .046, .050, .056), hk(.90, 0, .052, .050, .058), hk(1.0, -.004, .044, .040, .050)], 0.035))
for x in (1, -1):
    parts.append(ell(hp(.27 * HL, -.055, x * .040), (.040, .078, .085), H, .02, hd))            # ganacha
    parts.append(ell(hp(.245 * HL, .030, x * .072), (.022, .026, .036), H, .022, hd))            # órbita
    parts.append(cap(hp(.31 * HL, .008, x * .073), hp(.56 * HL, -.002, x * .046), .011, .007, H, k=.016))  # crista facial
    parts.append(ell(hp(.90 * HL, .020, x * .040), (.019, .022, .036), H, .014, hd))             # narina
    parts.append(ell(hp(.985 * HL, -.012, x * .022), (.024, .030, .024), H, .012, hd))
parts.append(ell(hp(.93 * HL, -.052), (.026, .022, .028), H, .014, hd))                          # queixo
carves = []
for x in (1, -1):
    c = hp(.925 * HL, .024, x * .062)
    carves.append((np.array(c), np.array([.016, .010, .020]), .010))
    carves.append((np.array(hp(.94 * HL, -.022, x * .056)), np.array([.024, .0035, .048]), .008))   # boca
# orelhas
for s, x in (("e", 1), ("d", -1)):
    E1 = {"cabeca": 1}; E2 = {"orelha_" + s: 1}
    parts.append(Loft([[x * .040, 1.99, 1.125, .024, .022, .022, E1], [x * .047, 2.045, 1.128, .026, .020, .024, E2], [x * .054, 2.10, 1.135, .022, .014, .020, E2], [x * .056, 2.155, 1.146, .006, .005, .006, E2]], .012))
    carves.append((np.array([x * .055, 2.085, 1.155]), np.array([.013, .042, .012]), .008))
# membros
for s, x in (("e", 1), ("d", -1)):
    SC, UM, AN, CA, QU, CS = ({n + "_" + s: 1} for n in ("escapula", "umero", "antebraco", "canela", "quartela", "casco"))
    mix = lambda a, b, t: {**{k: v * (1 - t) for k, v in a.items()}, **{k: v * t for k, v in b.items()}}
    parts.append(Loft([[x * .115, 1.53, .33, .05, .09, .09, mix(F, SC, .5)], [x * .145, 1.36, .45, .062, .13, .14, mix(F, SC, .7)], [x * .165, 1.18, .58, .060, .11, .12, mix(SC, UM, .5)]], .03))
    parts.append(ell((x * .185, 1.13, .39), (.050, .105, .15), mix(SC, UM, .6), .022, (0, .75, .55)))           # tríceps
    parts.append(Loft([[x * .165, 1.10, .50, .062, .11, .10, UM], [x * .165, .99, .495, .058, .088, .085, mix(UM, AN, .6)], [x * .163, .86, .51, .051, .064, .064, AN], [x * .16, .71, .525, .039, .045, .046, AN],
        [x * .16, .61, .533, .041, .042, .040, AN], [x * .16, .555, .538, .043, .045, .042, mix(AN, CA, .5)], [x * .16, .495, .531, .033, .035, .038, CA], [x * .16, .38, .526, .025, .028, .038, CA],
        [x * .16, .285, .523, .028, .032, .042, CA], [x * .16, .228, .523, .034, .040, .046, mix(CA, QU, .5)], [x * .16, .165, .548, .028, .029, .031, QU], [x * .16, .105, .580, .042, .042, .042, mix(QU, CS, .7)]], .035))
    FE, TI, JA, QT, CT = ({n + "_" + s: 1} for n in ("femur", "tibia", "jarrete", "quartelat", "cascot"))
    parts.append(Loft([[x * .10, 1.43, -.48, .11, .16, .20, mix(G, FE, .35)], [x * .135, 1.25, -.54, .115, .215, .225, FE], [x * .16, 1.08, -.53, .098, .185, .165, mix(FE, TI, .3)],
        [x * .168, .93, -.555, .072, .125, .098, mix(FE, TI, .8)], [x * .166, .80, -.625, .052, .078, .070, TI], [x * .162, .70, -.69, .040, .052, .052, TI], [x * .16, .63, -.728, .042, .050, .050, mix(TI, JA, .5)],
        [x * .16, .555, -.732, .038, .042, .046, JA], [x * .16, .43, -.718, .028, .031, .041, JA], [x * .16, .30, -.700, .029, .033, .043, JA], [x * .16, .238, -.695, .035, .041, .047, mix(JA, QT, .5)],
        [x * .16, .168, -.665, .028, .029, .031, QT], [x * .16, .105, -.632, .042, .042, .042, mix(QT, CT, .7)]], .04))
    parts.append(ell((x * .185, 1.02, -.36), (.055, .075, .085), mix(FE, TI, .5), .05, (0, 1, .3)))               # soldra
    parts.append(cap((x * .16, .665, -.765), (x * .16, .70, -.795), .024, .017, mix(TI, JA, .6), k=.02))           # ponta do jarrete
    parts.append(cap((x * .16, .70, -.783), (x * .165, .90, -.655), .018, .030, TI, k=.045))                       # tendão
parts.append(cap((0, 1.545, -.79), (0, 1.47, -.90), .045, .032, G, {"cauda1": 1}, k=.04))

hoofs = []
for s, x in (("e", 1), ("d", -1)):
    hoofs.append(Loft([[x * .16, .108, .583, .044, .046, .044, {"casco_" + s: 1}], [x * .16, -.02, .612, .064, .070, .062, {"casco_" + s: 1}]], .006, sub=3))
    hoofs.append(Loft([[x * .16, .108, -.630, .043, .045, .043, {"cascot_" + s: 1}], [x * .16, -.02, -.602, .060, .067, .060, {"cascot_" + s: 1}]], .006, sub=3))

def body(p, legs=True):
    d = np.full(len(p), 1.0)
    for L in parts:
        m = np.all((p > L.lo - .09) & (p < L.hi + .09), 1)
        if m.any():
            d[m] = smin(d[m], L.eval(p[m]), L.k)
    for L in hoofs:
        m = np.all((p > L.lo - .06) & (p < L.hi + .06), 1)
        if m.any():
            d[m] = smin(d[m], np.maximum(L.eval(p[m]), 0.0 - p[m, 1]), L.k)
    for c, r, k in carves:
        m = np.all(np.abs(p - c) < .11, 1)
        if m.any():
            q = p[m] - c
            if r[2] > r[1]:                      # gira para o eixo da cabeça
                q = np.stack([q[:, 0], q @ hf, q @ hd], 1)
            e = (np.linalg.norm(q / r, axis=1) - 1) * r.min()
            d[m] = -smin(-d[m], e, k)
    return d

def weights(p):
    W = np.zeros((len(p), len(B)))
    D = []
    for L in parts + hoofs:
        d = np.full(len(p), 9.0)
        w = np.zeros((len(p), len(B)))
        m = np.all((p > L.lo - .12) & (p < L.hi + .12), 1)
        if m.any():
            d[m], w[m] = L.eval(p[m], True)
        D.append((d, w))
    dm = np.min([d for d, _ in D], 0)
    for d, w in D:
        W += w * np.exp(-(d - dm) / .022)[:, None]
    return W / W.sum(1)[:, None]

def axis(cuts):
    """[(início, passo)...] até o último valor"""
    out = []
    for (a, st), (b, _) in zip(cuts[:-1], cuts[1:]):
        n = max(1, round((b - a) / st))
        out += list(np.linspace(a, b, n, endpoint=False))
    return np.array(out + [cuts[-1][0]])

def march(f, X, Y, Z):
    g = np.stack(np.meshgrid(X, Y, Z, indexing="ij"), -1).reshape(-1, 3)
    v = np.concatenate([f(g[i:i + 400000]) for i in range(0, len(g), 400000)]).reshape(len(X), len(Y), len(Z))
    P, T, _, _ = measure.marching_cubes(v.astype(np.float32), 0.0)
    ax = [np.interp(P[:, i], np.arange(len(A)), A) for i, A in enumerate((X, Y, Z))]
    return np.stack(ax, 1), T

def normals(f, p, e=.004):
    n = np.stack([f(p + e * np.eye(3)[i]) - f(p - e * np.eye(3)[i]) for i in range(3)], 1)
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]

def relax(P, T, it=1):
    n = len(P)
    from scipy.sparse import coo_matrix
    e = np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
    A = coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(n, n)).tocsr()
    A.data[:] = 1
    dg = np.asarray(A.sum(1)).ravel()
    return lambda V: (A @ V) / dg[:, None]

SURF = []
def add(name, P, T, Nn, C, W):
    # orienta: frente no sentido horário (Godot)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    flip = (fn * Nn[T[:, 0]]).sum(1) > 0
    T = T.copy()
    T[flip] = T[flip][:, [0, 2, 1]]
    idx = np.argsort(-W, 1)[:, :4]
    ww = np.take_along_axis(W, idx, 1)
    ww /= ww.sum(1)[:, None]
    SURF.append((name, P, Nn, np.clip(C, 0, 1), idx, ww, T))
    print(name, len(P), "vértices", len(T), "triângulos")

sst = lambda a, b, x: (lambda u: u * u * (3 - 2 * u))(np.clip((x - a) / (b - a), 0, 1))

def make_coat():
    X = axis([(-.36, .012), (-.24, .0095), (.24, .012), (.36, 0)])
    Y = axis([(-.02, .010), (.72, .016), (1.45, .013), (1.62, .0095), (2.19, 0)])
    Z = axis([(-.92, .014), (.42, .014), (1.08, .0085), (1.62, 0)])
    P, T = march(body, X, Y, Z)
    avg = relax(P, T)
    # suaviza a escada da grade e volta para a superfície
    for _ in range(2):
        P = P * .5 + avg(P) * .5
        n = normals(body, P)
        P = P - n * body(P)[:, None] * .9
    N = normals(body, P)
    W = weights(P)
    for _ in range(3):
        W = avg(W) * .6 + W * .4
    # oclusão pelo campo de distância
    ao = np.zeros(len(P))
    for h, w in ((.03, .3), (.08, .35), (.18, .35)):
        ao += w * np.clip((h - body(P + N * h)) / h, 0, 1)
    y, z, x = P[:, 1], P[:, 2], np.abs(P[:, 0])
    leg = np.where(z > 0, 1 - sst(.50, .74, y), 1 - sst(.55, .78, y))
    q = P - h0
    th, fh = q @ hd / HL, q @ hf
    head = (W[:, ID["cabeca"]] > .5).astype(float)
    muz = head * sst(.74, .92, th)
    ear = W[:, ID["orelha_e"]] + W[:, ID["orelha_d"]]
    hoof = np.min([L.eval(P) for L in hoofs], 0) < .0025
    hoof = (hoof & (y < .10)).astype(float)
    pts = np.clip(leg + ear * sst(2.06, 2.16, y) + muz * .8, 0, 1)
    # mancha branca da testa e das canelas (o jogo escolhe quais aparecem)
    face = head * np.clip(1 - x / (.020 + .022 * np.exp(-((th - .22) / .10) ** 2)), 0, 1) * sst(-.0, .03, fh) * sst(.10, .16, th) * (1 - sst(.84, .90, th))
    sock = (1 - sst(.30, .325, y)) * (1 - hoof)
    C = np.stack([pts, 1 - np.clip(ao, 0, 1) * .85, np.where(y < .6, sock * .5, .5 + .5 * np.clip(face * 3, 0, 1)), hoof], 1)
    add("pelo", P, T, N, C, W)

# ------------------------------------------------------------------ arreio: cascas em volta do corpo
def rbox(u, v, cu, cv, hu, hv, r):
    a = np.abs(u - cu) - hu + r
    b = np.abs(v - cv) - hv + r
    return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0) - r

trunk = [L for L in parts[:2]]
def shell(off, region, th=.030, dist=body):
    def f(p):
        reg = region(p)
        d = np.full(len(p), .2)
        m = reg < .05
        if m.any():
            b = dist(p[m]) if m.any() else 0
            sh = np.maximum(b - off, -(b - off + th))
            a, c = sh, reg[m]
            # borda arredondada
            d[m] = np.maximum(np.maximum(a, c), (a + c + .004) * .7071)
        return np.where(m, d, np.maximum(reg, .01))
    return f

saddle = Loft([[0, 1.668, .285, .040, .022, .09, R], [0, 1.650, .22, .075, .022, .10, R], [0, 1.618, .10, .115, .022, .11, R], [0, 1.608, -.03, .155, .024, .10, R],
               [0, 1.634, -.15, .172, .024, .10, R], [0, 1.672, -.225, .150, .022, .10, R], [0, 1.685, -.262, .10, .016, .08, R]], .02, cap=.5)
def head_t(p):
    q = p - h0
    return q @ hd / HL, q @ hf

def pad_reg(p):
    z, y = p[:, 2], p[:, 1]
    return rbox(z + (y - 1.4) * .10, y, .045, 1.52, .315, .40, .10)
def flap_reg(p):
    z, y = p[:, 2], p[:, 1]
    return np.maximum(rbox(z - (1.45 - y) * .16, y, .10, 1.36, .155 , .27, .13), .03 - np.abs(p[:, 0]))
def girth_reg(p):
    return np.maximum(np.abs(p[:, 2] - .20) - .048, p[:, 1] - 1.16)
def bridle_reg(p):
    t, f = head_t(p)
    x = np.abs(p[:, 0])
    near = np.where(p[:, 2] > 1.02, 0, 1)
    nose = np.maximum(np.abs(t - .60 + f * .35) * HL - .011, -f - .3)
    brow = np.maximum(np.abs(t - .115 - f * .5) * HL - .010, -f + .012)
    cheek = np.maximum(np.abs(f + .018 - (t - .1) * .025) - .008, np.maximum(.02 - x, np.maximum(t - .80, .03 - t) * HL))
    crown = np.maximum(np.abs(t - .035 - np.abs(f) * .10) * HL - .012, -f - .03)
    thr = np.maximum(np.abs(t - .06 + (f + .02) * .85) * HL - .007, f + .015)
    return np.minimum.reduce([nose, brow, cheek, crown, thr]) + near
def boot_reg(p):
    y = p[:, 1]
    top = np.where(p[:, 2] > 0, .49, .50)
    return np.maximum(np.maximum(.245 - y, y - top), np.abs(np.abs(p[:, 0]) - .16) - .09)
def breast_reg(p):
    # peitoral: tira que desce da cernelha pelo ombro até o peito
    q = p[:, 1] - (1.63 - (p[:, 2] - .34) * 1.05)
    return np.maximum(np.abs(q) * .69 - .013, np.maximum(.33 - p[:, 2], 1.2 - p[:, 1]))

def tack():
    fs = [("manta", shell(.011, pad_reg), axis([(-.36, .012), (.36, 0)]), axis([(1.08, .012), (1.74, 0)]), axis([(-.34, .012), (.44, 0)]), 0),
          ("couro", shell(.026, flap_reg), axis([(-.36, .010), (.36, 0)]), axis([(1.05, .010), (1.70, 0)]), axis([(-.12, .010), (.36, 0)]), 1),
          ("couro", shell(.017, girth_reg), axis([(-.33, .010), (.33, 0)]), axis([(.84, .010), (1.20, 0)]), axis([(.12, .008), (.28, 0)]), 1),
          ("couro", shell(.007, bridle_reg, .014), axis([(-.13, .0042), (.13, 0)]), axis([(1.46, .0050), (2.07, 0)]), axis([(1.02, .0050), (1.56, 0)]), 1),
          ("couro", shell(.007, breast_reg, .014), axis([(-.26, .0065), (.26, 0)]), axis([(1.18, .0065), (1.68, 0)]), axis([(.30, .0065), (.82, 0)]), 1),
          ("bota", shell(.0095, boot_reg, .018), axis([(-.23, .008), (.23, 0)]), axis([(.23, .009), (.52, 0)]), axis([(-.80, .008), (-.64, .2), (.45, .008), (.60, 0)]), 2)]
    for name, f, X, Y, Z, kind in fs:
        P, T = march(f, X, Y, Z)
        # só a face de fora interessa
        b = body(P)
        N = normals(f, P, .003)
        W = weights(P)
        if name == "manta" or P[:, 1].min() > 1.0 and P[:, 2].max() < .5:
            w2 = np.zeros_like(W); w2[:, ID["raiz"]] = 1
            W = w2 if name != "manta" else W * .35 + w2 * .65
        keep = (b[T] > -.004).any(1)
        T = T[keep]
        P, T, N, W, b = prune(P, T, N, W, b)
        ao = np.clip((b + .004) / .02, .45, 1)
        edge = np.zeros(len(P))
        if name == "manta":
            edge = sst(-.035, -.030, pad_reg(P))
        C = np.stack([np.full(len(P), kind / 4.0), ao, edge, np.ones(len(P))], 1)
        add(name, P, T, N, C, W)
    P, T = march(lambda p: saddle.eval(p), axis([(-.2, .010), (.2, 0)]), axis([(1.50, .008), (1.75, 0)]), axis([(-.30, .010), (.32, 0)]))
    N = normals(lambda p: saddle.eval(p), P)
    W = np.zeros((len(P), len(B))); W[:, ID["raiz"]] = 1
    add("couro", P, T, N, np.stack([np.full(len(P), .25), np.ones(len(P)), np.zeros(len(P)), np.ones(len(P))], 1), W)

def prune(P, T, *rest):
    u, inv = np.unique(T, return_inverse=True)
    return (P[u], inv.reshape(-1, 3)) + tuple(r[u] for r in rest)

# ------------------------------------------------------------------ crina trançada, topete, cauda e olhos
def spheres(cs, seg=12, rows=8):
    P, T, N, WW, CC = [], [], [], [], []
    for c, r, rot, w, col in cs:
        o = len(P) and sum(len(a) for a in P)
        th = np.linspace(0, np.pi, rows + 1); ph = np.linspace(0, 2 * np.pi, seg, endpoint=False)
        g = np.array([[np.sin(a) * np.cos(b), np.cos(a), np.sin(a) * np.sin(b)] for a in th for b in ph])
        r = np.array(r)
        P.append((g * r) @ rot + c)
        n = (g / r) @ rot
        N.append(n / np.linalg.norm(n, axis=1)[:, None])
        for i in range(rows):
            for j in range(seg):
                a, b = o + i * seg + j, o + i * seg + (j + 1) % seg
                T += [[a, b, a + seg], [b, b + seg, a + seg]]
        ww = np.zeros((len(g), len(B)))
        for k, v in w.items():
            ww[:, ID[k]] = v
        WW.append(ww)
        CC.append(np.tile(col, (len(g), 1)))
    return np.vstack(P), np.array(T), np.vstack(N), np.vstack(CC).astype(float), np.vstack(WW)

def surf_y(z, x=0.0, lo=1.2, hi=2.2):
    ys = np.arange(hi, lo, -.002)
    d = body(np.stack([np.full(len(ys), x), ys, np.full(len(ys), z)], 1))
    return ys[np.argmax(d < 0)]

def hair():
    cs = []
    rng = np.random.default_rng(3)
    # tranças em botão sobre a crista do pescoço
    crest = []
    for L in [parts[4]]:
        for q in np.linspace(.20, .93, 15):
            i = int(q * (len(L.C) - 1)); C = L.C[i]; T = L.T[i]
            n = np.array([0, T[2], -T[1]])
            c = C[:3] + n * (C[4] + .003)
            w = L.W[i]
            rot = np.stack([[1, 0, 0], n, T])
            cs.append((c + n * .004, (.013, .017, .015), rot, {B[k][0]: w[k] for k in np.nonzero(w)[0]}, [.5, 1, rng.uniform(.3, .7), 1]))
            cs.append((c + np.array([.012, 0, 0]) - n * .010, (.011, .020, .011), rot, {B[k][0]: w[k] for k in np.nonzero(w)[0]}, [.5, .85, rng.uniform(.3, .7), 1]))
    P, T, N, C, W = spheres(cs, 9, 6)
    add("crina", P, T, N, C, W)
    # cauda: mechas finas presas à cepa
    P, T, N, C, W = [], [], [], [], []
    spine = np.array([[0, 1.53, -.80], [0, 1.52, -.90], [0, 1.40, -.965], [0, 1.18, -.99], [0, .92, -.985], [0, .66, -.97], [0, .52, -.96]])
    s = np.linspace(0, 1, len(spine))
    names = ["cauda1", "cauda2", "cauda3", "cauda4"]
    n = 0
    for k in range(150):
        a = rng.uniform(0, 2 * np.pi); rr = np.sqrt(rng.uniform(.15, 1))
        ln = rng.uniform(.72, 1.0)
        t0 = rng.uniform(0, .22)
        m = 15
        wd = rng.uniform(.008, .015)
        for i in range(m):
            u = i / (m - 1)
            t = t0 + (ln - t0) * u
            c = np.array([np.interp(t, s, spine[:, j]) for j in range(3)])
            R_ = .026 + .050 * np.sin(np.pi * min(t * 1.05, 1)) ** .8 * (1 if t < .6 else 1 - .45 * (t - .6) / .4)
            off = np.array([np.cos(a) * R_ * 1.15, 0, np.sin(a) * R_]) * rr
            wob = .006 * np.sin(t * 14 + k)
            c = c + off + np.array([wob, 0, wob * .6])
            tang = np.array([-np.sin(a), 0, np.cos(a)])
            w = wd * (1 - .75 * u ** 3)
            nn = np.array([np.cos(a), .15, np.sin(a)]); nn /= np.linalg.norm(nn)
            ww = np.zeros(len(B))
            bt = np.interp(c[1], [.70, .98, 1.26, 1.50], [3, 2, 1, 0])
            j = int(min(bt, 2)); f = bt - j
            ww[ID[names[j]]] = 1 - f; ww[ID[names[j + 1]]] = f
            for sg in (-1, 1):
                P.append(c + tang * w * sg); N.append(nn); W.append(ww)
                C.append([.5, .45 + .55 * rr, .3 + .4 * ((k * 37) % 11) / 10, 1])
            if i:
                T += [[n - 2, n - 1, n], [n - 1, n + 1, n]]
            n += 2
    add("cauda", np.array(P), np.array(T), np.array(N), np.array(C), np.array(W))
    es = []
    for x in (1, -1):
        es.append((np.array(hp(.245 * HL, .030, x * .0795)), (.0175, .0175, .0195), np.stack([[1, 0, 0], hf, hd]), {"cabeca": 1}, [0, 1, 0, 1]))
    P, T, N, C, W = spheres(es, 16, 12)
    add("olho", P, T, N, C, W)

make_coat()
tack()
hair()

# ------------------------------------------------------------------ arquivo
raw = bytearray()
raw += struct.pack("<I", len(B))
for n, pai, p in B:
    b = n.encode()
    raw += struct.pack("<B", len(b)) + b + struct.pack("<b3f", ID.get(pai, -1), *p)
groups = {}
for s in SURF:
    groups.setdefault(s[0], []).append(s)
raw += struct.pack("<I", len(groups))
for n, ss in groups.items():
    off = np.cumsum([0] + [len(s[1]) for s in ss])
    P = np.vstack([s[1] for s in ss]); N = np.vstack([s[2] for s in ss]); C = np.vstack([s[3] for s in ss])
    I = np.vstack([s[4] for s in ss]); W = np.vstack([s[5] for s in ss]); T = np.vstack([s[6] + o for s, o in zip(ss, off)])
    b = n.encode()
    raw += struct.pack("<B", len(b)) + b + struct.pack("<II", len(P), T.size)
    raw += P.astype("<f4").tobytes() + N.astype("<f4").tobytes() + (C * 255).round().astype("u1").tobytes()
    raw += I.astype("<i4").tobytes() + W.astype("<f4").tobytes() + T.astype("<i4").tobytes()
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "wb") as f:
    f.write(struct.pack("<I", len(raw)) + zlib.compress(bytes(raw), 9))
print("arquivo", os.path.getsize(OUT) // 1024, "KB")
