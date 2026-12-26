#!/usr/bin/env python3
"""Movimentos com bola de basquete e futebol, da mesma captura livre da Carnegie Mellon que já serve às corridas
(https://github.com/una-dinosauria/cmu-mocap). Gera em assets/animacoes:

* quique.{bin,json}: acervo da busca de movimento de quem dribla no basquete (scripts/anim/steps.gd). Além do que o acervo de
  corrida guarda, cada quadro leva onde a bola está e qual mão a toca: a bola desce com a palma, quica pela física e volta à mão
  no instante em que o atleta gravado a recebeu.
* guarda.{bin,json}: acervo de quem marca (base baixa, passada lateral, recuo).
* lances.{bin,json}: gestos inteiros a 60 quadros por segundo (arremesso, bandeja, giro, chute, passe...), com o caminho do corpo
  no chão, a altura do salto, a bola na mão e o apoio dos pés separados, para o jogo poder levar o gesto até o alvo.
* lances_futebol.{bin,json}: o mesmo, para passes e chutes, com o ponto do contato e o rumo que o pé leva.

Uso: python3 tools/content/gerar_jogo.py <pasta cmu-mocap/data> [quique|guarda|lances|lances_futebol ...]
"""
import json
import os
import sys
from multiprocessing import Pool

import numpy as np
from scipy.signal import find_peaks

sys.path.insert(0, os.path.dirname(__file__))
from bvh import Bvh  # noqa: E402
from gerar_clipes import BVH, BVH_DIR, OP, OUT, OURS, PARENT, arc, mat_to_quat, our_dir, rest  # noqa: E402
from gerar_passos import smooth  # noqa: E402

F = 60
HIP = float(rest["quadril"])
G = 9.8 / HIP                      # gravidade em alturas de quadril
R = 0.12 / HIP                     # raio da bola de basquete
SUB = 4                            # posições da bola por quadro do acervo (120 por segundo)

# ------------------------------------------------------------------ dribles
# (arquivo, início, fim, ritmo, quiques). quiques "auto" acha as empurradas pela altura das mãos; ou a lista
# "mão que solta, instante, mão que recebe, instante", escrita olhando a tomada.
AUTO = [("06_02", 1.0, 5.2), ("06_03", 0.8, 4.3), ("06_04", 0.0, 3.3), ("06_05", 0.0, 3.1), ("06_06", 0.0, 3.3), ("06_07", 0.0, 3.3),
        ("06_08", 0.0, 2.85), ("06_09", 0.0, 2.85), ("06_10", 0.0, 9.2), ("06_11", 0.0, 9.2), ("06_12", 0.0, 10.2), ("06_13", 0.3, 40.6),
        ("86_14", 0.1, 5.3), ("86_14", 16.4, 42.4)]
MANUAL = [("102_01", 0.6, 2.3, "D.88D1.06 D1.42D1.62"), ("102_02", 0.05, 1.4, "D.14D.30 D.79D.95"), ("102_03", 0.05, 1.25, "D.40D.58 D.99D1.14"),
          ("102_05", 0.03, 0.9, "D.31D.62"), ("102_06", 0.03, 1.16, "D.25D.46"), ("102_07", 0.03, 0.75, "D.10D.32"),
          ("102_11", 0.05, 1.44, "D.38D.62 E1.03E1.20"), ("102_12", 0.05, 1.41, "D.52D.78 E1.21E1.36"),
          ("102_13", 0.05, 1.25, "E.18D.34 D.44D.62"), ("102_14", 0.05, 1.6, "D.57E.76 E1.28E1.46"),
          ("102_18", 0.45, 1.9, "D.83D1.0 D1.44D1.64"), ("102_19", 0.45, 1.87, "E.84E1.02"),
          ("102_30", 0.2, 1.77, "D.47D.62 D1.0D1.16 D1.55D1.72"), ("102_31", 0.03, 1.9, "D.09D.24 D.64D.82 D1.31D1.46"),
          ("102_32", 0.6, 2.5, "D.88D1.06 D1.52D1.70 D2.12D2.32"), ("102_33", 0.6, 1.82, "D.93D1.12"),
          ("102_20", 3.2, 5.04, "D3.82D3.99 D4.46D4.66"), ("102_21", 2.8, 4.3, "E3.21E3.38 E3.92E4.08")]
RITMO = {"06_02": [1.35], "06_03": [1.4], "06_04": [1.3], "06_05": [1.45], "06_06": [1.3], "06_08": [1.3], "06_09": [1.3], "102_05": [1.14],
         "102_06": [1.12], "102_30": [0.86], "102_31": [0.88], "102_02": [0.9]}
GUARDA = [("102_16", 0, 9), ("102_17", 0, 9), ("102_22", 0, 9), ("102_23", 0, 9), ("102_24", 0, 9), ("102_25", 0, 9), ("102_26", 0, 9),
          ("102_27", 0, 9), ("102_28", 0, 9)]

# ------------------------------------------------------------------ gestos
# nome: (arquivo, início, fim, {instantes}, bola). bola: trechos "mãos:início-fim" na ordem (A = as duas).
LANCES = {
    "arremesso": ("86_14", 5.62, 7.05, {"solta": 6.29}, "A5.62-6.14 D6.14-6.29"),
    "arremesso_b": ("86_14", 12.42, 13.75, {"solta": 13.10}, "A12.42-12.98 D12.98-13.10"),
    "suspensao": ("124_05", 2.72, 4.30, {"solta": 3.46}, "D2.72-2.86 A2.86-3.32 D3.32-3.46"),
    "livre": ("124_04", 3.10, 5.35, {"solta": 4.50}, "A3.10-4.35 D4.35-4.50"),
    "bandeja": ("124_06", 2.20, 4.05, {"solta": 3.44}, "D2.20-2.74 A2.74-3.18 D3.18-3.44"),
    "finta": ("102_20", 1.45, 3.50, {"alto": 2.20}, "A1.45-3.50"),
    "passe_peito": ("15_12", 17.02, 18.10, {"solta": 17.37}, "A17.02-17.37"),
    "giro": ("102_11", 0.10, 1.44, {"solta": 0.80}, "Q D.38D.62 E1.03E1.20"),
    "giro_b": ("102_12", 0.16, 1.41, {"solta": 0.92}, "Q D.52D.78 E1.21E1.36"),
    "segura": ("102_20", 0.12, 1.45, {}, "A0.12-1.45"),
    "passe_alto": ("15_12", 23.80, 24.95, {"solta": 24.34}, "A23.80-24.34"),
}

# Futebol: chutes numa bola de verdade (10 e 11: de chapa e com força) e com o peito do pé (74). O instante é o contato.
FUTEBOL = {
    "passe_a": ("10_03", 0.35, 2.05, {"toca": 1.145}, "C"),
    "passe_b": ("10_05", 1.62, 3.40, {"toca": 2.495}, "C"),
    "passe_c": ("10_06", 2.55, 4.45, {"toca": 3.425}, "C"),
    "toque_a": ("10_01", 4.25, 5.75, {"toca": 4.985}, "C"),
    "toque_b": ("10_02", 2.10, 3.75, {"toca": 2.930}, "C"),
    "chute_a": ("11_01", 2.45, 4.45, {"toca": 3.375}, "C"),
    "chute_b": ("74_04", 0.35, 2.30, {"toca": 1.335}, "P"),
    "chute_c": ("74_06", 0.45, 2.30, {"toca": 1.415}, "P"),
    "chute_d": ("74_05", 0.45, 2.30, {"toca": 1.435}, "P"),
    "bico_a": ("74_03", 0.90, 2.70, {"toca": 1.795}, "P"),
}
RF = 0.11 / HIP                    # raio da bola de futebol


def le(folder, fid):
    return Bvh(os.path.join(folder, "%03d" % int(fid.split("_")[0]), fid + ".bvh"))


def corpo(folder, fid, a, b, speed=1.0):
    """Trecho a 60 quadros por segundo no nosso esqueleto: giros globais, posições dos nossos ossos em alturas de quadril,
    caminho alisado do corpo, giro da frente, pés e apoio."""
    B = le(folder, fid)
    rate = 1.0 / B.dt
    n = len(B.data)
    # meio segundo de folga nas pontas, para as médias e as velocidades não nascerem tortas
    t = np.arange(a, min(b, (n - 2) * B.dt), speed / F)
    fr = np.clip(np.round(t * rate).astype(int), 1, n - 1)
    Rr, P = B.globals(fr)
    R0, P0 = B.globals([0])
    hip = P0[0, 0, 1] - P0[0, :, 1].min()
    todo = np.arange(1, n, max(1, int(rate / 20)))
    _, Pa = B.globals(todo)
    ground = np.percentile(np.minimum(Pa[:, B.idx["LeftToeBase"], 1], Pa[:, B.idx["RightToeBase"], 1]), 4)
    toe0 = min(P0[0, B.idx["LeftToeBase"], 1], P0[0, B.idx["RightToeBase"], 1]) - P0[0, :, 1].min()
    ground -= toe0
    W = np.zeros((len(fr), 21, 3, 3))
    for k, o in enumerate(OURS):
        w = Rr[:, B.idx[BVH[o]]]
        if o in BVH_DIR:
            _, v = BVH_DIR[o]
            W[:, k] = w @ arc(our_dir(o), B.off[B.idx[v]])
        else:
            W[:, k] = w
    H = (P[:, 0] - [0, ground, 0]) / hip
    # posições no nosso esqueleto: é nele que a mão e o pé vão tocar a bola
    X = np.zeros((len(fr), 21, 3))
    for k, o in enumerate(OURS):
        p = PARENT[o]
        X[:, k] = H if p < 0 else X[:, OURS.index(p)] + np.einsum("nij,j->ni", W[:, OURS.index(p)], (OP[o] - OP[p]) / HIP)
    palma = []
    for s, m in ((0, 8), (1, 12)):
        dedo = (OP[36 if s == 0 else 51] - OP[m]) * 0.9 + np.array([-0.03 if s == 0 else 0.03, 0, 0])
        k = OURS.index(m)
        palma.append((X[:, k] + np.einsum("nij,j->ni", W[:, k], dedo / HIP), W[:, k] @ np.array([-1.0 if s == 0 else 1.0, 0, 0])))
    pad = lambda x, s: smooth(x, s) if len(x) > 6 * s else x  # noqa: E731
    root = pad(H[:, [0, 2]], 0.13 * F)
    f = W[:, 0] @ np.array([0, 0, 1.0]) + W[:, 2] @ np.array([0, 0, 1.0])
    f = f[:, [0, 2]] / np.linalg.norm(f[:, [0, 2]], axis=1, keepdims=True)
    f = pad(f, 0.10 * F)
    yaw = np.unwrap(np.arctan2(f[:, 0], f[:, 1]))
    feet = np.stack([P[:, B.idx["LeftToeBase"]], P[:, B.idx["RightToeBase"]]], 1) - [0, ground, 0]
    feet = feet / hip
    fv = np.gradient(feet, 1 / F, axis=0)
    con = (np.linalg.norm(fv[..., [0, 2]], axis=-1) < 0.75) & (feet[..., 1] - toe0 / hip < 0.07)
    for i in range(2):
        c = con[:, i].copy()
        for j in range(2, len(c) - 2):
            c[j] = con[j - 2:j + 3, i].sum() >= 3
        con[:, i] = c
    return {"t": t, "W": W, "H": H, "X": X, "palma": palma, "root": root, "yaw": yaw, "feet": feet, "fv": fv, "con": con, "toe0": toe0 / hip}


def acha_quiques(C):
    """Picos de altura de cada mão: ali ela está com a bola. Entre um pico e o seguinte a bola foi ao chão."""
    ev = []
    y = [smooth(C["palma"][s][0][:, 1:2], 1.5)[:, 0] for s in (0, 1)]
    for s in (0, 1):
        pk, _ = find_peaks(y[s], prominence=0.13, distance=int(0.28 * F))
        ev += [(int(i), s) for i in pk]
    ev.sort()
    # as duas mãos subindo juntas é braço de corrida ou bola segura com as duas: fica a que sobe mais
    lim = []
    for i, s in ev:
        if lim and i - lim[-1][0] < 0.16 * F:
            if y[s][i] > y[lim[-1][1]][lim[-1][0]]:
                lim[-1] = (i, s)
            continue
        lim.append((i, s))
    out = []
    for (i, a), (j, b) in zip(lim[:-1], lim[1:]):
        if (j - i) / F > 1.5:
            continue
        ya, yb = y[a][i:j + 1], y[b][i:j + 1]
        ma, mb = int(np.argmin(ya[:max(3, int(len(ya) * 0.75))])), int(np.argmin(yb))
        ra = np.nonzero(ya[:ma + 1] > ya[ma] + 0.26 * (ya[0] - ya[ma]))[0]
        rb = np.nonzero(yb[mb:] > yb[mb] + 0.20 * (yb[-1] - yb[mb]))[0]
        r = i + (ra[-1] + 1 if len(ra) else 0)
        c = i + mb + (rb[0] if len(rb) else 0)
        out.append([a, r, b, c])
    return out


def le_quiques(txt, t0):
    out = []
    for w in txt.split():
        k = max(w.rfind("D"), w.rfind("E"))
        out.append(["ED".index(w[0]), (float(w[1:k]) - t0) * F, "ED".index(w[k]), (float(w[k + 1:]) - t0) * F])
    return [[a, int(round(r)), b, int(round(c))] for a, r, b, c in out]


def na_mao(C, s, i):
    """Centro da bola tocada pela palma s no instante i (quadros, com fração)."""
    p, n = C["palma"][s]
    i0 = int(np.clip(np.floor(i), 0, len(p) - 1))
    i1 = min(i0 + 1, len(p) - 1)
    u = np.clip(i - i0, 0, 1)
    d = n[i0] * (1 - u) + n[i1] * u + np.array([0, -0.55, 0])
    q = p[i0] * (1 - u) + p[i1] * u + d / np.linalg.norm(d) * R
    q[1] = max(q[1], R)
    return q


def voo(y0, y1, T, e=0.80):
    """Altura da bola solta em y0, que quica uma vez e chega a y1 depois de T segundos. Acha a força da empurrada."""
    def ponta(v0):
        td = (-v0 + np.sqrt(v0 * v0 + 2 * G * max(y0 - R, 1e-4))) / G
        v1 = (v0 + G * td) * e
        return td, v1, R + v1 * (T - td) - G * (T - td) ** 2 / 2
    lo, hi = 0.0, 16.0
    for _ in range(40):
        m = (lo + hi) / 2
        td, v1, y = ponta(m)
        if td > T * 0.8 or y < y1:
            lo = m
        else:
            hi = m
    v0 = (lo + hi) / 2
    td, v1, y = ponta(v0)
    err = y1 - y

    def h(t):
        if t < td:
            return max(R, y0 - v0 * t - G * t * t / 2)
        u = t - td
        return max(R, R + v1 * u - G * u * u / 2 + err * (u / max(T - td, 1e-3)) ** 2)
    return h, td


def trilha_da_bola(C, q, sub):
    """Bola em cada 1/(F*sub) s: na palma entre receber e soltar, em voo com um quique no resto. Devolve também o peso de cada mão."""
    n = len(C["t"])
    N = n * sub
    pos = np.zeros((N, 3))
    mao = np.zeros((N, 2))
    chao = []
    # arruma os tempos: a bola fica no ar entre 0,20 e 0,46 s
    ev = []
    for a, r, b, c in q:
        T = (c - r) / F
        if T < 0.20:
            f = (0.20 - T) * F
            r, c = r - f * 0.6, c + f * 0.4
        elif T > 0.46:
            f = (T - 0.46) * F
            r, c = r + f * 0.55, c - f * 0.45
        if ev and r < ev[-1][3] + 2:
            r = ev[-1][3] + 2
        if c - r < 0.17 * F or c > n - 1:
            continue
        ev.append([a, r, b, c])
    if not ev:
        return None
    k = 0
    cur = ev[0][0]
    for i in range(N):
        t = i / sub
        while k < len(ev) and t >= ev[k][3]:
            cur = ev[k][2]
            k += 1
        if k < len(ev) and t >= ev[k][1]:
            a, r, b, c = ev[k][:4]
            if len(ev[k]) == 4:
                A, D = na_mao(C, a, r), na_mao(C, b, c)
                h, td = voo(A[1], D[1], (c - r) / F)
                ev[k] = ev[k] + [A, D, h]
                chao.append((r / F + td, a, b))
            a, r, b, c, A, D, h = ev[k]
            u = (t - r) / (c - r)
            pos[i] = A + (D - A) * u
            pos[i, 1] = h((t - r) / F)
            mao[i, a] = max(mao[i, a], 1 - np.clip((t - r) / (0.07 * F), 0, 1))
            mao[i, b] = max(mao[i, b], 1 - np.clip((c - t) / (0.09 * F), 0, 1))
        else:
            # na mão: se a mão que recebe não é a que solta depois (giro), a bola passa de uma para a outra
            nxt = ev[k][0] if k < len(ev) else cur
            pos[i] = na_mao(C, cur, t)
            mao[i, cur] = 1
            if nxt != cur:
                t0 = ev[k - 1][3] if k > 0 else 0
                w = np.clip((t - t0) / max(ev[k][1] - t0, 1), 0, 1)
                w = np.clip((w - 0.35) / 0.4, 0, 1)
                w = w * w * (3 - 2 * w)
                pos[i] = pos[i] * (1 - w) + na_mao(C, nxt, t) * w
                mao[i] = 0
                mao[i, cur], mao[i, nxt] = min(1, 2 - 2 * w), min(1, 2 * w)
    mao = mao * mao * (3 - 2 * mao)
    # mão que recebe a bola depois do próximo quique: é por ela que o jogo pede uma troca de mão
    prox = np.zeros(N)
    for i in range(N):
        e = next((e for e in ev if i / sub < e[3]), ev[-1])
        prox[i] = -1.0 if e[2] == 0 else 1.0
    return pos, mao, chao, prox


def local(C, sel):
    """Giros locais virados para +Z, quadril em relação ao caminho e os 16 números da busca, nos quadros sel."""
    W, H, X, root, yaw, feet, fv, con = (C[k] for k in ("W", "H", "X", "root", "yaw", "feet", "fv", "con"))
    n = len(yaw)
    c, s_ = np.cos(yaw), np.sin(yaw)

    def loc(v, i):
        return np.stack([v[..., 0] * c[i] - v[..., 1] * s_[i], v[..., 0] * s_[i] + v[..., 1] * c[i]], -1)

    rv = np.gradient(root, 1 / F, axis=0)
    feat = np.zeros((len(sel), 16))
    for k, i in enumerate(sel):
        fut = []
        for t in (10, 20, 30):
            j = i + t
            fut.append(loc(root[j] - root[i], i) if j < n else loc(root[n - 1] - root[i] + rv[n - 1] * (j - n + 1) / F, i))
        dy = yaw[min(i + 20, n - 1)] - yaw[i]
        if i + 20 >= n:
            dy *= 20 / max(n - 1 - i, 4)
        ft = [loc(feet[i, q][[0, 2]] - root[i], i) for q in (0, 1)]
        ve = [loc(fv[i, q][[0, 2]] - rv[i], i) for q in (0, 1)]
        feat[k] = np.concatenate([fut[0], fut[1], fut[2], [np.sin(dy), 1 - np.cos(dy)], ft[0], ft[1], ve[0], ve[1]])
    Q = W[sel]
    cy, sy = np.cos(-yaw[sel]), np.sin(-yaw[sel])
    z = np.zeros_like(cy)
    Y = np.stack([np.stack([cy, z, sy], -1), np.stack([z, z + 1, z], -1), np.stack([-sy, z, cy], -1)], -2)
    Q = Y[:, None] @ Q
    L = np.zeros_like(Q)
    for k, o in enumerate(OURS):
        p = PARENT[o]
        L[:, k] = Q[:, k] if p < 0 else np.swapaxes(Q[:, OURS.index(p)], -1, -2) @ Q[:, k]
    for i, k in ((0, 19), (1, 20)):
        ang = np.arctan2(L[:, k, 2, 1], L[:, k, 1, 1])
        flat = con[sel, i] & (np.abs(np.arctan2(-Q[:, 15 if i == 0 else 18, 1, 2], Q[:, 15 if i == 0 else 18, 2, 2])) < 0.3)
        ang = np.clip((ang - (np.median(ang[flat]) if flat.sum() > 3 else 0.0)) * 0.8, -0.75, 0.05)
        co, si, zz = np.cos(ang), np.sin(ang), np.zeros_like(ang)
        L[:, k] = np.stack([np.stack([zz + 1, zz, zz], -1), np.stack([zz, co, -si], -1), np.stack([zz, si, co], -1)], -2)
    q = mat_to_quat(L)
    for k in range(1, len(q)):
        q[k][np.sum(q[k] * q[k - 1], -1) < 0] *= -1
    h = np.stack([loc(H[i, [0, 2]] - root[i], i) for i in sel])
    hip = np.stack([h[:, 0], H[sel, 1], h[:, 1]], 1)
    v = np.stack([loc(rv[i], i) for i in sel])
    st = np.stack([v[:, 0], v[:, 1], con[sel, 0] * 1.0, con[sel, 1] * 1.0], 1)
    return q, hip, feat, st, loc


def tomada(folder, fid, a, b, speed, quiques):
    C = corpo(folder, fid, a, b, speed)
    n = len(C["t"])
    sel = np.arange(0, n, F // 30)
    q, hip, feat, st, loc = local(C, sel)
    if quiques is None:
        return fid, q, hip, feat, st, None, 0
    ev = acha_quiques(C) if quiques == "auto" else [[x, int(a_), y, int(b_)] for x, a_, y, b_ in
                                                   [[e[0], (e[1] / F) / speed * F, e[2], (e[3] / F) / speed * F] for e in le_quiques(quiques, a)]]
    r = trilha_da_bola(C, ev, 2)
    if r is None:
        return fid, None, None, None, None, None, 0
    pos, mao, chao, prox = r
    v = np.gradient(pos, 1 / (F * 2), axis=0)
    rv = np.gradient(C["root"], 1 / F, axis=0)
    bola = np.zeros((len(sel), SUB * 3 + 2 + 6 + 1))
    for k, i in enumerate(sel):
        for u in range(SUB):
            j = min(i * 2 + u, len(pos) - 1)
            i0 = min(i + u // 2, n - 1)
            x = loc(pos[j, [0, 2]] - (C["root"][i0] + (rv[i0] / F * (u % 2) * 0.5)), i0)
            bola[k, u * 3:u * 3 + 3] = [x[0], pos[j, 1] - R, x[1]]
        j = i * 2
        bola[k, SUB * 3:SUB * 3 + 2] = mao[j]
        w = loc(v[j, [0, 2]] - rv[i], i)
        bola[k, -1] = prox[j]
        bola[k, SUB * 3 + 2:SUB * 3 + 8] = [bola[k, 0], bola[k, 1], bola[k, 2], w[0], np.clip(v[j, 1], -7, 7), w[1]]
    # só vale o trecho entre a primeira soltura e a última recepção, com uma folga
    i0 = max(0, int((ev[0][1] - 0.30 * F) / (F // 30)))
    i1 = min(len(sel), int((ev[-1][3] + 0.20 * F) / (F // 30)))
    s = slice(i0, i1)
    return fid, q[s], hip[s], feat[s], st[s], bola[s], len(chao)


def grava_acervo(nome, L, com_bola):
    Q, H, FE, ST, BO, clips = [], [], [], [], [], []
    at = 0
    for fid, q, h, fe, st, bo, nq in L:
        if q is None or len(q) < 14:
            print(fid, "sem uso")
            continue
        s = slice(1, -1)
        clips.append({"fonte": "CMU " + fid, "inicio": at, "quadros": len(q) - 2})
        at += len(q) - 2
        Q.append(q[s]), H.append(h[s]), FE.append(fe[s]), ST.append(st[s])
        if com_bola:
            BO.append(bo[s])
        sp = np.linalg.norm(st[s][:, :2], axis=1)
        print(fid, len(q), "v %.1f a %.1f" % (sp.min(), sp.max()), "quadril %.2f" % h[:, 1].mean(), "quiques", nq)
    cat = [np.concatenate(x).astype("<f4") for x in ([Q, H, FE, ST, BO] if com_bola else [Q, H, FE, ST])]
    # os giros vão em 16 bits: ocupam metade e o erro fica abaixo de um centésimo de grau
    with open(os.path.join(OUT, nome + ".bin"), "wb") as f:
        f.write(np.round(cat[0] * 32767).astype("<i2").tobytes())
        for x in cat[1:]:
            f.write(x.tobytes())
    d = {"fps": 30, "quadros": at, "tomadas": clips, "desvio": [round(float(x), 4) for x in cat[2].std(0)], "curto": True}
    if com_bola:
        d["bola"] = SUB
        d["desvio_bola"] = [round(float(x), 4) for x in cat[4][:, SUB * 3 + 2:SUB * 3 + 8].std(0)]
    json.dump(d, open(os.path.join(OUT, nome + ".json"), "w"), indent=1)
    print(nome, at, "quadros,", os.path.getsize(os.path.join(OUT, nome + ".bin")) // 1024, "KB")


def segura(C, i, m):
    if m != "A":
        return na_mao(C, "ED".index(m), i)
    # entre as duas palmas, um pouco à frente dos punhos
    p = [C["palma"][s][0][min(int(i), len(C["t"]) - 1)] for s in (0, 1)]
    n = [C["palma"][s][1][min(int(i), len(C["t"]) - 1)] for s in (0, 1)]
    c = [p[s] + n[s] * R for s in (0, 1)]
    return (c[0] + c[1]) / 2


def lance(folder, nome):
    fid, a, b, marcos, bola = (LANCES | FUTEBOL)[nome]
    C = corpo(folder, fid, a, b)
    n = len(C["t"])
    sel = np.arange(n)
    q, hip, _, st, loc = local(C, sel)
    X, W = C["X"], C["W"]
    # sola: o ponto mais baixo de cada pé, contado da altura em que ele descansa
    sola = []
    for an, de in ((15, 28), (18, 29)):
        A, D = X[:, OURS.index(an), 1] - OP[an][1] / HIP, X[:, OURS.index(de), 1] - OP[de][1] / HIP
        sola.append(np.minimum(A, D))
    alt = np.maximum(0, np.minimum(sola[0], sola[1]))
    alt = np.where(st[:, 2] + st[:, 3] > 0, np.minimum(alt, 0.03), alt)
    alt = np.maximum(0, smooth(np.maximum(alt - 0.02, 0)[:, None], 1.5)[:, 0])
    hip[:, 1] -= alt
    root, yaw = C["root"], C["yaw"]
    c0, s0 = np.cos(yaw[0]), np.sin(yaw[0])
    d = root - root[0]
    rz = np.stack([d[:, 0] * c0 - d[:, 1] * s0, d[:, 0] * s0 + d[:, 1] * c0], 1)
    ball = np.zeros((n, 3))
    mao = np.zeros((n, 2))
    rumo = None
    if bola in ("C", "P"):
        # a bola espera parada no chão, no ponto onde o pé direito a encontra; o rumo é para onde o pé vai nesse instante,
        # contado da frente do corpo
        i = int(round((marcos["toca"] - a) * F))
        T, D = X[:, OURS.index(18)], X[:, OURS.index(29)]
        v = ((T[i + 2] - T[i - 2]) + (D[i + 2] - D[i - 2]))[[0, 2]]
        v /= np.linalg.norm(v)
        pe = (D[i] - T[i])[[0, 2]]
        chapa = abs(np.degrees(np.arctan2(pe[0] * v[1] - pe[1] * v[0], pe @ v)))
        # de chapa a bola sai do meio do pé; de peito de pé, da ponta
        c = (T[i] * 0.45 + D[i] * 0.55)[[0, 2]] + v * (RF + 0.035 / HIP)
        if bola == "P":
            c = T[i - 1:i + 2].mean(0)[[0, 2]] + v * (RF + 0.10 / HIP)
        rumo = float(np.angle(np.exp(1j * (np.arctan2(v[0], v[1]) - yaw[i]))))
        for j in range(n):
            x = loc(c - root[j], j)
            ball[j] = [x[0], RF, x[1]]
        print("  %s chapa %.0f°, tornozelo a %.2f, ponta a %.2f, rumo %.0f°, bola local (%.2f, %.2f)" % (
            nome, chapa, T[i, 1], D[i, 1], np.degrees(rumo), ball[i, 0], ball[i, 2]))
    elif bola.startswith("Q"):
        pos, mao, _, _ = trilha_da_bola(C, le_quiques(bola[1:], a), 1)
        for i in range(n):
            x = loc(pos[i, [0, 2]] - root[i], i)
            ball[i] = [x[0], pos[i, 1] - alt[i], x[1]]
    elif bola:
        tr = []
        for w in bola.split():
            x, y = w[1:].split("-")
            tr.append((w[0], (float(x) - a) * F, (float(y) - a) * F))
        for i in range(n):
            ii = min(i, tr[-1][2])
            k = next((k for k, x in enumerate(tr) if ii <= x[2]), len(tr) - 1)
            p = segura(C, ii, tr[k][0])
            m = np.array([1.0 if tr[k][0] in "EA" else 0.0, 1.0 if tr[k][0] in "DA" else 0.0])
            # a troca de pegada leva um décimo de segundo
            if k > 0:
                w = np.clip((ii - tr[k][1]) / (0.10 * F), 0, 1)
                w = w * w * (3 - 2 * w)
                p = segura(C, ii, tr[k - 1][0]) * (1 - w) + p * w
                m = np.array([1.0 if tr[k - 1][0] in "EA" else 0.0, 1.0 if tr[k - 1][0] in "DA" else 0.0]) * (1 - w) + m * w
            if i > tr[-1][2]:
                m = m * max(0.0, 1 - (i - tr[-1][2]) / (0.08 * F))
            x = loc(p[[0, 2]] - root[min(i, n - 1)], min(i, n - 1))
            ball[i] = [x[0], p[1] - alt[i], x[1]]
            mao[i] = m
        k = OURS.index(3)
        ball[:int(tr[-1][2])] = smooth(ball[:int(tr[-1][2])], 1.2)
    dados = np.concatenate([hip, rz, (yaw - yaw[0])[:, None], alt[:, None], ball, mao, st[:, 2:4]], 1).astype("<f4")
    assert dados.shape[1] == 14
    info = {"quadros": n, "duracao": round(n / F, 4), "fonte": "CMU " + fid, "marcos": {k: round(v - a, 3) for k, v in marcos.items()}}
    if rumo is not None:
        info["rumo"] = round(rumo, 4)
    r = {k: int(round((v - a) * F)) for k, v in marcos.items()}
    print(nome, n, "salto %.2f" % alt.max(), "avanço %.2f" % np.linalg.norm(rz[-1]), "giro %.0f" % np.degrees(yaw[-1] - yaw[0]),
          {k: "mão %.2f bola %.2f alt %.2f v %.1f" % (C["palma"][1][0][i, 1], ball[i, 1] + alt[i], alt[i],
                                                   np.linalg.norm(C["palma"][1][0][min(i + 1, n - 1)] - C["palma"][1][0][i - 1]) * F / 2) for k, i in r.items()})
    return nome, info, np.round(q * 32767).astype("<i2"), dados


def main():
    folder = sys.argv[1]
    quais = sys.argv[2:] or ["quique", "guarda", "lances", "lances_futebol"]
    with Pool(4) as p:
        if "quique" in quais:
            T = [(folder, f, a, b, 1.0, "auto") for f, a, b in AUTO] + [(folder, f, a, b, 1.0, e) for f, a, b, e in MANUAL]
            T += [(folder, f, a, b, v, "auto") for f, a, b in AUTO for v in RITMO.get(f, [])]
            T += [(folder, f, a, b, v, e) for f, a, b, e in MANUAL for v in RITMO.get(f, [])]
            grava_acervo("quique", p.starmap(tomada, T), True)
        if "guarda" in quais:
            T = [(folder, f, a, b, v, None) for f, a, b in GUARDA for v in (1.0, 0.85)]
            grava_acervo("guarda", p.starmap(tomada, T), False)
        for arq, tab in (("lances", LANCES), ("lances_futebol", FUTEBOL)):
            if arq not in quais:
                continue
            meta, bq, bd, at = {}, [], [], 0
            for nome, info, q, d in p.starmap(lance, [(folder, k) for k in tab]):
                info["inicio"] = at
                at += info["quadros"]
                meta[nome] = info
                bq.append(q), bd.append(d)
            with open(os.path.join(OUT, arq + ".bin"), "wb") as f:
                f.write(np.concatenate(bq).tobytes())
                f.write(np.concatenate(bd).tobytes())
            json.dump({"fps": F, "quadros": at, "raio": round(R if arq == "lances" else RF, 5), "lances": meta}, open(os.path.join(OUT, arq + ".json"), "w"), indent=1)
            print(arq, at, "quadros,", os.path.getsize(os.path.join(OUT, arq + ".bin")) // 1024, "KB")


if __name__ == "__main__":
    main()
