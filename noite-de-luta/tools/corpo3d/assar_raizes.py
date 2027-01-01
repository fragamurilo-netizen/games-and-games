#!/usr/bin/env python3
"""Passo 2 das raízes dos fios: espalha as raízes sobre a cabeça do molde e grava data/corpo3d/fios.bin.

  python3 tools/corpo3d/assar_raizes.py /tmp/fios/molde.bin data/corpo3d/fios.bin

As raízes saem em ordem progressiva: qualquer começo da lista já cobre a cabeça por igual, então o jogo desenha
menos fios de longe (ou no celular) só cortando o fim. Cada raiz guarda a face, a posição nela e o caminho até a
raiz-mãe da sua mecha. Precisa de numpy e scipy. Formato: 'FIOS', versão, e por grupo (cabelo, barba, sobrancelha)
a contagem; depois, por raiz, 3 u16 (vértices), 2 u16 (baricêntricas), 3 i16 (caminho até a mãe, dm/8000).
"""
import struct
import sys

import numpy as np
from scipy.spatial import cKDTree

COUNT = {"cabelo": 24576, "barba": 12288, "sobrancelha": 2048}
# Uma mãe para cada tantas raízes: o tamanho da mecha.
MOTHERS = {"cabelo": 1100, "barba": 700, "sobrancelha": 160}


def load(path):
    raw = open(path, "rb").read()
    n, t = struct.unpack_from("<II", raw, 0)
    rows = np.frombuffer(raw, dtype=np.dtype([("p", "<f4", 3), ("ear", "<f4"), ("q", "<u4")]), count=n, offset=8)
    tri = np.frombuffer(raw, dtype="<u4", count=t, offset=8 + n * 20).reshape(-1, 3)
    return rows["p"].copy(), rows["ear"].copy(), tri.copy()


def region(name, p, ear):
    x, y, z = p[:, 0], p[:, 1], np.abs(p[:, 2])
    if name == "cabelo":
        return (ear < .6) & (y > 6.45) & ((x < 1.05) | (y > 7.66)) & ((y > 7.0) | (x < .95))
    if name == "barba":
        lips = ((z / .245) ** 2 + ((y - 6.605) / .115) ** 2 < .8) & (x > 1.15)
        return (ear < .6) & (x > .5) & (y > 5.75) & (y < 7.4) & ~lips & ~((y > 6.95) & (x > 1.12))
    return (x > .9) & (y > 7.34) & (y < 7.78) & (z > .05) & (z < .86)


def spread(points, count, rng):
    """Ordem progressiva: cada ponto novo é o mais longe dos que já entraram, em rodadas que dobram."""
    order = [int(rng.integers(len(points)))]
    taken = np.zeros(len(points), bool)
    taken[order[0]] = True
    while len(order) < count:
        want = min(max(len(order), 32), count - len(order))
        tree = cKDTree(points[order])
        far, _ = tree.query(points, workers=-1)
        far[taken] = -1
        cand = np.argsort(-(far * rng.uniform(.86, 1., len(points))))[:want * 4]
        # Entre os candidatos, ninguém encosta no vizinho que acabou de entrar.
        radius = far[cand[-1]] * .92
        fresh = []
        alive = np.ones(len(cand), bool)
        local = cKDTree(points[cand])
        for i in range(len(cand)):
            if not alive[i]:
                continue
            fresh.append(int(cand[i]))
            if len(fresh) >= want:
                break
            alive[local.query_ball_point(points[cand[i]], radius)] = False
        for q in fresh:
            taken[q] = True
        order += fresh
    return np.array(order[:count])


def main():
    p, ear, tri = load(sys.argv[1])
    rng = np.random.default_rng(463)
    blob = [b"FIOS", struct.pack("<I", 1), struct.pack("<III", *COUNT.values())]
    for name, count in COUNT.items():
        a, b, c = (p[tri[:, k]] for k in range(3))
        area = .5 * np.linalg.norm(np.cross(b - a, c - a), axis=1)
        mid = (a + b + c) / 3
        ok = region(name, mid, ear[tri].max(axis=1))
        # A linha da testa e o alto do crânio aparecem mais: um terço de raízes a mais ali.
        weight = area * ok
        if name == "cabelo":
            weight = weight * (1. + .35 * (mid[:, 1] > 7.7) + .5 * ((mid[:, 0] > .75) & (mid[:, 1] > 7.5)))
        pool = count * 5
        face = rng.choice(len(tri), pool, p=weight / weight.sum())
        r1, r2 = np.sqrt(rng.random(pool)), rng.random(pool)
        u, v = r1 * (1 - r2), r1 * r2
        at = a[face] * (1 - u - v)[:, None] + b[face] * u[:, None] + c[face] * v[:, None]
        keep = region(name, at, np.zeros(pool))
        face, u, v, at = face[keep], u[keep], v[keep], at[keep]
        pick = spread(at, count, rng)
        face, u, v, at = face[pick], u[pick], v[pick], at[pick]
        mothers = cKDTree(at[:MOTHERS[name]])
        # A mecha de verdade não é redonda nem certinha: a mãe é uma das três mais perto.
        dist, near = mothers.query(at, k=3)
        chance = np.exp(-(dist / (dist[:, :1] + 1e-6)) ** 2 * 1.4)
        chance /= chance.sum(axis=1, keepdims=True)
        which = (rng.random(len(at))[:, None] > np.cumsum(chance, axis=1)).sum(axis=1).clip(0, 2)
        mother = near[np.arange(len(at)), which]
        way = (at[mother] - at) * 8000
        rec = np.zeros(count, dtype=np.dtype([("i", "<u2", 3), ("b", "<u2", 2), ("w", "<i2", 3)]))
        rec["i"] = tri[face]
        rec["b"] = np.stack([u, v], axis=1) * 65535
        rec["w"] = np.clip(way, -32767, 32767)
        gap, _ = cKDTree(at).query(at, k=2)
        print(name, count, "faces", int(ok.sum()), "vão entre raízes %.2f mm" % (gap[:, 1].mean() * 100),
              "mecha de %.1f mm" % (np.linalg.norm(at[mother] - at, axis=1).mean() * 100))
        blob.append(rec.tobytes())
    open(sys.argv[2], "wb").write(b"".join(blob))


main()
