#!/usr/bin/env python3
"""Formas do rosto (expressões) para o shader: deslocamento de cada vértice em 16 canais, numa textura só para todo mundo.

Parte das unidades de expressão do MakeHuman (MPFB 2, só os ativos, CC0). A piscada é refeita como giro da pálpebra em
volta do olho, para ela deslizar por cima dele em vez de atravessar. Sai em assets/humanos/makehuman/expressoes.{bin,json}:
  json: canais, largura e linhas da textura, e o número da linha de cada vértice por peça (0 = não se mexe)
  bin: meia precisão RGBA; para cada canal, as linhas de posição (a = quanto a pele estufa no meio do caminho) e depois as de normal

Uso: python3 tools/content/gerar_expressoes.py <mpfb2>/src/mpfb/data/targets/expression/units"""
import gzip
import json
import os
import sys

import numpy as np

import gerar_anatomia as ga

D, RAIZ = ga.D, sys.argv[1]
N = len(ga.B)
CANAIS = ["piscar_e", "piscar_d", "olhos_abertos", "aperta", "testa_dentro", "testa_fora", "franzir", "nariz",
          "sorriso_e", "sorriso_d", "triste", "boca", "labios_apertados", "labios_estica", "bico", "bochecha"]
P = ga.soma({**ga.referencia("male"), "realista/male": 1})
J = {k: P[np.array(v)].mean(0) for k, v in ga.malha["juntas"].items()}


def un(nome, w=1.0):
    d = np.zeros((N, 3))
    for e in ("african", "asian", "caucasian"):
        for l in gzip.open(os.path.join(RAIZ, e, nome + ".target.gz"), "rt"):
            if l.strip() and l[0] != "#":
                a = l.split()
                if int(a[0]) < N:
                    d[int(a[0])] += np.array(a[1:4], float) * 0.1 / 3 * w
    return d


def dois(nome, w=1.0):
    return un(nome.replace("*", "left"), w) + un(nome.replace("*", "right"), w)


def passo(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def piscar(lado, junta):
    d = un("eye-%s-closure" % lado)
    c = J[junta]
    r = P - c
    raio = np.hypot(r[:, 1], r[:, 2])
    a = np.linalg.norm(d, axis=1) / np.maximum(raio, 0.004) * 1.17 * (raio < 0.03)
    s, co = np.sin(a), np.cos(a)
    y, z = r[:, 1] * co - r[:, 2] * s, r[:, 1] * s + r[:, 2] * co
    out = np.zeros((N, 3))
    out[:, 1], out[:, 2] = y - r[:, 1], z - r[:, 2]
    return out, raio * (1 - np.cos(a / 2))


ME = passo(-0.010, 0.010, P[:, 0])[:, None]
sorriso = un("mouth-corner-puller", 0.95)
# maçã do rosto que sobe com o sorriso
boch = {n: ga.dados[int(ga.indice[n][0]):sum(map(int, ga.indice[n]))] for n in ("cheek/l-cheek-volume-incr", "cheek/r-cheek-volume-incr")}
cheia = np.zeros((N, 3))
for b in boch.values():
    np.add.at(cheia, b["i"].astype(int), b["d"] * ga.Q)
pe, be = piscar("left", "l-eye")
pd, bd = piscar("right", "r-eye")
F = {"piscar_e": pe, "piscar_d": pd, "olhos_abertos": dois("eye-*-opened-up", 0.8), "aperta": dois("eye-*-slit", 0.8),
     "testa_dentro": dois("eyebrows-*-inner-up", 1.1), "testa_fora": dois("eyebrows-*-extern-up", 0.8), "franzir": dois("eyebrows-*-down", 0.9),
     "nariz": dois("nose-*-elevation") + un("nose-compression") + dois("nose-*-dilatation"),
     "sorriso_e": (sorriso + cheia * 0.30) * ME, "sorriso_d": (sorriso + cheia * 0.30) * (1 - ME), "triste": un("mouth-depression"),
     "boca": un("mouth-open"), "labios_apertados": un("mouth-compression"), "labios_estica": un("mouth-retraction"),
     "bico": un("mouth-pursing", 0.8), "bochecha": cheia}
POS = np.stack([F[c] for c in CANAIS])
EST = np.zeros((16, N))
EST[0], EST[1] = be, bd
print("queixo desce %.1f mm; pálpebra %.1f mm" % (np.linalg.norm(POS[11], axis=1).max() * 1000, np.linalg.norm(pe, axis=1).max() * 1000))

V = np.array(ga.malha["partes"]["pele"]["v"])
d = json.load(open(D + "rosto_fino.json"))
b = open(D + "rosto_fino.bin", "rb").read()
le = lambda k, t: np.frombuffer(b[d[k][0]:d[k][0] + d[k][1]], t)
ini, idx, pes, solda, tri = le("ini", "<i4"), le("idx", "<i4"), le("pes", "<f4"), le("solda", "<i4"), le("tri", "<i4").reshape(-1, 3)
dono = np.repeat(np.arange(d["n"]), np.diff(ini))


def fina(x):
    o = np.zeros((d["n"],) + x.shape[1:])
    np.add.at(o, dono, x[idx] * (pes[:, None] if x.ndim > 1 else pes))
    return o


def nfina(p):
    f = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
    n = np.zeros((solda.max() + 1, 3))
    for k in range(3):
        np.add.at(n, solda[tri[:, k]], f)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-14)
    return n[solda]


pecas = {}
q0 = fina(P)
n0, n1 = nfina(q0), ga.normais(P, ga.TRI)
fp, fn = np.stack([fina(x) for x in POS]), []
for x in fp:
    fn.append(nfina(q0 + x) - n0)
pecas["fina"] = (fp, np.stack(fn), np.stack([fina(x) for x in EST]))
pecas["pele"] = (POS[:, V], np.stack([ga.normais(P + x, ga.TRI) - n1 for x in POS])[:, V], EST[:, V])
for parte in ("dentes", "lingua"):
    v = np.array(ga.malha["partes"][parte]["v"])
    pecas[parte] = (POS[:, v], np.zeros((16, len(v), 3)), EST[:, v])
cart = json.load(open(D + "cartoes.json"))
for nome in ("sobrancelha", "sobrancelha_fina", "cilios"):
    r = np.array(cart[nome]["refs"], float).reshape(-1, 9)
    i, w = r[:, :3].astype(int), r[:, 3:6]
    pv = np.array(cart[nome]["pv"])
    pecas[nome] = ((POS[:, i] * w[None, :, :, None]).sum(2)[:, pv], np.zeros((16, len(pv), 3)), (EST[:, i] * w[None]).sum(2)[:, pv])

ids, bp, bn, be_, tot = {}, [np.zeros((16, 1, 3))], [np.zeros((16, 1, 3))], [np.zeros((16, 1))], 1
for nome, (p, n, e) in pecas.items():
    anda = np.linalg.norm(p, axis=2).max(0) > 5e-5
    i = np.zeros(len(anda), int)
    i[anda] = tot + np.arange(anda.sum())
    tot += int(anda.sum())
    ids[nome] = i.tolist()
    bp.append(p[:, anda]), bn.append(n[:, anda]), be_.append(e[:, anda])
    print(nome, int(anda.sum()), "de", len(anda))
L = 1024
R = -(-tot // L)
tex = np.zeros((16 * 2 * R, L, 4), np.float16)
p, n, e = np.concatenate(bp, 1), np.concatenate(bn, 1), np.concatenate(be_, 1)
for c in range(16):
    a = np.zeros((2, R * L, 4))
    a[0, :tot, :3], a[0, :tot, 3], a[1, :tot, :3] = p[c], e[c], n[c]
    tex[c * 2 * R:(c * 2 + 2) * R] = a.reshape(2 * R, L, 4)
tex.tofile(D + "expressoes.bin")
json.dump({"canais": CANAIS, "largura": L, "linhas": R, "total": tot, "ids": ids}, open(D + "expressoes.json", "w"), separators=(",", ":"))
print(tot, "vértices,", R, "linhas,", os.path.getsize(D + "expressoes.bin") // 1024, "KB")
