#!/usr/bin/env python3
"""Relevo da pele da luta 3D: músculos, tendões e oclusão num só mapa (assets/corpo3d/relevo_*.png).

R e G = normal dos músculos no espaço da textura; B = sombra das dobras (oclusão); A = veias.
A forma sai da própria malha: o corpo mais definido do MakeHuman (CC0), subdividido e realçado.
    python3 tools/corpo3d/assar_relevo.py PASTA_DO_MPFB/data [male|female]
Precisa de numpy, scipy, pillow e bpy (só pelo BVH dos raios da oclusão).
"""
import gzip, json, os, sys
import numpy as np
from scipy import sparse, ndimage
from PIL import Image

D = sys.argv[1].rstrip('/') + '/'
SEX = sys.argv[2] if len(sys.argv) > 2 else 'male'
N = 2048
HERE = os.path.dirname(os.path.abspath(__file__))
V, VT, F, FT = [], [], [], []
g = ''
for l in open(D + '3dobjs/base.obj'):
    p = l.split()
    if not p: continue
    if p[0] == 'v': V.append([float(x) for x in p[1:4]])
    elif p[0] == 'vt': VT.append([float(x) for x in p[1:3]])
    elif p[0] == 'g': g = p[1]
    elif p[0] == 'f' and g == 'body':
        q = [x.split('/') for x in p[1:]]
        F.append([int(x[0]) - 1 for x in q]); FT.append([int(x[1]) - 1 for x in q])
V = np.array(V); VT = np.array(VT); F = np.array(F); FT = np.array(FT)


def target(path):
    d = np.zeros_like(V)
    with gzip.open(D + 'targets/' + path + '.target.gz', 'rt') as fh:
        for l in fh:
            a = l.split()
            if len(a) == 4 and a[0][0] != '#': d[int(a[0])] = [float(x) for x in a[1:4]]
    return d


M = f'macrodetails/universal-{SEX}-young-'
P = V + target(f'macrodetails/caucasian-{SEX}-young') + 0.6 * target(M + 'maxmuscle-minweight') + 0.4 * target(M + 'maxmuscle-averageweight')
P += 0.7 * (target('torso/torso-muscle-pectoral-incr') + target('stomach/stomach-tone-incr'))
for s in 'lr':
    for n in ('arms/%s-upperarm-muscle-incr', 'arms/%s-lowerarm-muscle-incr', 'arms/%s-upperarm-shoulder-muscle-incr', 'legs/%s-upperleg-muscle-incr', 'legs/%s-lowerleg-muscle-incr'):
        P += 0.6 * target(n % s)
P = P[:13380]


def cc(P, F, UV, FT):
    """Uma subdivisão de Catmull-Clark, vetorizada (uv por canto, linear)."""
    n, m = len(P), len(F)
    fc = P[F].mean(1)
    e = np.stack([F, np.roll(F, -1, 1)], 2).reshape(-1, 2); es = np.sort(e, 1)
    ue, inv, cnt = np.unique(es, axis=0, return_inverse=True, return_counts=True); inv = inv.reshape(m, 4)
    ne = len(ue)
    acc = np.zeros((ne, 3)); np.add.at(acc, inv.ravel(), np.repeat(fc, 4, 0))
    mid = P[ue].mean(1); ep = np.where((cnt == 2)[:, None], (P[ue].sum(1) + acc) / 4, mid)
    val = np.zeros(n); np.add.at(val, F.ravel(), 1)
    fa = np.zeros((n, 3)); np.add.at(fa, F.ravel(), np.repeat(fc, 4, 0)); fa /= np.maximum(val, 1)[:, None]
    ea = np.zeros((n, 3)); ec = np.zeros(n)
    for k in (0, 1): np.add.at(ea, ue[:, k], mid); np.add.at(ec, ue[:, k], 1)
    ea /= np.maximum(ec, 1)[:, None]
    vp = (fa + 2 * ea + (val - 3)[:, None] * P) / np.maximum(val, 1)[:, None]
    b = np.zeros(n, bool); b[ue[cnt == 1].ravel()] = True; vp[b] = P[b]
    P2 = np.concatenate([vp, ep, fc])
    c = n + ne + np.arange(m)
    F2 = np.stack([np.stack([F[:, k], n + inv[:, k], c, n + inv[:, k - 1]], 1) for k in range(4)], 1).reshape(-1, 4)
    uvf = UV[FT] if FT is not None else UV
    um = (uvf + np.roll(uvf, -1, 1)) / 2; uc = uvf.mean(1)
    U2 = np.stack([np.stack([uvf[:, k], um[:, k], uc, um[:, k - 1]], 1) for k in range(4)], 1).reshape(-1, 4, 2)
    return P2, F2, U2


def normals(P, F):
    a = np.cross(P[F[:, 2]] - P[F[:, 0]], P[F[:, 3]] - P[F[:, 1]])
    n = np.zeros_like(P)
    for k in range(4): np.add.at(n, F[:, k], a)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def smooth(X, F, it, lam=0.6):
    n = len(X); e = np.stack([F, np.roll(F, -1, 1)], 2).reshape(-1, 2)
    A = sparse.coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr()
    A.data[:] = 1; A = sparse.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A
    for _ in range(it): X = X + lam * (A @ X - X)
    return X


P1, F1, U1 = cc(P, F, VT, FT)
P2, F2, U2 = cc(P1, F1, U1, None)
Nn = normals(P2, F2)
# Altura do músculo: diferença para o corpo alisado em três escalas, ao longo da normal.
h = np.zeros(len(P2))
prev = P2
for it, k in ((14, 1.4), (60, 1.5), (220, 1.0)):
    s = smooth(P2, F2, it)
    h += k * ((prev - s) * Nn).sum(1)
    prev = s

# Traços de anatomia que a malha só sugere, em coordenadas do corpo (dm).
x, y, z = np.abs(P2[:, 0]), P2[:, 1], P2[:, 2]
front = np.clip((Nn[:, 2] + 0.05) / 0.4, 0, 1); back = np.clip((-Nn[:, 2] + 0.05) / 0.4, 0, 1)
ga = lambda d, w: np.exp(-(d / w) ** 2)
torso = np.clip((2.1 - x) / 0.4, 0, 1)
nav, ster = (2.46, 4.42) if SEX == 'male' else (2.0, 3.9)     # umbigo e base do esterno
abd = np.clip((y - nav + 1.2) / 0.8, 0, 1) * np.clip((ster + 0.15 - y) / 0.3, 0, 1) * front * torso
if SEX == 'female': abd *= 0.75
h -= 0.045 * abd * ga(x, 0.05)                                    # linha alba
width = 0.62 + 0.10 * np.clip((y - nav) / 2, 0, 1)
h -= 0.050 * abd * ga(x - width - 0.02 * np.cos(y * 6), 0.075)    # borda do reto abdominal
for yy in (nav + 0.10, nav + 0.72, nav + 1.32):
    h -= 0.042 * abd * ga(y - yy - 0.06 * (x / 0.6) ** 2, 0.05) * np.clip((width - x) / 0.12, 0, 1)
for k in range(5):                                                # serrátil
    cy = nav + 0.75 + 0.38 * k; cx = 1.36 + 0.06 * k
    a = (y - cy) + 0.75 * (x - cx)
    h -= 0.034 * ga(a, 0.055) * ga(x - cx, 0.24) * np.clip((z + 0.6) / 0.5, 0, 1) * torso
h -= 0.038 * back * torso * ga(x, 0.085) * np.clip((y - nav + 1.0) / 0.5, 0, 1) * np.clip((ster + 1.7 - y) / 0.5, 0, 1)
h = smooth(h[:, None], F2, 2)[:, 0]

# --- Oclusão por raios ------------------------------------------------------------------------
import bpy  # traz o mathutils
from mathutils.bvhtree import BVHTree
from mathutils import Vector
bv = BVHTree.FromPolygons([tuple(v) for v in P], [tuple(f) for f in F])
nl = normals(P, F)
rng = np.random.default_rng(3)
dirs = rng.normal(size=(56, 3)); dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
ao = np.zeros(len(P))
for i in range(len(P)):
    o = Vector(P[i] + nl[i] * 0.02); c = dirs @ nl[i]; tot = hit = 0.0
    for d, k in zip(dirs, c):
        if k < 0.05: continue
        tot += k; r = bv.ray_cast(o, Vector(d), 2.2)
        if r[0] is not None: hit += k * (1 - r[3] / 2.2) ** 0.5
    ao[i] = 1 - hit / max(tot, 1e-6)
ao = smooth(ao[:, None], F, 1)
a1, _, _ = cc(np.repeat(ao, 3, 1), F, VT, FT); a2, _, _ = cc(a1, F1, U1, None); ao2 = np.clip(a2[:, 0], 0, 1)

# --- Desenho no espaço da textura ----------------------------------------------------------------
buf = np.zeros((N, N, 9), np.float32); mask = np.zeros((N, N), bool)
att = np.concatenate([P2 * 1.0, Nn, h[:, None], ao2[:, None], y[:, None]], 1).astype(np.float32)
uvp = U2 * [N, -N] + [0, N]
tri = [(F2[:, [0, 1, 2]], uvp[:, [0, 1, 2]]), (F2[:, [0, 2, 3]], uvp[:, [0, 2, 3]])]
for ids, uv in tri:
    lo = np.floor(uv.min(1) - 0.5).astype(int); hi = np.ceil(uv.max(1) + 0.5).astype(int)
    for i in range(len(ids)):
        x0, y0 = np.maximum(lo[i], 0); x1, y1 = np.minimum(hi[i], N - 1)
        if x1 < x0 or y1 < y0: continue
        a, b, c = uv[i]
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        w0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den
        w1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den
        w2 = 1 - w0 - w1; ok = (w0 > -0.08) & (w1 > -0.08) & (w2 > -0.08)
        if ok.any():
            yy, xx = Y[ok].astype(int), X[ok].astype(int)
            buf[yy, xx] = w0[ok][:, None] * att[ids[i, 0]] + w1[ok][:, None] * att[ids[i, 1]] + w2[ok][:, None] * att[ids[i, 2]]
            mask[yy, xx] = True
# Espalha a borda das ilhas para o mipmap não puxar o fundo
di, ind = ndimage.distance_transform_edt(~mask, return_indices=True)
near = di < 24
buf[near] = buf[ind[0][near], ind[1][near]]
pos, nrm, hh, aa = buf[..., :3], buf[..., 3:6], buf[..., 6], buf[..., 7]
gy = lambda q: np.gradient(q, axis=0); gx = lambda q: np.gradient(q, axis=1)
du, dv = gx(pos), -gy(pos)
hu, hv = gx(hh), -gy(hh)
lu, lv = np.linalg.norm(du, axis=2) + 1e-4, np.linalg.norm(dv, axis=2) + 1e-4
nx, ny = -hu / lu, -hv / lv
edge = ndimage.binary_erosion(mask, iterations=2)
for q in (nx, ny):
    q[~edge] = 0
    np.clip(q, -1.2, 1.2, out=q)
nx, ny = ndimage.gaussian_filter(nx, 1.0), ndimage.gaussian_filter(ny, 1.0)
ln = np.sqrt(nx ** 2 + ny ** 2 + 1)
# Veias: cristas de ruído ao longo de antebraço, bíceps, ombro e pé
r = np.random.default_rng(11)
def noise(freq):
    k = 24; g3 = r.random((k, k, k)); q = pos * freq
    return ndimage.map_coordinates(g3, [np.mod(q[..., i], k) for i in range(3)], order=1, mode='wrap')
warp = noise(0.9)
v = np.abs((noise(1.15) + 0.35 * (warp - 0.5)) - 0.5)
vein = np.clip(1 - v / 0.028, 0, 1) ** 1.5
ax = np.abs(pos[..., 0])
arm = np.clip((ax - 2.3) / 0.6, 0, 1) * (pos[..., 1] > 1.0)
foot = np.clip((-6.6 - pos[..., 1]) / 0.8, 0, 1) * (nrm[..., 1] > 0.1)
low = np.clip((1.0 - np.abs(pos[..., 1] - nav + 1.0)) / 0.5, 0, 1) * (ax < 1.3) * (nrm[..., 2] > 0.3) * 0.5
hand = np.clip((ax - 4.6) / 0.4, 0, 1)
vein *= np.clip(arm + foot * 0.8 + low, 0, 1)
vein = ndimage.gaussian_filter(vein, 1.2)
out = np.stack([nx / ln * 0.5 + 0.5, ny / ln * 0.5 + 0.5, aa, np.clip(vein * 1.6, 0, 1)], 2)
dst = os.path.join(HERE, '../../assets/corpo3d'); os.makedirs(dst, exist_ok=True)
Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(f'{dst}/relevo_{SEX}.png')
np.save('/tmp/corpo_mask.npy', mask)
print('relevo', SEX, 'altura', float(hh[mask].min()), float(hh[mask].max()), 'ao', float(aa[mask].mean()))
