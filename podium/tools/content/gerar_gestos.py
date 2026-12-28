#!/usr/bin/env python3
"""Gestos de esporte tirados de captura de movimento e gravados como quadros-chave da marionete.

O jogo já sabe levar a mão da marionete até a bola, prender o pé no chão, espelhar o gesto e misturá-lo com o resto
(`Athlete.solve_rig`, `Mover.act`, `Strokes`). Por isso o gesto captado não entra como clipe: cada quadro da captura vira
bacia, tronco, cabeça, palmas, cotovelos, tornozelos e joelhos no espaço do atleta. O resultado vai para
assets/animacoes/gestos.json, lido por scripts/athlete/gestos.gd.

Uso: python3 tools/content/gerar_gestos.py <pasta cmu-mocap/data> [--so=nome,nome] [--ver=/tmp/x.png] [--socos] [--cru=FID:ini:fim:esp]
--socos troca só os socos e a guarda em clipes.{bin,json}.
--cru desenha um trecho da captura sem gravar nada (esp = 1 espelha), para escolher a tomada.
Fonte: CMU Graphics Lab Motion Capture Database, em BVH por Bruce Hahne (https://github.com/una-dinosauria/cmu-mocap).
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bvh import Bvh  # noqa: E402
from gerar_clipes import BVH, BVH_DIR, OP, OUT, OURS, PARENT, arc, our_dir, unit  # noqa: E402

ESC = 0.95                    # os quadros-chave são escritos para um quadril a 0,95 m
K = ESC / OP[0][1]
IDX = {b: i for i, b in enumerate(OURS)}
TROCA = {5: 9, 6: 10, 7: 11, 8: 12, 13: 16, 14: 17, 15: 18, 28: 29}
TROCA.update({v: k for k, v in list(TROCA.items())})
_cache = {}


def captura(pasta, fid):
    if fid not in _cache:
        _cache[fid] = Bvh(os.path.join(pasta, "%03d" % int(fid.split("_")[0]), fid + ".bvh"))
    return _cache[fid]


def trecho(pasta, fid, ini, fim, espelho=False, passo=1 / 60.0):
    """Giros globais (n, 21, 3, 3) no nosso esqueleto e quadril (n, 3) em metros de marionete."""
    B = captura(pasta, fid)
    f = np.clip(np.round(np.arange(ini, fim + 1e-6, passo) / B.dt).astype(int), 0, len(B.data) - 1)
    R, P = B.globals(f)
    _, P0 = B.globals(np.arange(0, len(B.data), 30))
    chao = np.percentile(P0[:, :, 1].min(1), 10)
    _, Pr = B.globals([0])
    hip = Pr[0, 0, 1] - Pr[0, :, 1].min()
    G = np.zeros((len(f), 21, 3, 3))
    for k, o in enumerate(OURS):
        W = R[:, B.idx[BVH[o]]]
        if o in BVH_DIR:
            u, v = BVH_DIR[o]
            G[:, k] = W @ arc(our_dir(o), B.off[B.idx[v]])
        else:
            G[:, k] = W
    pos = (P[:, 0] - [0, chao, 0]) / hip * ESC
    if espelho:
        S = np.diag([-1.0, 1, 1])
        G2 = np.zeros_like(G)
        for k, o in enumerate(OURS):
            G2[:, IDX[TROCA.get(o, o)]] = S @ G[:, k] @ S
        G, pos = G2, pos * [-1, 1, 1]
    return G, pos


def fk(G, hip):
    """Posição (n, 30, 3) das juntas do nosso esqueleto, na escala da marionete."""
    P = np.zeros((len(G), 30, 3))
    P[:, 0] = hip
    for o in OURS[1:]:
        p = PARENT[o]
        P[:, o] = P[:, p] + (G[:, IDX[p]] @ (OP[o] - OP[p])) * K
    return P


def gira(G, pos, graus):
    a = np.radians(graus)
    Y = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    return Y @ G, pos @ Y.T


def eul(v):
    """Como Athlete._eul: gira em Y, inclina em X e tomba em -Z (graus)."""
    x, y, z = np.radians(v[0]), np.radians(v[1]), -np.radians(v[2])
    cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])


def ang(M):
    """O inverso de eul()."""
    return np.degrees([np.arcsin(np.clip(-M[1, 2], -1, 1)), np.arctan2(M[0, 2], M[2, 2]), -np.arctan2(M[1, 0], M[1, 1])])


def reparte(M, a, b):
    """Ângulo único v com eul(a v) @ eul(b v) = M: a marionete divide tronco e pescoço em dois ossos."""
    v = ang(M)
    for _ in range(12):
        v = v + ang(M) - ang(eul(v * a) @ eul(v * b))
    return v


RF = {8: OP[36] - OP[8], 12: OP[51] - OP[12]}          # do punho ao dedo médio
RN = {8: np.array([-1.0, 0, 0]), 12: np.array([1.0, 0, 0])}      # para onde a palma olha em repouso


def marionete(G, hip):
    """Cada quadro captado -> dicionário de Athlete.solve_rig."""
    P = fk(G, hip)
    sai = []
    for i in range(len(G)):
        g = {o: G[i, IDX[o]] for o in OURS}
        r = {"hip": hip[i], "rot": ang(g[0]), "spine": reparte(g[0].T @ g[2], 0.55, 0.45), "head": reparte(g[2].T @ g[4], 0.4, 0.6)}
        for n, omb, mao in (("hl", 6, 8), ("hr", 10, 12)):
            palma = RF[mao] * 0.9 - RN[mao] * -0.03
            r[n] = P[i, mao] + g[mao] @ palma * K
            r[n + "p"] = P[i, omb + 1] - 0.5 * (P[i, omb] + P[i, mao])
            r[n + "f"] = g[mao] @ RF[mao]
            r[n + "n"] = g[mao] @ RN[mao]
        for n, cox in (("fl", 13), ("fr", 16)):
            r[n] = P[i, cox + 2]
            r[n + "p"] = P[i, cox + 1] - 0.5 * (P[i, cox] + P[i, cox + 2])
            r[n + "f"] = g[cox + 2] @ [0, 0, 1.0]
        for k in r:
            if k[-1] in "pfn" and len(k) == 3:
                r[k] = r[k] / max(np.linalg.norm(r[k]), 1e-9)
        sai.append(r)
    return sai


def desenha(lista, saida, col=12, w=150, ang=60.0, raio=1.25):
    """lista de (rótulo, P (n, 30, 3), extras). Bonecos de cápsulas, lado esquerdo mais claro."""
    from PIL import Image, ImageDraw
    L = [(0, 1, .12, 0), (1, 2, .13, 0), (2, 4, .05, 0), (6, 7, .05, 1), (7, 8, .038, 1), (10, 11, .05, 2), (11, 12, .038, 2), (13, 14, .075, 1),
         (14, 15, .046, 1), (15, 28, .036, 1), (16, 17, .075, 2), (17, 18, .046, 2), (18, 29, .036, 2), (6, 10, .055, 0), (13, 16, .09, 0)]
    COR = [(225, 180, 70), (110, 180, 255), (235, 95, 80)]
    SS = 2
    h = int(w * 1.2)
    rows = sum((len(p) + col - 1) // col for _, p, _ in lista)
    im = Image.new("RGB", (col * w, rows * h), (38, 42, 50))
    dr0 = ImageDraw.Draw(im)
    y = 0
    a = np.radians(ang)
    fx = np.array([np.cos(a), 0, -np.sin(a)])
    fz = np.array([np.sin(a), 0, np.cos(a)])
    s = w * SS / (2 * raio)
    for rot, P, ex in lista:
        for i in range(len(P)):
            c = Image.new("RGB", (w * SS, h * SS), (52, 58, 68))
            d = ImageDraw.Draw(c)
            o = P[i, 0] * [1, 0, 1]

            def pr(p):
                q = p - o
                return w * SS / 2 + (q @ fx) * s, h * SS * 0.9 - (p[1] + (q @ fz) * 0.12) * s
            d.line([pr(o + fx * -9), pr(o + fx * 9)], fill=(80, 88, 100), width=2)
            for q in sorted(L, key=lambda q: float((P[i, q[0]] + P[i, q[1]]) @ fz)):
                A, B = pr(P[i, q[0]]), pr(P[i, q[1]])
                r = q[2] * s
                prof = 0.72 + 0.28 * np.clip(((P[i, q[0]] - o) @ fz) / 0.6 + 0.5, 0, 1)
                cor = tuple(int(v * prof) for v in COR[q[3]])
                d.line([A, B], fill=cor, width=max(2, int(r * 2)))
                for X in (A, B):
                    d.ellipse([X[0] - r, X[1] - r, X[0] + r, X[1] + r], fill=cor)
            X = pr(P[i, 4] + [0, 0.09 * K, 0])
            r = 0.105 * s
            d.ellipse([X[0] - r, X[1] - r * 1.2, X[0] + r, X[1] + r * 1.2], fill=(240, 215, 185))
            for seg in (ex[i] if ex else []):
                d.line([pr(np.asarray(seg[0])), pr(np.asarray(seg[1]))], fill=(250, 250, 250), width=5)
            im.paste(c.resize((w, h), Image.LANCZOS), ((i % col) * w, y + (i // col) * h))
        dr0.text((4, y + 3), rot, fill=(255, 255, 0))
        y += ((len(P) + col - 1) // col) * h
    im.save(saida)


def curva(chaves, t):
    """Catmull-Rom por tempo, como Athlete.sample_keys. chaves: [(tempo, vetor), ...]."""
    T = [c[0] for c in chaves]
    V = [np.asarray(c[1], float) for c in chaves]
    if t <= T[0]:
        return V[0]
    if t >= T[-1]:
        return V[-1]
    i = int(np.searchsorted(T, t, side="right")) - 1
    u = (t - T[i]) / (T[i + 1] - T[i])
    m = [np.zeros_like(V[0])] * 2
    for k in (0, 1):
        j = i + k
        if 0 < j < len(V) - 1:
            m[k] = (V[j + 1] - V[j - 1]) / (T[j + 1] - T[j - 1]) * (T[i + 1] - T[i])
    return V[i] * (2 * u ** 3 - 3 * u ** 2 + 1) + m[0] * (u ** 3 - 2 * u ** 2 + u) + V[i + 1] * (3 * u ** 2 - 2 * u ** 3) + m[1] * (u ** 3 - u ** 2)


def rampa(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


class Gesto:
    """Trecho captado posto no tempo do jogo: `tempo` liga instantes do gesto (s) a instantes da captura (s)."""

    def __init__(self, pasta, fid, tempo, espelho=False, giro=0.0, passo=0.025):
        x = np.array(tempo, float)
        n = int(round((x[-1, 0] - x[0, 0]) / passo))
        self.t = np.linspace(x[0, 0], x[-1, 0], n + 1)
        ini, fim = x[:, 1].min(), x[:, 1].max()
        G, pos = gira(*trecho(pasta, fid, ini, fim, espelho, 1 / 120.0), giro)
        # o tempo muda de ritmo sem quina: interpolação monótona
        from scipy.interpolate import PchipInterpolator
        f = np.clip(np.round((PchipInterpolator(x[:, 0], x[:, 1])(self.t) - ini) * 120).astype(int), 0, len(G) - 1)
        self.r = marionete(G[f], pos[f])

    def cada(self, fn):
        for t, r in zip(self.t, self.r):
            fn(t, r)
        return self

    def poe(self, nome, chaves, w=lambda t: 1.0):
        """Troca (ou mistura, com peso w(t)) um canal por quadros-chave escritos à mão."""
        for t, r in zip(self.t, self.r):
            v = curva(chaves, t)
            k = w(t)
            r[nome] = v if nome not in r else r[nome] * (1 - k) + v * k
        return self

    def tira(self, *nomes):
        for r in self.r:
            for n in nomes:
                r.pop(n, None)
        return self

    def chega(self, nome, quando, onde, antes, depois):
        """Leva o canal até `onde` no instante `quando`, somando um desvio que cresce e some aos poucos."""
        i = int(np.argmin(abs(self.t - quando)))
        d = np.asarray(onde, float) - self.r[i][nome]
        for t, r in zip(self.t, self.r):
            w = rampa(quando - antes, quando, t) if t < quando else 1 - rampa(quando, quando + depois, t)
            r[nome] = r[nome] + d * w
        return self

    def leva(self, caminho):
        """Põe a bacia em caminho(t, bacia captada) e carrega mãos e pés junto."""
        for t, r in zip(self.t, self.r):
            d = np.asarray(caminho(t, r["hip"]), float) - r["hip"]
            for n in ("hip", "hl", "hr", "fl", "fr"):
                r[n] = r[n] + d
        return self

    def espera(self, ini, fim, mao_d, mao_e):
        """Do instante ini ao fim, braços e mãos voltam à postura de espera do esporte."""
        w = lambda t: rampa(ini, fim, t)  # noqa: E731
        for n, m, x in (("hr", mao_d, -1.0), ("hl", mao_e, 1.0)):
            self.poe(n, [(0, V(*m))], w).poe(n + "p", [(0, V(x, -.8, -.4))], w).poe(n + "f", [(0, V(-.15 * x, -.1, 1))], w).poe(n + "n", [(0, V(-x, .2, 0))], w)
        return self

    def quadros(self):
        return [[round(float(t), 4), {k: [round(float(x), 3) for x in v] for k, v in r.items()}] for t, r in zip(self.t, self.r)]


def ossos(quadros):
    """Posições (n, 30, 3) aproximadas do que a marionete desenha, para conferir sem abrir o jogo."""
    P = np.zeros((len(quadros), 30, 3))
    for i, (_, r) in enumerate(quadros):
        r = {k: np.asarray(v) for k, v in r.items()}
        q0 = eul(r.get("rot", np.zeros(3)))
        q1 = q0 @ eul(r["spine"] * 0.55)
        q2 = q1 @ eul(r["spine"] * 0.45)
        q3 = q2 @ eul(r["head"] * 0.4)
        g = {0: q0, 1: q1, 2: q2, 3: q3}
        P[i, 0] = r["hip"]
        for b in (1, 2, 3, 4, 5, 6, 9, 10, 13, 16):
            p = PARENT[b]
            P[i, b] = P[i, p] + g.get(p, q2) @ (OP[b] - OP[p]) * K
        for n, a, braco in (("hl", 6, 1), ("hr", 10, 1), ("fl", 13, 0), ("fr", 16, 0)):
            S, T = P[i, a], r[n]
            if braco and n + "f" in r:
                T = T - unit(r[n + "f"]) * np.linalg.norm(RF[a + 2]) * 0.9 * K
            l1, l2 = np.linalg.norm(OP[a + 1] - OP[a]) * K, np.linalg.norm(OP[a + 2] - OP[a + 1]) * K
            d = np.linalg.norm(T - S)
            u = (T - S) / max(d, 1e-6)
            d = np.clip(d, abs(l1 - l2) + 0.01, (l1 + l2) * 0.999)
            pole = r.get(n + "p", (q2 @ np.array([0.3 if n == "hl" else -0.3, -0.3, -1.0])) if braco else q0 @ np.array([0.16 if n == "fl" else -0.16, 0, 1.0]))
            pole = unit(pole - u * (pole @ u))
            ca = np.clip((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
            P[i, a + 1] = S + u * l1 * ca + pole * l1 * np.sqrt(1 - ca * ca)
            P[i, a + 2] = S + u * d
        for n, a in (("fl", 15), ("fr", 18)):
            P[i, 28 if a == 15 else 29] = P[i, a] + unit(r.get(n + "f", np.array([0, 0, 1.0]))) * 0.14 * K + np.array([0, -0.03, 0]) * K
    return P


V = lambda *a: np.array(a, float)  # noqa: E731
# As pernas do salto não vêm da captura (o arremessador fica no chão): impulso com os dois pés, calcanhares recolhidos no arco,
# pernas para a frente na batida e queda nos dois pés.
PERNAS_CORTADA = {
    "fl": [(0, V(.16, .085, .16)), (.10, V(.14, .10, -.02)), (.24, V(.13, .34, -.30)), (.35, V(.13, .20, .04)), (.50, V(.15, .13, .20)), (.72, V(.18, .10, .12)), (.90, V(.20, .085, .10))],
    "fr": [(0, V(-.16, .085, -.08)), (.10, V(-.16, .12, -.12)), (.24, V(-.16, .46, -.40)), (.35, V(-.15, .26, -.04)), (.50, V(-.16, .14, .15)), (.72, V(-.18, .10, .06)), (.90, V(-.20, .085, 0))],
    "flf": [(0, V(.05, 0, 1)), (.10, V(.05, -.9, .5)), (.24, V(0, -1, -.35)), (.35, V(0, -1, .45)), (.50, V(0, -.7, 1)), (.72, V(.1, -.3, 1)), (.90, V(.1, 0, 1))],
    "frf": [(0, V(-.35, 0, 1)), (.10, V(-.2, -.9, .4)), (.24, V(0, -1, -.6)), (.35, V(0, -1, .3)), (.50, V(0, -.7, 1)), (.72, V(-.1, -.3, 1)), (.90, V(-.2, 0, 1))],
}


def cortada(pasta):
    """Ataque e saque em suspensão. Contato em 0,35."""
    g = Gesto(pasta, "124_01", [(0, 3.28), (.12, 3.42), (.24, 3.58), (.35, 3.70), (.43, 3.775), (.55, 3.90), (.72, 4.08), (.90, 4.30)])
    g.tira("flp", "frp")
    for n, c in PERNAS_CORTADA.items():
        g.poe(n, c)
    # sobe com os dois braços vindo de trás, como manda o impulso de duas pernas
    sobe = lambda t: 1 - rampa(.09, .20, t)  # noqa: E731
    g.poe("hl", [(0, V(.32, .82, -.36)), (.06, V(.34, 1.02, .16)), (.13, V(.24, 1.74, .38)), (.24, V(.16, 1.98, .40)), (.9, V(.16, 1.98, .40))], lambda t: 1 - rampa(.20, .33, t))
    g.poe("hr", [(0, V(-.34, .82, -.38)), (.06, V(-.38, 1.02, .10)), (.13, V(-.36, 1.60, .12)), (.24, V(-.44, 1.78, -.16)), (.9, V(-.44, 1.78, -.16))], sobe)
    for n in ("hlp", "hrp"):
        g.poe(n, [(0, V(.5 if n == "hlp" else -.5, -.3, -1)), (.12, V(.8 if n == "hlp" else -.8, -.6, .2)), (.9, V(.8 if n == "hlp" else -.8, -.6, .2))], sobe)
    for n in ("hlf", "hrf"):
        g.poe(n, [(0, V(0, -1, -.4)), (.12, V(0, 1, .3)), (.9, V(0, 1, .2))], sobe)
    g.poe("rot", [(0, V(6, -6, 0)), (.12, V(-6, -20, 0)), (.9, V(-6, -20, 0))], sobe)
    g.poe("spine", [(0, V(26, 0, 0)), (.12, V(-6, -10, 0)), (.9, V(-6, -10, 0))], sobe)
    g.poe("head", [(0, V(-26, 6, 0)), (.12, V(-30, 26, 0)), (.24, V(-24, 40, 0)), (.35, V(-18, 4, 0)), (.55, V(-10, -14, 0)), (.9, V(-12, 0, 0))])

    def corpo(t, r):
        solto = rampa(.33, .55, t)
        fim = rampa(.55, .88, t)
        # o arremessador termina dobrado sobre a perna da frente; no ar o tronco fecha, mas não desaba
        r["spine"] = r["spine"] * [1 - .45 * solto, 1 - .45 * solto, 1 - .6 * solto] * (1 - .75 * fim) + V(20, 0, 0) * fim
        r["rot"] = r["rot"] * [1 - .55 * solto, 1 - .30 * solto, 1 - .8 * solto] * (1 - fim)
        r["hip"] = curva([(0, V(0, .74, -.02)), (.10, V(0, .97, 0)), (.24, V(0, .98, 0)), (.35, V(0, .98, 0)), (.55, V(0, .95, .02)), (.72, V(0, .86, .02)), (.90, V(0, .74, 0))], t)
    # a mão acompanha o corpo que saiu do lugar da captura
    antes = [(r["hip"].copy()) for r in g.r]
    g.cada(corpo)
    for (t, r), h in zip(zip(g.t, g.r), antes):
        k = rampa(.09, .20, t)
        r["hr"] = r["hr"] + (r["hip"] - h) * k
        r["hl"] = r["hl"] + (r["hip"] - h) * rampa(.20, .33, t)
    g.chega("hr", .35, V(-.12, 2.12, .30), .13, .16)
    g.chega("hrf", .35, V(0, 1, .28), .10, .10)
    g.chega("hrn", .35, V(0, -.3, 1), .10, .10)
    return g.espera(.58, .88, (-.28, .94, .34), (.30, .96, .32))


PERNAS_ARREMESSO = {      # arremesso em suspensão: sai do pé esquerdo com o joelho direito alto
    "fl": [(0, V(.12, .085, .12)), (.12, V(.12, .22, -.20)), (.26, V(.12, .36, -.30)), (.35, V(.12, .30, -.12)), (.50, V(.12, .19, .02)), (.70, V(.12, .085, .10)), (.84, V(.14, .085, .10))],
    "fr": [(0, V(-.14, .22, -.20)), (.12, V(-.18, .58, .26)), (.26, V(-.22, .52, .20)), (.35, V(-.17, .40, .06)), (.50, V(-.15, .32, .06)), (.70, V(-.15, .20, -.06)), (.84, V(-.18, .085, -.04))],
    "flf": [(0, V(.1, 0, 1)), (.12, V(0, -1, .3)), (.26, V(0, -1, -.1)), (.35, V(0, -.9, .5)), (.50, V(0, -.6, 1)), (.70, V(.1, 0, 1)), (.84, V(.1, 0, 1))],
    "frf": [(0, V(0, -.8, .4)), (.12, V(0, -.6, 1)), (.35, V(0, -.8, .8)), (.50, V(0, -.6, 1)), (.70, V(0, -.6, 1)), (.84, V(-.1, 0, 1))],
}


def handebol_chute(pasta):
    """Arremesso em suspensão do handebol. Soltura em 0,35."""
    g = Gesto(pasta, "124_01", [(0, 3.30), (.12, 3.47), (.26, 3.59), (.35, 3.70), (.44, 3.79), (.56, 3.92), (.70, 4.10), (.84, 4.30)])
    g.tira("flp", "frp")
    for n, c in PERNAS_ARREMESSO.items():
        g.poe(n, c)
    alto = [(0, V(0, .80, 0)), (.12, V(0, .95, 0)), (.35, V(0, .96, 0)), (.50, V(0, .93, .02)), (.70, V(0, .79, .04)), (.84, V(0, .82, .02))]
    g.cada(lambda t, r: [r.__setitem__(n, r[n] + curva(alto, t) - r["hip"]) for n in ("hl", "hr")])
    g.poe("hip", alto)

    def corpo(t, r):
        k = rampa(.34, .56, t)
        fim = rampa(.56, .84, t)
        r["spine"] = r["spine"] * (1 - .35 * k) * (1 - .8 * fim) + V(18, 0, 0) * fim
        r["rot"] = r["rot"] * [1 - .5 * k, 1 - .2 * k, 1 - .7 * k] * (1 - fim)
    g.cada(corpo)
    g.poe("head", [(0, V(-14, 30, 0)), (.12, V(-12, 60, 0)), (.26, V(-10, 52, 0)), (.35, V(-8, 6, 0)), (.55, V(-14, -22, 0)), (.84, V(-10, 0, 0))])
    g.chega("hr", .35, V(-.24, 1.98, .36), .16, .16)
    g.chega("hrf", .35, V(0, .7, .8), .10, .10)
    g.chega("hrn", .35, V(0, -.8, .5), .10, .10)
    return g.espera(.58, .82, (-.26, .98, .32), (.28, .98, .32))


def handebol_passe(pasta):
    """Passe de ombro. Soltura em 0,35. Canhoto na captura, espelhado."""
    g = Gesto(pasta, "143_22", [(0, 6.72), (.16, 7.02), (.35, 7.22), (.50, 7.38), (.66, 7.60)], espelho=True, giro=-97.0)
    g.leva(lambda t, h: V(0, h[1] - .07, .10 * rampa(0, .35, t)))
    g.tira("flp", "frp")
    # em jogo o passe sai andando: os pés seguem os quadros de sempre, um passo curto à frente
    g.tira("fl", "fr", "flf", "frf")
    g.poe("fl", [(0, V(.14, .085, .14)), (.16, V(.14, .12, .30)), (.35, V(.14, .085, .32)), (.50, V(.14, .085, .32)), (.66, V(.16, .085, .28))])
    g.poe("fr", [(0, V(-.16, .085, -.12)), (.16, V(-.16, .085, -.14)), (.35, V(-.16, .12, -.12)), (.50, V(-.16, .13, -.10)), (.66, V(-.18, .085, -.04))])
    g.poe("flf", [(0, V(.1, 0, 1)), (.16, V(.1, -.2, 1)), (.35, V(.1, 0, 1)), (.66, V(.1, 0, 1))])
    g.poe("frf", [(0, V(-.3, 0, 1)), (.16, V(-.3, 0, 1)), (.35, V(-.2, -.5, 1)), (.50, V(-.2, -.5, 1)), (.66, V(-.2, 0, 1))])
    g.poe("hip", [(0, V(0, .84, 0)), (.16, V(0, .83, .04)), (.35, V(0, .84, .10)), (.50, V(0, .84, .12)), (.66, V(0, .84, .08))])
    g.chega("hr", .35, V(-.20, 1.60, .50), .14, .14)
    ini = lambda t: 1 - rampa(0, .10, t)  # noqa: E731
    g.poe("hr", [(0, V(-.30, 1.20, .22))], ini).poe("hl", [(0, V(.28, 1.10, .32))], ini)
    return g.espera(.46, .65, (-.26, 1.0, .34), (.28, 1.0, .34))


def dardo(pasta):
    """Lançamento do dardo depois da corrida: arco, perna esquerda que trava, chicote e passo de recuperação. Soltura em 0,15."""
    g = Gesto(pasta, "124_01", [(0, 3.50), (.07, 3.60), (.15, 3.69), (.24, 3.80), (.38, 3.98), (.60, 4.20), (.80, 4.38)], passo=0.02)
    i = g.r[0]["hip"].copy()
    g.leva(lambda t, h: V(0, curva([(0, V(.90)), (.15, V(.93)), (.38, V(.86)), (.80, V(.93))], t)[0], (h[2] - i[2]) * 1.15))
    # o dardo fica alto e longe atrás, e sai por cima do ombro
    g.poe("hr", [(0, V(-.40, 1.66, -.58)), (.05, V(-.40, 1.68, -.50))], lambda t: 1 - rampa(.03, .13, t))
    g.chega("hr", .15, V(-.20, 2.06, g.r[7]["hip"][2] + .30), .10, .12)
    g.cada(lambda t, r: r.__setitem__("spine", r["spine"] * (1 - .35 * rampa(.15, .38, t)) * (1 - .4 * rampa(.5, .8, t))))
    return g


GESTOS = {"cortada": cortada, "handebol_chute": handebol_chute, "handebol_passe": handebol_passe, "dardo": dardo}


# Socos de boxeadores de verdade no lugar dos de um ator em pé: {clipe: (tomada, tempo do clipe -> tempo da captura, giro)}. A duração
# e o instante do contato (`pico`) ficam como eram, para a luta não mudar de ritmo nem de resultado.
SOCOS = {
    "jab_e": ("17_10", [(0, 13.30), (.20, 13.325), (.383, 13.39), (.85, 13.66)], 4),
    "direto_d": ("13_17", [(0, 1.68), (.20, 1.80), (.40, 1.965), (.85, 2.42)], 0),
    "gancho_e": ("15_13", [(0, 64.15), (.417, 64.56), (.8667, 65.45)], 0),
    "cruzado_d": ("17_10", [(0, 17.72), (.383, 18.04), (.85, 18.52)], -10),
    "uper_e": ("15_13", [(0, 57.93), (.40, 58.34), (.90, 59.0)], 0),
}
GUARDA = ("13_17", 5.5, 8.4, 0)           # onde procurar o ciclo da guarda
BAIXA = 22.0                              # graus que os braços da guarda descem


def grava_clipes(pasta, ver=None):
    """Troca clipes em clipes.{bin,json}, deixando os outros byte a byte como estavam."""
    from scipy.interpolate import PchipInterpolator
    from gerar_clipes import best_loop, mat_to_quat
    js, bn = os.path.join(OUT, "clipes.json"), os.path.join(OUT, "clipes.bin")
    d = json.load(open(js))
    raw = open(bn, "rb").read()
    bpf = 21 * 8 + 12
    novos, lista = {}, []
    for n, (fid, tempo, giro) in SOCOS.items():
        m = d["clipes"][n]
        x = np.array(tempo)
        t = np.arange(m["quadros"]) / 60.0
        c = PchipInterpolator(x[:, 0], x[:, 1])(np.clip(t, 0, x[-1, 0]))
        G, pos = gira(*trecho(pasta, fid, x[0, 1], x[-1, 1], False, 1 / 120.0), giro)
        f = np.clip(np.round((c - x[0, 1]) * 120).astype(int), 0, len(G) - 1)
        novos[n] = (G[f], pos[f], "CMU " + fid)
    fid, a, b, giro = GUARDA
    G, pos = gira(*trecho(pasta, fid, a, b, False, 1 / 120.0), giro)
    i0, i1 = best_loop(G, fk(G, pos), 0.7, 1.5)
    print("guarda: %.2f a %.2f de %s" % (a + i0 / 120, a + i1 / 120, fid))
    G, pos = G[i0:i1 + 1:2], pos[i0:i1 + 1:2]
    # o boxeador da captura guarda as luvas na testa; no jogo elas ficam na altura do queixo e o golpe aparece no rosto
    ang = np.radians(BAIXA)
    desce = np.array([[1, 0, 0], [0, np.cos(ang), -np.sin(ang)], [0, np.sin(ang), np.cos(ang)]])
    for k, o in enumerate(OURS):
        if o in (6, 7, 8, 10, 11, 12):
            G[:, k] = desce @ G[:, k]
    q = mat_to_quat(G)
    n = len(q)
    w = rampa(.45, 1, np.arange(n) / (n - 1))[:, None, None]
    fim = np.where(np.sum(q[-1] * q[0], -1, keepdims=True) < 0, -q[0], q[0]) - q[-1]
    q = np.where(np.sum(q * q[-1], -1, keepdims=True) < 0, -q, q) + fim * w
    from gerar_clipes import quat_to_mat
    G = quat_to_mat(q / np.linalg.norm(q, axis=-1, keepdims=True))
    pos = pos + (pos[0] - pos[-1]) * np.linspace(0, 1, n)[:, None]
    novos["guarda"] = (G[:-1], pos[:-1], "CMU " + fid)
    blob = bytearray()
    for n, m in d["clipes"].items():
        ini = len(blob) // bpf
        if n not in novos:
            blob += raw[m["inicio"] * bpf:(m["inicio"] + m["quadros"]) * bpf]
            m["inicio"] = ini
            continue
        G, pos, fonte = novos[n]
        lista.append((n, fk(G, pos), None))
        L = np.stack([G[:, k] if PARENT[o] < 0 else np.swapaxes(G[:, IDX[PARENT[o]]], -1, -2) @ G[:, k] for k, o in enumerate(OURS)], 1)
        q = mat_to_quat(L)
        for k in range(1, len(q)):
            q[k][np.sum(q[k] * q[k - 1], -1) < 0] *= -1
        p = (pos - pos[0] * [1, 0, 1]) / ESC
        for k in range(len(q)):
            blob += np.round(q[k] * 32767).astype("<i2").tobytes() + p[k].astype("<f4").tobytes()
        m.update({"inicio": ini, "quadros": len(q), "duracao": round(len(q) / 60.0, 4), "fonte": fonte})
        if n == "guarda":
            m["avanco"] = 0.0
            m.pop("pico", None)
    open(bn, "wb").write(bytes(blob))
    json.dump(d, open(js, "w"), indent=1)
    if ver:
        desenha([(n, P[np.round(np.linspace(0, len(P) - 1, 11)).astype(int)], None) for n, P, _ in lista], ver, 11, 135, 60)


def args():
    a = {}
    for v in sys.argv[2:]:
        k, _, x = v.lstrip("-").partition("=")
        a[k] = x or "1"
    return a


if __name__ == "__main__":
    A = args()
    pasta = sys.argv[1]
    if "cru" in A:
        lista = []
        for c in A["cru"].split(","):
            q = c.split(":")
            G, pos = trecho(pasta, q[0], float(q[1]), float(q[2]), len(q) > 3 and q[3] == "1", (float(q[2]) - float(q[1])) / (int(A.get("n", 12)) - 1))
            if len(q) > 4:
                G, pos = gira(G, pos, float(q[4]))
            lista.append((c, fk(G, pos), None))
        desenha(lista, A.get("ver", "/tmp/g.png"), int(A.get("n", 12)), int(A.get("w", 150)), float(A.get("ang", 60)))
        sys.exit()
    if "socos" in A:
        grava_clipes(pasta, A.get("ver"))
        sys.exit()
    arq = os.path.join(OUT, "gestos.json")
    d = json.load(open(arq)) if os.path.exists(arq) else {}
    so = A["so"].split(",") if "so" in A else list(GESTOS)
    lista = []
    for n in so:
        d[n] = GESTOS[n](pasta).quadros()
        P = ossos(d[n])
        k = np.round(np.linspace(0, len(P) - 1, int(A.get("n", 12)))).astype(int)
        lista.append(("%s  %s" % (n, " ".join("%.2f" % d[n][i][0] for i in k)), P[k], None))
    json.dump({n: d[n] for n in GESTOS if n in d}, open(arq, "w"), separators=(",", ":"))
    print(", ".join("%s %d" % (n, len(d[n])) for n in d), os.path.getsize(arq) // 1024, "KB")
    if "ver" in A:
        desenha(lista, A["ver"], int(A.get("n", 12)), int(A.get("w", 150)), float(A.get("ang", 60)))
