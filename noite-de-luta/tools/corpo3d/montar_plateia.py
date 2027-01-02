#!/usr/bin/env python3
"""Torcida em 3D, parte 2 de 2: recebe a pasta gravada por assar_plateia.gd e monta os arquivos do jogo.

    python3 tools/corpo3d/montar_plateia.py /tmp/plateia [celular|pc|tudo]

Cada pessoa vestida (corpo, roupa, cabelo) vira um volume fechado, sem nada por dentro. Esse volume é enxugado até
poucas centenas de triângulos, recebe de volta os ossos do corpo e a cor das seis fotos. As ações vão numa tabela de
ossos por quadro, lida pela placa de vídeo. Só usa numpy e Pillow."""
import heapq
import json
import math
import os
import struct
import sys
import zlib
from multiprocessing import Pool

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
# Ossos que ficam e para quem vai cada osso que sai (numeração de Body3D e Human3D).
KEEP = [0, 13, 14, 1, 15, 2, 16, 17, 3, 58, 4, 20, 8, 59, 9, 21, 5, 60, 6, 7, 10, 61, 11, 12, 30, 45]
JOIN = {18: 4, 19: 9, 22: 7, 23: 12, 56: 3, 57: 8, 54: 2, 55: 2, 62: 4, 63: 9}
HEAD, CHEST, NECK = 2, 1, 15
KINDS = {
    # voxel, triângulos (de perto para longe), tamanho das fotos do corpo e da cabeça, pessoas, colunas da folha
    "celular": dict(h=0.060, tris=(1500, 560, 250), body=(256, 366), head=(128, 146), people=8, cols=4,
                    bin="data/corpo3d/plateia.bin", png="assets/corpo3d/plateia.png"),
    "pc": dict(h=0.052, tris=(1900, 640, 260), body=(448, 640), head=(224, 256), people=16, cols=4,
               bin="pc/arena/plateia.bin", png="pc/arena/plateia.png"),
}


def piece(folder, c, name):
    path = f"{folder}/{c:02d}_{name}"
    if not os.path.exists(path + ".f32"):
        return None
    v = np.fromfile(path + ".f32", np.float32).reshape(-1, 14)
    t = np.fromfile(path + ".i32", np.int32).reshape(-1, 3)
    return v, t


def photo(folder, c, name, dye=0):
    return np.asarray(Image.open(f"{folder}/{c:02d}_{name}_{dye}.png").convert("RGBA")).astype(np.float32) / 255.0


def turns(m):
    """Matriz 3x3 para quaternio (x, y, z, w), sem salto de sinal entre quadros."""
    u, _, vt = np.linalg.svd(m)
    r = u @ vt
    flip = np.linalg.det(r) < 0
    u[flip, :, 2] *= -1
    r = u @ vt
    t = np.trace(r, axis1=1, axis2=2)
    q = np.stack([1 + r[:, 0, 0] - r[:, 1, 1] - r[:, 2, 2], 1 - r[:, 0, 0] + r[:, 1, 1] - r[:, 2, 2], 1 - r[:, 0, 0] - r[:, 1, 1] + r[:, 2, 2], 1 + t], 1)
    best = np.argmax(q, 1)
    s = 0.5 / np.sqrt(np.maximum(np.take_along_axis(q, best[:, None], 1)[:, 0], 1e-9))
    a, b, c = r[:, 2, 1] - r[:, 1, 2], r[:, 0, 2] - r[:, 2, 0], r[:, 1, 0] - r[:, 0, 1]
    d, e, f = r[:, 0, 1] + r[:, 1, 0], r[:, 0, 2] + r[:, 2, 0], r[:, 1, 2] + r[:, 2, 1]
    g = np.take_along_axis(q, best[:, None], 1)[:, 0]
    pick = [np.stack([g, d, e, a], 1), np.stack([d, g, f, b], 1), np.stack([e, f, g, c], 1), np.stack([a, b, c, g], 1)]
    return np.stack(pick)[best, np.arange(len(r))] * s[:, None]


class Views:
    """Lugar de um ponto do corpo em cada foto, de 0 a 1."""

    def __init__(self, info, c):
        self.w, self.h = info["vista"]
        self.mid = info["piso"] + self.h * 0.5
        self.hw, self.hh = info["vista_cabeca"]
        self.crown = np.array(info["cabecas"][c])

    def body(self, p, back):
        u = p[:, 2] / self.w * (1.0 if back else -1.0) + 0.5
        return np.stack([u, 0.5 - (p[:, 1] - self.mid) / self.h], 1)

    def head(self, p, side):
        q = p - self.crown
        # 0 frente, 1 costas, 2 lado +Z, 3 lado -Z
        u = [-q[:, 2], q[:, 2], q[:, 0], -q[:, 0]][side]
        return np.stack([u / self.hw + 0.5, 0.5 - q[:, 1] / self.hh], 1)


def worn(img, uv):
    """A foto de tintas lisas diz onde há roupa de verdade: o resto da malha de pano é recortado na luta."""
    hh, ww = img.shape[:2]
    x = np.clip((uv[:, 0] * ww).astype(int), 0, ww - 1)
    y = np.clip((uv[:, 1] * hh).astype(int), 0, hh - 1)
    px = img[y, x]
    return (np.abs(px[:, 0] - px[:, 2]) > 0.30) & (px[:, 3] > 0.5)


def scatter(v, t, step):
    """Pontos espalhados por cima dos triângulos, nunca mais longe um do outro que `step`."""
    a, b, c = v[t[:, 0], :3], v[t[:, 1], :3], v[t[:, 2], :3]
    edge = np.sqrt(np.maximum(np.maximum(((a - b) ** 2).sum(1), ((b - c) ** 2).sum(1)), ((c - a) ** 2).sum(1)))
    n = np.clip(np.ceil(edge / step).astype(int), 1, 40)
    out = []
    for k in np.unique(n):
        sel = n == k
        i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1), indexing="ij")
        ok = i + j <= k
        wa, wb = (i[ok] / k)[None, :, None], (j[ok] / k)[None, :, None]
        out.append((a[sel][:, None] * wa + b[sel][:, None] * wb + c[sel][:, None] * (1 - wa - wb)).reshape(-1, 3))
    return np.concatenate(out)


def grow(m):
    o = m.copy()
    o[1:] |= m[:-1]
    o[:-1] |= m[1:]
    o[:, 1:] |= m[:, :-1]
    o[:, :-1] |= m[:, 1:]
    o[:, :, 1:] |= m[:, :, :-1]
    o[:, :, :-1] |= m[:, :, 1:]
    return o


def blur(f, sigma):
    r = max(1, int(math.ceil(sigma * 2.5)))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    for ax in range(3):
        f = np.moveaxis(f, ax, 0)
        g = np.zeros_like(f)
        for i, w in enumerate(k):
            d = i - r
            if d == 0:
                g += w * f
            elif d > 0:
                g[:-d] += w * f[d:]
            else:
                g[-d:] += w * f[:d]
        f = np.moveaxis(g, 0, ax)
    return f


def solid(pts, hair, h):
    lo = pts.min(0) - h * 5
    dims = np.ceil((pts.max(0) + h * 5 - lo) / h).astype(int)
    shell = np.zeros(dims, bool)
    q = ((pts - lo) / h).astype(int)
    shell[q[:, 0], q[:, 1], q[:, 2]] = True
    thick = grow(shell)
    if len(hair):
        # Mechas separadas viram um volume só.
        q = ((hair - lo) / h).astype(int)
        m = np.zeros(dims, bool)
        m[q[:, 0], q[:, 1], q[:, 2]] = True
        reach = max(1, int(round(0.11 / h)))
        for _ in range(reach):
            m = grow(m)
        out = ~m
        for _ in range(reach):
            out = grow(out)
        thick |= ~out
        shell |= ~out
        thick |= grow(shell)
    outside = np.zeros(dims, bool)
    outside[0] = outside[-1] = True
    outside[:, 0] = outside[:, -1] = True
    outside[:, :, 0] = outside[:, :, -1] = True
    free = ~thick
    outside &= free
    while True:
        nxt = grow(outside) & free
        if nxt.sum() == outside.sum():
            break
        outside = nxt
    full = ~grow(outside) | shell
    if len(hair):
        # Vão entre a cortina de cabelo e o pescoço: cercado dos quatro lados e por cima não aparece.
        top = int((pts[:, 1].max() - 2.6 - lo[1]) / h)
        for _ in range(2):
            hid = np.ones(dims, bool)
            for ax, flip in ((0, 0), (0, 1), (2, 0), (2, 1), (1, 1)):
                f = np.flip(full, ax) if flip else full
                acc = np.logical_or.accumulate(f, axis=ax)
                hid &= np.flip(acc, ax) if flip else acc
            hid[:, :top] = False
            full |= hid
    return full, lo


def nets(f, lo, h):
    """Superfície lisa do volume (surface nets): um vértice por cubo que a superfície atravessa."""
    on = f > 0.5
    nx, ny, nz = f.shape
    idx = -np.ones((nx - 1, ny - 1, nz - 1), np.int64)
    acc = np.zeros((nx - 1, ny - 1, nz - 1, 3))
    cnt = np.zeros((nx - 1, ny - 1, nz - 1))
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    cut = lambda o: f[o[0]:nx - 1 + o[0], o[1]:ny - 1 + o[1], o[2]:nz - 1 + o[2]]
    for a in corners:
        for ax in range(3):
            if a[ax]:
                continue
            b = list(a)
            b[ax] = 1
            fa, fb = cut(a), cut(b)
            hit = (fa > 0.5) != (fb > 0.5)
            s = np.where(hit, (0.5 - fa) / np.where(hit, fb - fa, 1.0), 0.0)
            for d in range(3):
                acc[..., d] += np.where(hit, a[d] + (s if d == ax else 0.0), 0.0)
            cnt += hit
    use = cnt > 0
    idx[use] = np.arange(use.sum())
    cell = np.argwhere(use)
    v = lo + (cell + 0.5 + acc[use] / cnt[use][:, None]) * h
    tris = []
    for ax in range(3):
        o = [0, 0, 0]
        o[ax] = 1
        a = on[: nx - o[0], : ny - o[1], : nz - o[2]]
        b = on[o[0]:, o[1]:, o[2]:]
        for flip in (False, True):
            e = np.argwhere((a & ~b) if not flip else (~a & b))
            u, w = [(1, 2), (2, 0), (0, 1)][ax]
            ok = (e[:, u] > 0) & (e[:, w] > 0)
            e = e[ok]
            at = lambda du, dw: idx[tuple((e - np.eye(3, dtype=int)[u] * du - np.eye(3, dtype=int)[w] * dw).T)]
            q = [at(1, 1), at(0, 1), at(0, 0), at(1, 0)]
            if flip:
                q = q[::-1]
            tris += [np.stack([q[0], q[1], q[2]], 1), np.stack([q[0], q[2], q[3]], 1)]
    t = np.concatenate(tris)
    return v, t[(t >= 0).all(1)]


def thin(v, t, target, care):
    """Enxuga a malha juntando pontas de aresta pelo menor erro de superfície (Garland e Heckbert)."""
    v = [tuple(map(float, p)) for p in v]
    care = care.tolist()
    faces = [list(map(int, f)) for f in t]
    near = [set() for _ in v]
    quad = [[0.0] * 10 for _ in v]
    for k, (a, b, c) in enumerate(faces):
        for i in (a, b, c):
            near[i].add(k)
        ax, ay, az = v[a]
        ux, uy, uz = v[b][0] - ax, v[b][1] - ay, v[b][2] - az
        wx, wy, wz = v[c][0] - ax, v[c][1] - ay, v[c][2] - az
        x, y, z = uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx
        l = math.sqrt(x * x + y * y + z * z) or 1e-12
        x, y, z = x / l, y / l, z / l
        d = -(x * ax + y * ay + z * az)
        g = l * 0.5 * (care[a] + care[b] + care[c]) / 3.0
        q = (x * x * g, x * y * g, x * z * g, x * d * g, y * y * g, y * z * g, y * d * g, z * z * g, z * d * g, d * d * g)
        for i in (a, b, c):
            m = quad[i]
            for j in range(10):
                m[j] += q[j]

    def cost(a, b):
        q = [m + n for m, n in zip(quad[a], quad[b])]
        pa, pb = v[a], v[b]
        mid = ((pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2, (pa[2] + pb[2]) / 2)
        spots = [mid, pa, pb]
        a00, a01, a02, b0, a11, a12, b1, a22, b2, _ = q
        c00, c01, c02 = a11 * a22 - a12 * a12, a02 * a12 - a01 * a22, a01 * a12 - a02 * a11
        det = a00 * c00 + a01 * c01 + a02 * c02
        if abs(det) > 1e-9 * (a00 + a11 + a22) ** 3:
            c11, c12, c22 = a00 * a22 - a02 * a02, a01 * a02 - a00 * a12, a00 * a11 - a01 * a01
            p = (-(c00 * b0 + c01 * b1 + c02 * b2) / det, -(c01 * b0 + c11 * b1 + c12 * b2) / det, -(c02 * b0 + c12 * b1 + c22 * b2) / det)
            span = (pa[0] - pb[0]) ** 2 + (pa[1] - pb[1]) ** 2 + (pa[2] - pb[2]) ** 2
            if (p[0] - mid[0]) ** 2 + (p[1] - mid[1]) ** 2 + (p[2] - mid[2]) ** 2 < span * 1.5:
                spots = [p]
        best = None
        for x, y, z in spots:
            e = q[0] * x * x + 2 * q[1] * x * y + 2 * q[2] * x * z + 2 * q[3] * x + q[4] * y * y + 2 * q[5] * y * z + 2 * q[6] * y \
                + q[7] * z * z + 2 * q[8] * z + q[9]
            if best is None or e < best[0]:
                best = (e, (x, y, z))
        # Aresta comprida espera um pouco mais: evita agulhas compridas.
        long_ = (pa[0] - pb[0]) ** 2 + (pa[1] - pb[1]) ** 2 + (pa[2] - pb[2]) ** 2
        return best[0] + long_ * 2e-5 * (care[a] + care[b]), best[1]

    stamp = [0] * len(v)
    heap = []
    seen = set()
    for f in faces:
        for i in range(3):
            a, b = f[i], f[(i + 1) % 3]
            k = (a, b) if a < b else (b, a)
            if k not in seen:
                seen.add(k)
                e, p = cost(*k)
                heap.append((e, k[0], k[1], 0, 0, p))
    heapq.heapify(heap)
    alive = len(faces)
    dead = [False] * len(faces)
    gone = [False] * len(v)

    def flips(i, j, p):
        for k in near[i]:
            f = faces[k]
            if j in f:
                continue
            o = [v[n] for n in f]
            s = f.index(i)
            r = list(o)
            r[s] = p
            n0 = _cross(o)
            n1 = _cross(r)
            dot = n0[0] * n1[0] + n0[1] * n1[1] + n0[2] * n1[2]
            l0 = n0[0] ** 2 + n0[1] ** 2 + n0[2] ** 2
            l1 = n1[0] ** 2 + n1[1] ** 2 + n1[2] ** 2
            if dot <= 0.25 * math.sqrt(l0 * l1) or l1 < 1e-12:
                return True
        return False

    while alive > target and heap:
        e, a, b, sa, sb, p = heapq.heappop(heap)
        if gone[a] or gone[b] or stamp[a] != sa or stamp[b] != sb:
            continue
        ring_a = {n for k in near[a] for n in faces[k]}
        ring_b = {n for k in near[b] for n in faces[k]}
        if len((ring_a & ring_b) - {a, b}) != 2 or flips(a, b, p) or flips(b, a, p):
            continue
        v[a] = p
        care[a] = max(care[a], care[b])
        quad[a] = [m + n for m, n in zip(quad[a], quad[b])]
        gone[b] = True
        for k in list(near[b]):
            f = faces[k]
            if a in f:
                dead[k] = True
                alive -= 1
                for n in f:
                    near[n].discard(k)
            else:
                f[f.index(b)] = a
                near[a].add(k)
        near[b].clear()
        stamp[a] += 1
        for n in {n for k in near[a] for n in faces[k]} - {a}:
            k = (a, n) if a < n else (n, a)
            e, p = cost(*k)
            heapq.heappush(heap, (e, k[0], k[1], stamp[k[0]], stamp[k[1]], p))
    left = np.array([f for f, d in zip(faces, dead) if not d])
    used = np.unique(left)
    back = -np.ones(len(v), int)
    back[used] = np.arange(len(used))
    return np.array([v[i] for i in used]), back[left], np.array([care[i] for i in used])


def _cross(o):
    a, b, c = o
    ux, uy, uz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    wx, wy, wz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
    return (uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx)


def sample(f, lo, h, p):
    q = (p - lo) / h - 0.5
    i = np.clip(np.floor(q).astype(int), 0, np.array(f.shape) - 2)
    s = q - i
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = np.abs(1 - dx - s[:, 0]) * np.abs(1 - dy - s[:, 1]) * np.abs(1 - dz - s[:, 2])
                out = out + w * f[i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz]
    return out


def person(folder, info, c, cfg):
    eyes = Views(info, c)
    dyed = [photo(folder, c, "frente", 1), photo(folder, c, "costas", 1)]
    parts, pts = [], []
    for name in ("corpo", "cabeca", "roupa", "cabelo0", "cabelo1", "solto"):
        got = piece(folder, c, name)
        if got is None:
            continue
        v, t = got
        if name == "roupa":
            keep = worn(dyed[0], eyes.body(v[:, :3], False)) | worn(dyed[1], eyes.body(v[:, :3], True))
            t = t[keep[t].all(1)]
        if name == "solto":
            # A ponta do cabelo acompanha o peito; a raiz, a cabeça.
            low = np.clip((eyes.crown[1] - 0.55 - v[:, 1]) / 1.1, 0, 1)
            v = v.copy()
            v[:, 7] = CHEST
            v[:, 11] = low * 0.85
            v[:, 10] = 1 - low * 0.85
        spread = scatter(v, t, cfg["h"] * 0.55)
        pts.append(spread)
        if name == "solto":
            hair = spread
        parts.append(v[np.unique(t)])
    h = cfg["h"]
    loose = hair if "hair" in locals() else np.zeros((0, 3))
    full, lo = solid(np.concatenate(pts), loose, h)
    f = blur(full.astype(np.float32), 0.75)
    v, t = nets(f, lo, h)
    soft = blur(full.astype(np.float32), 1.5)
    crown = eyes.crown
    q = v - crown
    face = (np.abs(q[:, 1]) < 0.85) & (np.abs(q[:, 2]) < 0.8)
    hand = (np.abs(v[:, 2]) > 1.9) & (v[:, 1] < 5.2)
    care = np.where(face, np.where(q[:, 0] > 0.0, 7.0, 4.0), np.where(hand, 2.6, 1.0))
    n0 = len(t)
    src = np.concatenate(parts)
    out = []
    for target in cfg["tris"]:
        v, t, care = thin(v, t, target, care)
        # Normal pelo volume, não pela malha enxugada: a luz corre lisa.
        n = -np.stack([sample(soft, lo, h, v + d) - sample(soft, lo, h, v - d) for d in np.eye(3) * h * 0.9], 1)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        ids, ws = bones(src, v)
        out.append(pack_uv(v, t, n, ids, ws, eyes))
    return out, n0


def bones(src, v):
    final = np.zeros(64, int)
    for b in range(64):
        k = b
        if b in JOIN:
            k = JOIN[b]
        elif 24 <= b < 39:
            k = 30 if b >= 27 else 20   # dedos andam juntos; o polegar segue a mão
        elif 39 <= b < 54:
            k = 45 if b >= 42 else 21
        final[b] = KEEP.index(k)
    dense = np.zeros((len(v), len(KEEP)))
    for s in range(0, len(v), 64):
        d = ((v[s:s + 64, None] - src[None, :, :3]) ** 2).sum(2)
        o = np.argpartition(d, 8, axis=1)[:, :8]
        g = 1.0 / (np.take_along_axis(d, o, 1) + 1e-4)
        g /= g.sum(1, keepdims=True)
        for j in range(8):
            for k in range(4):
                np.add.at(dense, (np.arange(s, min(s + 64, len(v))), final[src[o[:, j], 6 + k].astype(int)]), g[:, j] * src[o[:, j], 10 + k])
    top = np.argsort(-dense, axis=1)[:, :3]
    w = np.take_along_axis(dense, top, 1)
    w /= w.sum(1, keepdims=True)
    return top, w


def pack_uv(v, t, n, ids, ws, eyes):
    """Cada triângulo escolhe a foto que o vê de frente. Retorna vértices já repartidos por foto."""
    fn = n[t].mean(1)
    q = v - eyes.crown
    top = (q[:, 1] > -0.80) & (np.abs(q[:, 2]) < 0.95)
    on_head = top[t].all(1)
    view = np.where(fn[:, 0] >= 0, 0, 1)
    score = np.stack([fn[:, 0] * 1.18 + 0.06, -fn[:, 0], fn[:, 2], -fn[:, 2]], 1)
    view = np.where(on_head, 2 + np.argmax(score, 1), view)
    keys, out = {}, []
    tris = np.zeros_like(t)
    uv = [eyes.body(v, False), eyes.body(v, True)] + [eyes.head(v, k) for k in range(4)]
    for i, f in enumerate(t):
        for j in range(3):
            k = (int(f[j]), int(view[i]))
            if k not in keys:
                keys[k] = len(out)
                out.append(k)
            tris[i, j] = keys[k]
    at = np.array([k[0] for k in out])
    see = np.array([k[1] for k in out])
    coords = np.stack([uv[s][a] for a, s in out])
    return dict(v=v[at], n=n[at], b=ids[at], w=ws[at], uv=coords, view=see, t=tris)


# --- Fotos -----------------------------------------------------------------------------------------------------

def soak(rgb, a, rounds):
    """A cor da borda escorre para fora da pessoa: o filtro da placa nunca lê fundo."""
    a = (a > 0.9).astype(np.float32)
    rgb = rgb * a[..., None]
    for _ in range(rounds):
        sa, sc = np.zeros_like(a), np.zeros_like(rgb)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            sa += np.roll(a, (dy, dx), (0, 1))
            sc += np.roll(rgb, (dy, dx), (0, 1))
        fill = (a < 0.5) & (sa > 0)
        rgb[fill] = sc[fill] / sa[fill][..., None]
        a[fill] = 1.0
    rgb[a < 0.5] = np.array([0.45, 0.33, 0.27])
    return rgb


def around(z, r):
    """Média da vizinhança quadrada de raio `r`."""
    z = z.astype(np.float32)
    for ax in (0, 1):
        pad = [(0, 0)] * z.ndim
        pad[ax] = (r + 1, r)
        s = np.cumsum(np.pad(z, pad, mode="edge"), axis=ax, dtype=np.float64)
        z = ((np.take(s, range(2 * r + 1, s.shape[ax]), ax) - np.take(s, range(0, s.shape[ax] - 2 * r - 1), ax)) / (2 * r + 1)).astype(np.float32)
    return z


def smooth(x, m, r):
    """Média larga só dentro da máscara."""
    on = m[..., None] if x.ndim > 2 else m
    for _ in range(2):
        x = around(x * on, r) / np.maximum(around(on, r), 1e-4)
    return x


def dress(folder, info, c, name, size, head):
    """Cor da pele e do cabelo como está; pano em cinza, com A dizendo quem é quem: 0 calça, 0,45 camisa, 1 pessoa
    (nessa ordem o filtro da placa nunca inventa pele entre a camisa e a calça)."""
    img = photo(folder, c, name)
    eyes = Views(info, c)
    rgb, a = img[..., :3].copy(), img[..., 3]
    hh, ww = a.shape
    kind = np.full(a.shape, 1.0, np.float32)
    dye = photo(folder, c, name, 1)
    # A tinta muda a cor do pano e só dele: o que foi para o vermelho é camisa, o que foi para o azul é calça.
    turn = (dye[..., 0] - dye[..., 2]) - (rgb[..., 0] - rgb[..., 2])
    cloth, pants = turn > 0.16, turn < -0.16
    # Costura e barra escuras quase não mudam de cor: o que está cercado de pano é pano.
    skin = (rgb[..., 0] - rgb[..., 2]) > 0.12
    cloth |= (around(cloth, 4) > 0.55) & ~pants & ~skin
    pants |= (around(pants, 4) > 0.55) & ~cloth & ~skin
    if not head:
        y = info["piso"] + eyes.h - (np.arange(hh) + 0.5) / hh * eyes.h
        hem = 4.02 if c % 3 else 3.86
        shirt = pants & (y > hem)[:, None]
        # Barra da camisa por fora da calça: um risco de sombra logo abaixo dela.
        under = pants & ((y <= hem) & (y > hem - 0.09))[:, None]
        rgb[under] *= 0.62
        lum = rgb.mean(2)
        if shirt.any() and cloth.any():
            rgb[shirt] *= (np.median(lum[cloth]) / max(np.median(lum[shirt]), 1e-3))
        cloth |= shirt
        pants &= ~shirt
    lum = rgb.mean(2)
    for m, v, mid in ((cloth, 0.45, 0.74), (pants, 0.0, 0.70)):
        if not m.any():
            continue
        base = smooth(lum, m, hh // 40)
        flat = np.median(lum[m])
        # Dobras ficam; manchas largas do pano amassado perdem força.
        shade = (flat + 0.26 * (base - flat) + 0.85 * (lum - base)) / flat * mid
        rgb[m] = np.clip(shade, 0.05, 1.0)[m][:, None]
        kind[m] = v
    # Pele e cabelo encostados no pano guardam um fio claro dele: a cor vem de um pouco mais para dentro.
    person = (a > 0.6) & ~cloth & ~pants
    inner = person & (around(cloth | pants, 2) < 0.01)
    band = person & ~inner & (around(inner, 5) > 0.02)
    rgb[band] = smooth(rgb, inner, 5)[band]
    rgb[person] = np.maximum(rgb[person], 0.035)
    kind = np.where(a > 0.6, kind, 1.0)
    pair = np.concatenate([soak(rgb, a, hh // 24), spill(kind, a, hh // 24)[..., None]], 2)
    out = Image.fromarray((np.clip(pair, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    # Reduz cor e máscara separadas: a máscara não pode apagar a cor.
    r, g, b, k = [Image.fromarray(np.asarray(out)[..., i]).resize(size, Image.LANCZOS if i < 3 else Image.BOX) for i in range(4)]
    return np.stack([np.asarray(x) for x in (r, g, b, k)], 2)


def spill(kind, a, rounds):
    a = (a > 0.6)
    k = kind.copy()
    for _ in range(rounds):
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            b, q = np.roll(a, (dy, dx), (0, 1)), np.roll(k, (dy, dx), (0, 1))
            fill = ~a & b
            k[fill] = q[fill]
            a = a | fill
    return k


def uv_of(m, spots, shape):
    box = np.array(spots + [(0, 0, 1, 1)], float)[np.minimum(m["view"], 6)]
    return (box[:, :2] + np.clip(m["uv"], 0.006, 0.994) * box[:, 2:]) / np.array([shape[1], shape[0]])


def prop(m, mov, joints, clips, frames):
    """Telefone na mão esquerda: tela para o rosto, lanterna para a jaula. Só aparece nas ações de filmar."""
    k = KEEP.index(20)
    first = mov[clips.index("celular") * (frames + 1), k]
    at = first[:, :3] @ joints[k] + first[:, 3] + np.array([-0.07, 0.43, -0.02])
    back = np.linalg.inv(first[:, :3])
    corner = [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)]
    v, uv, tris = [], [], []
    for side in (0, 1):
        for u, w in corner:
            p = at + np.array([0.035 * (1 if side else -1), w * 0.66, u * 0.33])
            v.append(back @ (p - first[:, 3]))
            uv.append((-1.0 - side * 2 + (u + 0.5) * 0.5, w + 0.5))
        o = len(m["v"]) + side * 4
        quad = [[o, o + 1, o + 2], [o, o + 2, o + 3]]
        tris += quad if side else [t[::-1] for t in quad]
    n = len(v)
    m["v"] = np.concatenate([m["v"], np.array(v)])
    m["n"] = np.concatenate([m["n"], np.tile([[0.0, 1.0, 0.0]], (n, 1))])
    m["b"] = np.concatenate([m["b"], np.tile([[k, 0, 0]], (n, 1))])
    m["w"] = np.concatenate([m["w"], np.tile([[1.0, 0.0, 0.0]], (n, 1))])
    m["uv"] = np.concatenate([m["uv"], np.array(uv)])
    m["view"] = np.concatenate([m["view"], np.full(n, 6)])
    m["t"] = np.concatenate([m["t"], np.array(tris)])


def chair(m, seat):
    """Cadeira simples que não se mexe com a pessoa: osso nenhum, coordenada de foto abaixo de -5."""
    def box(lo, hi, skip):
        lo, hi = np.array(lo), np.array(hi)
        for ax in range(3):
            for side in (0, 1):
                if (ax, side) in skip:
                    continue
                u, w = (ax + 1) % 3, (ax + 2) % 3
                n = np.zeros(3)
                n[ax] = 1 if side else -1
                q = []
                for a, b in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    p = lo.copy()
                    p[ax] = hi[ax] if side else lo[ax]
                    p[u] = hi[u] if a else lo[u]
                    p[w] = hi[w] if b else lo[w]
                    q.append(p)
                yield q if side else q[::-1], n
    low = {(1, 0)}
    parts = [((-0.72, seat - 0.14, -0.86), (0.98, seat, 0.86), low), ((-0.92, seat + 0.55, -0.86), (-0.78, seat + 1.95, 0.86), set())]
    for x in (-0.66, 0.84):
        for z in (-0.78, 0.70):
            parts.append(((x, -0.1, z), (x + 0.09, seat - 0.14, z + 0.09), {(1, 0), (1, 1)}))
    v, nn, t = [], [], []
    for lo, hi, skip in parts:
        for q, n in box(np.array(lo, float), np.array(hi, float), skip):
            o = len(m["v"]) + len(v)
            v += q
            nn += [n] * 4
            t += [[o, o + 2, o + 1], [o, o + 3, o + 2]]
    k = len(v)
    m["v"] = np.concatenate([m["v"], np.array(v)])
    m["n"] = np.concatenate([m["n"], np.array(nn)])
    m["b"] = np.concatenate([m["b"], np.zeros((k, 3), int)])
    m["w"] = np.concatenate([m["w"], np.zeros((k, 3))])
    m["uv"] = np.concatenate([m["uv"], np.tile([[-6.0, 0.5]], (k, 1))])
    m["view"] = np.concatenate([m["view"], np.full(k, 6)])
    m["t"] = np.concatenate([m["t"], np.array(t)])


def one(job):
    folder, info, c, cfg = job
    levels, n0 = person(folder, info, c, cfg)
    tiles = [dress(folder, info, c, name, cfg["head"] if k >= 2 else cfg["body"], k >= 2)
             for k, name in enumerate(("frente", "costas", "rosto", "nuca", "lado_e", "lado_d"))]
    return levels, n0, tiles


def build(folder, kind):
    cfg = KINDS[kind]
    info = json.load(open(folder + "/info.json"))
    count = min(cfg["people"], len(info["pessoas"]))
    bw, bh = cfg["body"]
    hw, hh = cfg["head"]
    cw, ch = bw * 2, bh + hh
    rows = (count + cfg["cols"] - 1) // cfg["cols"]
    sheet = np.zeros((ch * rows, cw * cfg["cols"], 4), np.uint8)
    frames = info["quadros"]
    clips = info["acoes"]
    table = np.zeros((1 + len(clips) * (frames + 1), len(KEEP) * 2 * count, 4), np.float16)
    heads, blob = [], b""
    with Pool(4) as pool:
        made = pool.map(one, [(folder, info, c, cfg) for c in range(count)], 1)
    for c in range(count):
        levels, n0, tiles = made[c]
        x0, y0 = (c % cfg["cols"]) * cw, (c // cfg["cols"]) * ch
        spots = [(x0, y0, bw, bh), (x0 + bw, y0, bw, bh)] + [(x0 + hw * k, y0 + bh, hw, hh) for k in range(4)]
        for name, k in (("frente", 0), ("costas", 1), ("rosto", 2), ("nuca", 3), ("lado_e", 4), ("lado_d", 5)):
            x, y, w, h = spots[k]
            sheet[y:y + h, x:x + w] = tiles[k]
        mov = np.fromfile(f"{folder}/{c:02d}_mov.f32", np.float32).reshape(len(clips), frames, -1, 3, 4)[:, :, KEEP]
        joints = np.fromfile(f"{folder}/{c:02d}_juntas.f32", np.float32).reshape(-1, 3)[KEEP]
        mov = np.concatenate([mov, mov[:, :1]], 1).reshape(len(clips) * (frames + 1), len(KEEP), 3, 4)
        base = c * len(KEEP) * 2
        for k in range(len(KEEP)):
            q = turns(mov[:, k, :, :3].astype(np.float64))
            for i in range(1, len(q)):
                if (q[i] * q[i - 1]).sum() < 0:
                    q[i] *= -1
            table[1:, base + k * 2] = q
            table[1:, base + k * 2 + 1, :3] = (mov[:, k, :, :3] @ joints[k]) + mov[:, k, :, 3]
            table[0, base + k * 2, :3] = joints[k]
        first = mov[clips.index("senta") * (frames + 1), 0]
        seat = float((first[:, :3] @ joints[0] + first[:, 3])[1]) - 0.40
        ready = []
        for m in levels:
            # O lado de fora é o que se vê no sentido do relógio.
            p, q, r = (m["v"][m["t"][:, k]] for k in range(3))
            wrong = (np.cross(q - p, r - p) * m["n"][m["t"]].mean(1)).sum(1) > 0
            m["t"][wrong] = m["t"][wrong][:, ::-1]
            prop(m, mov, joints, clips, frames)
            chair(m, seat)
            uv = np.where(m["view"][:, None] < 6, uv_of(m, spots, sheet.shape), m["uv"])
            bone = np.concatenate([m["b"], np.full((len(m["b"]), 1), c)], 1).astype(np.uint8)
            wt = np.round(m["w"] * 255).astype(int)
            wt[:, 0] += np.where(wt.sum(1) > 0, 255 - wt.sum(1), 0)
            wt = np.concatenate([wt, np.zeros((len(wt), 1), int)], 1).astype(np.uint8)
            ready.append({"v": len(m["v"]), "t": len(m["t"]), "em": len(blob)})
            blob += m["v"].astype("<f4").tobytes() + m["n"].astype("<f4").tobytes() + uv.astype("<f4").tobytes() + bone.tobytes() \
                + wt.tobytes() + m["t"].astype("<i4").tobytes()
        heads.append({"fem": bool(info["pessoas"][c]["fem"]), "terno": bool(info["pessoas"][c].get("terno")), "malhas": ready})
        print(f"{kind} {c}: {n0} -> {[r['t'] for r in ready]} triângulos, {[r['v'] for r in ready]} vértices", flush=True)
    top = {"pessoas": heads, "acoes": clips, "quadros": frames, "ossos": len(KEEP), "largura": table.shape[1], "linhas": table.shape[0], "tabela": len(blob)}
    raw = blob + table.astype("<f2").tobytes()
    packed = zlib.compress(raw, 9)
    js = json.dumps(top).encode()
    os.makedirs(os.path.dirname(f"{GAME}/{cfg['bin']}"), exist_ok=True)
    with open(f"{GAME}/{cfg['bin']}", "wb") as f:
        f.write(b"PLT1" + struct.pack("<II", len(js), len(raw)) + js + packed)
    Image.fromarray(sheet, "RGBA").save(f"{GAME}/{cfg['png']}", optimize=True)
    print(kind, sheet.shape, os.path.getsize(f"{GAME}/{cfg['bin']}") // 1024, "KB +", os.path.getsize(f"{GAME}/{cfg['png']}") // 1024, "KB")


if __name__ == "__main__":
    what = sys.argv[2] if len(sys.argv) > 2 else "tudo"
    for k in KINDS:
        if what in ("tudo", k):
            build(sys.argv[1], k)
