#!/usr/bin/env python3
"""Dentes e gengiva modelados aqui, dente por dente (medidas médias de adulto), e o fundo da boca na malha da pele.

Saída: assets/humanos/makehuman/boca.bin e boca.json, lidos por scripts/athlete/fine_head.gd. As posições são em metros a
partir do encontro dos lábios (vértice `labio` da malha base), para uma pessoa de 1,75 m.
Uso: python3 tools/content/gerar_boca.py    Precisa de numpy, scipy e trimesh."""
import json

import numpy as np
import trimesh

import gerar_anatomia as ga

D = ga.D
# largura, altura e profundidade de cada dente, do meio para trás (mm)
CIMA = [(8.5, 9.6, 6.5), (6.6, 8.6, 6.0), (7.6, 9.8, 7.2), (7.0, 8.0, 8.5), (6.8, 7.4, 8.8), (10.0, 7.0, 10.5), (9.6, 6.6, 10.5)]
BAIXO = [(5.3, 8.6, 5.6), (5.9, 8.8, 5.8), (6.9, 9.8, 7.0), (7.0, 8.2, 7.6), (7.1, 7.8, 8.2), (10.8, 7.2, 10.2), (10.4, 6.8, 10.0)]


def arco(t, a, b):
    """Ponto do arco dental a t mm do meio, e a direção para fora."""
    u = np.linspace(0, np.pi / 2 * 0.98, 400)
    x, z = a * np.sin(u) ** 0.86, b * (np.cos(u) - 1)
    s = np.r_[0, np.cumsum(np.hypot(np.diff(x), np.diff(z)))]
    g = lambda q: np.array([np.interp(abs(q), s, x) * np.sign(q), np.interp(abs(q), s, z)])
    d = g(t + 0.4) - g(t - 0.4)
    d /= np.linalg.norm(d)
    return g(t), np.array([d[0], d[1]]), np.array([-d[1], d[0]])


def pot(v, e):
    return np.sign(v) * np.abs(v) ** e


def arcada(lista, a, b, sinal, rng):
    """sinal +1: dentes de cima (crescem para cima a partir da ponta); -1: de baixo."""
    P, C, T, o = [], [], [], 0
    N, M = 14, 7
    t = 0.0
    centros = []
    for k, (w, h, d) in enumerate(lista):
        centros.append(t + w / 2)
        t += w * 0.985
    for lado in (1, -1):
        for k, (w, h, d) in enumerate(lista):
            c, tg, fora = arco(centros[k] * lado, a, b)
            ang = np.linspace(0, 2 * np.pi, N, endpoint=False)
            torto = rng.normal(0, 0.035)
            for j in range(M):
                v = j / (M - 1)                           # 0 na ponta, 1 dentro da gengiva
                larg = w * 0.5 * (0.93 + 0.09 * np.sin(np.pi * min(v * 1.3, 1)) - 0.20 * v ** 2)
                if k == 2:
                    larg *= 0.62 + 0.38 * min(1, v * 3.2)      # canino pontudo
                fino = (0.30 if k < 3 else 0.86) + (0.70 if k < 3 else 0.14) * min(1, v * 1.7) ** 0.8
                x = larg * pot(np.cos(ang), 0.72)
                z = d * 0.5 * fino * pot(np.sin(ang), 0.80)
                z = z + (d * 0.5 * (1 - fino) * 0.55 if k < 3 else 0)       # a face da frente fica quase reta
                y = np.full(N, h * v)
                if j == 0:
                    y = y + 0.35 * np.abs(np.cos(ang)) ** 4
                    if k > 2:
                        y = y + 0.9 * (1 - np.abs(np.sin(ang)))
                gx, gz = tg * (x + 0 * z)[:, None] , fora * (z - d * 0.5)[:, None]
                q = c + gx + gz + tg * (torto * z)[:, None]
                P.append(np.stack([q[:, 0], y * sinal, q[:, 1]], 1))
                C.append(np.stack([np.full(N, v), np.full(N, 0.0), np.full(N, rng.random() if j == 0 else C[-1][0, 2])], 1))
                if j:
                    for i in range(N):
                        i2 = (i + 1) % N
                        A, B_, C_, D_ = o - N + i, o - N + i2, o + i2, o + i
                        T += [[A, B_, C_], [A, C_, D_]]
                o += N
            # tampa da ponta
            P.append((P[-M].mean(0) + [0, (0.25 if k > 2 else -0.05) * sinal, 0])[None])
            C.append(C[-M][:1].copy())
            for i in range(N):
                T.append([o, o - M * N + (i + 1) % N, o - M * N + i])
            o += 1
    # gengiva: um rolo em volta das raízes, com o recorte de cada dente
    tot, S, R = t, 90, 10
    bordas = np.r_[0, np.cumsum([w * 0.985 for w, _, _ in lista])]
    for i, s in enumerate(np.linspace(-tot, tot, S)):
        c, tg, fora = arco(s, a, b)
        k = min(int(np.searchsorted(bordas, abs(s), "right")) - 1, len(lista) - 1)
        w, h, d = lista[k]
        f = np.clip((abs(s) - bordas[k]) / (w * 0.985), 0, 1)
        papila = (2 * abs(f - 0.5)) ** 2.4
        y0 = h * 0.80 - 2.6 * papila
        for j in range(R):
            g = j / (R - 1) * np.pi
            r = d * 0.5 + 0.9
            q = c + fora * (np.cos(g) * r - d * 0.5)
            y = y0 + (0 if j in (0, R - 1) else 7.5 * np.sin(g))
            esp = 0.35 if j in (0, R - 1) else 1.0
            q = q + fora * np.cos(g) * esp
            P.append(np.array([[q[0], y * sinal, q[1]]]))
            C.append(np.array([[f, 1.0, j / (R - 1)]]))
        if i:
            for j in range(R - 1):
                A = o + (i - 1) * R + j
                T += [[A, A + 1, A + R + 1], [A, A + R + 1, A + R]]
    P, C, T = np.concatenate(P), np.concatenate(C), np.array(T)
    # sentido dos triângulos e normais, peça por peça
    m = trimesh.Trimesh(P, T, process=False)
    m.fix_normals(multibody=True)
    return P / 1000, np.array(m.vertex_normals), C, np.array(m.faces)


def principal():
    rng = np.random.default_rng(4)
    pc, nc, cc, tc = arcada(CIMA, 29.5, 43.0, 1, rng)
    pb, nb, cb, tb = arcada(BAIXO, 27.0, 40.0, -1, rng)
    # os de cima cobrem 1,5 mm dos de baixo; tudo atrás do lábio
    pc += [0, -0.0015, -0.0035]
    pb += [0, 0.0005, -0.0060]
    P = np.r_[pc, pb]
    C = np.c_[np.r_[cc, cb], np.r_[np.zeros(len(pc)), np.ones(len(pb))]]
    T = np.r_[tc, tb + len(pc)]
    sculpt = sum(ga.soma({**ga.referencia(x), "realista/" + x: 1}) for x in ("male", "female")) / 2
    V = np.array(ga.malha["partes"]["pele"]["v"])
    lab = V[np.array(ga.malha["mascaras"]["labios"]) > 0.6]
    meio = lab[np.abs(sculpt[lab, 0]) < 0.004]
    ordem = meio[np.argsort(np.abs(sculpt[meio, 1] - np.median(sculpt[meio, 1])))]
    # encontro dos lábios: o ponto mais para dentro perto do meio
    labio = int(min(meio, key=lambda i: sculpt[i, 2]))
    # fundo da boca: vértices da pele escondidos atrás do rosto, na altura dos lábios
    y, z = sculpt[labio, 1], sculpt[labio, 2]
    cand = np.flatnonzero((np.abs(sculpt[V, 0]) < 0.036) & (np.abs(sculpt[V, 1] - y) < 0.032) & (sculpt[V, 2] > z - 0.09))
    m = trimesh.Trimesh(sculpt, ga.TRI, process=False)
    bate = m.ray.intersects_any(sculpt[V[cand]] + [0, 0, 0.0015], np.tile([0, 0, 1.0], (len(cand), 1)))
    n = ga.normais(sculpt, ga.TRI)
    fundo = [int(c) for c, b in zip(cand, bate) if b and sculpt[V[c], 2] < z - 0.001]
    # ângulo da mandíbula com o canal `boca` em 1: medido nos dentes de baixo da malha base
    e = json.load(open(D + "expressoes.json"))
    tx = np.frombuffer(open(D + "expressoes.bin", "rb").read(), np.float16).reshape(-1, e["largura"], 4).astype(float)
    k = e["canais"].index("boca")
    dv, ids = np.array(ga.malha["partes"]["dentes"]["v"]), np.array(e["ids"]["dentes"])
    d = np.array([tx[k * 2 * e["linhas"] + i // e["largura"], i % e["largura"], :3] for i in ids])
    baixo = np.linalg.norm(d, axis=1) > 0.5 * np.linalg.norm(d, axis=1).max()
    # giro rígido que melhor explica o movimento (Kabsch, no plano y z) e o eixo dele em relação ao lábio
    p0 = sculpt[dv[baixo]][:, 1:]
    p1 = p0 + d[baixo][:, 1:]
    c0, c1 = p0.mean(0), p1.mean(0)
    h = (p0 - c0).T @ (p1 - c1)
    ang = np.arctan2(h[0, 1] - h[1, 0], h[0, 0] + h[1, 1])
    G = np.array([[np.cos(ang), -np.sin(ang)], [np.sin(ang), np.cos(ang)]])
    eixo = np.linalg.solve(np.eye(2) - G, c1 - G @ c0) - sculpt[labio, 1:]
    erro = np.linalg.norm((p0 - sculpt[labio, 1:] - eixo) @ G.T + eixo + sculpt[labio, 1:] - p1, axis=1).max()
    print("dentes", len(P), "vértices", len(T), "triângulos; fundo", len(fundo), "labio", labio, sculpt[labio].round(4), "ângulo", np.degrees(ang).round(1), "eixo", eixo.round(4), "erro (mm)", (erro * 1000).round(2))
    blob, ind = bytearray(), {}
    for nome, x in (("p", P.astype("<f4")), ("n", np.r_[nc, nb].astype("<f4")), ("c", C.astype("<f4")), ("tri", T.astype("<i4")), ("fundo", np.array(fundo, "<i4"))):
        b = x.tobytes()
        ind[nome] = [len(blob), len(b)]
        blob += b
    open(D + "boca.bin", "wb").write(blob)
    json.dump({**ind, "labio": labio, "angulo": round(float(ang), 4), "eixo": eixo.round(5).tolist()}, open(D + "boca.json", "w"), separators=(",", ":"))


if __name__ == "__main__":
    principal()
