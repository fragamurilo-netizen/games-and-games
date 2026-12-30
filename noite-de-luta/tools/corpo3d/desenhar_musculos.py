#!/usr/bin/env python3
"""Desenha a musculatura do atleta em assets/corpo3d/relevo_*.png (normal em R e G, sulcos em B).

Cada músculo é uma almofada em volta de uma linha que vai da origem à inserção, colada na malha do
jogo (`data/corpo3d/humano.bin`). Onde duas almofadas se encontram nasce o sulco. As contas são
feitas no espaço do corpo, então a costura da textura não aparece na pele.
    python3 tools/corpo3d/desenhar_musculos.py ORIGEM.png DESTINO.png male|female
ORIGEM é o mapa que sai de `assar_relevo.py` (dele ficam rosto, mão, pé, veia e parte do relevo).
Rode sempre sobre a origem, nunca sobre um mapa já desenhado. Precisa de numpy, scipy e pillow.
"""
import gzip, json, os, struct, sys
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
from PIL import Image

SRC, DST, SEX = sys.argv[1:4]
HERE = os.path.dirname(os.path.abspath(__file__))
raw = gzip.decompress(open(HERE + '/../../data/corpo3d/humano.bin', 'rb').read())
size = struct.unpack('<I', raw[4:8])[0]
info = json.loads(raw[8:8 + size])
blob = raw[(8 + size + 3) & ~3:]


def load(key, kind, w):
    at, n = info['toc'][key]
    return np.frombuffer(blob[int(at):int(at) + int(n)], kind).reshape(-1, w)


pos, uv = load('pos', '<f4', 3), load('uv', '<f4', 2)
rpos, tri = load('rpos', '<i4', 1)[:, 0], load('tri_body', '<i4', 3)
J = {k: load('joints', '<f4', 3)[i] for i, k in enumerate(info['joints'])}
base = np.asarray(Image.open(SRC).convert('RGBA'))
N = base.shape[0]

# --- Posição e tangentes de cada ponto da textura, triângulo por triângulo (como o shader faz) ---
P = np.zeros((N, N, 3), np.float32)
TU, TV = np.zeros_like(P), np.zeros_like(P)
M = np.zeros((N, N), bool)
Q, T2 = pos[rpos[tri]], uv[tri] * N
for i in range(len(tri)):
    a, b, c = T2[i]
    x0, y0 = np.maximum(np.floor(T2[i].min(0) - .5).astype(int), 0)
    x1, y1 = np.minimum(np.ceil(T2[i].max(0) + .5).astype(int), N - 1)
    den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if x1 < x0 or y1 < y0 or abs(den) < 1e-9:
        continue
    X, Y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5)
    w0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den
    w1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den
    w2 = 1 - w0 - w1
    ok = (w0 > -.08) & (w1 > -.08) & (w2 > -.08)
    if not ok.any():
        continue
    yy, xx = Y[ok].astype(int), X[ok].astype(int)
    P[yy, xx] = w0[ok][:, None] * Q[i, 0] + w1[ok][:, None] * Q[i, 1] + w2[ok][:, None] * Q[i, 2]
    e1, e2, d1, d2 = Q[i, 1] - Q[i, 0], Q[i, 2] - Q[i, 0], b - a, c - a
    k = d1[0] * d2[1] - d2[0] * d1[1]
    for img, v in ((TU, (e1 * d2[1] - e2 * d1[1]) / k), (TV, (e2 * d1[0] - e1 * d2[0]) / k)):
        img[yy, xx] = v / max(np.linalg.norm(v), 1e-9)
    M[yy, xx] = True

# --- Pontos de apoio sobre a pele do lado direito -------------------------------------------------
used = np.unique(rpos[tri])
S = pos[used]
S = np.concatenate([S, pos[rpos[tri]].mean(1)])
S = S[S[:, 2] > -.02]
tree = cKDTree(S)
SH, EL, WR = J['l-shoulder'], J['l-elbow'], J['l-hand']
HP, KN, AN = J['l-upper-leg'], J['l-knee'], J['l-ankle']


def around(a, b, t, ang, front, out):
    """Ponto na pele à altura `t` do osso a-b, no ângulo `ang` (0 na frente, 90 do lado de fora)."""
    axis = (b - a) / np.linalg.norm(b - a)
    f = front - axis * front.dot(axis)
    f /= np.linalg.norm(f)
    o = out - axis * out.dot(axis) - f * out.dot(f)
    o /= np.linalg.norm(o)
    r = np.radians(ang)
    d = f * np.cos(r) + o * np.sin(r)
    c = a + (b - a) * t
    v = S - c
    along = v @ axis
    side = v @ d
    off = np.linalg.norm(v - np.outer(side, d), axis=1)
    near = (side > 0) & (np.linalg.norm(v, axis=1) < 1.25)
    return S[near][np.argmin(off[near] + .05 * np.abs(along[near]))]


X, Yv, Zv = np.eye(3)
A = lambda t, g: around(SH, EL, t, g, X, np.array([0, .638, .77]))
W = lambda t, g: around(EL, WR, t, g, np.array([-.589, 0, .809]), np.array([.372, .888, .27]))
L = lambda t, g: around(HP, KN, t, g, X, Zv)
C = lambda t, g: around(KN, AN, t, g, X, Zv)


def pick(mask, d):
    return S[mask][np.argmin(d[mask])]


trunk = (S[:, 2] < 1.46) | (S[:, 1] > 4.55)
F = lambda z, y: pick(trunk & (S[:, 0] > .45), (S[:, 2] - z) ** 2 + (S[:, 1] - y) ** 2)
B = lambda z, y: pick(trunk & (S[:, 0] < .30), (S[:, 2] - z) ** 2 + (S[:, 1] - y) ** 2)
D = lambda x, y: pick(trunk & (S[:, 2] > .75), (S[:, 0] - x) ** 2 + (S[:, 1] - y) ** 2 - .2 * S[:, 2])

arm_pit, back_pit = A(.24, -8), A(.14, 212)
# nome: altura (dm), achatamento do topo, [(ponto, meia largura)...]
MUSCLES = [
    ('peito', .100, 3, [(F(.44, 5.10), .20), (F(.95, 5.08), .25), (arm_pit, .13)]),
    ('peito', .108, 3, [(F(.24, 4.78), .23), (F(.80, 4.74), .26), (arm_pit, .13)]),
    ('peito', .114, 3, [(F(.24, 4.42), .24), (F(.80, 4.42), .27), (F(1.22, 4.66), .24), (arm_pit, .13)]),
    ('peito', .116, 3, [(F(.26, 4.08), .23), (F(.78, 4.10), .26), (F(1.20, 4.42), .22), (arm_pit, .12)]),
    ('peito', .118, 2.5, [(F(.40, 3.78), .19), (F(.82, 3.80), .24), (F(1.16, 4.14), .19), (arm_pit, .11)]),
    ('clavicula', .038, 2, [(F(.16, 5.40), .08), (F(.70, 5.46), .075), (F(1.30, 5.60), .08)]),
    ('deltoide', .092, 3, [(F(1.28, 5.42), .15), (A(.17, 32), .27), (A(.36, 48), .15), (A(.50, 70), .07)]),
    ('deltoide', .092, 3, [(A(-.04, 90), .15), (A(.17, 90), .26), (A(.36, 82), .14), (A(.51, 76), .07)]),
    ('deltoide', .086, 3, [(B(1.30, 5.36), .13), (A(.15, 152), .25), (A(.34, 122), .14), (A(.50, 86), .07)]),
    ('biceps', .098, 2, [(A(.32, 8), .13), (A(.56, 4), .29), (A(.74, 2), .22), (A(.93, 0), .09)]),
    ('braquial', .052, 2, [(A(.52, 60), .08), (A(.70, 54), .13), (A(.90, 46), .10)]),
    ('triceps', .088, 2.5, [(A(.22, 132), .10), (A(.46, 126), .22), (A(.70, 142), .11)]),
    ('triceps', .080, 2.5, [(A(.20, 196), .12), (A(.48, 192), .22), (A(.76, 184), .11)]),
    ('triceps', .034, 2, [(A(.76, 160), .13), (A(.96, 172), .11)]),
    ('radial', .072, 2, [(A(.80, 62), .10), (W(.14, 38), .19), (W(.40, 46), .16), (W(.74, 40), .05)]),
    ('extensor', .054, 2, [(W(.06, 92), .10), (W(.30, 90), .15), (W(.74, 88), .06)]),
    ('extensor', .046, 2, [(W(.08, 136), .09), (W(.34, 136), .13), (W(.78, 130), .05)]),
    ('flexor', .058, 2, [(W(.04, -48), .13), (W(.27, -42), .20), (W(.74, -58), .06)]),
    ('flexor', .054, 2, [(W(.04, -112), .13), (W(.27, -108), .19), (W(.76, -96), .06)]),
    ('flexor', .044, 2, [(W(.04, 180), .12), (W(.30, 184), .15), (W(.80, 184), .06)]),
    ('abdome', .060, 5, [(F(.30, 3.30), .245), (F(.31, 3.12), .25)]),
    ('abdome', .062, 5, [(F(.30, 2.74), .24), (F(.31, 2.60), .245)]),
    ('abdome', .056, 5, [(F(.29, 2.22), .23), (F(.29, 2.08), .23)]),
    ('abdome', .040, 4, [(F(.26, 1.64), .22), (F(.22, 1.10), .19), (F(.12, .45), .10)]),
    ('serratil', .031, 2, [(D(.22, 4.02), .12), (D(.62, 3.86), .14), (D(.92, 3.66), .07)]),
    ('serratil', .032, 2, [(D(.22, 3.66), .12), (D(.60, 3.50), .14), (D(.94, 3.30), .07)]),
    ('serratil', .031, 2, [(D(.24, 3.30), .12), (D(.60, 3.14), .14), (D(.96, 2.94), .07)]),
    ('serratil', .027, 2, [(D(.26, 2.94), .11), (D(.60, 2.78), .13), (D(.94, 2.60), .07)]),
    ('obliquo', .044, 3, [(D(.42, 2.58), .18), (D(.72, 2.06), .27), (F(.82, 1.48), .16)]),
    ('obliquo', .046, 3, [(D(.02, 2.40), .16), (D(.16, 1.90), .24), (D(.40, 1.46), .16)]),
    ('dorsal', .084, 3, [(back_pit, .13), (D(-.02, 4.16), .25), (B(1.02, 3.40), .30), (B(.62, 2.62), .20), (B(.36, 2.10), .09)]),
    ('dorsal', .072, 3, [(D(-.12, 4.30), .16), (B(.80, 3.92), .27), (B(.48, 3.20), .22), (B(.32, 2.62), .10)]),
    ('trapezio', .076, 3, [(B(.14, 6.00), .12), (B(.52, 5.72), .24), (B(1.24, 5.56), .14)]),
    ('trapezio', .054, 3, [(B(.13, 5.30), .24), (B(.62, 5.28), .20), (B(1.12, 5.32), .10)]),
    ('trapezio', .052, 3, [(B(.11, 3.96), .08), (B(.24, 4.56), .17), (B(.52, 5.00), .12)]),
    ('infraespinhal', .062, 2.5, [(B(.66, 4.86), .11), (B(1.02, 4.88), .19), (B(1.46, 5.04), .13)]),
    ('redondo', .064, 2, [(B(.84, 4.42), .12), (B(1.18, 4.52), .17), (back_pit, .10)]),
    ('espinhal', .072, 2.5, [(B(.20, 1.40), .12), (B(.23, 2.20), .17), (B(.22, 3.10), .15), (B(.19, 3.86), .08)]),
    ('gluteo', .070, 3, [(B(.42, .85), .20), (B(.72, .30), .42), (B(1.05, -.10), .22)]),
    ('coxa', .076, 2, [(L(.10, 6), .13), (L(.46, 4), .27), (L(.70, 2), .19), (L(.90, 0), .08)]),
    ('coxa', .080, 2.5, [(L(.12, 68), .17), (L(.48, 54), .34), (L(.74, 44), .24), (L(.93, 32), .10)]),
    ('coxa', .092, 2, [(L(.50, -40), .10), (L(.78, -42), .25), (L(.95, -32), .13)]),
    ('sartorio', .032, 2, [(L(.02, 34), .08), (L(.40, -34), .09), (L(.80, -86), .09), (L(1.0, -100), .06)]),
    ('adutor', .050, 3, [(L(.08, -76), .20), (L(.42, -92), .27), (L(.72, -108), .10)]),
    ('posterior', .076, 2.5, [(L(.14, 166), .15), (L(.50, 150), .26), (L(.76, 138), .14), (L(.98, 122), .06)]),
    ('posterior', .076, 2.5, [(L(.14, 200), .15), (L(.50, 208), .25), (L(.76, 220), .13), (L(.98, 234), .06)]),
    ('patela', .062, 2, [(L(.965, 0), .19), (L(1.0, 0), .17)]),
    ('patela', .036, 2, [(C(.03, 0), .08), (C(.10, 0), .07)]),
    ('gemeo', .096, 2.5, [(C(.04, 200), .12), (C(.27, 210), .30), (C(.42, 212), .20), (C(.49, 208), .06)]),
    ('gemeo', .086, 2.5, [(C(.04, 160), .12), (C(.24, 148), .26), (C(.36, 148), .18), (C(.43, 152), .06)]),
    ('soleo', .050, 2, [(C(.26, 112), .08), (C(.46, 124), .14), (C(.70, 150), .06)]),
    ('soleo', .050, 2, [(C(.30, 250), .08), (C(.50, 238), .14), (C(.72, 210), .06)]),
    ('aquiles', .050, 2, [(C(.56, 180), .15), (C(.80, 180), .09), (C(.97, 180), .08)]),
    ('tibial', .058, 2, [(C(.07, 36), .11), (C(.32, 34), .17), (C(.60, 22), .11), (C(.82, 2), .05)]),
    ('fibular', .042, 2, [(C(.08, 82), .10), (C(.36, 82), .13), (C(.72, 100), .06)]),
]
# No corpo feminino o peito fica sob o top e a massa é menor.
GAIN = {'peito': .0, 'abdome': .80, 'trapezio': .75, 'deltoide': .85, 'clavicula': .9} if SEX == 'female' else {}
# Os músculos do corpo se encostam; só tendão, osso e gomo do abdome guardam a largura desenhada.
WIDE = {'abdome': 1.10, 'clavicula': 1.1, 'patela': 1.1, 'aquiles': 1.15, 'sartorio': 1.1, 'serratil': 1.12}
BASE = .82 if SEX == 'female' else 1.0


def height(p):
    """Altura do músculo em dm nos pontos `p` (já com o lado esquerdo dobrado sobre o direito)."""
    top = np.zeros(len(p), np.float32)
    acc = np.full(len(p), 1.0, np.float32)
    k = .0085
    for name, h, flat, line in MUSCLES:
        amp = h * GAIN.get(name, BASE)
        if amp <= 0:
            continue
        pts = np.array([q for q, _ in line], np.float32)
        wid = np.array([w for _, w in line], np.float32) * WIDE.get(name, 1.32)
        lo, hi = pts.min(0) - wid.max(), pts.max(0) + wid.max()
        ids = np.nonzero(((p > lo) & (p < hi)).all(1))[0]
        if not len(ids):
            continue
        q = p[ids]
        best = np.full(len(ids), 9.0, np.float32)
        for a, b, wa, wb in zip(pts[:-1], pts[1:], wid[:-1], wid[1:]):
            d = b - a
            t = np.clip(((q - a) @ d) / max(d @ d, 1e-6), 0, 1)
            r = np.linalg.norm(q - a - t[:, None] * d, axis=1) / (wa + (wb - wa) * t)
            best = np.minimum(best, r)
        dome = np.clip(1 - best ** flat, 0, 1)
        acc[ids] += np.exp(np.minimum(amp * dome / k, 30)) - 1
    return k * np.log(acc)


ys, xs = np.nonzero(M)
p = P[ys, xs].copy()
flip = np.where(p[:, 2] < 0, -1.0, 1.0).astype(np.float32)
tu, tv = TU[ys, xs].copy(), TV[ys, xs].copy()
for v in (p, tu, tv):
    v[:, 2] *= flip
eps = .022
h0 = height(p)
du = (height(p + tu * eps) - height(p - tu * eps)) / (2 * eps)
dv = (height(p + tv * eps) - height(p - tv * eps)) / (2 * eps)
# Fora do rosto, da mão e do pé.
fore = ((p - EL) @ (WR - EL)) / ((WR - EL) @ (WR - EL))
on_arm = p[:, 2] > 2.2
step = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
k = step(6.05, 5.70, p[:, 1]) * step(-7.1, -6.6, p[:, 1]) * np.where(on_arm, step(.96, .80, fore), 1)
src = base[ys, xs].astype(np.float32) / 255
old = (src[:, :2] - .502) * 2
print('sentido do mapa de origem em x e y:', [round(float(np.corrcoef(old[k > .9, i], -g[k > .9])[0, 1]), 3) for i, g in ((0, du), (1, dv))])
new = np.stack([-du, -dv], 1)
# A pele e a gordura por cima arredondam a borda do músculo: duas larguras de desfoque, só dentro da ilha.
weight = M.astype(np.float32)
soft = np.zeros_like(new)
for sigma, part in ((4, .72), (11, .80)):
    full = np.maximum(ndimage.gaussian_filter(weight, sigma), 1e-3)
    for i in (0, 1):
        img = np.zeros((N, N), np.float32)
        img[ys, xs] = new[:, i]
        soft[:, i] += part * (ndimage.gaussian_filter(img, sigma) / full)[ys, xs]
new = soft
new /= np.sqrt(1 + (new ** 2).sum(1, keepdims=True))
# Do relevo antigo fica um terço; nas costas ele tinha a mesma emenda da textura e sai todo.
keep = .33 * step(.0, .5, p[:, 0])
old_part = old * (1 - k * (1 - keep))[:, None]
mix = np.clip(old_part + new * k[:, None], -.98, .98)

# A oclusão assada muda de tom nas costuras das costas. Aqui ela vira uma média no espaço do corpo.
sample = np.nonzero(k > 0)[0][::37]
bake = cKDTree(p[sample])
d, i = bake.query(p, k=40, workers=-1)
w = np.exp(-(d / .20) ** 2) + 1e-6
occ = (w * src[sample, 2][i]).sum(1) / w.sum(1)
occ = src[:, 2] * (1 - k) + occ * k
# Sulco: quanto a pele está abaixo da vizinhança, medido no corpo e não na textura.
cells = np.unique(np.round(p[k > 0] / .035).astype(np.int32), axis=0).astype(np.float32) * .035
hc = height(cells)
grid = cKDTree(cells)
cav = np.zeros(len(cells), np.float32)
for radius, gain in ((.13, .8), (.27, .95)):
    d, i = grid.query(cells, k=64 if radius < .2 else 200, distance_upper_bound=radius * 1.8, workers=-1)
    ok = np.isfinite(d)
    w = np.exp(-(np.where(ok, d, 9) / radius) ** 2)
    m = (w * np.where(ok, hc[np.minimum(i, len(cells) - 1)], 0)).sum(1) / w.sum(1)
    cav += gain * np.clip((m - hc) / .026, 0, 1.3)
d, i = grid.query(p, k=24, workers=-1)
w = np.exp(-(d / .06) ** 2) + 1e-6
c = np.clip((w * cav[i]).sum(1) / w.sum(1), 0, 1.7) / 1.7
out = base.copy()
out[ys, xs, 0] = np.clip((mix[:, 0] / 2 + .502) * 255 + .5, 0, 255)
out[ys, xs, 1] = np.clip((mix[:, 1] / 2 + .502) * 255 + .5, 0, 255)
out[ys, xs, 2] = np.clip(occ * (1 - .60 * c * k) * 255 + .5, 0, 255)
# Espalha a borda das ilhas para o mipmap não puxar o fundo.
dist, ind = ndimage.distance_transform_edt(~M, return_indices=True)
near = (dist > 0) & (dist < 16) & (base[..., 0] != 128)
out[near] = out[ind[0][near], ind[1][near]]
Image.fromarray(out, 'RGBA').save(DST)
print(SEX, 'altura', float(h0.max()), 'inclinacao p95', float(np.percentile(np.abs(new[k > .9]), 95)), 'sulco', float(c[k > .9].mean()))
