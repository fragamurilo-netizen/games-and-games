#!/usr/bin/env python3
"""Calibra a medida do rosto: mede retratos desenhados pelo próprio jogo (render_retratos.gd)
com os pontos do jogo e aprende como cada traço do FaceGen muda cada proporção.

Com isso o jogo consegue o caminho de volta: dada a proporção medida na foto, acha os eixos
(an_*) que fazem o retrato desenhado ter a mesma proporção (scripts/generation/photo_model.gd).

    /opt/mpvenv/bin/python -I tools/modelagem/calibrar.py --renders /opt/treino/renders \
        --pontos data/modelagem/pontos.bin --saida data/modelagem/calibracao.json
"""
import argparse
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medir  # noqa: E402
import pontos_py  # noqa: E402


def guide_ratios(p):
    """As proporções das guias do editor (photo_reference.gd › _from_landmarks e head_ratios)."""
    P = lambda i: np.asarray(p[medir.P[i]], dtype=float)
    lr = lambda a, b: (a, b) if a[0] <= b[0] else (b, a)
    chin, top = P(152), P(10)
    vertex = chin + (top - chin) * 1.24
    straight = P(33)[0] < P(263)[0]
    le = [33, 133, 160, 158, 144, 153] if straight else [263, 362, 385, 387, 380, 373]
    re = [362, 263] if straight else [133, 33]
    pts = [*lr(P(234), P(454)), *lr(P(172), P(397)), vertex, chin, *lr(P(468), P(473)), *lr(P(64), P(294)),
           *lr(P(61), P(291)), *lr(P(234) + (P(132) - P(234)) * 0.3, P(454) + (P(361) - P(454)) * 0.3),
           P(le[0]), P(le[1]), P(re[0]), P(re[1]), (P(le[2]) + P(le[3])) / 2, (P(le[4]) + P(le[5])) / 2, P(0), P(17)]
    axis = pts[7] - pts[6]
    axis = axis / np.linalg.norm(axis)
    down = np.array([-axis[1], axis[0]])
    drop = lambda a, b: float(np.dot(b - a, down))
    vertical = {2, 9, 10}
    size = lambda i: drop(pts[2 * i], pts[2 * i + 1]) if i in vertical else float(np.dot(pts[2 * i + 1] - pts[2 * i], axis))
    mid = lambda i: (pts[2 * i] + pts[2 * i + 1]) / 2
    width, h = size(0), size(2)
    eyes = mid(3)
    return {
        "width": width / h, "length": drop(eyes, pts[5]) / width, "jaw": size(1) / width,
        "chin": drop(mid(5), pts[5]) / h, "spacing": size(3) / width, "nose": size(4) / width,
        "bridge": drop(eyes, mid(4)) / h, "mouth": size(5) / width, "cheek": size(6) / width,
        "eyes": (size(7) + size(8)) / 2 / width,
        "slant": (drop(pts[14], pts[15]) - drop(pts[16], pts[17])) / 2 / width,
        "lid": size(9) / width, "lips": size(10) / h,
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--renders", required=True)
    ap.add_argument("--pontos", required=True)
    ap.add_argument("--saida", required=True)
    ap.add_argument("--lambda_", type=float, default=3.0)
    ap.add_argument("--base", default="/opt/treino/base_lfw.npz", help="rostos reais para a escala (LFW)")
    ap.add_argument("--reais", type=int, default=1500)
    args = ap.parse_args()
    meta = json.load(open(os.path.join(args.renders, "retratos.json")))
    model = pontos_py.load(args.pontos)
    import cv2
    det = cv2.CascadeClassifier(os.path.join(cv2.data.haarcascades, "haarcascade_frontalface_alt.xml"))
    cache = os.path.join(args.renders, "medidas_cache.json")
    rows_mp, rows_game, feats, keep = [], [], [], []
    if os.path.exists(cache):
        rows_mp, rows_game, feats = json.load(open(cache))
        meta = []
    else:
        models = medir.load_models("/opt/mpmodels")
    for n, m in enumerate(meta):
        path = os.path.join(args.renders, m["file"])
        out, rgb, _ = medir.measure(models, path)
        if not out.get("faces") or "ratios" not in out:
            continue
        gray = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]).astype(np.uint8)
        pts = pontos_py.find_points(model, det, gray)
        if pts is None:
            continue
        rows_mp.append(list(out["ratios"].values()))
        rows_game.append(list(medir.ratios(pontos_py.frontal(model, pts)).values()))
        feats.append(m["feat"])
        keep.append(m)
        if n % 200 == 0:
            print("%d/%d retratos" % (n, len(meta)), flush=True)
    if meta:
        medir.close(models)
        json.dump([rows_mp, rows_game, feats], open(cache, "w"))
    names = list(medir.ratios(np.zeros((60, 2)) + np.arange(120).reshape(60, 2)).keys())
    # Só medidas contínuas: índices de tipo e sementes não são grandezas.
    skip = ("seed", "portrait_", "stature", "weight", "age")
    keys = sorted(k for k in feats[0] if not any(w in k for w in skip)
                  and all(isinstance(f.get(k), float) for f in feats))
    X = np.array([[float(f[k]) for k in keys] for f in feats])
    std = X.std(0)
    use = [i for i, s in enumerate(std) if s > 1e-6]
    keys = [keys[i] for i in use]
    X = X[:, use]
    mu, sd = X.mean(0), X.std(0)
    Z = (X - mu) / sd
    n = len(Z)
    rng = np.random.default_rng(3)
    order = rng.permutation(n)
    test = order[: n // 6]
    train = order[n // 6:]
    report = {}
    out = {"ratios": names, "feat_keys": keys, "feat_mean": mu.tolist(), "feat_std": sd.tolist()}
    for label, Rall in (("mediapipe", np.array(rows_mp)), ("jogo", np.array(rows_game))):
        W, b, noise, r2 = [], [], [], []
        for j in range(Rall.shape[1]):
            y = Rall[:, j]
            A = Z[train]
            w = np.linalg.solve(A.T @ A + args.lambda_ * np.eye(A.shape[1]), A.T @ (y[train] - y[train].mean()))
            bb = y[train].mean()
            pred = Z[test] @ w + bb
            res = y[test] - pred
            r2.append(1 - res.var() / y[test].var())
            noise.append(float(res.std()))
            W.append(w.tolist())
            b.append(float(bb))
        report[label] = dict(zip(names, np.round(r2, 3).tolist()))
        out[label] = {"W": W, "b": b, "noise": noise, "spread": Rall.std(0).tolist()}
    G = np.array(rows_game)
    out["jogo"]["mean"] = G.mean(0).tolist()
    # Rostos reais medidos pelo mesmo caminho do jogo: média, espalhamento e confiança
    # (correlação com a medida de referência do MediaPipe de frente).
    npz = np.load(args.base)
    base = {k: npz[k] for k in ("gray", "front", "pose")}  # cada acesso ao npz relê o arquivo
    idx = np.random.default_rng(5).permutation(len(base["gray"]))[: args.reais]
    meas, truth, guides = [], [], []
    for i in idx:
        pts = pontos_py.find_points(model, det, base["gray"][i])
        if pts is None:
            continue
        meas.append(list(medir.ratios(pontos_py.frontal(model, pts)).values()))
        if abs(base["pose"][i][0]) < 15:
            guides.append(guide_ratios(pts))
        truth.append(list(medir.ratios(base["front"][i]).values()))
    M, T = np.array(meas), np.array(truth)
    med = np.median(M, 0)
    mad = np.median(np.abs(M - med), 0) * 1.4826
    rel = [max(0.0, float(np.corrcoef(M[:, j], T[:, j])[0, 1])) for j in range(M.shape[1])]
    out["real"] = {"mean": med.tolist(), "std": mad.tolist(), "rel": rel, "n": len(M)}
    # Guias do editor: o eixo vai de −1 a 1 em ±1,8 desvio dos rostos reais.
    out["guias"] = {}
    for key in guides[0]:
        v = np.array([g[key] for g in guides])
        c = float(np.median(v))
        sd = float(np.median(np.abs(v - c)) * 1.4826)
        out["guias"][key] = [round(c, 4), round(1.8 * sd, 4)]
    print("guias:", out["guias"])
    for j, nm in enumerate(names):
        print("  %-16s R² MediaPipe %.3f   jogo %.3f   confiança na foto %.2f   real %.3f±%.3f   jogo %.3f±%.3f" % (
            nm, report["mediapipe"][nm], report["jogo"][nm], rel[j], med[j], mad[j], G[:, j].mean(), G[:, j].std()))
    with open(args.saida, "w") as fh:
        json.dump(out, fh, separators=(",", ":"))
    print("gravado", args.saida, "com", len(keys), "traços e", len(names), "proporções")


if __name__ == "__main__":
    sys.exit(main())
