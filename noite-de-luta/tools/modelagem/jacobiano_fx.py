#!/usr/bin/env python3
"""Quanto cada ajuste fino do rosto ("fx" no visual: fator sobre um traço do FaceGen) muda as 22
proporções medidas no retrato (3.23). Renderiza com render_retratos.gd a lista feita aqui e mede
com os mesmos pontos do jogo; grava o bloco "fx" em data/modelagem/calibracao.json.

    python3 jacobiano_fx.py --lista /opt/treino/jacob/looks.json
    (render_retratos.gd --looks=/opt/treino/jacob/looks.json --out=/opt/treino/jacob)
    /opt/mpvenv/bin/python -I jacobiano_fx.py --medir --lista /opt/treino/jacob/looks.json \\
        --renders /opt/treino/jacob --pontos data/modelagem/pontos.bin --calibracao data/modelagem/calibracao.json
"""
import argparse
import json
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medir  # noqa: E402
import pontos_py  # noqa: E402

KEYS = ["fw", "fh", "jaw", "cheek_w", "temple_width", "eye_w", "eye_h", "eye_dx", "nose_len", "nose_w",
        "mouth_w", "mouth_y", "lip_u", "lip_l", "brow_gap", "chin_width", "jaw_v", "forehead"]
DELTA = 0.07
LIMIT = [0.86, 1.16]


def make_list(path):
    random.seed(5)
    items = []
    for b in range(12):
        seed = random.randint(1, 2 ** 31)
        eth = random.randint(0, 21)
        fem = b >= 9
        look = {"hs": random.choice([0, 1, 4, 11, 17, 26]), "bd": 0, "ex": 0}
        if fem:
            look = {"fem": 1, "hs": random.choice([1, 8, 22]), "ex": 0}
        for ax in ["width", "length", "jaw", "chin", "cheek", "eyes", "spacing", "nose", "mouth"]:
            look["an_" + ax] = round(random.uniform(-0.7, 0.7), 2)
        items.append({"seed": seed, "eth": eth, "age": 28, "look": dict(look), "b": b, "k": "", "s": 0})
        for k in KEYS:
            for s in (1, -1):
                lk = dict(look)
                lk["fx"] = {k: round(1 + s * DELTA, 3)}
                items.append({"seed": seed, "eth": eth, "age": 28, "look": lk, "b": b, "k": k, "s": s})
    json.dump(items, open(path, "w"))
    print(len(items), "retratos na lista", path)


def measure(args):
    import cv2
    from treinar_camadas import load_rgb, points_of
    det = cv2.CascadeClassifier(os.path.join(cv2.data.haarcascades, "haarcascade_frontalface_alt.xml"))
    model = pontos_py.load(args.pontos)
    items = json.load(open(args.lista))
    cal = json.load(open(args.calibracao))
    names = cal["ratios"]
    R = {}
    for i, it in enumerate(items):
        p = os.path.join(args.renders, "%05d.png" % i)
        if not os.path.exists(p):
            continue
        pts = points_of(model, det, load_rgb(p))
        if pts is None:
            continue
        r = medir.ratios(pontos_py.frontal(model, pts))
        R[(it["b"], it["k"], it["s"])] = np.array([r[n] for n in names])
    J = np.zeros((len(names), len(KEYS)))
    spread = np.zeros(len(KEYS))
    for kk, k in enumerate(KEYS):
        cols = []
        for b in range(12):
            if (b, k, 1) in R and (b, k, -1) in R:
                cols.append((R[(b, k, 1)] - R[(b, k, -1)]) / (2 * DELTA))
        if cols:
            c = np.array(cols)
            J[:, kk] = np.median(c, 0)
            spread[kk] = float(np.median(np.abs(c - J[:, kk]).sum(1)))
    # Em unidades do ruído de cada proporção no jogo, para ver o que cada ajuste mexe.
    noise = np.array(cal["jogo"]["noise"])
    strong = np.abs(J / noise[:, None])
    for kk, k in enumerate(KEYS):
        top = np.argsort(-strong[:, kk])[:3]
        print("%-13s %s" % (k, ", ".join("%s %.1f" % (names[t], J[t, kk] / noise[t]) for t in top)))
    cal["fx"] = {"keys": KEYS, "J": np.round(J, 5).tolist(), "delta": DELTA, "lim": LIMIT,
                 "_doc": "d(proporção)/d(fator) dos ajustes finos, medido em retratos (tools/modelagem/jacobiano_fx.py)"}
    json.dump(cal, open(args.calibracao, "w"), separators=(",", ":"))
    print("ok", args.calibracao, "bases medidas:", len({b for b, _, _ in R}))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--lista", required=True)
    ap.add_argument("--medir", action="store_true")
    ap.add_argument("--renders")
    ap.add_argument("--pontos")
    ap.add_argument("--calibracao")
    args = ap.parse_args()
    if args.medir:
        measure(args)
    else:
        make_list(args.lista)


if __name__ == "__main__":
    main()
