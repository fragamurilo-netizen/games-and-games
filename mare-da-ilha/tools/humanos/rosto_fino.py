#!/usr/bin/env python3
"""Malha fina da cabeça (e da roupa justa, de onde sai a lycra): uma subdivisão de Catmull-Clark (a mesma do Blender) guardada como receita.

Cada vértice novo é uma soma de vértices da malha base, então a cabeça lisa segue todos os alvos de
rosto e corpo. Sai em assets/humanos/makehuman/rosto_fino e justa_fina (.json, .bin). Rode com python3 (só numpy)."""
import json
import os

import numpy as np

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/humanos/makehuman/")
m = json.load(open(D + "malha.json"))
B = np.fromfile(D + "base.bin", np.float32).reshape(-1, 3)
olho = B[np.array(m["juntas"]["l-eye"])].mean(0)


def gera(nome, parte, corte):
    v = np.array(m["partes"][parte]["v"])
    tri = np.array(m["partes"][parte]["tri"]).reshape(-1, 3)
    assert (tri[0::2, 0] == tri[1::2, 0]).all() and (tri[0::2, 2] == tri[1::2, 1]).all()
    Q = np.stack([tri[0::2, 0], tri[0::2, 1], tri[0::2, 2], tri[1::2, 2]], 1)     # quads (índice de render)
    dentro = B[v[Q]][:, :, 1].min(1) > corte

    # topologia por posição (a costura de UV não pode abrir)
    arestas, faces_v = {}, {}
    for f, q in enumerate(v[Q]):
        for k in range(4):
            a, b = int(q[k]), int(q[(k + 1) % 4])
            arestas.setdefault((min(a, b), max(a, b)), []).append(f)
            faces_v.setdefault(a, set()).add(f)
    viz_a = {}
    for e in arestas:
        viz_a.setdefault(e[0], []).append(e)
        viz_a.setdefault(e[1], []).append(e)


    def soma(*p):
        r = {}
        for d, w in p:
            for i, x in d.items():
                r[i] = r.get(i, 0) + x * w
        return r


    cf = {f: {int(i): 0.25 for i in v[Q[f]]} for f in range(len(Q))}


    def ponto_aresta(e):
        fs = arestas[e]
        meio = {e[0]: 0.5, e[1]: 0.5}
        if len(fs) != 2 or not (dentro[fs[0]] and dentro[fs[1]]):
            return meio
        return soma((meio, 0.5), (cf[fs[0]], 0.25), (cf[fs[1]], 0.25))


    def ponto_vertice(i):
        fs, es = faces_v[i], viz_a[i]
        if not all(dentro[f] for f in fs):
            return {i: 1.0}
        borda = [e for e in es if len(arestas[e]) == 1]
        if borda:
            r = [({i: 1.0}, 0.75)]
            for e in borda[:2]:
                r.append(({e[0] if e[1] == i else e[1]: 1.0}, 0.125))
            return soma(*r) if len(borda) == 2 else {i: 1.0}
        n = len(fs)
        r = [({i: 1.0}, (n - 3) / n)]
        r += [(cf[f], 1 / n / n) for f in fs]
        r += [({e[0]: 0.5, e[1]: 0.5}, 2 / n / len(es)) for e in es]
        return soma(*r)


    # vértices de render novos: [receita de posição, até 4 pais de render com peso (uv, cor, ossos)]
    rec, pais, novo = [], [], {}


    def poe(chave, receita, pp):
        if chave not in novo:
            novo[chave] = len(rec)
            rec.append(receita)
            pais.append(pp)
        return novo[chave]


    T = []
    for f in np.flatnonzero(dentro):
        q = [int(x) for x in Q[f]]
        c = poe(("f", f), cf[f], [(i, 0.25) for i in q])
        vs = [poe(("v", i), ponto_vertice(int(v[i])), [(i, 1.0)]) for i in q]
        es = []
        for k in range(4):
            a, b = q[k], q[(k + 1) % 4]
            va, vb = int(v[a]), int(v[b])
            es.append(poe(("e", min(a, b), max(a, b)), ponto_aresta((min(va, vb), max(va, vb))), [(a, 0.5), (b, 0.5)]))
        for k in range(4):
            T += [vs[k], es[k], c, vs[k], c, es[k - 1]]

    ini, idx, pes = [0], [], []
    for r in rec:
        for i, w in r.items():
            idx.append(i)
            pes.append(w)
        ini.append(len(idx))
    pi = np.zeros((len(rec), 4), np.int32)
    pw = np.zeros((len(rec), 4), np.float32)
    for k, p in enumerate(pais):
        for j, (i, w) in enumerate(p):
            pi[k, j], pw[k, j] = i, w
    # mesmo ponto no espaço = mesma normal
    _, solda = np.unique(np.round(np.array([sum(B[i] * w for i, w in r.items()) for r in rec]), 6), axis=0, return_inverse=True)
    blocos = [("ini", np.array(ini, np.int32)), ("idx", np.array(idx, np.int32)), ("pes", np.array(pes, np.float32)),
              ("pais", pi.ravel()), ("pesos", pw.ravel()), ("tri", np.array(T, np.int32)), ("solda", solda.ravel().astype(np.int32)),
              ("faces", np.flatnonzero(dentro).astype(np.int32))]
    dic, o = {"n": len(rec), "solda_n": int(solda.max() + 1)}, 0
    with open(D + nome + ".bin", "wb") as arq:
        for k, a in blocos:
            arq.write(a.tobytes())
            dic[k] = [o, a.nbytes]
            o += a.nbytes
    json.dump(dic, open(D + nome + ".json", "w"))
    print(nome, len(rec), "vértices,", len(T) // 3, "triângulos,", len(idx), "termos,", o, "bytes")


gera("rosto_fino", "pele", olho[1] - 0.155)
gera("justa_fina", "justa", -9.0)
