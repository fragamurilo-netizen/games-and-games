#!/usr/bin/env python3
"""Leva a anatomia esculpida do Blender Studio (CC0) para a malha do jogo.

A malha MakeHuman é posada e encaixada no corpo esculpido por registro não rígido (Amberg 2007: uma transformação
afim por vértice, rigidez que afrouxa, marcos no rosto e na orelha). O resultado volta para a pose da malha base e é
guardado como dois alvos de forma novos em alvos.bin: `realista/male` e `realista/female`. Como são alvos, somam com
todos os outros (etnia, músculo, idade, traços do rosto) e ossos, cabelo e roupa continuam servindo.

Uso: python3 tools/content/gerar_anatomia.py PASTA_DO_EXPORTA_ESCULPIDO [saida_para_conferir]
Rodar de novo troca os alvos. Precisa de numpy e scipy."""
import json
import os
import sys

import numpy as np
import scipy.sparse as sp
import scipy.sparse.linalg as sl
from scipy.spatial import cKDTree

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/humanos/makehuman/")
Q = 0.00005
REG = np.dtype([("i", "<u2"), ("d", "<i2", 3)])
malha = json.load(open(D + "malha.json"))
B = np.fromfile(D + "base.bin", np.float32).reshape(-1, 3).astype(float)
_w = np.fromfile(D + "pesos.bin", np.dtype([("b", "<i4", 4), ("w", "<f4", 4)]))
OSSO, PESO = _w["b"], _w["w"]
indice = json.load(open(D + "alvos.json"))
dados = np.fromfile(D + "alvos.bin", REG)
pele = np.array(malha["partes"]["pele"]["v"])
TRI = pele[np.array(malha["partes"]["pele"]["tri"]).reshape(-1, 3)]
U = np.unique(pele)


def soma(ps):
    p = B.copy()
    for n, w in ps.items():
        s, c = map(int, indice[n])
        np.add.at(p, dados["i"][s:s + c].astype(int), dados["d"][s:s + c] * Q * w)
    return p


def guarda(novos):
    """Troca ou acrescenta alvos {nome: deslocamento (n, 3)} em alvos.bin e alvos.json."""
    blocos, ind, pos = [], {}, 0
    for n, (s, c) in indice.items():
        if n not in novos:
            blocos.append(dados[int(s):int(s) + int(c)])
            ind[n] = [pos, int(c)]
            pos += int(c)
    for n, d in novos.items():
        q = np.clip(np.round(d / Q), -32767, 32767).astype(np.int16)
        i = np.flatnonzero(np.abs(q).max(1) > 0)
        b = np.zeros(len(i), REG)
        b["i"], b["d"] = i, q[i]
        blocos.append(b)
        ind[n] = [pos, len(i)]
        pos += len(i)
    np.concatenate(blocos).tofile(D + "alvos.bin")
    json.dump(ind, open(D + "alvos.json", "w"), separators=(",", ":"))


def referencia(sexo):
    """O corpo MakeHuman que o esculpido substitui: jovem, treinado, sem etnia."""
    a = "macrodetails/universal-%s-young-" % sexo
    e = {"macrodetails/%s-%s-young" % (x, sexo): 1 / 3 for x in ("african", "asian", "caucasian")}
    if sexo == "male":
        return {a + "averagemuscle-averageweight": 0.35, a + "maxmuscle-averageweight": 0.65, **e}
    return {a + "averagemuscle-averageweight": 0.75, a + "maxmuscle-averageweight": 0.25,
            "breast/female-young-averagemuscle-averageweight-mincup-averagefirmness": 0.28, **e}


def normais(p, t):
    f = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    n = np.zeros_like(p)
    for k in range(3):
        np.add.at(n, t[:, k], f)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def gira(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v = np.cross(a, b)
    s = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + s + s @ s / (1 + a @ b)


def afim(r, c, d):
    m = np.eye(4)
    m[:3, :3], m[:3, 3] = r, d - r @ c
    return m


def posa(p, junta, alvo, olho):
    """Põe a malha base na pose do esculpido, com cada segmento no comprimento dele. Devolve a transformação por vértice."""
    g = np.tile(np.eye(4), (60, 1, 1))
    for s, sd in ((1, "l"), (-1, "r")):
        a = lambda k: alvo[k] * np.array([s, 1, 1])
        j = lambda k: junta[sd + "-" + k]

        def leva(de, ate):
            r = gira(j(ate) - j(de), a(ate) - a(de))
            e = np.linalg.norm(a(ate) - a(de)) / np.linalg.norm(j(ate) - j(de))
            x = (j(ate) - j(de)) / np.linalg.norm(j(ate) - j(de))
            return afim(r @ (np.eye(3) + (e - 1) * np.outer(x, x)), j(de), a(de)), r
        o, d, q = (0, 30, 0) if s == 1 else (4, 45, 3)
        g[6 + o], _ = leva("shoulder", "elbow")
        g[7 + o], r = leva("elbow", "hand")
        g[8 + o] = g[d:d + 15] = afim(r, j("hand"), a("hand"))
        g[5 + o] = afim(np.eye(3), j("shoulder"), (a("shoulder") + j("shoulder")) / 2)
        g[13 + q], _ = leva("upper-leg", "knee")
        g[14 + q], _ = leva("knee", "ankle")
        g[15 + q] = g[28 if s == 1 else 29] = afim(np.eye(3), j("ankle"), a("ankle"))
    cab = afim(np.eye(3), (junta["l-eye"] + junta["r-eye"]) / 2, olho * [0, 1, 1])
    g[4] = cab
    g[19:28] = cab
    g[3] = afim(np.eye(3), np.zeros(3), cab[:3, 3] / 2)
    m = (g[OSSO] * PESO[..., None, None]).sum(1) / PESO.sum(1)[:, None, None]
    return m


# marcos do rosto e da orelha em centímetros, lidos nas duas malhas (frente: x, y; lado: z, y)
FRENTE = [((1.6, 79.95), (1.85, 156.95)), ((4.35, 80.15), (4.75, 157.15)), ((3.2, 80.5), (3.35, 157.75)), ((3.2, 79.75), (3.35, 156.8)),
          ((3.1, 81.0), (3.25, 158.02)), ((1.8, 76.2), (1.93, 153.55)), ((2.45, 72.95), (3.02, 150.1)), ((0, 73.95), (0, 150.95)),
          ((0, 72.3), (0, 149.6)), ((0, 71.4), (0, 148.6)), ((0, 70.5), (0, 147.8)), ((0, 76.4), (0, 154.0)), ((0, 75.35), (0, 152.75)),
          ((0, 80.5), (0, 157.9)), ((0, 82.5), (0, 159.5)), ((1.2, 72.4), (1.4, 149.65)), ((1.2, 73.9), (1.4, 150.85))]
LADO = [((4.4, 81.0), (3.6, 158.05)), ((5.6, 75.4), (5.0, 152.6)), ((3.0, 79.0), (2.05, 156.0)), ((5.4, 77.9), (4.8, 154.9))]


def marcos(p, n, cand, k):
    out = []
    for par in FRENTE:
        x, y = np.array(par[k]) / 100
        for s in ((1, -1) if x else (1,)):
            c = cand[n[cand, 2] > 0]
            d = np.hypot(p[c, 0] - s * x, p[c, 1] - y)
            c = c[d < max(0.0016, d.min() * 1.2)]
            out.append(c[p[c, 2].argmax()])
    for par in LADO:
        z, y = np.array(par[k]) / 100
        for s in (1, -1):
            c = cand[(s * n[cand, 0] > 0) & (s * p[cand, 0] > 0)]
            d = np.hypot(p[c, 2] - z, p[c, 1] - y)
            c = c[d < max(0.002, d.min() * 1.2)]
            out.append(c[(s * p[c, 0]).argmax()])
    return np.array(out)


class Registro:
    """Mínimos quadrados de Amberg: uma transformação afim por vértice, vizinhos parecidos."""

    def __init__(self, x):
        self.x, self.n = x, len(x)
        r = -np.ones(len(B), int)
        r[U] = np.arange(len(U))
        self.r, self.t = r, r[TRI]
        t = self.t
        e = np.unique(np.sort(np.vstack([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0)
        self.m = len(e)
        k = np.arange(self.m)
        inc = sp.csr_matrix((np.r_[-np.ones(self.m), np.ones(self.m)], (np.r_[k, k], np.r_[e[:, 0], e[:, 1]])), shape=(self.m, self.n))
        self.g = sp.kron(inc, sp.diags([1, 1, 1, 0.10])).tocsr()
        self.d = sp.csr_matrix((np.c_[x, np.ones(self.n)].ravel(), (np.repeat(np.arange(self.n), 4), np.arange(4 * self.n))), shape=(self.n, 4 * self.n))

    def resolve(self, rigidez, w, alvo, extra=()):
        l, b = [rigidez * self.g, sp.diags(w) @ self.d], [np.zeros((4 * self.m, 3)), w[:, None] * alvo]
        for peso, i, q in extra:
            l.append(peso * self.d[i])
            b.append(peso * q)
        l, b = sp.vstack(l).tocsr(), np.vstack(b)
        a = (l.T @ l + 1e-9 * sp.eye(4 * self.n)).tocsc()
        return self.d @ sl.splu(a, permc_spec="MMD_AT_PLUS_A", options=dict(SymmetricMode=True)).solve(l.T @ b)


def baricentro(p, tri, v):
    """Ponto mais perto na superfície: triângulo, pesos e distância com sinal pela normal lisa."""
    n = normais(v, tri)
    c = v[tri].mean(1)
    _, cand = cKDTree(c).query(p, k=12)
    a, b, d = (v[tri[cand]][:, :, k] for k in range(3))
    ab, ac, ap = b - a, d - a, p[:, None] - a
    d00, d01, d11 = (ab * ab).sum(2), (ab * ac).sum(2), (ac * ac).sum(2)
    d20, d21 = (ap * ab).sum(2), (ap * ac).sum(2)
    den = np.maximum(d00 * d11 - d01 * d01, 1e-18)
    y, z = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den
    w = np.clip(np.stack([1 - y - z, y, z], 2), 0, 1)
    w /= w.sum(2, keepdims=True)
    q = w[..., :1] * a + w[..., 1:2] * b + w[..., 2:] * d
    k = np.linalg.norm(q - p[:, None], axis=2).argmin(1)
    r = np.arange(len(p))
    return tri[cand[r, k]], w[r, k], ((p - q[r, k]) * n[tri[cand[r, k], 0]]).sum(1)


def principal(pasta, confere=""):
    esc = {s: np.load(os.path.join(pasta, s + "_2.npz")) for s in ("male", "female")}
    bv = {s: esc[s]["V"].astype(float) for s in esc}
    bt = esc["male"]["T"]
    # juntas do esculpido masculino: centro do membro na altura escolhida; no feminino, os mesmos vértices
    centro = {"shoulder": (0.19, 1.345, 0.0), "elbow": (0.279, 1.108, -0.007), "hand": (0.374, 0.874, 0.073),
              "upper-leg": (0.10, 0.88, 0.01), "knee": (0.127, 0.489, -0.003), "ankle": (0.175, 0.083, -0.045)}
    kd = cKDTree(bv["male"])
    novos = {}
    for sexo in ("male", "female"):
        p0 = soma(referencia(sexo))
        j = {k: p0[np.array(v)].mean(0) for k, v in malha["juntas"].items()}
        v = bv[sexo]
        alto = p0[U][:, 1].max() - p0[U][:, 1].min()
        k = alto / np.ptp(v[:, 1])
        off = np.array([0, p0[U][:, 1].min() - v[:, 1].min() * k, 0])
        ts = v * k + off
        alvo = {}
        for nome, c in centro.items():
            viz = kd.query(c, k=400)[1]
            alvo[nome] = (np.array(c) + (bv[sexo][viz] - bv["male"][viz]).mean(0)) * k + off
        olho = esc[sexo]["olho"] * k + off
        m = posa(p0, j, alvo, olho)
        x0 = np.einsum("nij,nj->ni", m[:, :3, :3], p0) + m[:, :3, 3]
        reg = Registro(x0[U])
        mao = (PESO * np.isin(OSSO, [8, 12] + list(range(30, 60)))).sum(1)[U]
        pe = (PESO * np.isin(OSSO, [15, 18, 28, 29])).sum(1)[U]
        livre = (1 - np.clip(mao * 1.5, 0, 1)) * (1 - np.clip(pe * 2.0, 0, 1))      # mão e pé continuam os do MakeHuman
        if sexo == "male":
            li = reg.r[marcos(p0, normais(p0, TRI), U, 0)]
            lt = marcos(v, normais(v, bt), np.arange(len(v)), 1)
            tn, kt = normais(ts, bt), cKDTree(ts)
            x = x0[U]
            for rig, pm, voltas in ((60, 8, 2), (25, 8, 2), (10, 6, 3), (4, 4, 3), (1.6, 2.5, 3), (0.6, 1.5, 4), (0.25, 1, 4)):
                for _ in range(voltas):
                    n = normais(x, reg.t)
                    d, i = kt.query(x, k=6)
                    c = (tn[i] * n[:, None]).sum(2)
                    e = np.where(c > 0.5, d, 9).argmin(1)
                    r = np.arange(len(x))
                    d, i, c = d[r, e], i[r, e], c[r, e]
                    q = x - tn[i] * ((x - ts[i]) * tn[i]).sum(1)[:, None]
                    q = np.where((d < 0.006)[:, None], q, ts[i])
                    w = livre * (c > 0.5) * (d < 0.05)
                    x = reg.resolve(rig, w, q, [(pm, li, ts[lt])])
            print("homem: distância mediana %.2f mm" % (np.median(d[w > 0.5]) * 1000))
            tri_c, bar, dist = baricentro((x - off) / k, bt, v)
            preso = w * (np.abs(dist) < 0.004)
        else:
            # mulher: cada vértice vai para o mesmo ponto da superfície que ele achou no homem
            q = (v[tri_c] * bar[..., None]).sum(1) + normais(v, bt)[tri_c[:, 0]] * dist[:, None]
            q = q * k + off
            x = reg.resolve(3.0, preso, q)
            fora = np.linalg.norm(x - q, axis=1) > 0.004        # par ruim (dobra, avesso): sai da conta
            x = reg.resolve(3.0, preso * ~fora, q)
            tn, kt = normais(ts, bt), cKDTree(ts)
            for rig in (2.0, 1.5, 1.0, 1.0):                    # e encosta no próprio esculpido feminino
                n = normais(x, reg.t)
                d, i = kt.query(x, k=6)
                c = (tn[i] * n[:, None]).sum(2)
                e = np.where(c > 0.6, d, 9).argmin(1)
                r = np.arange(len(x))
                d, i, c = d[r, e], i[r, e], c[r, e]
                p = x - tn[i] * ((x - ts[i]) * tn[i]).sum(1)[:, None]
                w = livre * (c > 0.6) * (d < 0.006)
                x = reg.resolve(rig, w, p, [(0.25, np.flatnonzero((preso > 0.5) & ~fora), q[(preso > 0.5) & ~fora])])
            print("mulher: distância mediana %.2f mm" % (np.median(d[w > 0.5]) * 1000))
        # volta para a pose da malha base
        inv = np.linalg.inv(m[U])
        volta = np.einsum("nij,nj->ni", inv[:, :3, :3], x) + inv[:, :3, 3]
        d = np.zeros_like(B)
        d[U] = volta - p0[U]
        # vértices de apoio (roupa justa, juntas, dentes, cabelo): seguem a pele em volta
        resto = np.setdiff1d(np.arange(len(B)), U)
        dd, ii = cKDTree(p0[U]).query(p0[resto], k=16)
        w = np.exp(-(dd / np.maximum(dd[:, :1] * 1.5, 0.006)) ** 2)
        d[resto] = (d[U][ii] * w[..., None]).sum(1) / w.sum(1)[:, None]
        # olho: no lugar e no tamanho do esculpido
        inv = np.linalg.inv(m[malha["partes"]["olho_e"]["v"][0]])
        for s, parte, nome in ((1, "olho_e", "l-eye"), (-1, "olho_d", "r-eye")):
            v_ = np.unique(np.r_[malha["partes"][parte]["v"], malha["juntas"][nome]])
            c0 = p0[np.unique(malha["partes"][parte]["v"])].mean(0)
            raio = np.linalg.norm(p0[np.unique(malha["partes"][parte]["v"])] - c0, axis=1).mean()
            c1 = inv[:3, :3] @ (olho * [s, 1, 1]) + inv[:3, 3]
            d[v_] = c1 + (p0[v_] - c0) * (0.012 * k / raio) - p0[v_]
            print(nome, "raio", round(raio * 1000, 2), "->", round(12 * k, 2), "mm, centro andou", ((c1 - c0) * 1000).round(1))
        # dentes e língua: vão inteiros com a boca
        lab = pele[np.array(malha["mascaras"]["labios"]) > 0.5]
        for parte in ("dentes", "lingua"):
            d[np.unique(malha["partes"][parte]["v"])] = d[lab].mean(0)
        novos["realista/" + sexo] = d
        if confere:
            y = x0.copy()
            y[U] = x
            np.savez(os.path.join(confere, "enc_%s.npz" % sexo), V=y, T=TRI, BASE=p0 + d, k=k, off=off, M=m)
    guarda(novos)


if __name__ == "__main__":
    principal(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "")
