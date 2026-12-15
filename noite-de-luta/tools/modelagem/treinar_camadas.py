#!/usr/bin/env python3
"""Treina a rede pequena das camadas da foto (3.23): fundo, cabelo, pele do corpo, pele do rosto e
roupa, em cada ponto da grade presa aos olhos (tools/modelagem/grade.py).

O professor é o segmentador do MediaPipe (selfie_multiclass_256x256); o aluno é uma rede 14 → 32 → 5
que o jogo roda no aparelho em GDScript (scripts/generation/photo_layers.gd). Entram fotos reais do
elenco e retratos do próprio jogo, para a mesma rede ler as duas coisas.

    /opt/mpvenv/bin/python -I tools/modelagem/treinar_camadas.py --pontos data/modelagem/pontos.bin \\
        --fotos /opt/treino/fotos_elenco --renders /opt/treino/renders /opt/treino/tabela \\
        --segmentador /opt/mpmodels/selfie_multiclass_256x256.tflite --saida data/modelagem/camadas.json
"""
import argparse
import json
import os
import sys
import time

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grade  # noqa: E402
import medir  # noqa: E402
import pontos_py  # noqa: E402

# MediaPipe: 0 fundo, 1 cabelo, 2 pele do corpo, 3 pele do rosto, 4 roupa, 5 outros (acessórios).
TEACH = np.array([0, 1, 2, 3, 4, 4])


def load_rgb(path):
    from PIL import Image
    rgb = np.asarray(Image.open(path).convert("RGB"))
    if max(rgb.shape[:2]) > 1280:
        k = 1280 / max(rgb.shape[:2])
        rgb = np.asarray(Image.fromarray(rgb).resize((round(rgb.shape[1] * k), round(rgb.shape[0] * k)), Image.BILINEAR))
    return rgb


def points_of(model, det, rgb):
    gray = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]).astype(np.uint8)
    face, _ = pontos_py.find_face(det, gray)
    if face is None:
        return None
    return pontos_py.fit(model, gray, face)


def teacher_mask(seg, rgb):
    import mediapipe as mp
    from PIL import Image
    im = Image.fromarray(rgb)
    k = min(1.0, 512 / max(im.size))
    if k < 1:
        im = im.resize((round(im.size[0] * k), round(im.size[1] * k)), Image.BILINEAR)
    arr = np.ascontiguousarray(np.asarray(im))
    r = seg.segment(mp.Image(image_format=mp.ImageFormat.SRGB, data=arr))
    return r.category_mask.numpy_view().squeeze().astype(int), k


def labels_at(mask, k, g):
    h, w = mask.shape
    x = np.floor(g[..., 0] * k).astype(int)
    y = np.floor(g[..., 1] * k).astype(int)
    ok = (x >= 0) & (y >= 0) & (x < w) & (y < h)
    lab = np.zeros(x.shape, dtype=int)
    lab[ok] = TEACH[mask[y[ok], x[ok]]]
    return lab


def images(args):
    out = []
    if args.fotos:
        for key in sorted(os.listdir(args.fotos)):
            d = os.path.join(args.fotos, key)
            if os.path.isdir(d):
                for fn in sorted(os.listdir(d)):
                    if fn.lower().rsplit(".", 1)[-1] in ("jpg", "jpeg", "png", "webp"):
                        out.append(("foto", os.path.join(d, fn)))
    for d in args.renders or []:
        for fn in sorted(os.listdir(d)):
            if fn.endswith(".png"):
                out.append(("jogo", os.path.join(d, fn)))
    return out


def collect(args):
    import cv2
    from mediapipe.tasks import python as mpp
    from mediapipe.tasks.python import vision
    det = cv2.CascadeClassifier(os.path.join(cv2.data.haarcascades, "haarcascade_frontalface_alt.xml"))
    model = pontos_py.load(args.pontos)
    seg = vision.ImageSegmenter.create_from_options(vision.ImageSegmenterOptions(
        base_options=mpp.BaseOptions(model_asset_path=args.segmentador), output_category_mask=True))
    rng = np.random.default_rng(7)
    X, Y, G = [], [], []
    items = images(args)
    t0 = time.time()
    for n, (kind, path) in enumerate(items):
        try:
            rgb = load_rgb(path)
            pts = points_of(model, det, rgb)
        except Exception as e:
            print(path, e)
            continue
        if pts is None:
            continue
        g, L, inside, fr, bg = grade.sample(rgb, pts, medir.P)
        if fr[1] < 12:
            continue
        U, V = grade.grid_uv()
        skin = grade.skin_of(L, U, V)
        F = grade.features(L, inside, skin, bg)
        mask, k = teacher_mask(seg, rgb)
        lab = labels_at(mask, k, g)
        idx = np.flatnonzero((inside.reshape(-1) > 0) | (rng.random(inside.size) < 0.15))
        if idx.size > args.por_foto:
            idx = rng.choice(idx, args.por_foto, replace=False)
        X.append(F.reshape(-1, grade.NF)[idx].astype(np.float32))
        Y.append(lab.reshape(-1)[idx].astype(np.int8))
        G.append(np.full(idx.size, n, dtype=np.int32))
        if n % 200 == 0:
            print("%d/%d %.0f s" % (n, len(items), time.time() - t0), flush=True)
    return np.concatenate(X), np.concatenate(Y), np.concatenate(G)


def train(X, Y, G, hidden=32, epochs=10, seed=3):
    rng = np.random.default_rng(seed)
    groups = np.unique(G)
    test_g = set(rng.choice(groups, max(1, groups.size // 10), replace=False).tolist())
    te = np.isin(G, list(test_g))
    Xtr, Ytr, Xte, Yte = X[~te], Y[~te], X[te], Y[te]
    mu = Xtr.mean(0)
    sd = Xtr.std(0) + 1e-6
    Xtr = (Xtr - mu) / sd
    Xte = (Xte - mu) / sd
    nc = 5
    freq = np.bincount(Ytr, minlength=nc) / Ytr.size
    cw = 1.0 / np.sqrt(np.maximum(freq, 1e-4))
    cw /= (cw * freq).sum()
    W1 = rng.normal(0, np.sqrt(2 / X.shape[1]), (X.shape[1], hidden))
    b1 = np.zeros(hidden)
    W2 = rng.normal(0, np.sqrt(2 / hidden), (hidden, nc))
    b2 = np.zeros(nc)
    params = [W1, b1, W2, b2]
    m = [np.zeros_like(p) for p in params]
    v = [np.zeros_like(p) for p in params]
    lr, b1m, b2m, eps = 3e-3, 0.9, 0.999, 1e-8
    step = 0
    bs = 4096
    for ep in range(epochs):
        order = rng.permutation(Xtr.shape[0])
        if ep == epochs - 3:
            lr *= 0.3
        for s in range(0, order.size, bs):
            ix = order[s:s + bs]
            x, y = Xtr[ix], Ytr[ix]
            h = np.maximum(0, x @ W1 + b1)
            z = h @ W2 + b2
            z -= z.max(1, keepdims=True)
            p = np.exp(z)
            p /= p.sum(1, keepdims=True)
            w = cw[y][:, None]
            dz = p.copy()
            dz[np.arange(y.size), y] -= 1
            dz *= w / y.size
            gW2 = h.T @ dz
            gb2 = dz.sum(0)
            dh = (dz @ W2.T) * (h > 0)
            gW1 = x.T @ dh
            gb1 = dh.sum(0)
            step += 1
            for i, gr in enumerate([gW1, gb1, gW2, gb2]):
                m[i] = b1m * m[i] + (1 - b1m) * gr
                v[i] = b2m * v[i] + (1 - b2m) * gr * gr
                mh = m[i] / (1 - b1m ** step)
                vh = v[i] / (1 - b2m ** step)
                params[i] -= lr * mh / (np.sqrt(vh) + eps)
        acc = ((np.maximum(0, Xte @ W1 + b1) @ W2 + b2).argmax(1) == Yte).mean()
        print("época %d: acerto %.3f" % (ep + 1, acc), flush=True)
    pred = (np.maximum(0, Xte @ W1 + b1) @ W2 + b2).argmax(1)
    conf = np.zeros((nc, nc), dtype=int)
    for a, b in zip(Yte, pred):
        conf[a, b] += 1
    return {"mu": mu, "sd": sd, "W1": W1, "b1": b1, "W2": W2, "b2": b2}, float((pred == Yte).mean()), conf


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pontos", required=True)
    ap.add_argument("--fotos")
    ap.add_argument("--renders", nargs="*")
    ap.add_argument("--segmentador", required=True)
    ap.add_argument("--saida", required=True)
    ap.add_argument("--cache", default="/opt/treino/camadas_dados.npz")
    ap.add_argument("--por-foto", dest="por_foto", type=int, default=900)
    args = ap.parse_args()
    if os.path.exists(args.cache):
        d = np.load(args.cache)
        X, Y, G = d["X"], d["Y"], d["G"]
    else:
        X, Y, G = collect(args)
        np.savez_compressed(args.cache, X=X, Y=Y, G=G)
    print("pontos: %d, classes %s" % (X.shape[0], np.bincount(Y, minlength=5).tolist()))
    net, acc, conf = train(X.astype(np.float64), Y.astype(int), G)
    print("acerto nas fotos de teste: %.3f" % acc)
    print(conf)
    out = {"_doc": "Rede das camadas da foto (fundo, cabelo, corpo, rosto, roupa). Gerada por "
                   "tools/modelagem/treinar_camadas.py; professor: MediaPipe selfie_multiclass_256x256.",
           "classes": grade.CLASSES, "grade": {"nu": grade.NU, "nv": grade.NV, "passo": grade.STEP,
           "u0": grade.U0, "v0": grade.V0, "iod_px": grade.IOD_PX}, "acerto": round(acc, 4),
           "rede": {k: np.round(v, 6).tolist() for k, v in net.items()}}
    json.dump(out, open(args.saida, "w"), separators=(",", ":"))
    print("ok", args.saida)


if __name__ == "__main__":
    main()
