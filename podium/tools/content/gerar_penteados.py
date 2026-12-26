#!/usr/bin/env python3
"""Penteados presos de esporte feitos a partir do rabo de cavalo do MakeHuman (CC0).

Tira a cauda do `ponytail01`, mantém o cabelo puxado para trás e acrescenta um coque enrolado ou uma trança de
três mechas. Grava `penteados.json`, no mesmo formato de `cartoes.json` (a textura é a do `ponytail01`).
Uso: python3 tools/content/gerar_penteados.py
"""
import json
import os

import numpy as np

D = os.path.join(os.path.dirname(__file__), "../../assets/humanos/makehuman/")
card = json.load(open(D + "cartoes.json"))["ponytail01"]
P = np.fromfile(D + "base.bin", "<f4").reshape(-1, 3)
refs = np.array(card["refs"]).reshape(-1, 9)
ri = refs[:, :3].astype(int)
scale = np.array([abs(P[card["escala"][a][0]] - P[card["escala"][a][1]])[k] / card["escala"][a][2] for k, a in enumerate("xyz")])
V = sum(P[ri[:, k]] * refs[:, 3 + k:4 + k] for k in range(3)) + refs[:, 6:] * scale
pv = np.array(card["pv"])
uv = np.array(card["uv"]).reshape(-1, 2)
tri = np.array(card["tri"]).reshape(-1, 3)


def cap():
    """Triângulos do cabelo preso, sem a cauda (componentes que ficam inteiros atrás do elástico)."""
    par = list(range(len(V)))

    def root(x):
        while par[x] != x:
            par[x] = par[par[x]]
            x = par[x]
        return x
    for a, b, c in pv[tri]:
        par[root(a)] = root(b)
        par[root(b)] = root(c)
    comp = np.array([root(i) for i in range(len(V))])
    tail = [c for c in set(comp) if V[comp == c][:, 2].max() < -0.035]
    return tri[~np.isin(comp[pv[tri[:, 0]]], tail)]


class Extra:
    def __init__(self):
        self.p, self.uv, self.t = [], [], []

    def tube(self, path, rad, u0, u1, v0, v1, seg=10, flat=1.0):
        """Mecha: tubo ao longo de `path` com raio por ponto; a textura corre no sentido do fio."""
        path = np.array(path)
        n = len(path)
        tan = np.gradient(path, axis=0)
        tan /= np.linalg.norm(tan, axis=1, keepdims=True)
        up = np.array([0.13, 0.2, 1.0])
        base = len(self.p)
        for i in range(n):
            side = np.cross(up, tan[i])
            side /= np.linalg.norm(side)
            up = np.cross(tan[i], side)
            for j in range(seg + 1):
                a = 2 * np.pi * j / seg
                self.p.append(path[i] + (side * np.cos(a) + up * np.sin(a) * flat) * rad[i])
                w = 1 - abs(2 * j / seg - 1)
                self.uv.append((u0 + (u1 - u0) * w, v0 + (v1 - v0) * i / (n - 1)))
        for i in range(n - 1):
            for j in range(seg):
                a = base + i * (seg + 1) + j
                b = a + seg + 1
                self.t += [(a, b, a + 1), (a + 1, b, b + 1)]


def write(ex):
    t = cap()
    used = np.unique(t)
    new = {int(o): i for i, o in enumerate(used)}
    vs = np.unique(pv[used])
    vnew = {int(o): i for i, o in enumerate(vs)}
    r_out = [list(map(float, refs[i])) for i in vs]
    anchor = refs[0, :6]
    a_pos = sum(P[int(anchor[k])] * anchor[3 + k] for k in range(3))
    for q in ex.p:
        r_out.append(list(anchor) + list((q - a_pos) / scale))
    nv, nr = len(vs), len(used)
    flat = []
    for r in r_out:
        flat += [int(r[0]), int(r[1]), int(r[2])] + [round(float(x), 5) for x in r[3:]]
    return {
        "refs": flat, "escala": card["escala"], "textura": "ponytail01",
        "pv": [vnew[int(pv[o])] for o in used] + [nv + i for i in range(len(ex.p))],
        "uv": [round(float(x), 4) for o in used for x in uv[o]] + [round(float(x), 4) for q in ex.uv for x in q],
        "tri": [new[int(x)] for q in t for x in q] + [nr + int(x) for q in ex.t for x in q],
        "parte": [0] * nv + [9] * len(ex.p),
    }


TIE = np.array([0.0, 0.782, -0.052])
STRANDS = [(0.475, 0.515), (0.03, 0.08), (0.885, 0.915)]


def bun():
    """Coque: mecha grossa enrolada em volta do elástico, com a ponta escondida no meio."""
    ex = Extra()
    back = np.array([0.0, 0.30, -0.95])
    back /= np.linalg.norm(back)
    side = np.array([1.0, 0, 0])
    up = np.cross(back, side)
    n = 84
    path, rad = [], []
    for i in range(n):
        k = i / (n - 1)
        a = k * 2 * np.pi * 2.6
        r = 0.0265 * (1 - k) ** 0.62 + 0.002
        path.append(TIE + back * (0.012 + 0.024 * k) + (side * np.cos(a) + up * np.sin(a)) * r)
        rad.append((0.0165 - 0.004 * k) * min(1.0, 0.35 + k * 9))
    ex.tube(path, rad, 0.475, 0.515, 0.60, 0.94, 12)
    return ex


def braid():
    """Trança de três mechas que desce pela nuca, com elástico e ponta solta."""
    ex = Extra()
    key = np.array([[0, 0.780, -0.050], [0, 0.778, -0.080], [0, 0.745, -0.108], [0, 0.690, -0.114], [0, 0.620, -0.118], [0, 0.550, -0.128], [0, 0.505, -0.134]])
    n = 74
    ks = np.linspace(0, len(key) - 1, n)
    mid = np.stack([np.interp(ks, range(len(key)), key[:, c]) for c in range(3)], 1)
    for _ in range(6):
        mid[1:-1] = (mid[:-2] + 2 * mid[1:-1] + mid[2:]) / 4
    for m in range(3):
        path, rad = [], []
        for i in range(n):
            k = i / (n - 1)
            a = 2 * np.pi * (k * 5.2 + m / 3)
            w = (0.0135 - 0.0055 * k) * min(1.0, 0.25 + k * 7)
            path.append(mid[i] + np.array([np.sin(a) * w, 0, np.sin(2 * a) * w * 0.50]))
            rad.append((0.0125 - 0.0055 * k) * min(1.0, 0.55 + k * 5))
        ex.tube(path, rad, *STRANDS[m], 0.60, 0.90, 9)
    tip = [mid[-1] + np.array([0, -0.045 * i / 8, -0.004 * i / 8]) for i in range(9)]
    ex.tube(tip, [0.006, 0.008, 0.010, 0.0105, 0.010, 0.0085, 0.0065, 0.004, 0.001], 0.475, 0.515, 0.7, 0.95, 9)
    return ex


out = {"coque_liso": write(bun()), "tranca_lisa": write(braid())}
json.dump(out, open(D + "penteados.json", "w"), separators=(",", ":"))
print({k: (len(v["pv"]), len(v["tri"]) // 3) for k, v in out.items()}, os.path.getsize(D + "penteados.json"))
