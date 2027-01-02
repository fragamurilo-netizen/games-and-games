#!/usr/bin/env python3
"""Passo 2 das raízes dos fios: espalha as raízes sobre a cabeça do molde e grava data/corpo3d/fios.bin.

  python3 tools/corpo3d/assar_raizes.py /tmp/fios/molde.bin data/corpo3d/fios.bin
  python3 tools/corpo3d/assar_raizes.py /tmp/fios/molde.bin pc/imagem/fios.bin 2     (o computador, com o dobro)

Onde a câmera chega perto há mais raízes: a linha da testa, a têmpora, o bigode e o queixo. As raízes saem em ordem progressiva: qualquer começo da lista já cobre a cabeça por igual, então o jogo desenha
menos fios de longe (ou no celular) só cortando o fim. Precisa de numpy e scipy. Formato: 'FIOS', versão, três
contagens (cabelo, barba, sobrancelha) e, por raiz, 8 floats, já no desenho da textura que o shader lê: os três
vértices da face, as duas baricêntricas em 12 bits cada, o caminho até a raiz-mãe da mecha (dm) e o número da mãe.
"""
import struct
import sys

import numpy as np
from scipy.spatial import cKDTree

COUNT = {"cabelo": 24576, "barba": 12288, "sobrancelha": 3072}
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


def ramp(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def crowd(name, p):
    """Quanto as raízes se juntam em cada lugar: 1,5 é um vão uma vez e meia menor."""
    x, y, z = p[:, 0], p[:, 1], np.abs(p[:, 2])
    if name == "cabelo":
        front = ramp(.55, .95, x) * ramp(7.45, 7.70, y) * (1 - ramp(8.20, 8.42, y))
        temple = ramp(.30, .60, x) * ramp(6.85, 7.10, y) * (1 - ramp(7.60, 7.90, y))
        back = (1 - ramp(-.35, .25, x)) * (1 - ramp(7.5, 8.1, y))
        return 1 + .55 * front + .30 * temple - .22 * back
    if name == "barba":
        front = ramp(.95, 1.25, x)
        neck = 1 - ramp(6.02, 6.28, y)
        return 1 + .35 * front - .25 * neck
    # O corpo da sobrancelha é uma faixa de um centímetro; em volta dela quase nada nasce.
    return .62 + ramp(7.37, 7.43, y) * (1 - ramp(7.64, 7.72, y)) * ramp(.08, .14, z) * (1 - ramp(.62, .74, z))


def spread(points, count, rng, tight):
    """Ordem progressiva: cada ponto novo é o mais longe dos que já entraram, em rodadas que dobram."""
    order = [int(rng.integers(len(points)))]
    taken = np.zeros(len(points), bool)
    taken[order[0]] = True
    while len(order) < count:
        want = min(max(len(order), 32), count - len(order))
        tree = cKDTree(points[order])
        far, _ = tree.query(points, workers=-1)
        far *= tight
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
            alive[local.query_ball_point(points[cand[i]], radius / tight[cand[i]])] = False
        for q in fresh:
            taken[q] = True
        order += fresh
    return np.array(order[:count])


def main():
    p, ear, tri = load(sys.argv[1])
    times = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    for name in COUNT:
        COUNT[name] *= times
    rng = np.random.default_rng(463)
    blob = [b"FIOS", struct.pack("<I", 1), struct.pack("<III", *COUNT.values())]
    for name, count in COUNT.items():
        a, b, c = (p[tri[:, k]] for k in range(3))
        area = .5 * np.linalg.norm(np.cross(b - a, c - a), axis=1)
        mid = (a + b + c) / 3
        ok = region(name, mid, ear[tri].max(axis=1))
        weight = area * ok * crowd(name, mid) ** 2
        pool = count * 5
        face = rng.choice(len(tri), pool, p=weight / weight.sum())
        r1, r2 = np.sqrt(rng.random(pool)), rng.random(pool)
        u, v = r1 * (1 - r2), r1 * r2
        at = a[face] * (1 - u - v)[:, None] + b[face] * u[:, None] + c[face] * v[:, None]
        keep = region(name, at, np.zeros(pool))
        face, u, v, at = face[keep], u[keep], v[keep], at[keep]
        pick = spread(at, count, rng, crowd(name, at))
        face, u, v, at = face[pick], u[pick], v[pick], at[pick]
        mothers = cKDTree(at[:MOTHERS[name]])
        # A mecha de verdade não é redonda nem certinha: a mãe é uma das três mais perto.
        dist, near = mothers.query(at, k=3)
        chance = np.exp(-(dist / (dist[:, :1] + 1e-6)) ** 2 * 1.4)
        chance /= chance.sum(axis=1, keepdims=True)
        which = (rng.random(len(at))[:, None] > np.cumsum(chance, axis=1)).sum(axis=1).clip(0, 2)
        mother = near[np.arange(len(at)), which]
        way = at[mother] - at
        rec = np.zeros((count, 8), "<f4")
        rec[:, :3] = tri[face]
        rec[:, 3] = np.floor(u * 4095) * 4096 + np.floor(v * 4095)
        rec[:, 4:7] = way
        rec[:, 7] = mother
        gap, _ = cKDTree(at).query(at, k=2)
        print(name, count, "faces", int(ok.sum()), "vão entre raízes %.2f mm" % (gap[:, 1].mean() * 100),
              "mecha de %.1f mm" % (np.linalg.norm(at[mother] - at, axis=1).mean() * 100))
        blob.append(rec.tobytes())
    open(sys.argv[2], "wb").write(b"".join(blob))


main()
