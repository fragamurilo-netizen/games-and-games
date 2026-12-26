"""Assa os trechos de captura de movimento usados na luta 3D em data/corpo3d/captura.bin.

    python tools/captura/assar.py PASTA_DOS_BVH data/corpo3d/captura.bin

Os BVH são os da base da Carnegie Mellon (mocap.cs.cmu.edu), convertidos por Bruce Hahne, de uso
livre inclusive em produto comercial. Cada quadro vira direções de ossos num eixo próprio (frente,
cima, direita do atleta), sem o tamanho de quem gravou: a luta aplica no corpo de cada lutador.
"""
import json, struct, sys, gzip
import numpy as np
from scipy.ndimage import gaussian_filter1d
from bvh import load

FPS = 60
# nome: (arquivo, contato no quadro de 30 fps, lado que bate, antes, depois) em segundos
GOLPES = {
    "jab": [("13_17", 646, "L"), ("14_01", 246, "L"), ("15_13", 83, "R")],
    "jab_longo": [("15_13", 951, "R")],
    "jab_corpo": [("14_03", 813, "L"), ("13_17", 88, "L")],
    "direto": [("13_17", 57, "R"), ("13_17", 265, "R"), ("14_01", 82, "R")],
    "direto_corpo": [("14_03", 808, "R")],
    "gancho": [("15_13", 450, "R"), ("15_13", 1986, "L")],
    "gancho_tras": [("14_03", 1016, "R"), ("14_01", 1119, "R")],
    "overhand": [("14_03", 891, "R")],
    "uppercut": [("15_13", 251, "R"), ("13_17", 879, "L")],
    "uppercut_tras": [("14_01", 402, "R"), ("13_17", 327, "R")],
    "gancho_corpo": [("13_17", 611, "L")],
    "gancho_corpo_tras": [("13_17", 619, "R")],
}
# Chutes de carateca: (arquivo, quadro de 60 fps da perna mais esticada, perna que chuta).
CHUTES = {
    "circular": [("135_07", 58, "R"), ("135_07", 220, "L"), ("135_07", 386, "R"), ("135_07", 562, "L")],
    "frontal": [("135_04", 187, "R"), ("135_04", 291, "L"), ("135_04", 405, "R")],
    "lateral": [("135_11", 172, "R"), ("135_11", 442, "R"), ("135_11", 786, "L")],
}
# nome: (arquivo, início, fim) em quadros de 30 fps; o fim volta ao começo
GINGA = {
    "boxe_a": ("13_17", 1014, 1098), "boxe_b": ("13_17", 686, 733), "boxe_c": ("13_17", 364, 406),
    "solto_a": ("13_18", 134, 170), "solto_b": ("14_01", 292, 330),
    "firme_a": ("15_13", 341, 376), "firme_b": ("15_13", 844, 879),
    "baixo_a": ("14_02", 1176, 1226), "baixo_b": ("17_10", 438, 476),
}
PASSO = {
    "calmo": ("12_01", 26, 64), "firme": ("82_09", 215, 256), "largo": ("08_05", 24, 58),
    "lento": ("07_04", 14, 58), "comum": ("35_01", 1, 35),
}
# Sair do chão: (arquivo, início, fim) em segundos, até ficar em pé de frente.
LEVANTA = {
    "levanta_costas": ("140_08", 1.40, 5.35),
}
ANTES, DEPOIS = 0.42, 0.50
VOLTA = 0.62  # a perna do chute demora mais para voltar que o braço
CAMPOS = 73


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Clip:
    cache = {}

    def __new__(cls, pasta, nome):
        if nome not in cls.cache:
            o = super().__new__(cls); o._ler(pasta, nome); cls.cache[nome] = o
        return cls.cache[nome]

    def _ler(self, pasta, nome):
        d = load("%s/%s.bvh" % (pasta, nome), 2)
        N = d["names"]
        self.N = N
        R0 = d["R"][0]
        P = d["P"][1:]
        # Orientação relativa à pose em T, em que o corpo olha para +Z.
        R = np.einsum("njab,jcb->njac", d["R"][1:], R0)
        g = lambda k: P[:, N.index(k)]
        self.g = g
        self.leg = float(np.median(np.linalg.norm(g("LeftUpLeg") - g("LeftLeg"), axis=1) + np.linalg.norm(g("LeftLeg") - g("LeftFoot"), axis=1)))
        self.R, self.P, self.T = R, P, d["P"][0]

    def quadros(self, a, b, face, mira=None):
        """a e b em quadros de 60 fps. Devolve CAMPOS números por quadro.

        `mira` (quadro do contato, mão) vira o eixo até o punho cair na linha do adversário."""
        N, g, R, P = self.N, self.g, self.R, self.P
        head = R[:, N.index("Head"), :, 2]
        chest = R[:, N.index("Spine1"), :, 2]
        v = unit(head * [1, 0, 1]) * (1.0 if face == "olhar" else 0.2) + unit(chest * [1, 0, 1]) * (0.0 if face == "olhar" else 1.0)
        v = v[:, [0, 2]]
        if face == "golpe":
            m = v[a:b].mean(0)
            alvo = (g(mira[1]) - g("Hips" if mira[1].endswith("Foot") else "Neck"))[mira[0], [0, 2]]
            self.desvio = float(np.degrees(np.arctan2(m[0] * alvo[1] - m[1] * alvo[0], m @ alvo)))
            v = np.tile(alvo, (len(v), 1))
        else:
            v = gaussian_filter1d(v, 40 if face == "olhar" else 60, axis=0)
        v = v / np.linalg.norm(v, axis=1)[:, None]
        F = np.stack([v[:, 0], 0 * v[:, 0], v[:, 1]], 1)
        U = np.tile([0, 1.0, 0], (len(v), 1))
        S = np.cross(F, U)
        M = np.stack([F, U, S], 1)[a:b]
        L = lambda x: np.einsum("nij,nj->ni", M, x[a:b])
        J = lambda k: g(k)
        feet = (J("LeftFoot") + J("RightFoot")) * 0.5
        base = J("Hips") - feet
        base = np.stack([base[:, 0], J("Hips")[:, 1], base[:, 2]], 1)
        cols = [L(base) / self.leg]
        for k in ("Hips", "Spine1", "Head"):
            q = R[:, N.index(k)]
            cols += [L(q[:, :, 2]), L(q[:, :, 1])]
        cols.append(L(unit(J("Neck1") - J("Hips"))))
        ch = R[:, N.index("Spine1")]
        for lado in ("Right", "Left"):
            sh, el, wr = J(lado + "Arm"), J(lado + "ForeArm"), J(lado + "Hand")
            # Avanço da escápula: o ombro no quadro do peito, descontada a pose em T.
            of = np.einsum("nji,nj->ni", ch, sh - J("Neck")) - (self.T[N.index(lado + "Arm")] - self.T[N.index("Neck")])
            cols.append(np.stack([of[:, 2], of[:, 1], -of[:, 0]], 1)[a:b] / self.leg)
            cols += [L(unit(el - sh)), L(unit(wr - el)), L(unit(J(lado + "HandIndex1") - J(lado + "Hand") + 1e-6))]
        for lado in ("Right", "Left"):
            hi, kn, an, to = J(lado + "UpLeg"), J(lado + "Leg"), J(lado + "Foot"), J(lado + "ToeBase")
            cols += [L(unit(kn - hi)), L(unit(an - kn)), L(unit(to - an))]
            rel = an - feet
            cols.append(L(np.stack([rel[:, 0], an[:, 1], rel[:, 2]], 1)) / self.leg)
        raiz = J("Hips") * [1, 0, 1]
        self.vel = float(np.linalg.norm(raiz[b - 1] - raiz[a]) / self.leg / (b - a) * FPS)
        out = np.concatenate(cols, 1)
        assert out.shape[1] == CAMPOS - 1, out.shape
        if face == "passo":
            # Avanço da bacia medido no próprio rumo da caminhada.
            m = np.linalg.norm(np.cumsum(np.diff(raiz[a:b], axis=0, prepend=raiz[a:a + 1]), axis=0), axis=1) / self.leg
        else:
            m = np.zeros(b - a)
        return np.concatenate([out, m[:, None]], 1)


    def erguer(self, a, b):
        """Do chão até ficar em pé, num eixo só: a frente do peito no último quadro.

        Bacia, tornozelos e punhos são posições em pernas, com a origem embaixo da bacia no fim. Os
        punhos ocupam os campos da escápula, que aqui não servem."""
        N, g, R = self.N, self.g, self.R
        F = unit(R[b - 1, N.index("Spine1"), :, 2] * [1, 0, 1])
        M = np.stack([F, [0, 1.0, 0], np.cross(F, [0, 1.0, 0])])
        L = lambda x: x[a:b] @ M.T
        chao = np.percentile(np.minimum(g("LeftToeBase"), g("RightToeBase"))[:, 1], 5) - 0.03 * self.leg
        origem = g("Hips")[b - 1] * [1, 0, 1] + [0, chao, 0]
        lugar = lambda k: L(g(k) - origem) / self.leg
        cols = [lugar("Hips")]
        for k in ("Hips", "Spine1", "Head"):
            q = R[:, N.index(k)]
            cols += [L(q[:, :, 2]), L(q[:, :, 1])]
        cols.append(L(unit(g("Neck1") - g("Hips"))))
        for lado in ("Right", "Left"):
            sh, el, wr = g(lado + "Arm"), g(lado + "ForeArm"), g(lado + "Hand")
            cols += [lugar(lado + "Hand"), L(unit(el - sh)), L(unit(wr - el)), L(unit(g(lado + "HandIndex1") - wr + 1e-6))]
        for lado in ("Right", "Left"):
            hi, kn, an, to = g(lado + "UpLeg"), g(lado + "Leg"), g(lado + "Foot"), g(lado + "ToeBase")
            cols += [L(unit(kn - hi)), L(unit(an - kn)), L(unit(to - an)), lugar(lado + "Foot")]
        return np.concatenate(cols + [np.zeros((b - a, 1))], 1)


def espelhar(x):
    """Troca a mão da frente: inverte a direita do corpo e permuta braços e pernas."""
    y = x.copy()
    y[:, 24:36], y[:, 36:48] = x[:, 36:48], x[:, 24:36]
    y[:, 48:60], y[:, 60:72] = x[:, 60:72], x[:, 48:60]
    y[:, 2:72:3] *= -1
    return y


def fechar_cotovelo(x, i, limite, lado):
    """O gancho gravado sai de braço quase reto. Dobra o cotovelo sem mudar a linha do punho."""
    y = x.copy()
    u, f = x[:, i + 3:i + 6], x[:, i + 6:i + 9]
    ext = (u * f).sum(1)
    novo = np.where(ext > limite - 0.25, limite - 0.25 + 0.25 * np.tanh((ext - limite + 0.25) / 0.25), ext)
    d = unit(u + f)
    polo = u - d * (u * d).sum(1)[:, None]
    fora = np.tile([0.0, 0.55, lado], (len(x), 1))
    fora = fora - d * (fora * d).sum(1)[:, None]
    polo = unit(unit(polo) * 0.4 + unit(fora))
    meio = np.arccos(np.clip(novo, -1, 1)) / 2
    y[:, i + 3:i + 6] = d * np.cos(meio)[:, None] + polo * np.sin(meio)[:, None]
    y[:, i + 6:i + 9] = d * np.cos(meio)[:, None] - polo * np.sin(meio)[:, None]
    return y


def fechar(x, k, corda):
    """x traz k quadros a mais no fim: mistura a cauda com o começo e fecha o ciclo."""
    n = len(x) - k
    w = np.linspace(1, 0, k)[:, None]
    w = w * w * (3 - 2 * w)
    y = x[:n].copy()
    cauda = x[n:].copy()
    if corda:
        cauda[:, -1] -= x[n, -1] - x[0, -1]
    y[:k] = cauda * w + y[:k] * (1 - w)
    return y


def main():
    pasta, saida = sys.argv[1:3]
    meta, blocos, pos = {}, [], 0

    def por(nome, x, **info):
        nonlocal pos
        meta.setdefault(nome, []).append(dict(at=pos, n=len(x), **info))
        blocos.append(np.clip(np.round(x * 8192), -32767, 32767).astype("<i2")); pos += len(x)

    for nome, lista in GOLPES.items():
        for arq, contato, lado in lista:
            c = Clip(pasta, arq)
            t = contato * 2 + 3  # a marcação foi feita em 30 fps, sem os dois primeiros quadros
            a, b = int(t - ANTES * FPS), int(t + DEPOIS * FPS)
            mao = "Left" if lado == "L" else "Right"
            x = c.quadros(a, b, "golpe", (t, mao + "Hand"))
            # O contato fica um quadro antes de o punho parar de avançar.
            i = 24 if lado == "R" else 36
            frente = x[:, 21] * 0.75 + x[:, i + 3] * 0.4 + x[:, i + 6] * 0.35
            m = t - a
            t += int(np.argmax(frente[m - 5:m + 8])) - 5 - 1
            a, b = int(t - ANTES * FPS), int(t + DEPOIS * FPS)
            x = c.quadros(a, b, "golpe", (t, mao + "Hand"))
            if nome == "gancho":
                x = fechar_cotovelo(x, i, 0.28, -1 if lado == "L" else 1)
            # Tudo é guardado com a esquerda na frente; a luta espelha para o canhoto.
            tras = nome.startswith(("direto", "overhand")) or nome.endswith("_tras")
            if lado != ("R" if tras else "L"):
                x = espelhar(x)
            por(nome, x, hit=t - a, desvio=round(c.desvio, 1))
    for nome, lista in CHUTES.items():
        for arq, t, lado in lista:
            c = Clip(pasta, arq)
            t -= 1  # a canela chega um quadro antes de a perna esticar toda
            a, b = int(t - ANTES * FPS), int(t + VOLTA * FPS)
            x = c.quadros(a, b, "golpe", (t, ("Left" if lado == "L" else "Right") + "Foot"))
            # Guardado com a direita chutando; a luta espelha para a perna da frente e para o canhoto.
            por(nome, espelhar(x) if lado == "L" else x, hit=t - a)
    for nome, (arq, a, b) in GINGA.items():
        c = Clip(pasta, arq)
        a, b = a * 2 + 3, b * 2 + 3
        x = c.quadros(a, b + 20, "olhar")
        y = fechar(x, 20, False)
        pr, pl = y[:, 57], y[:, 69]  # tornozelos à frente
        if pr.mean() > pl.mean():
            y = espelhar(y)
        por(nome, y, mean=[round(float(v), 4) for v in y.mean(0)])
    for nome, (arq, a, b) in PASSO.items():
        c = Clip(pasta, arq)
        a, b = a * 2 + 3, b * 2 + 3
        x = c.quadros(a, b + 10, "passo")
        por(nome, fechar(x, 10, True), stride=float(x[b - a, -1]))
    for nome, (arq, a, b) in LEVANTA.items():
        x = Clip(pasta, arq).erguer(int(a * FPS), int(b * FPS))
        assert np.abs(x).max() < 3.9, nome
        por(nome, x)
    raw = np.concatenate(blocos).tobytes()
    head = json.dumps(dict(fps=FPS, campos=CAMPOS, escala=8192, clipes=meta), separators=(",", ":")).encode()
    body = b"NLM1" + struct.pack("<I", len(head)) + head
    body += b"\0" * ((4 - len(body) % 4) % 4) + raw
    open(saida, "wb").write(gzip.compress(body, 9, mtime=0))
    print(pos, "quadros", len(raw) // 1024, "KB,", len(open(saida, "rb").read()) // 1024, "KB no arquivo")
    for k, v in meta.items():
        print(k, [{q: w for q, w in i.items() if q != "mean"} for i in v])


if __name__ == "__main__":
    main()
