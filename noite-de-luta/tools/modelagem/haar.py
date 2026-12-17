#!/usr/bin/env python3
"""Converte o detector de rostos de Viola-Jones do OpenCV (haarcascade_frontalface_alt.xml,
licença Intel de código aberto, texto em data/modelagem/LICENCA_haarcascade.txt) para o JSON
que o jogo lê (data/modelagem/rosto_haar.json) e roda a mesma conta do jogo em Python, para
conferir contra o OpenCV.

    /opt/mpvenv/bin/python -I tools/modelagem/haar.py --converter data/modelagem/rosto_haar.json
    /opt/mpvenv/bin/python -I tools/modelagem/haar.py --testar FOTO.jpg [...]
"""
import argparse
import json
import os
import re
import sys
import xml.etree.ElementTree as ET

import numpy as np


def source_xml():
    import cv2
    return os.path.join(cv2.data.haarcascades, "haarcascade_frontalface_alt.xml")


def convert(path):
    root = ET.parse(path).getroot().find("cascade")
    W = int(root.find("width").text)
    H = int(root.find("height").text)
    stages = []
    for st in root.find("stages"):
        thr = float(st.find("stageThreshold").text)
        weak = []
        for wc in st.find("weakClassifiers"):
            nodes = wc.find("internalNodes").text.split()
            leaves = wc.find("leafValues").text.split()
            if len(nodes) != 4:
                raise SystemExit("só detectores de um corte por classificador")
            weak.append([int(nodes[2]), float(nodes[3]), float(leaves[0]), float(leaves[1])])
        stages.append([thr, weak])
    feats = []
    for f in root.find("features"):
        rects = []
        for r in f.find("rects"):
            x, y, w, h, wt = r.text.split()
            rects.append([int(x), int(y), int(w), int(h), float(wt.rstrip("."))])
        tilted = f.find("tilted")
        if tilted is not None and tilted.text.strip() == "1":
            raise SystemExit("traços inclinados não são suportados")
        feats.append(rects)
    return {"w": W, "h": H, "stages": stages, "features": feats}


def integral(gray):
    g = gray.astype(np.float64)
    ii = np.zeros((g.shape[0] + 1, g.shape[1] + 1))
    sq = np.zeros_like(ii)
    ii[1:, 1:] = g.cumsum(0).cumsum(1)
    sq[1:, 1:] = (g * g).cumsum(0).cumsum(1)
    return ii, sq


def detect(cas, gray, scale_factor=1.1, min_size=40, min_neighbors=3):
    """Mesma conta de scripts/generation/face_finder.gd: os traços crescem com a janela
    (como o OpenCV antigo), a variância normaliza o contraste e janelas vizinhas se juntam."""
    ii, sq = integral(gray)
    h, w = gray.shape
    W, H = cas["w"], cas["h"]
    hits = []
    scale = max(1.0, min_size / W)
    while W * scale <= w and H * scale <= h:
        win = int(round(W * scale))
        step = max(1, int(round(scale * 1.0)))
        xs = np.arange(0, w - win + 1, step)
        ys = np.arange(0, h - win + 1, step)
        X, Y = np.meshgrid(xs, ys)
        X = X.ravel()
        Y = Y.ravel()
        # Retângulo de normalização: a janela sem a borda de um pixel (na escala).
        ex = int(round(scale))
        ew = int(round((W - 2) * scale))
        eh = int(round((H - 2) * scale))
        inv = 1.0 / (ew * eh)
        def rsum(t, x, y, rw, rh):
            return t[y + rh, x + rw] - t[y, x + rw] - t[y + rh, x] + t[y, x]
        s1 = rsum(ii, X + ex, Y + ex, ew, eh)
        s2 = rsum(sq, X + ex, Y + ex, ew, eh)
        mean = s1 * inv
        var = s2 * inv - mean * mean
        norm = np.where(var > 0, np.sqrt(np.maximum(var, 0)), 1.0)
        alive = np.ones(len(X), bool)
        for thr, weak in cas["stages"]:
            idx = np.nonzero(alive)[0]
            if len(idx) == 0:
                break
            total = np.zeros(len(idx))
            for fi, t, lv, rv in weak:
                rects = cas["features"][fi]
                val = np.zeros(len(idx))
                area0 = 0
                sum0 = 0.0
                scaled = []
                for k, (rx, ry, rw, rh, wt) in enumerate(rects):
                    sx, sy = int(round(rx * scale)), int(round(ry * scale))
                    sw, sh = min(int(round(rw * scale)), win - sx), min(int(round(rh * scale)), win - sy)
                    weight = wt * inv
                    if k == 0:
                        area0 = sw * sh
                    else:
                        sum0 += weight * sw * sh
                    scaled.append([sx, sy, sw, sh, weight])
                scaled[0][4] = -sum0 / max(1, area0)
                for sx, sy, sw, sh, weight in scaled:
                    val += rsum(ii, X[idx] + sx, Y[idx] + sy, sw, sh) * weight
                total += np.where(val < t * norm[idx], lv, rv)
            alive[idx[total < thr]] = False
        for k in np.nonzero(alive)[0]:
            hits.append((int(X[k]), int(Y[k]), win, win))
        scale *= scale_factor
    return group(hits, min_neighbors)


def group(rects, min_neighbors, eps=0.2):
    """Agrupa janelas parecidas (como groupRectangles do OpenCV) e devolve a média de cada grupo."""
    n = len(rects)
    label = list(range(n))
    def find(a):
        while label[a] != a:
            label[a] = label[label[a]]
            a = label[a]
        return a
    for i in range(n):
        for j in range(i + 1, n):
            a, b = rects[i], rects[j]
            d = eps * (min(a[2], b[2]) + min(a[3], b[3])) * 0.5
            if abs(a[0] - b[0]) <= d and abs(a[1] - b[1]) <= d and abs(a[0] + a[2] - b[0] - b[2]) <= d and abs(a[1] + a[3] - b[1] - b[3]) <= d:
                label[find(i)] = find(j)
    groups = {}
    for i in range(n):
        groups.setdefault(find(i), []).append(rects[i])
    out = []
    for g in groups.values():
        if len(g) >= min_neighbors:
            m = np.mean(g, axis=0)
            out.append((int(round(m[0])), int(round(m[1])), int(round(m[2])), int(round(m[3])), len(g)))
    out.sort(key=lambda r: -r[4])
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--converter")
    ap.add_argument("--testar", nargs="*")
    args = ap.parse_args()
    cas = convert(source_xml())
    if args.converter:
        with open(args.converter, "w") as fh:
            json.dump(cas, fh, separators=(",", ":"))
        print("gravado", args.converter, len(cas["stages"]), "estágios", len(cas["features"]), "traços")
    if args.testar:
        import cv2
        from PIL import Image
        det = cv2.CascadeClassifier(source_xml())
        for p in args.testar:
            im = Image.open(p).convert("L")
            k = 320 / max(im.size)
            im = im.resize((round(im.size[0] * k), round(im.size[1] * k)), Image.BILINEAR)
            g = np.asarray(im)
            print(p, "jogo:", detect(cas, g)[:3], "opencv:", det.detectMultiScale(g, 1.1, 3, minSize=(40, 40)).tolist()[:3])


if __name__ == "__main__":
    sys.exit(main())
