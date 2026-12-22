"""Leitura do data/modelagem/pontos.bin e a mesma conta de scripts/generation/face_points.gd,
em Python, para calibrar e conferir o jogo fora do Godot."""
import struct

import numpy as np

import medir

EYE_A = medir.P[468]
EYE_B = medir.P[473]


def load(path):
    b = open(path, "rb").read()
    assert b[:4] == b"CPP1"
    at = 4
    n, k, levels, trees, depth, pool = struct.unpack_from("<6I", b, at)
    at += 24
    work = struct.unpack_from("<f", b, at)[0]
    at += 4
    mean = np.frombuffer(b, "<f4", n * 2, at).reshape(n, 2)
    at += n * 8
    basis = np.frombuffer(b, "<f4", n * 2 * k, at).reshape(n * 2, k)
    at += n * 2 * k * 4
    box = np.frombuffer(b, "<f4", 6, at)
    at += 24
    W = np.frombuffer(b, "<f4", (n * 2) ** 2, at).reshape(n * 2, n * 2)
    at += (n * 2) ** 2 * 4
    bias = np.frombuffer(b, "<f4", n * 2, at)
    at += n * 2 * 4
    nodes = (1 << depth) - 1
    leaves = 1 << depth
    lv = []
    for _ in range(levels):
        anchor = np.zeros(pool, int)
        off = np.zeros((pool, 2), np.float32)
        for p in range(pool):
            anchor[p], off[p, 0], off[p, 1] = struct.unpack_from("<Bff", b, at)
            at += 9
        tr = []
        for _ in range(trees):
            sp = []
            for _ in range(nodes):
                sp.append(struct.unpack_from("<HHf", b, at))
                at += 8
            leaf = np.frombuffer(b, "<f2", leaves * k, at).reshape(leaves, k).astype(np.float32)
            at += leaves * k * 2
            tr.append((sp, leaf))
        lv.append((anchor, off, tr))
    return {"n": n, "k": k, "depth": depth, "work": work, "mean": mean, "basis": basis, "box": box, "W": W,
            "bias": bias, "levels": lv}


def similarity(mean, cur):
    mc = mean.mean(0)
    cc = cur.mean(0)
    m = mean - mc
    d = cur - cc
    norm = (m ** 2).sum()
    p = (m * d).sum() / norm
    q = (m[:, 0] * d[:, 1] - m[:, 1] * d[:, 0]).sum() / norm
    return p, q


def run(model, gray, c, s):
    h, w = gray.shape
    cur = model["mean"] * s + c
    for anchor, off, trees in model["levels"]:
        a, bq = similarity(model["mean"], cur)
        q = cur[anchor]
        x = np.clip(np.round(q[:, 0] + a * off[:, 0] - bq * off[:, 1]), 0, w - 1).astype(int)
        y = np.clip(np.round(q[:, 1] + bq * off[:, 0] + a * off[:, 1]), 0, h - 1).astype(int)
        feat = gray[y, x].astype(np.float32)
        delta = np.zeros(model["k"], np.float32)
        for sp, leaf in trees:
            j = 0
            for d in range(model["depth"]):
                u, v, t = sp[(1 << d) - 1 + j]
                j = 2 * j + (0 if feat[u] - feat[v] > t else 1)
            delta += leaf[j]
        step = (model["basis"] @ delta).reshape(-1, 2)
        cur = cur + np.stack([a * step[:, 0] - bq * step[:, 1], bq * step[:, 0] + a * step[:, 1]], 1)
    return cur


def fit(model, gray, face):
    """face = (x, y, w, h) na imagem cinza. Devolve os 60 pontos (pixels)."""
    from PIL import Image
    x, y, w, h = face
    box = model["box"]
    center = np.array([x + w / 2, y + h / 2]) + box[:2] * w
    scale = box[2] * w
    k = model["work"] / scale
    half = scale * 3.2
    H, Wd = gray.shape
    x0, y0 = int(max(0, center[0] - half)), int(max(0, center[1] - half))
    x1, y1 = int(min(Wd, center[0] + half)), int(min(H, center[1] + half))
    crop = gray[y0:y1, x0:x1]
    cw, ch = max(8, round(crop.shape[1] * k)), max(8, round(crop.shape[0] * k))
    small = np.asarray(Image.fromarray(crop).resize((cw, ch), Image.BILINEAR))
    kx, ky = cw / crop.shape[1], ch / crop.shape[0]
    c = (center - [x0, y0]) * [kx, ky]
    s = scale * kx
    runs = [run(model, small, c + np.array(j[:2]) * s, s * np.exp(j[2])) for j in [(0, 0, 0), (0.03, -0.02, 0.04), (-0.03, 0.02, -0.04)]]
    med = np.median(np.array(runs), axis=0)
    return med / [kx, ky] + [x0, y0]


def pick(faces, h):
    if len(faces) == 0:
        return None
    best, score = None, -1
    for (x, y, w, hh) in faces:
        sc = w / (1.0 + (y + hh * 0.5) / h)
        if sc > score:
            best, score = (x, y, w, hh), sc
    return best


WORK = 256  # o mesmo FaceFinder.WORK do jogo


def find_face(det, gray, min_frac=0.1):
    """Rosto principal como o FaceFinder do jogo: (x, y, w, h) na imagem e vizinhos."""
    k = WORK / max(gray.shape)
    from PIL import Image
    if k < 1:
        small = np.asarray(Image.fromarray(gray).resize((round(gray.shape[1] * k), round(gray.shape[0] * k)), Image.BILINEAR))
    else:
        small, k = gray, 1.0
    faces, counts = det.detectMultiScale2(small, 1.1, 3, minSize=(max(24, int(min_frac * max(small.shape))),) * 2)
    if len(faces) == 0:
        return None, 0
    best, score, nb = None, -1, 0
    for (x, y, w, hh), n in zip(faces, counts):
        sc = n * w / (1.0 + (y + hh * 0.5) / small.shape[0])
        if sc > score:
            best, score, nb = (x, y, w, hh), sc, int(n)
    return tuple(np.array(best, dtype=float) / k), nb


def find_points(model, det, gray):
    face, _ = find_face(det, gray)
    if face is None:
        return None
    return fit(model, gray, face)


def normalized(pts):
    c = pts.mean(0)
    s = np.sqrt(((pts - c) ** 2).sum(1).mean())
    v = pts[EYE_B] - pts[EYE_A]
    ang = np.arctan2(v[1], v[0])
    cs, sn = np.cos(-ang), np.sin(-ang)
    R = np.array([[cs, -sn], [sn, cs]])
    return ((pts - c) / s) @ R.T


def frontal(model, pts):
    x = normalized(pts).reshape(-1)
    return (x @ model["W"] + model["bias"]).reshape(-1, 2)
