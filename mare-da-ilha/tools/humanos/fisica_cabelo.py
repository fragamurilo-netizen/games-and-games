#!/usr/bin/env python3
"""Prepara cada cartão de cabelo para o vento: de onde cada ponto pende (pai em direção à raiz), a
ordem da raiz para a ponta, a distância até o couro e as ligações entre mechas vizinhas que não
dividem malha (senão a trança se desmancha). Sai em assets/humanos/makehuman/cabelo_fisica.{json,bin}."""
import heapq
import json
import os

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

D = os.path.join(os.path.dirname(__file__), "../../assets/humanos/makehuman/")
malha = json.load(open(D + "malha.json"))
base = np.fromfile(D + "base.bin", np.float32).reshape(-1, 3)
cart = json.load(open(D + "cartoes.json"))
cart = cart.get("cartoes", cart)
pele = np.array(malha["partes"]["pele"]["v"])
alt = np.ptp(base[pele][:, 1])
base = base * (1.75 / alt)
tri_p = pele[np.array(malha["partes"]["pele"]["tri"]).reshape(-1, 3)]
nor = np.zeros_like(base)
fn = np.cross(base[tri_p[:, 1]] - base[tri_p[:, 0]], base[tri_p[:, 2]] - base[tri_p[:, 0]])
for k in range(3):
    np.add.at(nor, tri_p[:, k], fn)
nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-12)
pu = np.unique(pele)
kp = cKDTree(base[pu])
topo = base[pu][:, 1].max()

cab, corpo, off = {}, [], 0
for nome, cd in cart.items():
    if not isinstance(cd, dict) or nome.startswith("sobr") or nome == "cilios":
        continue
    r = np.array(cd["refs"], dtype=np.float64).reshape(-1, 9)
    ix = r[:, :3].astype(int)
    s = np.ones(3)
    for a, ax in enumerate("xyz"):
        if ax in cd["escala"]:
            e = cd["escala"][ax]
            s[a] = abs(base[int(e[0]), a] - base[int(e[1]), a]) / max(float(e[2]), 1e-5)
    p = (base[ix] * r[:, 3:6, None]).sum(1) + r[:, 6:9] * s
    n = len(p)
    pv = np.array(cd["pv"], dtype=int)
    T = pv[np.array(cd["tri"], dtype=int)].reshape(-1, 3)
    dist, j = kp.query(p)
    dp = np.minimum(np.abs(((p - base[pu[j]]) * nor[pu[j]]).sum(1)) + 0.0, dist)
    dp = np.where(dist < 0.012, dp, dist)
    E = np.unique(np.sort(np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), axis=1), axis=0)
    E = E[E[:, 0] != E[:, 1]]
    nc, comp = connected_components(coo_matrix((np.ones(len(E)), (E[:, 0], E[:, 1])), shape=(n, n)), directed=False)
    viz = [[] for _ in range(n)]
    for a, b in E:
        w = float(np.linalg.norm(p[a] - p[b]))
        viz[a].append((b, w))
        viz[b].append((a, w))
    # ligações entre mechas diferentes que se encostam
    k = cKDTree(p)
    d, q = k.query(p, k=12, distance_upper_bound=0.016)
    lig = np.full((n, 4), -1, dtype=np.int32)
    for i in range(n):
        c, usados = 0, set()
        for dd, jj in zip(d[i], q[i]):
            if c == 4 or jj >= n:
                break
            if comp[jj] != comp[i] and comp[jj] not in usados:
                lig[i, c] = jj
                usados.add(comp[jj])
                c += 1
                viz[i].append((int(jj), float(dd) + 0.002))
                viz[jj].append((i, float(dd) + 0.002))
    # raízes: rente ao couro e na cabeça; mecha solta sem raiz pende do ponto mais alto
    alto = p[:, 1] > topo - 0.21
    raiz = (dp < 0.009) & alto
    L = np.full(n, np.inf)
    pai = np.full(n, -1, dtype=np.int32)

    def anda(fontes):
        h = [(L[i], i) for i in fontes]
        heapq.heapify(h)
        while h:
            l, i = heapq.heappop(h)
            if l > L[i]:
                continue
            for jj, w in viz[i]:
                if l + w < L[jj] - 1e-9:
                    L[jj] = l + w
                    pai[jj] = i
                    heapq.heappush(h, (L[jj], jj))

    L[raiz] = 0
    anda(np.flatnonzero(raiz))
    soltos = 0
    while np.isinf(L).any():
        f = np.flatnonzero(np.isinf(L))
        i = f[np.argmax(p[f, 1] - dp[f])]
        soltos += 1
        L[i] = 0
        anda([i])
    ordem = np.argsort(L, kind="stable").astype(np.int32)
    bloco = np.zeros((n, 7), dtype=np.int32)
    bloco[:, 0] = pai
    bloco[:, 1] = ordem
    bloco[:, 2] = np.frombuffer(dp.astype(np.float32).tobytes(), np.int32)
    bloco[:, 3:7] = lig
    corpo.append(bloco)
    cab[nome] = {"n": n, "ini": off}
    off += n
    print(f"{nome:20s} n={n:5d} partes={nc:4d} raizes={int(raiz.sum()):5d} soltas={soltos:3d} maior fio={L.max():.3f} m  ligados={int((lig[:,0]>=0).sum())}")
np.vstack(corpo).tofile(D + "cabelo_fisica.bin")
json.dump(cab, open(D + "cabelo_fisica.json", "w"))
