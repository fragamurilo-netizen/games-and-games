#!/usr/bin/env python3
"""Gera assets/animacoes/passos.{bin,json}: o acervo da busca de movimento (scripts/anim/steps.gd).

São arrancadas, freadas, curvas, trocas de direção, passos de lado e de costas e corridas gravadas (Carnegie Mellon,
https://github.com/una-dinosauria/cmu-mocap, uso livre inclusive em jogos vendidos), cortadas em quadros de 30 por
segundo. Cada quadro leva a pose, o apoio de cada pé e os 16 números que a busca compara: por onde o corpo passa no
próximo meio segundo, para onde olha, e onde estão e para onde vão os pés.

Uso: python3 tools/content/gerar_passos.py <pasta cmu-mocap/data>
"""
import json
import os
import sys
from multiprocessing import Pool

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from bvh import Bvh  # noqa: E402
from gerar_clipes import BVH, BVH_DIR, OUT, OURS, PARENT, arc, mat_to_quat, our_dir  # noqa: E402

FPS = 30
# (arquivo, início, fim em segundos; None = inteiro)
TAKES = ["127_%02d" % i for i in (3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20)]
TAKES += ["128_02", "128_03", "128_05", "128_06", "128_07", "143_01", "143_02", "143_03", "143_04", "143_29", "143_32", "143_38",
          "143_39", "143_40", "143_42"]
TAKES += ["102_%02d" % i for i in (1, 3, 4, 5, 6, 8, 10, 16, 17, 18, 19, 22, 23, 24, 25, 26, 27, 28)]
TAKES += ["104_06", "104_10", "104_37", "104_53", "104_54", "104_56", "104_57", "16_08", "16_35", "16_41", "16_43", "16_51", "16_53",
          "16_57", "09_01", "09_05", "09_12", "141_01", "141_31", "141_33", "141_34", "35_01", "35_17", "38_03", "02_03", "16_17", "16_19"]
CUT = {"69_13": (0, 14)}
TAKES += list(CUT)
# corridas constantes também em outro ritmo: o acervo tem poucas velocidades altas sem aceleração
RATE = [("102_05", 1.14), ("102_10", 1.14), ("127_08", 1.12), ("143_01", 0.87), ("141_01", 0.87), ("143_01", 0.94), ("141_01", 0.94),
        ("35_17", 1.18), ("09_01", 1.18), ("09_05", 1.10), ("104_37", 1.12)]


def smooth(x, s):
    r = int(3 * s)
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / s) ** 2)
    k /= k.sum()
    y = np.pad(x, [(r, r)] + [(0, 0)] * (x.ndim - 1), "reflect", reflect_type="odd")
    return np.stack([np.convolve(y[:, i], k, "valid") for i in range(x.shape[1])], 1)


def take(folder, fid, speed=1.0):
    s, _ = fid.split("_")
    B = Bvh(os.path.join(folder, "%03d" % int(s), fid + ".bvh"))
    rate = 1.0 / B.dt
    step = int(round(rate / 60))
    n = len(B.data)
    a, b = CUT.get(fid, (0, 1e9))
    fr = np.arange(max(1, int(a * rate)), min(n, int(b * rate)) - 0.5, step * speed).round().astype(int)      # 60 por segundo; o quadro 0 é a pose em T
    R, P = B.globals(fr)
    R0, P0 = B.globals([0])
    hip = P0[0, 0, 1] - P0[0, :, 1].min()
    ground = np.percentile(np.minimum(P[:, B.idx["LeftToeBase"], 1], P[:, B.idx["RightToeBase"], 1]), 4)
    toe0 = min(P0[0, B.idx["LeftToeBase"], 1], P0[0, B.idx["RightToeBase"], 1]) - P0[0, :, 1].min()
    ground -= toe0
    G = np.zeros((len(fr), 21, 3, 3))
    for k, o in enumerate(OURS):
        W = R[:, B.idx[BVH[o]]]
        if o in BVH_DIR:
            u, v = BVH_DIR[o]
            G[:, k] = W @ arc(our_dir(o), B.off[B.idx[v]])
        else:
            G[:, k] = W
    P = (P - [0, ground, 0]) / hip
    F = 60
    # raiz: caminho alisado do quadril; frente: média alisada de quadril e peito
    root = smooth(P[:, 0][:, [0, 2]], 0.13 * F)
    f = G[:, 0] @ np.array([0, 0, 1.0]) + G[:, 2] @ np.array([0, 0, 1.0])
    f = f[:, [0, 2]] / np.linalg.norm(f[:, [0, 2]], axis=1, keepdims=True)
    f = smooth(f, 0.12 * F)
    yaw = np.unwrap(np.arctan2(f[:, 0], f[:, 1]))
    feet = np.stack([P[:, B.idx["LeftToeBase"]], P[:, B.idx["RightToeBase"]]], 1)
    fv = np.gradient(feet, 1 / F, axis=0)
    # apoio: pé baixo e quase parado no mundo, sem piscar
    sp = np.linalg.norm(fv[..., [0, 2]], axis=-1)
    low = feet[..., 1] - toe0 / hip
    con = (sp < 0.75) & (low < 0.07)
    for i in range(2):
        c = con[:, i].copy()
        for j in range(2, len(c) - 2):
            c[j] = con[j - 2:j + 3, i].sum() >= 3
        con[:, i] = c
    sel = np.arange(0, len(fr), F // FPS)
    c, s_ = np.cos(yaw), np.sin(yaw)

    def loc(v, i):        # mundo (x, z) -> espaço do atleta no quadro i
        return np.stack([v[..., 0] * c[i] - v[..., 1] * s_[i], v[..., 0] * s_[i] + v[..., 1] * c[i]], -1)

    n = len(fr)
    rv = np.gradient(root, 1 / F, axis=0)
    feat = np.zeros((len(sel), 16))
    for k, i in enumerate(sel):
        fut = []
        for t in (10, 20, 30):
            j = i + t
            if j < n:
                fut.append(loc(root[j] - root[i], i))
            else:
                fut.append(loc(root[n - 1] - root[i] + rv[n - 1] * (j - n + 1) / F, i))
        dy = yaw[min(i + 20, n - 1)] - yaw[i]
        if i + 20 >= n:
            dy *= 20 / max(n - 1 - i, 4)
        ft = [loc(feet[i, q][[0, 2]] - root[i], i) for q in (0, 1)]
        ve = [loc(fv[i, q][[0, 2]] - rv[i], i) for q in (0, 1)]
        feat[k] = np.concatenate([fut[0], fut[1], fut[2], [np.sin(dy), 1 - np.cos(dy)], ft[0], ft[1], ve[0], ve[1]])
    # pose com a raiz na origem, virada para +Z
    G = G[sel]
    cy, sy = np.cos(-yaw[sel]), np.sin(-yaw[sel])
    z = np.zeros_like(cy)
    Y = np.stack([np.stack([cy, z, sy], -1), np.stack([z, z + 1, z], -1), np.stack([-sy, z, cy], -1)], -2)
    G = Y[:, None] @ G
    L = np.zeros_like(G)
    for k, o in enumerate(OURS):
        p = PARENT[o]
        L[:, k] = G[:, k] if p < 0 else np.swapaxes(G[:, OURS.index(p)], -1, -2) @ G[:, k]
    # dedos do pé: só dobram para cima, contados a partir do pé chapado (cada ator tem um zero diferente)
    for i, k in ((0, 19), (1, 20)):
        ang = np.arctan2(L[:, k, 2, 1], L[:, k, 1, 1])
        flat = con[sel, i] & (np.abs(np.arctan2(-G[:, 15 if i == 0 else 18, 1, 2], G[:, 15 if i == 0 else 18, 2, 2])) < 0.3)
        ang = np.clip((ang - (np.median(ang[flat]) if flat.sum() > 3 else 0.0)) * 0.8, -0.75, 0.05)
        co, si, zz = np.cos(ang), np.sin(ang), np.zeros_like(ang)
        L[:, k] = np.stack([np.stack([zz + 1, zz, zz], -1), np.stack([zz, co, -si], -1), np.stack([zz, si, co], -1)], -2)
    q = mat_to_quat(L)
    for k in range(1, len(q)):
        q[k][np.sum(q[k] * q[k - 1], -1) < 0] *= -1
    h = np.stack([loc(P[i, 0, [0, 2]] - root[i], i) for i in sel])
    H = np.stack([h[:, 0], P[sel, 0, 1], h[:, 1]], 1)
    v = np.stack([loc(rv[i], i) for i in sel])
    st = np.stack([v[:, 0], v[:, 1], con[sel, 0] * 1.0, con[sel, 1] * 1.0], 1)
    pc = np.degrees(np.arctan2(-G[:, 15, 1, 2], G[:, 15, 2, 2]))[con[sel, 0] & (np.linalg.norm(st[:, :2], axis=1) < 2.0)]
    return fid, q, H, feat, st, float(np.median(pc)) if len(pc) else 0.0


def main():
    folder = sys.argv[1]
    with Pool(4) as p:
        L = p.starmap(take, [(folder, t, 1.0) for t in TAKES] + [(folder, t, v) for t, v in RATE])
    Q, H, FE, ST, clips = [], [], [], [], []
    at = 0
    for fid, q, h, fe, st, pitch in L:
        # as bordas têm velocidade mal medida
        q, h, fe, st = q[1:-1], h[1:-1], fe[1:-1], st[1:-1]
        clips.append({"fonte": "CMU " + fid, "inicio": at, "quadros": len(q)})
        at += len(q)
        Q.append(q), H.append(h), FE.append(fe), ST.append(st)
        print(fid, len(q), "v %.1f a %.1f" % (np.linalg.norm(st[:, :2], axis=1).min(), np.linalg.norm(st[:, :2], axis=1).max()),
              "apoio %.0f%% %.0f%%" % (100 * st[:, 2].mean(), 100 * st[:, 3].mean()), "quadril %.2f" % h[:, 1].mean(), "pé %.0f" % pitch)
    Q = np.concatenate(Q).astype("<f4")
    H = np.concatenate(H).astype("<f4")
    FE = np.concatenate(FE).astype("<f4")
    ST = np.concatenate(ST).astype("<f4")
    with open(os.path.join(OUT, "passos.bin"), "wb") as f:
        for x in (Q, H, FE, ST):
            f.write(x.tobytes())
    json.dump({"fps": FPS, "quadros": at, "tomadas": clips, "desvio": [round(float(x), 4) for x in FE.std(0)]},
              open(os.path.join(OUT, "passos.json"), "w"), indent=1)
    print(at, "quadros,", os.path.getsize(os.path.join(OUT, "passos.bin")) // 1024, "KB", FE.std(0).round(3))


if __name__ == "__main__":
    main()
